package com.vocabmaster.app

import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.view.View
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import com.vocabmaster.app.data.local.AppPreferences
import com.vocabmaster.app.data.local.AssetDataLoader
import com.vocabmaster.app.data.local.WordEntity
import java.util.Locale

/**
 * Interactive Leitner Spaced Repetition (SRS) Flashcard trainer with TTS pronunciation
 * and daily study goal tracking.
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

    private lateinit var tvHeader: TextView
    private lateinit var tvDailyGoal: TextView
    private lateinit var tvCounter: TextView
    private lateinit var pbProgress: ProgressBar
    private lateinit var tvExamBadge: TextView
    private lateinit var tvWord: TextView
    private lateinit var tvMeaning: TextView
    private lateinit var tvExample: TextView
    private lateinit var tvFlipHint: TextView
    private lateinit var layoutBack: View

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_flashcard)

        tts = TextToSpeech(this, this)

        tvHeader = findViewById(R.id.tvFlashcardHeader)
        tvDailyGoal = findViewById(R.id.tvDailyGoalProgress)
        tvCounter = findViewById(R.id.tvCardCounter)
        pbProgress = findViewById(R.id.pbFlashcardProgress)
        tvExamBadge = findViewById(R.id.tvCardExamBadge)
        tvWord = findViewById(R.id.tvCardWord)
        tvMeaning = findViewById(R.id.tvCardMeaning)
        tvExample = findViewById(R.id.tvCardExample)
        tvFlipHint = findViewById(R.id.tvTapToFlipHint)
        layoutBack = findViewById(R.id.layoutCardBack)

        findViewById<View>(R.id.btnFlashcardBack).setOnClickListener { finish() }

        val filter = intent.getStringExtra(EXTRA_EXAM_FILTER) ?: AppPreferences.getTargetExam(this)
        val allWords = AssetDataLoader.loadWords(this)
        val filtered = if (filter.isBlank() || filter.equals("ALL", ignoreCase = true)) {
            allWords
        } else {
            allWords.filter { it.targetExam.equals(filter, ignoreCase = true) }.ifEmpty { allWords }
        }

        // Prioritize words with lower SRS mastery boxes first
        deck = filtered.sortedBy { AppPreferences.getSrsBox(this, it.id) }.toMutableList()
        tvHeader.text = if (filter.equals("ALL", ignoreCase = true)) "SRS Flashcards" else "$filter Flashcards"

        findViewById<View>(R.id.cardFlashcard).setOnClickListener { toggleFlip() }
        findViewById<View>(R.id.btnSpeakWord).setOnClickListener { speakCurrent() }
        findViewById<View>(R.id.btnRateHard).setOnClickListener { rateCurrent(easy = false) }
        findViewById<View>(R.id.btnRateEasy).setOnClickListener { rateCurrent(easy = true) }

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
        tvFlipHint.visibility = View.VISIBLE

        tvExamBadge.text = word.targetExam.ifBlank { "ACADEMIC" }
        tvWord.text = word.englishWord
        tvMeaning.text = word.turkishMeaning
        tvExample.text = word.exampleSentence

        tvCounter.text = "${index + 1} / ${deck.size}"
        pbProgress.progress = (((index + 1) * 100f) / deck.size).toInt().coerceIn(1, 100)
        updateGoalText()
    }

    private fun updateGoalText() {
        val reviewed = AppPreferences.getTodayReviewedCount(this)
        val goal = AppPreferences.getDailyGoal(this)
        val streak = AppPreferences.getStreakDays(this)
        tvDailyGoal.text = "Daily Goal: $reviewed / $goal  •  🔥 ${streak}d streak"
    }

    private fun toggleFlip() {
        isFlipped = !isFlipped
        layoutBack.visibility = if (isFlipped) View.VISIBLE else View.GONE
        tvFlipHint.visibility = if (isFlipped) View.GONE else View.VISIBLE
    }

    private fun rateCurrent(easy: Boolean) {
        val current = deck[index]
        AppPreferences.recordCardReview(this, current.id, easy)
        if (!easy && index + 3 < deck.size) {
            // Re-queue hard word 3 cards later in this session
            deck.add(index + 3, current)
        }
        if (index + 1 < deck.size) {
            index++
            renderCard()
        } else {
            Toast.makeText(this, "Session complete! Great work.", Toast.LENGTH_LONG).show()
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
