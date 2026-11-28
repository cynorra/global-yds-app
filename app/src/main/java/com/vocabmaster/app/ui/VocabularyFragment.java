package com.vocabmaster.app.ui;

import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.view.animation.OvershootInterpolator;
import android.widget.ImageView;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.fragment.app.Fragment;
import androidx.lifecycle.ViewModelProvider;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.PagerSnapHelper;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.snackbar.Snackbar;
import com.google.firebase.firestore.FirebaseFirestore;
import com.vocabmaster.app.R;
import com.vocabmaster.app.data.local.AppDatabase;
import com.vocabmaster.app.data.remote.RetrofitClient;
import com.vocabmaster.app.data.repository.RealVocabularyRepositoryImpl;
import com.vocabmaster.app.ui.adapters.VocabularyAdapter;
import com.vocabmaster.app.ui.viewmodels.VocabularyViewModel;

import io.supercharge.shimmerlayout.ShimmerLayout;
import jp.wasabeef.recyclerview.animators.SlideInUpAnimator;

public class VocabularyFragment extends Fragment {

    public VocabularyFragment() {
        // Required empty public constructor
    }

    @Override
    public View onCreateView(LayoutInflater inflater, ViewGroup container,
                             Bundle savedInstanceState) {
        return inflater.inflate(R.layout.fragment_vocabulary, container, false);
    }

    @Override
    public void onViewCreated(@NonNull View view, @Nullable Bundle savedInstanceState) {
        super.onViewCreated(view, savedInstanceState);

        RecyclerView rvVocabulary = view.findViewById(R.id.rvVocabulary);
        rvVocabulary.setLayoutManager(new LinearLayoutManager(getContext(), LinearLayoutManager.HORIZONTAL, false));

        new PagerSnapHelper().attachToRecyclerView(rvVocabulary);

        ShimmerLayout shimmerLayout = view.findViewById(R.id.shimmer_view_container);
        View emptyStateRoot = view.findViewById(R.id.emptyStateRoot);
        ImageView emptyStateIcon = view.findViewById(R.id.ivEmptyStateIcon);
        TextView emptyStateTitle = view.findViewById(R.id.tvEmptyStateTitle);
        TextView emptyStateSubtitle = view.findViewById(R.id.tvEmptyStateSubtitle);
        MaterialButton emptyStateRetry = view.findViewById(R.id.btnEmptyStateRetry);

        RealVocabularyRepositoryImpl repo = new RealVocabularyRepositoryImpl(
                RetrofitClient.INSTANCE.getApi(),
                AppDatabase.getDatabase(requireContext()).wordDao(),
                FirebaseFirestore.getInstance(),
                requireContext()
        );

        VocabularyViewModel viewModel = new ViewModelProvider(this, new ViewModelProvider.Factory() {
            @NonNull
            @Override
            public <T extends androidx.lifecycle.ViewModel> T create(@NonNull Class<T> modelClass) {
                return (T) new VocabularyViewModel(repo);
            }
        }).get(VocabularyViewModel.class);

        shimmerLayout.startShimmerAnimation();
        emptyStateRetry.setOnClickListener(v -> viewModel.loadWords());

        View btnStartFlashcards = view.findViewById(R.id.btnStartFlashcards);
        if (btnStartFlashcards != null) {
            btnStartFlashcards.setOnClickListener(v -> {
                android.content.Intent intent = new android.content.Intent(requireContext(), com.vocabmaster.app.FlashcardActivity.class);
                intent.putExtra(com.vocabmaster.app.FlashcardActivity.EXTRA_EXAM_FILTER,
                        com.vocabmaster.app.data.local.AppPreferences.getTargetExam(requireContext()));
                startActivity(intent);
            });
        }

        com.google.android.material.chip.ChipGroup chipGroup = view.findViewById(R.id.chipGroupVocabFilter);
        if (chipGroup != null) {
            String savedTarget = com.vocabmaster.app.data.local.AppPreferences.getTargetExam(requireContext());
            if ("TOEIC".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabToeic);
                viewModel.filterWordsByExam("TOEIC");
            } else if ("IELTS".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabIelts);
                viewModel.filterWordsByExam("IELTS");
            } else if ("TOEFL".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabToefl);
                viewModel.filterWordsByExam("TOEFL");
            } else if ("CAMBRIDGE".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabCambridge);
                viewModel.filterWordsByExam("CAMBRIDGE");
            } else if ("SAT".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabSat);
                viewModel.filterWordsByExam("SAT");
            } else if ("PTE".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabPte);
                viewModel.filterWordsByExam("PTE");
            } else if ("DET".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabDet);
                viewModel.filterWordsByExam("DET");
            } else if ("EIKEN".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabEiken);
                viewModel.filterWordsByExam("EIKEN");
            } else if ("GRE".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabGre);
                viewModel.filterWordsByExam("GRE");
            } else if ("YDS".equalsIgnoreCase(savedTarget)) {
                chipGroup.check(R.id.chipVocabYds);
                viewModel.filterWordsByExam("YDS");
            } else {
                chipGroup.check(R.id.chipVocabAll);
            }

            chipGroup.setOnCheckedStateChangeListener((group, checkedIds) -> {
                if (checkedIds.isEmpty()) {
                    viewModel.filterWordsByExam("ALL");
                    return;
                }
                int checkedId = checkedIds.get(0);
                if (checkedId == R.id.chipVocabToeic) {
                    viewModel.filterWordsByExam("TOEIC");
                } else if (checkedId == R.id.chipVocabIelts) {
                    viewModel.filterWordsByExam("IELTS");
                } else if (checkedId == R.id.chipVocabToefl) {
                    viewModel.filterWordsByExam("TOEFL");
                } else if (checkedId == R.id.chipVocabCambridge) {
                    viewModel.filterWordsByExam("CAMBRIDGE");
                } else if (checkedId == R.id.chipVocabSat) {
                    viewModel.filterWordsByExam("SAT");
                } else if (checkedId == R.id.chipVocabPte) {
                    viewModel.filterWordsByExam("PTE");
                } else if (checkedId == R.id.chipVocabDet) {
                    viewModel.filterWordsByExam("DET");
                } else if (checkedId == R.id.chipVocabEiken) {
                    viewModel.filterWordsByExam("EIKEN");
                } else if (checkedId == R.id.chipVocabGre) {
                    viewModel.filterWordsByExam("GRE");
                } else if (checkedId == R.id.chipVocabYds) {
                    viewModel.filterWordsByExam("YDS");
                } else {
                    viewModel.filterWordsByExam("ALL");
                }
            });
        }

        viewModel.getUiState().observe(getViewLifecycleOwner(), state -> {
            if (state.isLoading()) {
                shimmerLayout.setVisibility(View.VISIBLE);
                shimmerLayout.startShimmerAnimation();
                rvVocabulary.setVisibility(View.GONE);
                emptyStateRoot.setVisibility(View.GONE);
                return;
            }

            shimmerLayout.stopShimmerAnimation();
            shimmerLayout.setVisibility(View.GONE);

            if (state.getErrorMessage() != null) {
                rvVocabulary.setVisibility(View.GONE);
                emptyStateRoot.setVisibility(View.VISIBLE);
                emptyStateIcon.setImageResource(R.drawable.ic_state_error);
                emptyStateTitle.setText(R.string.error_generic_title);
                emptyStateSubtitle.setText(R.string.error_generic_subtitle);
                emptyStateRetry.setVisibility(View.VISIBLE);
                Snackbar.make(view, R.string.error_generic_title, Snackbar.LENGTH_SHORT)
                        .setAction(R.string.action_retry, v -> viewModel.loadWords())
                        .show();
                return;
            }

            if (state.getItems().isEmpty()) {
                rvVocabulary.setVisibility(View.GONE);
                emptyStateRoot.setVisibility(View.VISIBLE);
                emptyStateIcon.setImageResource(R.drawable.ic_state_empty);
                emptyStateTitle.setText(R.string.vocabulary_empty_title);
                emptyStateSubtitle.setText(R.string.vocabulary_empty_subtitle);
                emptyStateRetry.setVisibility(View.GONE);
                return;
            }

            emptyStateRoot.setVisibility(View.GONE);
            rvVocabulary.setVisibility(View.VISIBLE);

            VocabularyAdapter adapter = new VocabularyAdapter(
                    state.getItems(),
                    word -> {
                        viewModel.markWordAsLearned(word.getId());
                        com.vocabmaster.app.util.HapticUtils.tap(view);
                        ViewGroup root = (ViewGroup) requireActivity().findViewById(android.R.id.content);
                        if (root != null) {
                            com.github.jinatonic.confetti.CommonConfetti.explosion(
                                root,
                                root.getWidth() / 2,
                                root.getHeight() / 2,
                                new int[]{0xFF4F46E5, 0xFF10B981, 0xFFF59E0B, 0xFF6366F1}
                            ).oneShot();
                        }
                        Snackbar.make(view, getString(R.string.vocabulary_word_learned), Snackbar.LENGTH_SHORT).show();
                    },
                    word -> {
                        viewModel.deleteWord(word.getId());
                        Snackbar.make(view, getString(R.string.vocabulary_word_deleted), Snackbar.LENGTH_SHORT).show();
                    }
            );

            // Animasyon paket çakışmasını önlemek için doğrudan adaptörü set ediyoruz
            // Eğer AlphaInAnimationAdapter kullanılacaksa, kütüphane versiyonuyla uyumlu paket adı kullanılmalı
            rvVocabulary.setAdapter(adapter);

            // Custom item animator
            rvVocabulary.setItemAnimator(new SlideInUpAnimator(new OvershootInterpolator(1f)));
        });

        viewModel.loadWords();
    }
}
