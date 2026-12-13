package com.altamino.legacy.patcher;

import com.reandroid.apk.ApkModule;
import com.reandroid.arsc.chunk.xml.AndroidManifestBlock;

import java.io.File;
import java.util.Locale;

public class ApkInspector {

    public static class ApkInfo {
        public final String packageName;
        public final String versionName;
        public final int versionCode;
        public final boolean isCommunityApp;
        public final boolean hasCommunityJson;
        public final String detectedTypeLabel;

        public ApkInfo(String packageName, String versionName, int versionCode,
                       boolean isCommunityApp, boolean hasCommunityJson) {
            this.packageName = packageName;
            this.versionName = versionName;
            this.versionCode = versionCode;
            this.isCommunityApp = isCommunityApp;
            this.hasCommunityJson = hasCommunityJson;
            this.detectedTypeLabel = isCommunityApp ? "COMUNIDAD (x)" : "MASTER";
        }

        public String buildUniquePackageName(int communityNdcId) {
            String verSlug = buildVersionSlug();
            if (isCommunityApp && communityNdcId > 0) {
                return "com.altamino.x" + communityNdcId + ".v" + verSlug;
            }
            return "com.altamino.master.v" + verSlug;
        }

        public String buildVersionSlug() {
            if (versionName != null && !versionName.isEmpty()) {
                String digits = versionName.replaceAll("[^0-9]", "");
                if (!digits.isEmpty()) {
                    if (digits.length() > 10) digits = digits.substring(0, 10);
                    return digits;
                }
            }
            return String.valueOf(Math.max(1, versionCode));
        }

        public String buildOutputFileName(AltAminoApi.CommunityInfo community) {
            String ver = (versionName != null && !versionName.isEmpty())
                    ? versionName.replaceAll("[^0-9A-Za-z._-]", "_")
                    : String.valueOf(versionCode);
            if (isCommunityApp && community != null) {
                String safeName = community.name
                        .replaceAll("[^0-9A-Za-z]+", "_")
                        .replaceAll("^_+|_+$", "");
                if (safeName.isEmpty()) safeName = "Community";
                if (safeName.length() > 24) safeName = safeName.substring(0, 24);
                return safeName + "_x" + community.ndcId + "_v" + ver + "_altamino.apk";
            }
            return "AminoMaster_v" + ver + "_altamino.apk";
        }
    }

    public static ApkInfo inspect(File apkFile) throws Exception {
        try (ApkModule module = ApkModule.loadApkFile(apkFile)) {
            if (!module.hasAndroidManifest()) {
                throw new IllegalArgumentException("El archivo no tiene AndroidManifest.xml válido.");
            }
            AndroidManifestBlock manifest = module.getAndroidManifest();
            String pkg = manifest.getPackageName();
            if (pkg == null || pkg.isEmpty()) {
                throw new IllegalArgumentException("No se pudo leer el package name del APK.");
            }
            String versionName = manifest.getVersionName();
            if (versionName == null) versionName = "1.0";
            Integer vc = manifest.getVersionCode();
            int versionCode = vc != null ? vc : 1;

            boolean hasCommunityJson = module.getInputSource("assets/community.json") != null;
            String lowerPkg = pkg.toLowerCase(Locale.US);

            boolean isMaster = lowerPkg.equals("com.narvii.amino.master")
                    || lowerPkg.startsWith("com.altamino.master");
            boolean isCommunity = !isMaster && (
                    hasCommunityJson
                            || lowerPkg.matches(".*\\.x\\d+.*")
                            || lowerPkg.startsWith("com.narvii.amino.")
                            || lowerPkg.startsWith("com.narvii.x")
            );

            return new ApkInfo(pkg, versionName, versionCode, isCommunity, hasCommunityJson);
        }
    }
}
