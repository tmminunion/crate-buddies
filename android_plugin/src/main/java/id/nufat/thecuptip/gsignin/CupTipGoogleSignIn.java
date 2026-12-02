package id.nufat.thecuptip.gsignin;

import android.app.Activity;

import androidx.annotation.NonNull;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/**
 * Plugin Godot: login akun Google lewat Android Credential Manager.
 * GDScript: Engine.get_singleton("CupTipGoogleSignIn").signIn(web_client_id)
 * Sinyal: id_token_received(String), sign_in_failed(String)
 */
public class CupTipGoogleSignIn extends GodotPlugin {
    private final Executor executor = Executors.newSingleThreadExecutor();

    public CupTipGoogleSignIn(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "CupTipGoogleSignIn";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("id_token_received", String.class));
        signals.add(new SignalInfo("sign_in_failed", String.class));
        return signals;
    }

    @UsedByGodot
    public void signIn(String serverClientId) {
        final Activity activity = getActivity();
        if (activity == null) {
            emitSignal("sign_in_failed", "Aplikasi belum siap. Coba lagi.");
            return;
        }
        final String cid = serverClientId != null ? serverClientId.trim() : "";
        if (cid.isEmpty()) {
            emitSignal("sign_in_failed", "Client ID Google kosong.");
            return;
        }
        // Wajib jalankan Credential Manager di Android UI Thread agar dialog & result tidak drop saat Godot fullscreen
        activity.runOnUiThread(() -> launchSignInFlow(activity, cid, false));
    }

    private void launchSignInFlow(final Activity activity, final String cid, final boolean useGoogleIdFallback) {
        try {
            CredentialManager manager = CredentialManager.create(activity);
            GetCredentialRequest.Builder reqBuilder = new GetCredentialRequest.Builder();
            if (!useGoogleIdFallback) {
                GetSignInWithGoogleOption option = new GetSignInWithGoogleOption.Builder(cid)
                        .build();
                reqBuilder.addCredentialOption(option);
            } else {
                GetGoogleIdOption fallbackOption = new GetGoogleIdOption.Builder()
                        .setFilterByAuthorizedAccounts(false)
                        .setAutoSelectEnabled(false)
                        .setServerClientId(cid)
                        .build();
                reqBuilder.addCredentialOption(fallbackOption);
            }
            GetCredentialRequest request = reqBuilder.build();

            manager.getCredentialAsync(
                    activity,
                    request,
                    null,
                    executor,
                    new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                        @Override
                        public void onResult(GetCredentialResponse result) {
                            Credential credential = result.getCredential();
                            if (credential instanceof CustomCredential
                                    && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(credential.getType())) {
                                try {
                                    GoogleIdTokenCredential google =
                                            GoogleIdTokenCredential.createFrom(((CustomCredential) credential).getData());
                                    String idToken = google.getIdToken();
                                    if (idToken != null && !idToken.trim().isEmpty()) {
                                        emitSignal("id_token_received", idToken);
                                    } else {
                                        emitSignal("sign_in_failed", "Token Google kosong.");
                                    }
                                } catch (Exception e) {
                                    emitSignal("sign_in_failed", "Token Google tidak valid.");
                                }
                            } else {
                                emitSignal("sign_in_failed", "Jenis kredensial tidak didukung.");
                            }
                        }

                        @Override
                        public void onError(GetCredentialException e) {
                            String raw = e.getErrorMessage() != null
                                    ? e.getErrorMessage().toString().trim()
                                    : e.getClass().getSimpleName();
                            String rawLower = raw.toLowerCase(Locale.ROOT);
                            boolean isTrueUserCancel = (e instanceof GetCredentialCancellationException)
                                    && (rawLower.contains("cancelled by the user")
                                    || rawLower.contains("canceled by the user")
                                    || rawLower.contains("user canceled")
                                    || rawLower.contains("user cancelled"));

                            // Bila gagal bukan karena user menekan Batal (mis. [16] Account reauth failed / NoCredential),
                            // coba fallback otomatis sekali lewat GetGoogleIdOption di UI Thread.
                            if (!useGoogleIdFallback && !isTrueUserCancel) {
                                activity.runOnUiThread(() -> launchSignInFlow(activity, cid, true));
                                return;
                            }

                            if (isTrueUserCancel) {
                                emitSignal("sign_in_failed", "Login dibatalkan.");
                                return;
                            }

                            String shownRaw = raw.length() > 110 ? raw.substring(0, 110) : raw;
                            boolean looksLikeSha1 = rawLower.contains("reauth")
                                    || rawLower.contains("[16]")
                                    || rawLower.contains("28444")
                                    || rawLower.contains("developer console")
                                    || (e instanceof NoCredentialException);
                            String message;
                            if (looksLikeSha1) {
                                message = "Login Google gagal (" + shownRaw + "). Cek SHA-1 signing APK di Google Cloud.";
                            } else {
                                message = "Login Google gagal (" + shownRaw + ").";
                            }
                            emitSignal("sign_in_failed", message);
                        }
                    });
        } catch (Exception e) {
            String err = e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName();
            emitSignal("sign_in_failed", "Login Google gagal (" + err + ").");
        }
    }

    @UsedByGodot
    public void signOut() {
        final Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        activity.runOnUiThread(() -> {
            try {
                CredentialManager.create(activity).clearCredentialStateAsync(
                        new ClearCredentialStateRequest(),
                        null,
                        executor,
                        new CredentialManagerCallback<Void, ClearCredentialException>() {
                            @Override
                            public void onResult(Void result) {
                            }

                            @Override
                            public void onError(ClearCredentialException e) {
                            }
                        });
            } catch (Exception ignored) {
            }
        });
    }
}
