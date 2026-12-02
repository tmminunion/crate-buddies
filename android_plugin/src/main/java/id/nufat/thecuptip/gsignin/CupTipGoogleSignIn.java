package id.nufat.thecuptip.gsignin;

import android.app.Activity;
import android.os.CancellationSignal;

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

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;

/**
 * Plugin Godot: login akun Google lewat Credential Manager.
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
        try {
            CredentialManager manager = CredentialManager.create(activity);
            GetSignInWithGoogleOption option = new GetSignInWithGoogleOption.Builder(serverClientId)
                    .build();
            GetCredentialRequest request = new GetCredentialRequest.Builder()
                    .addCredentialOption(option)
                    .build();
            manager.getCredentialAsync(
                    activity,
                    request,
                    new CancellationSignal(),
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
                                    emitSignal("id_token_received", google.getIdToken());
                                } catch (Exception e) {
                                    emitSignal("sign_in_failed", "Token Google tidak valid.");
                                }
                            } else {
                                emitSignal("sign_in_failed", "Jenis kredensial tidak didukung.");
                            }
                        }

                        @Override
                        public void onError(GetCredentialException e) {
                            String raw = e.getErrorMessage() != null ? e.getErrorMessage().toString() : e.getClass().getSimpleName();
                            if (raw.length() > 80) {
                                raw = raw.substring(0, 80);
                            }
                            String message;
                            if (e instanceof GetCredentialCancellationException) {
                                message = "Login dibatalkan.";
                            } else if (e instanceof NoCredentialException) {
                                message = "Akun Google tidak ditemukan (" + raw + "). Cek SHA-1 App Signing di Google Cloud.";
                            } else {
                                message = "Login Google gagal (" + raw + ").";
                            }
                            emitSignal("sign_in_failed", message);
                        }
                    });
        } catch (Exception e) {
            emitSignal("sign_in_failed", "Login Google gagal.");
        }
    }

    @UsedByGodot
    public void signOut() {
        final Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        try {
            CredentialManager.create(activity).clearCredentialStateAsync(
                    new ClearCredentialStateRequest(),
                    new CancellationSignal(),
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
    }
}
