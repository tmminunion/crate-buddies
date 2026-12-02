package id.nufat.thecuptip.admob;

import android.app.Activity;
import androidx.annotation.NonNull;
import androidx.collection.ArraySet;

import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Set;

public class CupTipAdMob extends GodotPlugin {
    private boolean initialized = false;
    private RewardedAd rewardedAd = null;
    private InterstitialAd interstitialAd = null;

    public CupTipAdMob(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "CupTipAdMob";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new ArraySet<>();
        signals.add(new SignalInfo("admob_initialized"));
        signals.add(new SignalInfo("rewarded_loaded"));
        signals.add(new SignalInfo("rewarded_failed", String.class));
        signals.add(new SignalInfo("rewarded_earned", Integer.class, String.class));
        signals.add(new SignalInfo("rewarded_closed"));
        signals.add(new SignalInfo("interstitial_loaded"));
        signals.add(new SignalInfo("interstitial_closed"));
        return signals;
    }

    @UsedByGodot
    public void initialize() {
        Activity act = getActivity();
        if (act == null || initialized) return;
        initialized = true;
        act.runOnUiThread(() -> MobileAds.initialize(act, status -> emitSignal("admob_initialized")));
    }

    @UsedByGodot
    public void loadRewarded(String adUnitId) {
        Activity act = getActivity();
        if (act == null || adUnitId == null || adUnitId.isEmpty()) return;
        act.runOnUiThread(() -> {
            AdRequest req = new AdRequest.Builder().build();
            RewardedAd.load(act, adUnitId, req, new RewardedAdLoadCallback() {
                @Override
                public void onAdLoaded(@NonNull RewardedAd ad) {
                    rewardedAd = ad;
                    emitSignal("rewarded_loaded");
                }

                @Override
                public void onAdFailedToLoad(@NonNull LoadAdError err) {
                    rewardedAd = null;
                    emitSignal("rewarded_failed", err.getMessage());
                }
            });
        });
    }

    @UsedByGodot
    public boolean isRewardedReady() {
        return rewardedAd != null;
    }

    @UsedByGodot
    public boolean showRewarded() {
        Activity act = getActivity();
        if (act == null || rewardedAd == null) return false;
        final RewardedAd adToShow = rewardedAd;
        rewardedAd = null;
        act.runOnUiThread(() -> {
            adToShow.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    emitSignal("rewarded_closed");
                }

                @Override
                public void onAdFailedToShowFullScreenContent(@NonNull AdError err) {
                    emitSignal("rewarded_failed", err.getMessage());
                    emitSignal("rewarded_closed");
                }
            });
            adToShow.show(act, rewardItem -> {
                emitSignal("rewarded_earned", rewardItem.getAmount(), rewardItem.getType());
            });
        });
        return true;
    }

    @UsedByGodot
    public void loadInterstitial(String adUnitId) {
        Activity act = getActivity();
        if (act == null || adUnitId == null || adUnitId.isEmpty()) return;
        act.runOnUiThread(() -> {
            AdRequest req = new AdRequest.Builder().build();
            InterstitialAd.load(act, adUnitId, req, new InterstitialAdLoadCallback() {
                @Override
                public void onAdLoaded(@NonNull InterstitialAd ad) {
                    interstitialAd = ad;
                    emitSignal("interstitial_loaded");
                }

                @Override
                public void onAdFailedToLoad(@NonNull LoadAdError err) {
                    interstitialAd = null;
                }
            });
        });
    }

    @UsedByGodot
    public boolean isInterstitialReady() {
        return interstitialAd != null;
    }

    @UsedByGodot
    public boolean showInterstitial() {
        Activity act = getActivity();
        if (act == null || interstitialAd == null) return false;
        final InterstitialAd adToShow = interstitialAd;
        interstitialAd = null;
        act.runOnUiThread(() -> {
            adToShow.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    emitSignal("interstitial_closed");
                }

                @Override
                public void onAdFailedToShowFullScreenContent(@NonNull AdError err) {
                    emitSignal("interstitial_closed");
                }
            });
            adToShow.show(act);
        });
        return true;
    }
}
