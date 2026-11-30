package com.vocabmaster.app;

import android.os.Bundle;
import androidx.appcompat.app.AppCompatActivity;
import androidx.fragment.app.Fragment;
import androidx.fragment.app.FragmentManager;
import androidx.fragment.app.FragmentTransaction;

import com.vocabmaster.app.ui.HomeFragment;
import com.vocabmaster.app.ui.VocabularyFragment;
import com.vocabmaster.app.ui.ExamFragment;
import com.vocabmaster.app.ui.LeaderboardFragment;
import com.vocabmaster.app.ui.ProfileFragment;

import com.google.android.material.bottomnavigation.BottomNavigationView;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.AdListener;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.AdSize;
import com.google.android.gms.ads.AdView;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;
import com.vocabmaster.app.data.remote.RemoteConfigManager;

import android.util.Log;
import android.util.SparseArray;
import android.view.Gravity;
import android.view.View;
import android.widget.FrameLayout;

public class MainActivity extends AppCompatActivity {

    public static final String EXTRA_OPEN_TAB = "extra_open_tab";
    public static final String TAB_VOCABULARY = "vocabulary";

    // GDPR/UK consent (Google User Messaging Platform) flow. When true, defers ad init until
    // Google's UMP SDK has resolved consent (shows an EEA/UK consent form only where legally
    // required) before loading any ads.
    private static final boolean GDPR_CONSENT_ENABLED = true;

    private BottomNavigationView bottomNav;
    private FrameLayout adContainer;
    // One banner per bottom-nav tab, created the first time the tab is shown and then reused.
    private final SparseArray<AdView> banners = new SparseArray<>();
    private boolean adsReady = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);



        bottomNav = findViewById(R.id.bottomNav);

        adContainer = findViewById(R.id.adContainer);

        RemoteConfigManager.INSTANCE.initialize();
        initializeAds();

        // Load Home Fragment by default, unless we were opened via a deep link (e.g. a reminder notification)
        if (savedInstanceState == null) {
            if (TAB_VOCABULARY.equals(getIntent().getStringExtra(EXTRA_OPEN_TAB))) {
                loadFragment(new VocabularyFragment());
                bottomNav.setSelectedItemId(R.id.nav_vocabulary);
            } else {
                loadFragment(new HomeFragment());
                bottomNav.setSelectedItemId(R.id.nav_home);
            }
        }

        bottomNav.setOnItemSelectedListener(item -> {
            int id = item.getItemId();
            showBanner(id);
            if (id == R.id.nav_home) {
                loadFragment(new HomeFragment());
                return true;
            } else if (id == R.id.nav_vocabulary) {
                loadFragment(new VocabularyFragment());
                return true;
            } else if (id == R.id.nav_exam) {
                loadFragment(new ExamFragment());
                return true;
            } else if (id == R.id.nav_leaderboard) {
                loadFragment(new LeaderboardFragment());
                return true;
            } else if (id == R.id.nav_profile) {
                loadFragment(new ProfileFragment());
                return true;
            }
            return false;
        });
    }

    @Override
    protected void onPause() {
        for (int i = 0; i < banners.size(); i++) {
            banners.valueAt(i).pause();
        }
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        // Also covers a restored activity, where the tab listener is not called.
        showBanner(bottomNav.getSelectedItemId());
    }

    @Override
    protected void onDestroy() {
        for (int i = 0; i < banners.size(); i++) {
            banners.valueAt(i).destroy();
        }
        banners.clear();
        super.onDestroy();
    }

    /**
     * When GDPR_CONSENT_ENABLED is false, initializes ads and enables banners immediately,
     * no consent form. When true (default), defers ad init until Google's UMP SDK has resolved
     * consent (shows an EEA/UK consent form only where legally required); falls back to
     * initializing ads anyway if the consent info request itself fails (e.g. offline), same as
     * the no-consent-flow behavior.
     */
    private void initializeAds() {
        if (!GDPR_CONSENT_ENABLED) {
            MobileAds.initialize(this, initializationStatus -> {});
            onAdsReady();
            return;
        }

        ConsentInformation consentInformation = UserMessagingPlatform.getConsentInformation(this);
        ConsentRequestParameters params = new ConsentRequestParameters.Builder().build();

        consentInformation.requestConsentInfoUpdate(
                this,
                params,
                () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(this, formError -> {
                    if (consentInformation.canRequestAds()) {
                        MobileAds.initialize(this, initializationStatus -> {});
                        onAdsReady();
                    }
                }),
                requestConsentError -> {
                    MobileAds.initialize(this, initializationStatus -> {});
                    onAdsReady();
                }
        );
    }

    private void onAdsReady() {
        adsReady = true;
        showBanner(bottomNav.getSelectedItemId());
    }

    private static String bannerUnitFor(int tabId) {
        if (tabId == R.id.nav_vocabulary) return "ca-app-pub-4674211063760769/9819730713";
        if (tabId == R.id.nav_exam) return "ca-app-pub-4674211063760769/4302525200";
        if (tabId == R.id.nav_leaderboard) return "ca-app-pub-4674211063760769/7193567372";
        if (tabId == R.id.nav_profile) return "ca-app-pub-4674211063760769/9032107702";
        return "ca-app-pub-4674211063760769/8537283689"; // Discover (home)
    }

    /** Shows the banner that belongs to the given tab and pauses the others. */
    private void showBanner(int tabId) {
        if (!adsReady || tabId == 0 || isFinishing() || isDestroyed()) return;

        AdView current = banners.get(tabId);
        if (current == null) {
            current = new AdView(this);
            current.setAdSize(AdSize.BANNER);
            current.setAdUnitId(bannerUnitFor(tabId));
            current.setAdListener(new AdListener() {
                @Override
                public void onAdFailedToLoad(LoadAdError adError) {
                    Log.w("MainActivity", "Banner ad failed to load: " + adError.getMessage());
                }
            });
            adContainer.addView(current, new FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER_HORIZONTAL));
            banners.put(tabId, current);
            current.loadAd(new AdRequest.Builder().build());
        }

        for (int i = 0; i < banners.size(); i++) {
            AdView banner = banners.valueAt(i);
            if (banner == current) {
                banner.setVisibility(View.VISIBLE);
                banner.resume();
            } else {
                banner.setVisibility(View.GONE);
                banner.pause();
            }
        }
    }

    private void loadFragment(Fragment fragment) {
        openFragment(fragment, false);
    }

    /**
     * Opens a fragment on top of the current tab. Used by HomeFragment to drill into
     * Grammar/Reading, which are not bottom-nav tabs of their own.
     */
    public void openFragment(Fragment fragment, boolean addToBackStack) {
        FragmentManager fm = getSupportFragmentManager();
        FragmentTransaction ft = fm.beginTransaction();
        if (addToBackStack) {
            // Drilling into a sub-screen (e.g. Home -> Grammar/Reading): forward push slides in
            // from the right; popping the back stack (system/toolbar back) reverses it, sliding
            // the previous screen back in from the left.
            ft.setCustomAnimations(
                    R.anim.motion_slide_enter, R.anim.motion_slide_exit,
                    R.anim.motion_pop_enter, R.anim.motion_pop_exit);
        } else {
            // Sibling-level bottom-nav tab switch: a simple cross-fade (no back-stack entry).
            ft.setCustomAnimations(R.anim.motion_tab_enter, R.anim.motion_tab_exit);
        }
        ft.replace(R.id.fragment_container, fragment);
        if (addToBackStack) {
            ft.addToBackStack(null);
        }
        ft.commit();
    }

    public void selectBottomNavTab(int itemId) {
        bottomNav.setSelectedItemId(itemId);
    }
}
