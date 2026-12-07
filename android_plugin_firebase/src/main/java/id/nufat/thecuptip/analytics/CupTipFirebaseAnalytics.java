package id.nufat.thecuptip.analytics;

import android.app.Activity;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;

import androidx.annotation.NonNull;

import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.analytics.FirebaseAnalytics;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Iterator;

/**
 * Plugin Godot: Firebase Analytics (SDK asli), diinisialisasi MANUAL tanpa google-services.json.
 *
 * Kenapa manual: Godot custom-build membuat ulang folder android/build dari template mesin setiap
 * CI run, jadi tidak ada tempat permanen untuk menaruh google-services.json atau menambah plugin
 * Gradle com.google.gms.google-services di root project. Sebagai gantinya, 4 nilai proyek Firebase
 * (apiKey/appId/projectId/senderId) disuntik lewat AndroidManifest meta-data saat build (lihat
 * build.gradle manifestPlaceholders + build-apk.yml), lalu dibaca di sini dan dipakai membangun
 * FirebaseOptions secara langsung.
 *
 * Konsekuensi dari pendekatan ini: event kustom lewat logEvent() di bawah ini SELALU bekerja begitu
 * kredensial asli dipasang. Namun event otomatis bawaan Firebase (first_open, session_start,
 * screen_view) TIDAK dijamin terkirim, karena modul pengumpul otomatis itu mencoba membaca
 * konfigurasi dari resource yang dihasilkan google-services.json (yang sengaja kita lewati) jauh
 * lebih awal daripada inisialisasi manual plugin ini berjalan. Andalkan event eksplisit (logEvent)
 * untuk kebutuhan Ludo, bukan event otomatis.
 *
 * GDScript (lihat scripts/Analytics.gd untuk jembatan siap pakai):
 *   var p = Engine.get_singleton("CupTipFirebaseAnalytics")
 *   p.call("initialize")
 *   p.call("logEvent", "ludo_match_start", JSON.stringify({"board_id": "neon_nexus"}))
 *   p.call("setUserProperty", "ludo_tier", "Gold")
 */
public class CupTipFirebaseAnalytics extends GodotPlugin {
    private static final String META_API_KEY = "id.nufat.thecuptip.firebase.API_KEY";
    private static final String META_APP_ID = "id.nufat.thecuptip.firebase.APP_ID";
    private static final String META_PROJECT_ID = "id.nufat.thecuptip.firebase.PROJECT_ID";
    private static final String META_SENDER_ID = "id.nufat.thecuptip.firebase.SENDER_ID";
    private static final String PLACEHOLDER_PREFIX = "GANTI_";

    private FirebaseAnalytics analytics = null;
    private boolean ready = false;
    private boolean triedInit = false;

    public CupTipFirebaseAnalytics(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "CupTipFirebaseAnalytics";
    }

    // Dipanggil sekali dari GDScript saat game start (lihat scripts/Analytics.gd). Aman dipanggil
    // berkali-kali: percobaan berikutnya langsung no-op bila sudah siap atau sudah gagal sekali.
    @UsedByGodot
    public void initialize() {
        ensureInit();
    }

    private void ensureInit() {
        if (triedInit) {
            return;
        }
        triedInit = true;
        Activity act = getActivity();
        if (act == null) {
            triedInit = false; // Activity belum siap: boleh dicoba lagi nanti
            return;
        }
        try {
            Bundle meta = readMeta(act);
            String apiKey = meta != null ? meta.getString(META_API_KEY) : null;
            String appId = meta != null ? meta.getString(META_APP_ID) : null;
            String projectId = meta != null ? meta.getString(META_PROJECT_ID) : null;
            String senderId = meta != null ? meta.getString(META_SENDER_ID) : null;
            if (isPlaceholder(appId) || isPlaceholder(apiKey) || isPlaceholder(projectId)) {
                return; // kredensial Firebase belum dipasang (build demo/dev) — diam saja
            }
            FirebaseOptions options = new FirebaseOptions.Builder()
                    .setApiKey(apiKey)
                    .setApplicationId(appId)
                    .setProjectId(projectId)
                    .setGcmSenderId(senderId)
                    .build();
            if (FirebaseApp.getApps(act.getApplicationContext()).isEmpty()) {
                FirebaseApp.initializeApp(act.getApplicationContext(), options);
            }
            analytics = FirebaseAnalytics.getInstance(act);
            ready = true;
        } catch (Exception ignored) {
            // Jaga agar kegagalan konfigurasi Firebase tidak pernah menjatuhkan game.
        }
    }

    private static Bundle readMeta(@NonNull Activity act) {
        try {
            ApplicationInfo info = act.getPackageManager()
                    .getApplicationInfo(act.getPackageName(), PackageManager.GET_META_DATA);
            return info.metaData;
        } catch (PackageManager.NameNotFoundException e) {
            return null;
        }
    }

    private static boolean isPlaceholder(String v) {
        return v == null || v.trim().isEmpty() || v.startsWith(PLACEHOLDER_PREFIX);
    }

    // paramsJson: objek JSON datar, mis. {"board_id":"neon_nexus","result":"win","duration_s":182}.
    // Boleh "" atau null untuk event tanpa parameter.
    @UsedByGodot
    public void logEvent(String name, String paramsJson) {
        ensureInit();
        if (!ready || analytics == null || name == null || name.trim().isEmpty()) {
            return;
        }
        Bundle bundle = new Bundle();
        if (paramsJson != null && !paramsJson.trim().isEmpty()) {
            try {
                JSONObject obj = new JSONObject(paramsJson);
                Iterator<String> keys = obj.keys();
                while (keys.hasNext()) {
                    String k = keys.next();
                    Object v = obj.get(k);
                    if (v instanceof Integer || v instanceof Long) {
                        bundle.putLong(k, ((Number) v).longValue());
                    } else if (v instanceof Double || v instanceof Float) {
                        bundle.putDouble(k, ((Number) v).doubleValue());
                    } else if (v instanceof Boolean) {
                        bundle.putString(k, v.toString());
                    } else {
                        bundle.putString(k, String.valueOf(v));
                    }
                }
            } catch (JSONException ignored) {
                // parameter rusak: tetap kirim event tanpa parameter daripada membatalkannya
            }
        }
        try {
            analytics.logEvent(name, bundle);
        } catch (Exception ignored) {
        }
    }

    @UsedByGodot
    public void setUserProperty(String name, String value) {
        ensureInit();
        if (!ready || analytics == null || name == null || name.trim().isEmpty()) {
            return;
        }
        try {
            analytics.setUserProperty(name, value);
        } catch (Exception ignored) {
        }
    }

    @UsedByGodot
    public void setUserId(String id) {
        ensureInit();
        if (!ready || analytics == null) {
            return;
        }
        try {
            analytics.setUserId((id == null || id.isEmpty()) ? null : id);
        } catch (Exception ignored) {
        }
    }

    @UsedByGodot
    public boolean isReady() {
        ensureInit();
        return ready;
    }
}
