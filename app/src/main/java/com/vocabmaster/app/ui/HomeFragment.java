package com.vocabmaster.app.ui;

import android.content.Intent;
import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.view.animation.OvershootInterpolator;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.fragment.app.Fragment;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.vocabmaster.app.FlashcardActivity;
import com.vocabmaster.app.MainActivity;
import com.vocabmaster.app.R;
import com.vocabmaster.app.data.local.AppPreferences;
import com.vocabmaster.app.domain.models.ExamType;
import com.vocabmaster.app.ui.adapters.HomeExamCardAdapter;
import com.vocabmaster.app.ui.adapters.HomeExamItem;

import java.util.ArrayList;
import java.util.List;

import jp.wasabeef.recyclerview.animators.SlideInRightAnimator;

/**
 * 2027 Quiet Luxury Academic Precision — Elite Prep Cockpit Home Dashboard.
 */
public class HomeFragment extends Fragment {

    private RecyclerView rvExamHub;
    private TextView tvHomeStreakPill;
    private TextView tvActiveExamPill;
    private TextView tvDailyQuotaCount;
    private TextView tvDailyQuotaSub;
    private ProgressBar pbDailyQuota;

    public HomeFragment() {}

    @Override
    public View onCreateView(@NonNull LayoutInflater inflater, ViewGroup container, Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_home, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);

        rvExamHub = view.findViewById(R.id.rvExamHub);
        tvHomeStreakPill = view.findViewById(R.id.tvHomeStreakPill);
        tvActiveExamPill = view.findViewById(R.id.tvActiveExamPill);
        tvDailyQuotaCount = view.findViewById(R.id.tvDailyQuotaCount);
        tvDailyQuotaSub = view.findViewById(R.id.tvDailyQuotaSub);
        pbDailyQuota = view.findViewById(R.id.pbDailyQuota);

        setupExamHub();
        refreshCockpitMetrics();

        view.findViewById(R.id.tvHomeAvatar).setOnClickListener(v -> navTab(R.id.nav_profile));
        view.findViewById(R.id.tvActiveExamPill).setOnClickListener(v -> navTab(R.id.nav_exam));
        view.findViewById(R.id.tvFullAnalyticsLink).setOnClickListener(v -> navTab(R.id.nav_profile));

        view.findViewById(R.id.btnContinueSimulation).setOnClickListener(v -> openFlashcards());
        view.findViewById(R.id.engineTimedMocks).setOnClickListener(v -> navTab(R.id.nav_exam));
        view.findViewById(R.id.engineSrsCards).setOnClickListener(v -> openFlashcards());
        view.findViewById(R.id.engineGrammar).setOnClickListener(v -> {
            if (getActivity() instanceof MainActivity) {
                ((MainActivity) getActivity()).openFragment(new GrammarFragment(), true);
            }
        });
        view.findViewById(R.id.engineReading).setOnClickListener(v -> {
            if (getActivity() instanceof MainActivity) {
                ((MainActivity) getActivity()).openFragment(new ReadingFragment(), true);
            }
        });
    }

    @Override
    public void onResume() {
        super.onResume();
        refreshCockpitMetrics();
    }

    private void refreshCockpitMetrics() {
        if (!isAdded()) return;
        int reviewed = AppPreferences.getTodayReviewedCount(requireContext());
        int goal = AppPreferences.getDailyGoal(requireContext());
        int streak = AppPreferences.getStreakDays(requireContext());
        String target = AppPreferences.getTargetExam(requireContext());
        if (target == null || target.isEmpty() || "ALL".equalsIgnoreCase(target)) target = "IELTS";

        if (tvHomeStreakPill != null) tvHomeStreakPill.setText("🔥 " + streak + "d");
        if (tvActiveExamPill != null) tvActiveExamPill.setText("● " + target.toUpperCase() + " ACADEMIC");
        if (tvDailyQuotaCount != null) tvDailyQuotaCount.setText(reviewed + " / " + goal + " cards");
        int remaining = Math.max(0, goal - reviewed);
        if (tvDailyQuotaSub != null) {
            tvDailyQuotaSub.setText(remaining == 0
                    ? "Daily retention quota complete! Excellent discipline."
                    : remaining + " critical lexical drills remaining today");
        }
        if (pbDailyQuota != null) {
            int pct = goal > 0 ? Math.min(100, (reviewed * 100) / goal) : 0;
            pbDailyQuota.setProgress(Math.max(8, pct));
        }
    }

    private void navTab(int tabId) {
        if (getActivity() instanceof MainActivity) {
            ((MainActivity) getActivity()).selectBottomNavTab(tabId);
        }
    }

    private void openFlashcards() {
        Intent i = new Intent(requireContext(), FlashcardActivity.class);
        i.putExtra(FlashcardActivity.EXTRA_EXAM_FILTER, AppPreferences.getTargetExam(requireContext()));
        startActivity(i);
    }

    private void setupExamHub() {
        if (rvExamHub == null) return;
        rvExamHub.setLayoutManager(new LinearLayoutManager(getContext(), LinearLayoutManager.HORIZONTAL, false));
        rvExamHub.setItemAnimator(new SlideInRightAnimator(new OvershootInterpolator(1f)));

        List<HomeExamItem> examItems = new ArrayList<>();
        examItems.add(new HomeExamItem(ExamType.IELTS, getString(R.string.exam_candidates_format, "~4M")));
        examItems.add(new HomeExamItem(ExamType.TOEFL, getString(R.string.exam_candidates_format, "~3M")));
        examItems.add(new HomeExamItem(ExamType.PTE, getString(R.string.exam_candidates_format, "~2M")));
        examItems.add(new HomeExamItem(ExamType.TOEIC, getString(R.string.exam_candidates_format, "~7M")));
        examItems.add(new HomeExamItem(ExamType.CAMBRIDGE, getString(R.string.exam_candidates_format, "~6M")));
        examItems.add(new HomeExamItem(ExamType.SAT, getString(R.string.exam_candidates_format, "~2M")));
        examItems.add(new HomeExamItem(ExamType.DET, getString(R.string.exam_candidates_format, "~2M")));
        examItems.add(new HomeExamItem(ExamType.EIKEN, getString(R.string.exam_candidates_format, "~3.5M")));
        examItems.add(new HomeExamItem(ExamType.GRE, getString(R.string.exam_candidates_format, "~500K")));
        examItems.add(new HomeExamItem(ExamType.YDS, getString(R.string.exam_candidates_format, "~400K")));

        HomeExamCardAdapter examAdapter = new HomeExamCardAdapter(examItems, examType -> {
            AppPreferences.setTargetExam(requireContext(), examType.getCode());
            refreshCockpitMetrics();
            navTab(R.id.nav_exam);
        });
        rvExamHub.setAdapter(examAdapter);
    }
}
