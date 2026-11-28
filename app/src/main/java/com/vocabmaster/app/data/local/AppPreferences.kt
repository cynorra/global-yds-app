package com.vocabmaster.app.data.local

import android.content.Context
import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object AppPreferences {
    private const val PREFS_NAME = "vocabmaster_prefs"
    private const val KEY_ONBOARDING_COMPLETE = "onboarding_complete"
    private const val KEY_REMINDER_ENABLED = "reminder_enabled"
    private const val KEY_THEME_MODE = "theme_mode"
    private const val KEY_TARGET_EXAM = "target_exam"
    private const val KEY_DAILY_GOAL = "daily_study_goal"
    private const val KEY_TODAY_COUNT = "daily_reviewed_count"
    private const val KEY_TODAY_DATE = "daily_reviewed_date"
    private const val KEY_STREAK_DAYS = "study_streak_days"
    private const val KEY_SRS_PREFIX = "srs_box_"

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    @JvmStatic
    fun getThemeMode(context: Context): Int =
        prefs(context).getInt(KEY_THEME_MODE, androidx.appcompat.app.AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM)

    @JvmStatic
    fun setThemeMode(context: Context, mode: Int) {
        prefs(context).edit().putInt(KEY_THEME_MODE, mode).apply()
    }

    @JvmStatic
    fun getTargetExam(context: Context): String =
        prefs(context).getString(KEY_TARGET_EXAM, "ALL") ?: "ALL"

    @JvmStatic
    fun setTargetExam(context: Context, examCode: String) {
        prefs(context).edit().putString(KEY_TARGET_EXAM, examCode).apply()
    }

    @JvmStatic
    fun isOnboardingComplete(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ONBOARDING_COMPLETE, false)

    @JvmStatic
    fun setOnboardingComplete(context: Context) {
        prefs(context).edit().putBoolean(KEY_ONBOARDING_COMPLETE, true).apply()
    }

    @JvmStatic
    fun isReminderEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_REMINDER_ENABLED, false)

    @JvmStatic
    fun setReminderEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_REMINDER_ENABLED, enabled).apply()
    }

    // ---- Daily Goal, Streak & Leitner SRS Mastery ----

    private fun todayKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    @JvmStatic
    fun getDailyGoal(context: Context): Int =
        prefs(context).getInt(KEY_DAILY_GOAL, 15)

    @JvmStatic
    fun getTodayReviewedCount(context: Context): Int {
        val p = prefs(context)
        return if (p.getString(KEY_TODAY_DATE, "") == todayKey()) p.getInt(KEY_TODAY_COUNT, 0) else 0
    }

    @JvmStatic
    fun getStreakDays(context: Context): Int =
        prefs(context).getInt(KEY_STREAK_DAYS, 1)

    @JvmStatic
    fun recordCardReview(context: Context, wordId: String, easy: Boolean) {
        val p = prefs(context)
        val today = todayKey()
        val lastDate = p.getString(KEY_TODAY_DATE, "")
        val count = if (lastDate == today) p.getInt(KEY_TODAY_COUNT, 0) + 1 else 1
        var streak = p.getInt(KEY_STREAK_DAYS, 1)
        if (lastDate != today && !lastDate.isNullOrEmpty()) {
            streak += 1
        }
        val curBox = p.getInt(KEY_SRS_PREFIX + wordId, 0)
        val nextBox = if (easy) (curBox + 1).coerceAtMost(5) else 1
        p.edit()
            .putString(KEY_TODAY_DATE, today)
            .putInt(KEY_TODAY_COUNT, count)
            .putInt(KEY_STREAK_DAYS, streak)
            .putInt(KEY_SRS_PREFIX + wordId, nextBox)
            .apply()
    }

    @JvmStatic
    fun getSrsBox(context: Context, wordId: String): Int =
        prefs(context).getInt(KEY_SRS_PREFIX + wordId, 0)
}
