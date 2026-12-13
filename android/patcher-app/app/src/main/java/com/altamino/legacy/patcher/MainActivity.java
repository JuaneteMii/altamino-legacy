package com.altamino.legacy.patcher;

import android.content.Intent;
import android.database.Cursor;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.view.View;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.content.ContextCompat;
import androidx.core.content.FileProvider;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends AppCompatActivity {

    private TextView tvApkFileName, tvApkTypeBadge, tvApkVersion, tvApkPackageInfo;
    private LinearLayout layoutApkMeta, sectionCommunity, layoutCommunityPreview, layoutResultActions;
    private EditText etCommunityLink, etServerDomain;
    private ImageView ivCommunityIcon;
    private TextView tvCommunityName, tvCommunityId, tvLog;
    private TextView btnSelectApk, btnResolveCommunity, btnPatchApk, btnInstallApk, btnSaveApk;
    private TextView btnDomainDefault, btnDomainMirror;
    private ProgressBar progressBar;

    private final ExecutorService executor = Executors.newSingleThreadExecutor();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final StringBuilder logBuffer = new StringBuilder();

    private File selectedApkFile;
    private ApkInspector.ApkInfo currentApkInfo;
    private AltAminoApi.CommunityInfo resolvedCommunity;
    private File lastPatchedApk;

    private final ActivityResultLauncher<String[]> pickApkLauncher =
            registerForActivityResult(new ActivityResultContracts.OpenDocument(), uri -> {
                if (uri != null) {
                    onApkSelected(uri);
                }
            });

    private final ActivityResultLauncher<String> saveApkLauncher =
            registerForActivityResult(new ActivityResultContracts.CreateDocument("application/vnd.android.package-archive"), uri -> {
                if (uri != null && lastPatchedApk != null && lastPatchedApk.exists()) {
                    savePatchedApkToUri(uri);
                }
            });

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        tvApkFileName = findViewById(R.id.tvApkFileName);
        tvApkTypeBadge = findViewById(R.id.tvApkTypeBadge);
        tvApkVersion = findViewById(R.id.tvApkVersion);
        tvApkPackageInfo = findViewById(R.id.tvApkPackageInfo);
        layoutApkMeta = findViewById(R.id.layoutApkMeta);
        sectionCommunity = findViewById(R.id.sectionCommunity);
        layoutCommunityPreview = findViewById(R.id.layoutCommunityPreview);
        layoutResultActions = findViewById(R.id.layoutResultActions);
        etCommunityLink = findViewById(R.id.etCommunityLink);
        etServerDomain = findViewById(R.id.etServerDomain);
        ivCommunityIcon = findViewById(R.id.ivCommunityIcon);
        tvCommunityName = findViewById(R.id.tvCommunityName);
        tvCommunityId = findViewById(R.id.tvCommunityId);
        tvLog = findViewById(R.id.tvLog);
        btnSelectApk = findViewById(R.id.btnSelectApk);
        btnResolveCommunity = findViewById(R.id.btnResolveCommunity);
        btnPatchApk = findViewById(R.id.btnPatchApk);
        btnInstallApk = findViewById(R.id.btnInstallApk);
        btnSaveApk = findViewById(R.id.btnSaveApk);
        btnDomainDefault = findViewById(R.id.btnDomainDefault);
        btnDomainMirror = findViewById(R.id.btnDomainMirror);
        progressBar = findViewById(R.id.progressBar);

        btnSelectApk.setOnClickListener(v -> pickApkLauncher.launch(new String[]{
                "application/vnd.android.package-archive", "application/octet-stream", "*/*"
        }));

        btnDomainDefault.setOnClickListener(v -> etServerDomain.setText("altamino.top"));
        btnDomainMirror.setOnClickListener(v -> etServerDomain.setText("mirror.altamino.top"));

        btnResolveCommunity.setOnClickListener(v -> resolveCommunityAsync());
        btnPatchApk.setOnClickListener(v -> startPatchingAsync());
        btnInstallApk.setOnClickListener(v -> installLastPatchedApk());
        btnSaveApk.setOnClickListener(v -> {
            if (lastPatchedApk != null) {
                saveApkLauncher.launch(lastPatchedApk.getName());
            }
        });

        updatePatchButtonState();
    }

    private void onApkSelected(Uri uri) {
        setBusy(true);
        layoutResultActions.setVisibility(View.GONE);
        resolvedCommunity = null;
        layoutCommunityPreview.setVisibility(View.GONE);
        clearLog();
        appendLog("Copiando y analizando APK...");

        String displayName = queryFileName(uri);
        tvApkFileName.setText(displayName);

        executor.execute(() -> {
            try {
                File tmp = new File(getCacheDir(), "input_selected.apk");
                try (InputStream is = getContentResolver().openInputStream(uri);
                     FileOutputStream fos = new FileOutputStream(tmp)) {
                    if (is == null) throw new IllegalStateException("No se pudo abrir el archivo.");
                    byte[] buf = new byte[16384];
                    int n;
                    while ((n = is.read(buf)) != -1) fos.write(buf, 0, n);
                }

                ApkInspector.ApkInfo info = ApkInspector.inspect(tmp);
                selectedApkFile = tmp;
                currentApkInfo = info;

                mainHandler.post(() -> {
                    setBusy(false);
                    layoutApkMeta.setVisibility(View.VISIBLE);
                    tvApkTypeBadge.setText(info.detectedTypeLabel);
                    int badgeColor = ContextCompat.getColor(this,
                            info.isCommunityApp ? R.color.amino_badge_community : R.color.amino_badge_master);
                    GradientDrawable gd = new GradientDrawable();
                    gd.setColor(badgeColor);
                    gd.setCornerRadius(24f);
                    tvApkTypeBadge.setBackground(gd);
                    tvApkTypeBadge.setTextColor(ContextCompat.getColor(this,
                            info.isCommunityApp ? R.color.amino_green_text : R.color.amino_text_primary));

                    tvApkVersion.setText("v" + info.versionName + " (" + info.versionCode + ")");
                    if (info.isCommunityApp) {
                        sectionCommunity.setVisibility(View.VISIBLE);
                        tvApkPackageInfo.setText("Paquete original: " + info.packageName
                                + "\nIntroduce el enlace de la comunidad para obtener su ID, nombre e icono.");
                        appendLog("Detectado: APK de COMUNIDAD (" + info.packageName + ", v" + info.versionName + ")");
                    } else {
                        sectionCommunity.setVisibility(View.GONE);
                        String targetPkg = info.buildUniquePackageName(0);
                        tvApkPackageInfo.setText("Paquete original: " + info.packageName
                                + "\nNuevo paquete: " + targetPkg);
                        appendLog("Detectado: Amino MASTER (" + info.packageName + ", v" + info.versionName + ")");
                        appendLog("Nuevo ID único: " + targetPkg);
                    }
                    updatePatchButtonState();
                });
            } catch (Exception e) {
                mainHandler.post(() -> {
                    setBusy(false);
                    currentApkInfo = null;
                    selectedApkFile = null;
                    layoutApkMeta.setVisibility(View.GONE);
                    sectionCommunity.setVisibility(View.GONE);
                    tvApkPackageInfo.setText("Error: " + e.getMessage());
                    appendLog("ERROR al analizar APK: " + e.getMessage());
                    updatePatchButtonState();
                });
            }
        });
    }

    private void resolveCommunityAsync() {
        String link = etCommunityLink.getText().toString().trim();
        String domain = etServerDomain.getText().toString().trim();
        if (link.isEmpty()) {
            Toast.makeText(this, "Introduce el enlace o ID de la comunidad", Toast.LENGTH_SHORT).show();
            return;
        }

        setBusy(true);
        appendLog("Resolviendo comunidad desde " + AltAminoApi.normalizeDomain(domain) + "...");

        executor.execute(() -> {
            try {
                AltAminoApi.CommunityInfo info = AltAminoApi.resolveCommunity(link, domain);
                resolvedCommunity = info;
                mainHandler.post(() -> {
                    setBusy(false);
                    layoutCommunityPreview.setVisibility(View.VISIBLE);
                    tvCommunityName.setText(info.name);
                    String targetPkg = currentApkInfo != null
                            ? currentApkInfo.buildUniquePackageName(info.ndcId)
                            : ("com.altamino.x" + info.ndcId);
                    tvCommunityId.setText("ID: x" + info.ndcId + "  •  " + targetPkg);
                    if (info.iconBitmap != null) {
                        ivCommunityIcon.setImageBitmap(info.iconBitmap);
                    } else {
                        ivCommunityIcon.setImageResource(R.drawable.ic_legacy_logo);
                    }
                    appendLog("✓ Comunidad encontrada: " + info.name + " (x" + info.ndcId + ")");
                    if (info.iconBitmap != null) {
                        appendLog("✓ Icono descargado (" + info.iconBitmap.getWidth() + "x" + info.iconBitmap.getHeight() + ")");
                    }
                    updatePatchButtonState();
                });
            } catch (Exception e) {
                mainHandler.post(() -> {
                    setBusy(false);
                    resolvedCommunity = null;
                    layoutCommunityPreview.setVisibility(View.GONE);
                    appendLog("ERROR al resolver comunidad: " + e.getMessage());
                    Toast.makeText(this, "Error: " + e.getMessage(), Toast.LENGTH_LONG).show();
                    updatePatchButtonState();
                });
            }
        });
    }

    private void startPatchingAsync() {
        if (selectedApkFile == null || currentApkInfo == null) return;
        if (currentApkInfo.isCommunityApp && resolvedCommunity == null) {
            Toast.makeText(this, "Primero obtén los datos de la comunidad", Toast.LENGTH_SHORT).show();
            return;
        }

        String domain = etServerDomain.getText().toString().trim();
        setBusy(true);
        layoutResultActions.setVisibility(View.GONE);
        appendLog("--- Iniciando parcheo ---");

        executor.execute(() -> {
            try {
                File outApk = ApkPatcher.patchApk(
                        this,
                        selectedApkFile,
                        currentApkInfo,
                        resolvedCommunity,
                        domain,
                        msg -> mainHandler.post(() -> appendLog(msg))
                );
                lastPatchedApk = outApk;
                mainHandler.post(() -> {
                    setBusy(false);
                    layoutResultActions.setVisibility(View.VISIBLE);
                    Toast.makeText(this, "¡APK parcheado y firmado!", Toast.LENGTH_SHORT).show();
                });
            } catch (Throwable e) {
                mainHandler.post(() -> {
                    setBusy(false);
                    appendLog("ERROR durante el parcheo: " + e.getClass().getSimpleName() + ": " + e.getMessage());
                    Toast.makeText(this, "Error: " + e.getMessage(), Toast.LENGTH_LONG).show();
                });
            }
        });
    }

    private void installLastPatchedApk() {
        if (lastPatchedApk == null || !lastPatchedApk.exists()) return;
        Uri apkUri = FileProvider.getUriForFile(this, getPackageName() + ".fileprovider", lastPatchedApk);
        Intent intent = new Intent(Intent.ACTION_VIEW);
        intent.setDataAndType(apkUri, "application/vnd.android.package-archive");
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
        startActivity(intent);
    }

    private void savePatchedApkToUri(Uri destUri) {
        executor.execute(() -> {
            try (InputStream is = new FileInputStream(lastPatchedApk);
                 OutputStream os = getContentResolver().openOutputStream(destUri)) {
                if (os == null) throw new IllegalStateException("No se pudo abrir destino");
                byte[] buf = new byte[16384];
                int n;
                while ((n = is.read(buf)) != -1) os.write(buf, 0, n);
                mainHandler.post(() -> {
                    appendLog("✓ APK guardado correctamente.");
                    Toast.makeText(this, "APK guardado", Toast.LENGTH_SHORT).show();
                });
            } catch (Exception e) {
                mainHandler.post(() -> Toast.makeText(this, "Error al guardar: " + e.getMessage(), Toast.LENGTH_LONG).show());
            }
        });
    }

    private void updatePatchButtonState() {
        boolean ready = selectedApkFile != null && currentApkInfo != null
                && (!currentApkInfo.isCommunityApp || resolvedCommunity != null);
        btnPatchApk.setEnabled(ready);
    }

    private void setBusy(boolean busy) {
        progressBar.setVisibility(busy ? View.VISIBLE : View.GONE);
        btnSelectApk.setEnabled(!busy);
        btnResolveCommunity.setEnabled(!busy);
        if (busy) {
            btnPatchApk.setEnabled(false);
        } else {
            updatePatchButtonState();
        }
    }

    private void clearLog() {
        logBuffer.setLength(0);
        tvLog.setText("");
    }

    private void appendLog(String line) {
        if (logBuffer.length() > 0) logBuffer.append("\n");
        logBuffer.append(line);
        tvLog.setText(logBuffer.toString());
    }

    private String queryFileName(Uri uri) {
        try (Cursor c = getContentResolver().query(uri, null, null, null, null)) {
            if (c != null && c.moveToFirst()) {
                int idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (idx >= 0) return c.getString(idx);
            }
        } catch (Exception ignored) {}
        return "selected.apk";
    }
}
