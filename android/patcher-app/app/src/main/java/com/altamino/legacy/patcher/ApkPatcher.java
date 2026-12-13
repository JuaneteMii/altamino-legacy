package com.altamino.legacy.patcher;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;

import com.android.apksig.ApkSigner;
import com.reandroid.apk.ApkModule;
import com.reandroid.archive.ByteInputSource;
import com.reandroid.archive.InputSource;
import com.reandroid.arsc.chunk.TableBlock;
import com.reandroid.arsc.chunk.xml.AndroidManifestBlock;
import com.reandroid.arsc.chunk.xml.ResXmlAttribute;
import com.reandroid.arsc.chunk.xml.ResXmlElement;
import com.reandroid.arsc.value.Entry;
import com.reandroid.arsc.value.ResValue;
import com.reandroid.arsc.value.ValueType;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.Certificate;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Date;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;

public class ApkPatcher {

    public interface Logger {
        void log(String msg);
    }

    public static File patchApk(Context context,
                                File inputApk,
                                ApkInspector.ApkInfo apkInfo,
                                AltAminoApi.CommunityInfo community,
                                String baseDomain,
                                Logger logger) throws Exception {
        String domain = AltAminoApi.normalizeDomain(baseDomain);
        int ndcId = (apkInfo.isCommunityApp && community != null) ? community.ndcId : 0;
        String newPkg = apkInfo.buildUniquePackageName(ndcId);

        File outDir = new File(context.getCacheDir(), "patched");
        if (!outDir.exists()) outDir.mkdirs();

        File unsignedApk = new File(outDir, "unsigned_tmp.apk");
        File signedApk = new File(outDir, apkInfo.buildOutputFileName(community));
        if (unsignedApk.exists()) unsignedApk.delete();
        if (signedApk.exists()) signedApk.delete();

        logger.log(context.getString(R.string.log_opening_apk, apkInfo.packageName, apkInfo.versionName));
        try (ApkModule module = ApkModule.loadApkFile(inputApk)) {

            // 1. Patch AndroidManifest.xml (unique package name, authorities, permissions, label)
            logger.log(context.getString(R.string.log_renaming_pkg, newPkg));
            patchManifest(module, apkInfo.packageName, newPkg,
                    apkInfo.isCommunityApp && community != null ? community.name : null);

            // 1b. Rename PackageBlock in resources.arsc so getResources().getIdentifier(..., getPackageName())
            // (used by FlexLayout and Amino views) resolves every resource ID properly!
            renamePackageInResources(module, apkInfo.packageName, newPkg);

            // 2. If Community app: update app_name in resources.arsc, assets/community.json, and launcher icons
            if (apkInfo.isCommunityApp && community != null) {
                logger.log(context.getString(R.string.log_updating_name, community.name));
                patchAppNameInResources(module, community.name);

                logger.log(context.getString(R.string.log_saving_community_json, community.ndcId));
                byte[] jsonBytes = community.rawCommunityJson.getBytes(StandardCharsets.UTF_8);
                module.add(new ByteInputSource(jsonBytes, "assets/community.json"));

                if (community.iconBitmap != null) {
                    int iconCount = replaceLauncherIcons(module, community.iconBitmap);
                    logger.log(context.getString(R.string.log_icons_replaced, iconCount));
                }
            }

            // 3. Patch all classes*.dex files
            List<String> dexPaths = new ArrayList<>();
            for (InputSource src : module.listInputSources()) {
                String p = src.getAlias();
                if (p != null && p.matches("^classes\\d*\\.dex$")) {
                    dexPaths.add(p);
                }
            }
            logger.log(context.getString(R.string.log_patching_dex, dexPaths.size(), domain));
            for (String dexPath : dexPaths) {
                InputSource src = module.getInputSource(dexPath);
                byte[] origBytes = readAll(src.openStream());
                byte[] patchedBytes = DexPatcher.patchDex(context, origBytes, domain, ndcId,
                        apkInfo.isCommunityApp, logger::log);
                if (patchedBytes != null) {
                    module.add(new ByteInputSource(patchedBytes, dexPath));
                    logger.log(context.getString(R.string.log_dex_updated, dexPath));
                }
            }

            // 4. Remove old signatures in META-INF/
            module.removeDir("META-INF");

            logger.log(context.getString(R.string.log_packaging_apk));
            module.writeApk(unsignedApk);
        }

        // 5. Sign APK with Google apksig (v1 + v2 + v3)
        logger.log(context.getString(R.string.log_signing_apk));
        signApk(context, unsignedApk, signedApk);
        unsignedApk.delete();

        logger.log(context.getString(R.string.log_apk_ready, signedApk.getName()));
        return signedApk;
    }

    private static void patchManifest(ApkModule module, String oldPkg, String newPkg, String newLabel) {
        AndroidManifestBlock manifest = module.getAndroidManifest();
        manifest.setPackageName(newPkg);

        ResXmlElement root = manifest.getManifestElement();
        if (root != null) {
            rewriteElementRecursive(root, oldPkg, newPkg);
            if (newLabel != null && !newLabel.isEmpty()) {
                ResXmlElement appEl = manifest.getApplicationElement();
                if (appEl != null) {
                    ResXmlAttribute labelAttr = appEl.searchAttributeByResourceId(0x01010001); // android:label
                    if (labelAttr != null) {
                        labelAttr.setValueAsString(newLabel);
                    }
                }
            }
        }
        manifest.refresh();
    }

    private static void rewriteElementRecursive(ResXmlElement el, String oldPkg, String newPkg) {
        String tag = el.getName();
        boolean isComponentTag = "application".equals(tag)
                || "activity".equals(tag)
                || "activity-alias".equals(tag)
                || "service".equals(tag)
                || "receiver".equals(tag)
                || "provider".equals(tag);
        boolean isPermTag = "permission".equals(tag)
                || "uses-permission".equals(tag)
                || "uses-permission-sdk-23".equals(tag);

        Iterator<ResXmlAttribute> it = el.getAttributes();
        while (it.hasNext()) {
            ResXmlAttribute attr = it.next();
            if (attr.getValueType() != ValueType.STRING) continue;
            String val = attr.getValueAsString();
            if (val == null || val.isEmpty()) continue;

            String attrName = attr.getName();
            int resId = attr.getNameId();
            boolean isAndroidName = (resId == 0x01010003) || "name".equals(attrName);
            boolean isTargetActivity = (resId == 0x01010402) || "targetActivity".equals(attrName);
            boolean isAuthorities = (resId == 0x01010018) || "authorities".equals(attrName);
            boolean isPermissionAttr = (resId == 0x01010006) || "permission".equals(attrName)
                    || "readPermission".equals(attrName) || "writePermission".equals(attrName);

            // 1. Component class names (android:name / android:targetActivity):
            // NEVER rename oldPkg -> newPkg! Instead expand relative ".Foo" -> oldPkg + ".Foo"
            // so Android still finds the real Java class inside classes.dex.
            if (isComponentTag && (isAndroidName || isTargetActivity)) {
                if (val.startsWith(".")) {
                    attr.setValueAsString(oldPkg + val);
                } else if (!val.contains(".")) {
                    attr.setValueAsString(oldPkg + "." + val);
                }
                continue;
            }

            // 2. Provider authorities: MUST be unique per installed APK!
            if (isAuthorities) {
                String updated = val.replace(oldPkg, newPkg);
                updated = updated.replaceAll("com\\.narvii\\.amino\\.account\\.[^;]+", newPkg + ".account");
                if (updated.equals(val) && !updated.contains(newPkg)) {
                    updated = newPkg + "." + val;
                }
                if (!updated.equals(val)) {
                    attr.setValueAsString(updated);
                }
                continue;
            }

            // 3. Custom permissions (ACCESS_ACCOUNT, C2D_MESSAGE, etc.) & category names for GCM/FCM
            if (isPermTag || isPermissionAttr || "category".equals(tag) || "action".equals(tag)) {
                String updated = val;
                if (updated.contains(oldPkg)) {
                    updated = updated.replace(oldPkg, newPkg);
                }
                if (updated.contains("com.narvii.amino.ACCESS_ACCOUNT")) {
                    updated = updated.replace("com.narvii.amino.ACCESS_ACCOUNT", newPkg + ".ACCESS_ACCOUNT");
                }
                if (updated.startsWith("com.narvii.amino.account.")) {
                    updated = newPkg + ".account";
                }
                if (!updated.equals(val)) {
                    attr.setValueAsString(updated);
                }
            }
        }
        for (ResXmlElement child : el.listElements()) {
            rewriteElementRecursive(child, oldPkg, newPkg);
        }
    }

    private static void renamePackageInResources(ApkModule module, String oldPkg, String newPkg) {
        try {
            if (!module.hasTableBlock()) return;
            TableBlock table = module.getTableBlock();
            for (com.reandroid.arsc.chunk.PackageBlock pb : table.listPackages()) {
                String name = pb.getName();
                if (name == null || name.equals(oldPkg) || name.startsWith("com.narvii.")) {
                    pb.setName(newPkg);
                }
            }
            table.refresh();
        } catch (Exception ignored) {}
    }

    private static void patchAppNameInResources(ApkModule module, String newName) {
        try {
            if (!module.hasTableBlock()) return;
            TableBlock table = module.getTableBlock();
            com.reandroid.arsc.model.ResourceEntry resEntry = table.getLocalResource("string", "app_name");
            if (resEntry != null) {
                for (Entry entry : resEntry) {
                    ResValue val = entry.getResValue();
                    if (val != null && val.getValueType() == ValueType.STRING) {
                        val.setValueAsString(newName);
                    }
                }
            }
            table.refresh();
        } catch (Exception ignored) {}
    }

    private static int replaceLauncherIcons(ApkModule module, Bitmap newIcon) {
        int replaced = 0;
        List<String> iconPaths = new ArrayList<>();
        for (InputSource src : module.listInputSources()) {
            String p = src.getAlias();
            if (p == null) continue;
            String low = p.toLowerCase(Locale.US);
            if ((low.startsWith("res/mipmap") || low.startsWith("res/drawable"))
                    && (low.endsWith(".png") || low.endsWith(".webp"))
                    && (low.contains("ic_launcher") || low.contains("app_icon"))) {
                iconPaths.add(p);
            }
        }

        for (String path : iconPaths) {
            try {
                InputSource src = module.getInputSource(path);
                byte[] origBytes = readAll(src.openStream());
                BitmapFactory.Options opts = new BitmapFactory.Options();
                opts.inJustDecodeBounds = true;
                BitmapFactory.decodeByteArray(origBytes, 0, origBytes.length, opts);
                int w = opts.outWidth > 0 ? opts.outWidth : 192;
                int h = opts.outHeight > 0 ? opts.outHeight : 192;

                Bitmap scaled = Bitmap.createScaledBitmap(newIcon, w, h, true);
                ByteArrayOutputStream pngOut = new ByteArrayOutputStream();
                scaled.compress(Bitmap.CompressFormat.PNG, 100, pngOut);
                if (scaled != newIcon) scaled.recycle();

                module.add(new ByteInputSource(pngOut.toByteArray(), path));
                replaced++;
            } catch (Exception ignored) {}
        }
        return replaced;
    }

    private static void signApk(Context context, File inputApk, File outputApk) throws Exception {
        KeyStore ks = getOrCreateKeystore(context);
        char[] pass = "altamino".toCharArray();
        PrivateKey key = (PrivateKey) ks.getKey("altamino", pass);
        Certificate[] chain = ks.getCertificateChain("altamino");
        List<X509Certificate> certs = new ArrayList<>();
        for (Certificate c : chain) {
            certs.add((X509Certificate) c);
        }

        ApkSigner.SignerConfig signerConfig = new ApkSigner.SignerConfig.Builder(
                "altamino", key, certs).build();

        ApkSigner signer = new ApkSigner.Builder(Collections.singletonList(signerConfig))
                .setInputApk(inputApk)
                .setOutputApk(outputApk)
                .setV1SigningEnabled(true)
                .setV2SigningEnabled(true)
                .setV3SigningEnabled(true)
                .setMinSdkVersion(16)
                .build();
        signer.sign();
    }

    private static KeyStore getOrCreateKeystore(Context context) throws Exception {
        File ksFile = new File(context.getFilesDir(), "altamino_legacy.bks");
        char[] pass = "altamino".toCharArray();
        KeyStore ks = KeyStore.getInstance(KeyStore.getDefaultType());

        if (ksFile.exists()) {
            try (FileInputStream fis = new FileInputStream(ksFile)) {
                ks.load(fis, pass);
                if (ks.containsAlias("altamino")) {
                    return ks;
                }
            } catch (Exception ignored) {
                ksFile.delete();
            }
        }

        // Load bundled pre-generated debug keystore from assets/altamino_signing.bks (or pkcs12)
        ks = KeyStore.getInstance("PKCS12");
        try (InputStream is = context.getAssets().open("altamino_signing.p12")) {
            ks.load(is, pass);
        }
        return ks;
    }

    private static byte[] readAll(InputStream is) throws Exception {
        try (InputStream in = is) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[16384];
            int n;
            while ((n = in.read(buf)) != -1) out.write(buf, 0, n);
            return out.toByteArray();
        }
    }
}
