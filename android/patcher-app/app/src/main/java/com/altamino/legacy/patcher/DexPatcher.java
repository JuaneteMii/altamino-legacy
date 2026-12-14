package com.altamino.legacy.patcher;

import android.content.Context;

import com.android.tools.smali.dexlib2.DexFileFactory;
import com.android.tools.smali.dexlib2.Opcode;
import com.android.tools.smali.dexlib2.Opcodes;
import com.android.tools.smali.dexlib2.builder.MutableMethodImplementation;
import com.android.tools.smali.dexlib2.builder.instruction.BuilderInstruction11n;
import com.android.tools.smali.dexlib2.builder.instruction.BuilderInstruction11x;
import com.android.tools.smali.dexlib2.builder.instruction.BuilderInstruction21c;
import com.android.tools.smali.dexlib2.builder.instruction.BuilderInstruction31c;
import com.android.tools.smali.dexlib2.builder.instruction.BuilderInstruction31i;
import com.android.tools.smali.dexlib2.dexbacked.DexBackedDexFile;
import com.android.tools.smali.dexlib2.iface.ClassDef;
import com.android.tools.smali.dexlib2.iface.DexFile;
import com.android.tools.smali.dexlib2.iface.Method;
import com.android.tools.smali.dexlib2.iface.MethodImplementation;
import com.android.tools.smali.dexlib2.iface.instruction.Instruction;
import com.android.tools.smali.dexlib2.iface.instruction.OneRegisterInstruction;
import com.android.tools.smali.dexlib2.iface.instruction.ReferenceInstruction;
import com.android.tools.smali.dexlib2.iface.reference.Reference;
import com.android.tools.smali.dexlib2.iface.reference.StringReference;
import com.android.tools.smali.dexlib2.immutable.ImmutableClassDef;
import com.android.tools.smali.dexlib2.immutable.ImmutableDexFile;
import com.android.tools.smali.dexlib2.immutable.ImmutableMethod;
import com.android.tools.smali.dexlib2.immutable.reference.ImmutableStringReference;
import com.android.tools.smali.dexlib2.rewriter.DexRewriter;
import com.android.tools.smali.dexlib2.rewriter.MethodImplementationRewriter;
import com.android.tools.smali.dexlib2.rewriter.MethodParameterRewriter;
import com.android.tools.smali.dexlib2.rewriter.Rewriter;
import com.android.tools.smali.dexlib2.rewriter.RewriterModule;
import com.android.tools.smali.dexlib2.rewriter.Rewriters;
import com.android.tools.smali.dexlib2.iface.MethodParameter;
import com.android.tools.smali.dexlib2.iface.debug.DebugItem;
import com.android.tools.smali.dexlib2.writer.io.MemoryDataStore;
import com.android.tools.smali.dexlib2.writer.pool.DexPool;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

public class DexPatcher {

    public interface Logger {
        void log(String message);
    }

    private static final Set<String> HOST_TARGET_CLASSES = new HashSet<>(Arrays.asList(
            "Lcom/narvii/app/NVApplication;",
            "Lcom/narvii/app/AminoApplication;",
            "Lcom/narvii/app/incubator/IncubatorApplication;",
            "Lcom/narvii/amino/BuildConfig;",
            "Lcom/narvii/util/http/ApiRequest$Builder;",
            "Lcom/narvii/util/http/ApiService;"
    ));

    private static final String OLD_API_REGEX = "^(https?)://([a-zA-Z\\d-_]*).narvii.com(/.*)$";

    public static byte[] patchDex(Context context, byte[] dexBytes, String baseDomain,
                                  int communityNdcId, boolean isCommunityApp, Logger logger) throws Exception {
        DexBackedDexFile dexFile = DexBackedDexFile.fromInputStream(Opcodes.getDefault(),
                new java.io.ByteArrayInputStream(dexBytes));

        boolean modified = false;
        List<ClassDef> outClasses = new ArrayList<>();

        for (ClassDef classDef : dexFile.getClasses()) {
            String type = classDef.getType();

            if ("Lcom/narvii/util/NativeHelper;".equals(type)) {
                boolean isV11 = detectV11NativeHelper(classDef);
                String assetName = isV11 ? "native_helper_v11.dex" : "native_helper_v18.dex";
                ClassDef replacement = loadNativeHelperClass(context, assetName);
                outClasses.add(replacement);
                modified = true;
                logger.log("  • NativeHelper reemplazado (" + (isV11 ? "v1.0-v1.1" : "v1.8-v3.4") + ")");
                continue;
            }

            if (HOST_TARGET_CLASSES.contains(type)
                    || "Lcom/narvii/util/http/ApiService$WrappedRequest;".equals(type)
                    || "Lcom/narvii/util/PreferencesHelper;".equals(type)
                    || (isCommunityApp && communityNdcId > 0 && "Lcom/narvii/util/PackageUtils;".equals(type))
                    || type.startsWith("Lcom/narvii/master/")
                    || type.startsWith("Lcom/narvii/headlines/")) {
                ClassDef patched = patchClass(classDef, baseDomain, communityNdcId, isCommunityApp, logger);
                if (patched != classDef) {
                    modified = true;
                }
                outClasses.add(patched);
            } else {
                outClasses.add(classDef);
            }
        }

        if (!modified) {
            return null;
        }

        // Strip debug_info_item parameter names & debug items to prevent ART verifier
        // "Bad index for debug_info_item parameter_name" errors on older obfuscated DEX files.
        DexRewriter debugStripper = new DexRewriter(new RewriterModule() {
            @Override
            public Rewriter<MethodParameter> getMethodParameterRewriter(Rewriters rewriters) {
                return new MethodParameterRewriter(rewriters) {
                    @Override
                    public MethodParameter rewrite(MethodParameter param) {
                        return new RewrittenMethodParameter(param) {
                            @Override
                            public String getName() {
                                return null;
                            }
                        };
                    }
                };
            }

            @Override
            public Rewriter<MethodImplementation> getMethodImplementationRewriter(Rewriters rewriters) {
                return new MethodImplementationRewriter(rewriters) {
                    @Override
                    public MethodImplementation rewrite(MethodImplementation impl) {
                        return new RewrittenMethodImplementation(impl) {
                            @Override
                            public Iterable<? extends DebugItem> getDebugItems() {
                                return Collections.emptyList();
                            }
                        };
                    }
                };
            }
        });

        DexFile cleanedDex = debugStripper.getDexFileRewriter().rewrite(
                new ImmutableDexFile(dexFile.getOpcodes(), outClasses));
        MemoryDataStore store = new MemoryDataStore();
        DexPool.writeTo(store, cleanedDex);
        byte[] raw = store.getBuffer();
        return Arrays.copyOf(raw, store.getSize());
    }

    private static boolean detectV11NativeHelper(ClassDef nhClass) {
        // In v1.0-v1.1, NativeHelper.g() does not exist or signature differs; check for method 'a' taking (Context)
        boolean hasTwoArgSig = false;
        for (Method m : nhClass.getMethods()) {
            if ("a".equals(m.getName()) && m.getParameterTypes().size() == 2) {
                hasTwoArgSig = true;
                break;
            }
        }
        // In v1.8-v3.4 NativeHelper has static method c(byte[]) or a(byte[]) returning String,
        // whereas v1.0-v1.1 has fewer methods (~10 vs ~15). Check for "getDeviceId" or "b" signature:
        int methodCount = 0;
        for (Method ignored : nhClass.getMethods()) methodCount++;
        return !hasTwoArgSig && methodCount <= 12;
    }

    private static ClassDef loadNativeHelperClass(Context context, String assetName) throws Exception {
        byte[] bytes;
        try (InputStream is = context.getAssets().open(assetName)) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) != -1) out.write(buf, 0, n);
            bytes = out.toByteArray();
        }
        DexBackedDexFile nhDex = DexBackedDexFile.fromInputStream(Opcodes.getDefault(),
                new java.io.ByteArrayInputStream(bytes));
        for (ClassDef cd : nhDex.getClasses()) {
            if ("Lcom/narvii/util/NativeHelper;".equals(cd.getType())) {
                return ImmutableClassDef.of(cd);
            }
        }
        throw new IllegalStateException("No se encontró NativeHelper en " + assetName);
    }

    private static ClassDef patchClass(ClassDef classDef, String baseDomain,
                                       int communityNdcId, boolean isCommunityApp, Logger logger) {
        String type = classDef.getType();
        boolean classChanged = false;
        List<Method> newDirectMethods = new ArrayList<>();
        List<Method> newVirtualMethods = new ArrayList<>();

        for (Method method : classDef.getDirectMethods()) {
            Method updated = patchMethod(method, type, baseDomain, communityNdcId, isCommunityApp, logger);
            if (updated != method) classChanged = true;
            newDirectMethods.add(updated);
        }
        for (Method method : classDef.getVirtualMethods()) {
            Method updated = patchMethod(method, type, baseDomain, communityNdcId, isCommunityApp, logger);
            if (updated != method) classChanged = true;
            newVirtualMethods.add(updated);
        }

        if (!classChanged) {
            return classDef;
        }

        // Preserve staticFields & instanceFields explicitly (10-arg constructor)
        List<com.android.tools.smali.dexlib2.iface.Field> staticFields = new ArrayList<>();
        for (com.android.tools.smali.dexlib2.iface.Field f : classDef.getStaticFields()) {
            staticFields.add(f);
        }
        List<com.android.tools.smali.dexlib2.iface.Field> instanceFields = new ArrayList<>();
        for (com.android.tools.smali.dexlib2.iface.Field f : classDef.getInstanceFields()) {
            instanceFields.add(f);
        }

        return new ImmutableClassDef(
                classDef.getType(),
                classDef.getAccessFlags(),
                classDef.getSuperclass(),
                classDef.getInterfaces(),
                classDef.getSourceFile(),
                classDef.getAnnotations(),
                staticFields,
                instanceFields,
                newDirectMethods,
                newVirtualMethods
        );
    }

    private static Method patchMethod(Method method, String type, String baseDomain,
                                      int communityNdcId, boolean isCommunityApp, Logger logger) {
        // 1. ApiService.userAgent(NVContext) -> compliant UA
        if ("Lcom/narvii/util/http/ApiService;".equals(type)
                && "userAgent".equals(method.getName())
                && "Ljava/lang/String;".equals(method.getReturnType())) {
            logger.log("  • ApiService.userAgent() parcheado");
            return makeReturnStringMethod(method, AltAminoApi.USER_AGENT);
        }
        // 2. ApiService$WrappedRequest.verifySig([B, String)Z -> true
        if ("Lcom/narvii/util/http/ApiService$WrappedRequest;".equals(type)
                && "verifySig".equals(method.getName())
                && "Z".equals(method.getReturnType())) {
            logger.log("  • WrappedRequest.verifySig() -> true");
            return makeReturnBoolMethod(method, true);
        }
        // 3. PackageUtils.getCommunityIdFromPackageName()I -> communityNdcId
        if (isCommunityApp && communityNdcId > 0
                && "Lcom/narvii/util/PackageUtils;".equals(type)
                && "getCommunityIdFromPackageName".equals(method.getName())
                && "I".equals(method.getReturnType())) {
            logger.log("  • PackageUtils.getCommunityIdFromPackageName() -> " + communityNdcId);
            return makeReturnIntMethod(method, communityNdcId);
        }
        // 3b. Keep built-in default home background & primary color (ignore AltAmino dark hallway theme)
        if ("Lcom/narvii/util/PreferencesHelper;".equals(type)
                && "getMasterMediaList".equals(method.getName())
                && "Ljava/util/List;".equals(method.getReturnType())) {
            logger.log("  • PreferencesHelper.getMasterMediaList() -> null (default bg)");
            return makeReturnNullMethod(method);
        }
        if ("Lcom/narvii/util/PreferencesHelper;".equals(type)
                && "getMasterThemeColor".equals(method.getName())
                && "I".equals(method.getReturnType())) {
            logger.log("  • PreferencesHelper.getMasterThemeColor() -> -1 (default color)");
            return makeReturnIntMethod(method, -1);
        }
        // 4. String constant rewrites in host/API/appearance classes
        if ((HOST_TARGET_CLASSES.contains(type)
                || type.startsWith("Lcom/narvii/master/")
                || type.startsWith("Lcom/narvii/headlines/"))
                && method.getImplementation() != null) {
            return rewriteMethodStrings(method, type, baseDomain);
        }
        return method;
    }

    private static Method rewriteMethodStrings(Method method, String classType, String baseDomain) {
        MethodImplementation impl = method.getImplementation();
        if (impl == null) return method;

        boolean changed = false;
        MutableMethodImplementation mutable = new MutableMethodImplementation(impl);
        List<com.android.tools.smali.dexlib2.builder.BuilderInstruction> insns = mutable.getInstructions();

        for (int i = 0; i < insns.size(); i++) {
            Instruction insn = insns.get(i);
            if (!(insn instanceof ReferenceInstruction) || !(insn instanceof OneRegisterInstruction)) {
                continue;
            }
            Reference ref = ((ReferenceInstruction) insn).getReference();
            if (!(ref instanceof StringReference)) continue;

            String orig = ((StringReference) ref).getString();
            String replaced = replaceHostString(orig, classType, baseDomain);
            if (replaced != null && !replaced.equals(orig)) {
                int reg = ((OneRegisterInstruction) insn).getRegisterA();
                Opcode op = insn.getOpcode();
                if (op == Opcode.CONST_STRING) {
                    mutable.replaceInstruction(i, new BuilderInstruction21c(
                            Opcode.CONST_STRING, reg, new ImmutableStringReference(replaced)));
                    changed = true;
                } else if (op == Opcode.CONST_STRING_JUMBO) {
                    mutable.replaceInstruction(i, new BuilderInstruction31c(
                            Opcode.CONST_STRING_JUMBO, reg, new ImmutableStringReference(replaced)));
                    changed = true;
                }
            }
        }

        if (!changed) return method;

        return new ImmutableMethod(
                method.getDefiningClass(),
                method.getName(),
                method.getParameters(),
                method.getReturnType(),
                method.getAccessFlags(),
                method.getAnnotations(),
                method.getHiddenApiRestrictions(),
                mutable
        );
    }

    private static String replaceHostString(String s, String classType, String baseDomain) {
        if (s == null) return null;
        if ("/client-config/appearance-settings".equals(s) || "client-config/appearance-settings".equals(s)) {
            return "/client-config/disabled-appearance";
        }
        if (!HOST_TARGET_CLASSES.contains(classType)) {
            return null;
        }
        if (".narvii.com".equals(s)) {
            return "." + baseDomain;
        }
        if ("service.narvii.com".equals(s)) {
            return "service." + baseDomain;
        }
        if ("up1.narvii.com".equals(s)) {
            return "up1." + baseDomain;
        }
        if (OLD_API_REGEX.equals(s)) {
            return "^(https?)://([a-zA-Z\\d-_]*)." + baseDomain + "(/.*)$";
        }
        if ("Lcom/narvii/util/http/ApiRequest$Builder;".equals(classType) && "http://".equals(s)) {
            return "https://";
        }
        if (s.contains("narvii.com")) {
            return s.replace("narvii.com", baseDomain);
        }
        return null;
    }

    private static Method makeReturnStringMethod(Method method, String value) {
        int paramRegs = countParamRegisters(method);
        MutableMethodImplementation impl = new MutableMethodImplementation(1 + paramRegs);
        impl.addInstruction(new BuilderInstruction21c(
                Opcode.CONST_STRING, 0, new ImmutableStringReference(value)));
        impl.addInstruction(new BuilderInstruction11x(Opcode.RETURN_OBJECT, 0));
        return copyMethodWithImpl(method, impl);
    }

    private static Method makeReturnNullMethod(Method method) {
        int paramRegs = countParamRegisters(method);
        MutableMethodImplementation impl = new MutableMethodImplementation(1 + paramRegs);
        impl.addInstruction(new BuilderInstruction11n(Opcode.CONST_4, 0, 0));
        impl.addInstruction(new BuilderInstruction11x(Opcode.RETURN_OBJECT, 0));
        return copyMethodWithImpl(method, impl);
    }

    private static Method makeReturnBoolMethod(Method method, boolean value) {
        int paramRegs = countParamRegisters(method);
        MutableMethodImplementation impl = new MutableMethodImplementation(1 + paramRegs);
        impl.addInstruction(new BuilderInstruction11n(Opcode.CONST_4, 0, value ? 1 : 0));
        impl.addInstruction(new BuilderInstruction11x(Opcode.RETURN, 0));
        return copyMethodWithImpl(method, impl);
    }

    private static Method makeReturnIntMethod(Method method, int value) {
        int paramRegs = countParamRegisters(method);
        MutableMethodImplementation impl = new MutableMethodImplementation(1 + paramRegs);
        impl.addInstruction(new BuilderInstruction31i(Opcode.CONST, 0, value));
        impl.addInstruction(new BuilderInstruction11x(Opcode.RETURN, 0));
        return copyMethodWithImpl(method, impl);
    }

    private static int countParamRegisters(Method method) {
        boolean isStatic = (method.getAccessFlags() & 0x8) != 0;
        int regs = isStatic ? 0 : 1;
        for (CharSequence p : method.getParameterTypes()) {
            char c = p.charAt(0);
            regs += (c == 'J' || c == 'D') ? 2 : 1;
        }
        return regs;
    }

    private static Method copyMethodWithImpl(Method method, MethodImplementation impl) {
        return new ImmutableMethod(
                method.getDefiningClass(),
                method.getName(),
                method.getParameters(),
                method.getReturnType(),
                method.getAccessFlags(),
                method.getAnnotations(),
                method.getHiddenApiRestrictions(),
                impl
        );
    }
}
