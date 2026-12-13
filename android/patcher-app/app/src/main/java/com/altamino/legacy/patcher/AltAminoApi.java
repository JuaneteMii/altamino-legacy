package com.altamino.legacy.patcher;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

public class AltAminoApi {

    public static final String USER_AGENT =
            "Dalvik/2.1.0 (Linux; U; Android 13; SM-G991B Build/TP1A.220624.014; com.narvii.amino.master/3.5.35161)";

    private static final byte[] DEVICE_KEY = new byte[] {
            (byte) 0xe7, 0x30, (byte) 0x9e, (byte) 0xcc, 0x09, 0x53, (byte) 0xc6, (byte) 0xfa,
            0x60, 0x00, 0x5b, 0x27, 0x65, (byte) 0xf9, (byte) 0x9d, (byte) 0xbb,
            (byte) 0xc9, 0x65, (byte) 0xc8, (byte) 0xe9
    };

    public static class CommunityInfo {
        public final int ndcId;
        public final String name;
        public final String iconUrl;
        public final String rawCommunityJson;
        public final Bitmap iconBitmap;

        public CommunityInfo(int ndcId, String name, String iconUrl, String rawCommunityJson, Bitmap iconBitmap) {
            this.ndcId = ndcId;
            this.name = name;
            this.iconUrl = iconUrl;
            this.rawCommunityJson = rawCommunityJson;
            this.iconBitmap = iconBitmap;
        }
    }

    public static String generateDeviceId() throws Exception {
        byte[] raw = new byte[20];
        raw[0] = 0x19;
        byte[] rnd = new byte[19];
        new SecureRandom().nextBytes(rnd);
        System.arraycopy(rnd, 0, raw, 1, 19);

        Mac mac = Mac.getInstance("HmacSHA1");
        mac.init(new SecretKeySpec(DEVICE_KEY, "HmacSHA1"));
        byte[] sig = mac.doFinal(raw);

        StringBuilder sb = new StringBuilder(80);
        for (byte b : raw) sb.append(String.format(Locale.US, "%02X", b & 0xFF));
        for (byte b : sig) sb.append(String.format(Locale.US, "%02X", b & 0xFF));
        return sb.toString();
    }

    public static CommunityInfo resolveCommunity(String rawInput, String baseDomain) throws Exception {
        String input = rawInput == null ? "" : rawInput.trim();
        if (input.isEmpty()) {
            throw new IllegalArgumentException("Introduce un enlace o ID de comunidad.");
        }
        String domain = normalizeDomain(baseDomain);
        String deviceId = generateDeviceId();

        int ndcId = parseDirectNdcId(input);
        if (ndcId <= 0) {
            ndcId = resolveLinkToNdcId(input, domain, deviceId);
        }

        // Fetch full community info JSON
        String infoUrl = "https://service." + domain + "/api/v1/g/s/community/info?ndcId=" + ndcId;
        String rawJson = httpGetString(infoUrl, deviceId);
        JSONObject root = new JSONObject(rawJson);
        if (root.optInt("api:statuscode", -1) != 0) {
            throw new RuntimeException("Error API AltAmino: " + root.optString("api:message", "Desconocido"));
        }

        JSONObject community = root.getJSONObject("community");
        String name = community.optString("name", "Community x" + ndcId).trim();
        String iconUrl = community.optString("icon", "");
        if (iconUrl.isEmpty() && community.has("promotionalMediaList")) {
            try {
                iconUrl = community.getJSONArray("promotionalMediaList").getJSONArray(0).getString(1);
            } catch (Exception ignored) {}
        }

        Bitmap iconBitmap = null;
        if (!iconUrl.isEmpty()) {
            try {
                byte[] imgBytes = httpGetBytes(iconUrl, null);
                iconBitmap = BitmapFactory.decodeByteArray(imgBytes, 0, imgBytes.length);
            } catch (Exception ignored) {}
        }

        return new CommunityInfo(ndcId, name, iconUrl, rawJson, iconBitmap);
    }

    private static int parseDirectNdcId(String input) {
        String clean = input.trim();
        if (clean.matches("^[xX]?\\d+$")) {
            String digits = clean.replaceAll("[^0-9]", "");
            try {
                return Integer.parseInt(digits);
            } catch (NumberFormatException ignored) {}
        }
        Matcher m = Pattern.compile("/x(\\d+)(?:/|$|\\?)").matcher(clean);
        if (m.find()) {
            try {
                return Integer.parseInt(m.group(1));
            } catch (NumberFormatException ignored) {}
        }
        return -1;
    }

    private static int resolveLinkToNdcId(String link, String domain, String deviceId) throws Exception {
        String encoded = URLEncoder.encode(link, "UTF-8");
        String url = "https://service." + domain + "/api/v1/g/s/link-resolution?q=" + encoded;
        String body = httpGetString(url, deviceId);
        JSONObject root = new JSONObject(body);
        if (root.optInt("api:statuscode", -1) != 0) {
            throw new RuntimeException("No se pudo resolver el enlace: " + root.optString("api:message", "Error"));
        }

        JSONObject linfoV2 = root.optJSONObject("linkInfoV2");
        if (linfoV2 != null) {
            JSONObject ext = linfoV2.optJSONObject("extensions");
            if (ext != null) {
                JSONObject comm = ext.optJSONObject("community");
                if (comm != null && comm.optInt("ndcId", 0) > 0) {
                    return comm.getInt("ndcId");
                }
                JSONObject li = ext.optJSONObject("linkInfo");
                if (li != null && li.optInt("ndcId", 0) > 0) {
                    return li.getInt("ndcId");
                }
            }
        }
        JSONObject linfo = root.optJSONObject("linkInfo");
        if (linfo != null && linfo.optInt("ndcId", 0) > 0) {
            return linfo.getInt("ndcId");
        }
        throw new RuntimeException("El enlace no contiene un ID de comunidad válido.");
    }

    public static String normalizeDomain(String input) {
        String d = input == null ? "" : input.trim().toLowerCase(Locale.US);
        d = d.replaceFirst("^https?://", "");
        d = d.replaceFirst("/.*$", "");
        if (d.startsWith("service.")) d = d.substring("service.".length());
        if (d.startsWith(".")) d = d.substring(1);
        return d.isEmpty() ? "altamino.top" : d;
    }

    private static String httpGetString(String urlStr, String deviceId) throws Exception {
        return new String(httpGetBytes(urlStr, deviceId), StandardCharsets.UTF_8);
    }

    private static byte[] httpGetBytes(String urlStr, String deviceId) throws Exception {
        HttpURLConnection conn = (HttpURLConnection) new URL(urlStr).openConnection();
        conn.setConnectTimeout(15000);
        conn.setReadTimeout(20000);
        conn.setInstanceFollowRedirects(true);
        conn.setRequestProperty("User-Agent", USER_AGENT);
        if (deviceId != null) {
            conn.setRequestProperty("NDCDEVICEID", deviceId);
        }
        int code = conn.getResponseCode();
        InputStream is = (code >= 200 && code < 400) ? conn.getInputStream() : conn.getErrorStream();
        if (is == null) {
            throw new RuntimeException("HTTP " + code + " al conectar con " + urlStr);
        }
        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) != -1) out.write(buf, 0, n);
            if (code < 200 || code >= 400) {
                throw new RuntimeException("HTTP " + code + ": " + new String(out.toByteArray(), StandardCharsets.UTF_8));
            }
            return out.toByteArray();
        } finally {
            is.close();
            conn.disconnect();
        }
    }
}
