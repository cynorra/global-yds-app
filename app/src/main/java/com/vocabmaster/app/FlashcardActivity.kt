package com.vocabmaster.app

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ObjectAnimator
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.view.View
import android.view.animation.AccelerateDecelerateInterpolator
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import com.vocabmaster.app.data.local.AppPreferences
import com.vocabmaster.app.data.local.AssetDataLoader
import com.vocabmaster.app.data.local.WordEntity
import java.util.Locale

/**
 * 2027 Quiet Luxury Academic Precision — Interactive 3D-Flip Leitner SRS Flashcard Trainer.
 */
class FlashcardActivity : AppCompatActivity(), TextToSpeech.OnInitListener {

    companion object {
        const val EXTRA_EXAM_FILTER = "extra_exam_filter"
    }

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var deck: MutableList<WordEntity> = mutableListOf()
    private var index = 0
    private var isFlipped = false
    private var isAnimating = false

    private lateinit var cardContainer: View
    private lateinit var tvHeader: TextView
    private lateinit var tvDailyGoal: TextView
    private lateinit var tvCounter: TextView
    private lateinit var pbProgress: ProgressBar
    private lateinit var tvSrsStageBadge: TextView
    private lateinit var tvSrsInterval: TextView
    private lateinit var tvExamBadge: TextView
    private lateinit var tvWord: TextView
    private lateinit var tvMeaning: TextView
    private lateinit var tvExample: TextView
    private lateinit var tvFlipHint: TextView
    private lateinit var tvCardRef: TextView
    private lateinit var layoutBack: View

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_flashcard)

        tts = TextToSpeech(this, this)

        cardContainer = findViewById(R.id.cardFlashcard)
        tvHeader = findViewById(R.id.tvFlashcardHeader)
        tvDailyGoal = findViewById(R.id.tvDailyGoalProgress)
        tvCounter = findViewById(R.id.tvCardCounter)
        pbProgress = findViewById(R.id.pbFlashcardProgress)
        tvSrsStageBadge = findViewById(R.id.tvSrsStageBadge)
        tvSrsInterval = findViewById(R.id.tvSrsInterval)
        tvExamBadge = findViewById(R.id.tvCardExamBadge)
        tvWord = findViewById(R.id.tvCardWord)
        tvMeaning = findViewById(R.id.tvCardMeaning)
        tvExample = findViewById(R.id.tvCardExample)
        tvFlipHint = findViewById(R.id.tvTapToFlipHint)
        tvCardRef = findViewById(R.id.tvCardRef)
        layoutBack = findViewById(R.id.layoutCardBack)

        findViewById<View>(R.id.btnFlashcardBack).setOnClickListener { finish() }

        val filter = intent.getStringExtra(EXTRA_EXAM_FILTER) ?: AppPreferences.getTargetExam(this)
        val allWords = AssetDataLoader.loadWords(this)
        val filtered = if (filter.isBlank() || filter.equals("ALL", ignoreCase = true)) {
            allWords
        } else {
            allWords.filter { it.targetExam.equals(filter, ignoreCase = true) }.ifEmpty { allWords }
        }

        deck = filtered.sortedBy { AppPreferences.getSrsBox(this, it.id) }.toMutableList()
        tvHeader.text = if (filter.equals("ALL", ignoreCase = true)) "C1/C2 Academic Lexicon" else "$filter C1/C2 Lexicon"

        // Set camera distance for smooth 3D Y-axis card flip
        cardContainer.cameraDistance = 12000f * resources.displayMetrics.density

        cardContainer.setOnClickListener { animateFlip() }
        tvFlipHint.setOnClickListener { animateFlip() }
        findViewById<View>(R.id.btnSpeakWord).setOnClickListener { speakCurrent() }
        findViewById<View>(R.id.btnRateHard).setOnClickListener { rateCurrent(easy = false, requeueOffset = 2) }
        findViewById<View>(R.id.btnRateReview).setOnClickListener { rateCurrent(easy = false, requeueOffset = 5) }
        findViewById<View>(R.id.btnRateEasy).setOnClickListener { rateCurrent(easy = true, requeueOffset = 0) }

        if (deck.isEmpty()) {
            Toast.makeText(this, "No flashcards available.", Toast.LENGTH_SHORT).show()
            finish()
            return
        }
        renderCard()
    }

    private fun renderCard() {
        val word = deck[index]
        isFlipped = false
        layoutBack.visibility = View.GONE
        tvFlipHint.text = "↻  Tap to Flip / Çevir (Meaning & Context)"

        val box = AppPreferences.getSrsBox(this, word.id).coerceIn(1, 5)
        val dots = "●".repeat(box) + "○".repeat(5 - box)
        tvSrsStageBadge.text = "$dots  Stage $box/5"
        tvSrsInterval.text = when (box) {
            1 -> "Interval: 10m"
            2 -> "Interval: 1d"
            3 -> "Interval: 2d"
            4 -> "Interval: 4d"
            else -> "Interval: 14d"
        }

        val examTag = word.targetExam.ifBlank { "ACADEMIC" }
        tvExamBadge.text = "● CEFR · C1 $examTag"
        tvWord.text = word.englishWord
        tvMeaning.text = word.turkishMeaning
        tvExample.text = word.exampleSentence
        tvCardRef.text = "SRS Ref #${index + 1}"

        tvCounter.text = "${index + 1} / ${deck.size}"
        pbProgress.progress = (((index + 1) * 100f) / deck.size).toInt().coerceIn(1, 100)
        updateGoalText()
    }

    private fun updateGoalText() {
        val reviewed = AppPreferences.getTodayReviewedCount(this)
        val goal = AppPreferences.getDailyGoal(this)
        val streak = AppPreferences.getStreakDays(this)
        tvDailyGoal.text = "Daily Goal: $reviewed / $goal  •  🔥 ${streak}d"
    }

    private fun animateFlip() {
        if (isAnimating) return
        isAnimating = true
        val firstHalf = ObjectAnimator.ofFloat(cardContainer, "rotationY", 0f, 90f).apply {
            duration = 140
            interpolator = AccelerateDecelerateInterpolator()
        }
        val secondHalf = ObjectAnimator.ofFloat(cardContainer, "rotationY", -90f, 0f).apply {
            duration = 160
            interpolator = AccelerateDecelerateInterpolator()
        }
        firstHalf.addListener(object : AnimatorListenerAdapter() {
            override fun onAnimationEnd(animation: Animator) {
                isFlipped = !isFlipped
                layoutBack.visibility = if (isFlipped) View.VISIBLE else View.GONE
                tvFlipHint.text = if (isFlipped) "↻  Tap to Hide Meaning" else "↻  Tap to Flip / Çevir (Meaning & Context)"
                secondHalf.start()
            }
        })
        secondHalf.addListener(object : AnimatorListenerAdapter() {
            override fun onAnimationEnd(animation: Animator) {
                isAnimating = false
            }
        })
        firstHalf.start()
    }

    private fun rateCurrent(easy: Boolean, requeueOffset: Int) {
        val current = deck[index]
        AppPreferences.recordCardReview(this, current.id, easy)
        if (!easy && requeueOffset > 0 && index + requeueOffset < deck.size) {
            deck.add(index + requeueOffset, current)
        }
        if (index + 1 < deck.size) {
            index++
            renderCard()
        } else {
            Toast.makeText(this, "SRS Session complete! Daily retention updated.", Toast.LENGTH_LONG).show()
            finish()
        }
    }

    private fun speakCurrent() {
        if (!ttsReady || deck.isEmpty()) return
        tts?.speak(deck[index].englishWord, TextToSpeech.QUEUE_FLUSH, null, "flashcard_word")
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.US
            ttsReady = true
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
