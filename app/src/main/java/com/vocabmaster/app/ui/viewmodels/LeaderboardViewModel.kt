package com.vocabmaster.app.ui.viewmodels

import android.util.Log
import androidx.lifecycle.LiveData
import androidx.lifecycle.MutableLiveData
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.google.firebase.crashlytics.FirebaseCrashlytics
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.Query
import com.vocabmaster.app.domain.models.LeaderboardUser
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

class LeaderboardViewModel : ViewModel() {

    private val firestore = FirebaseFirestore.getInstance()

    private val _users = MutableLiveData<List<LeaderboardUser>>()
    val users: LiveData<List<LeaderboardUser>> get() = _users

    private val _isLoading = MutableLiveData<Boolean>()
    val isLoading: LiveData<Boolean> get() = _isLoading

    // One-shot error signal (not sticky state): set when the leaderboard cannot be loaded
    private val _error = MutableLiveData<String?>()
    val error: LiveData<String?> get() = _error

    fun fetchLeaderboard() {
        _isLoading.value = true
        viewModelScope.launch {
            try {
                val snapshot = firestore.collection("users")
                    .orderBy("totalScore", Query.Direction.DESCENDING)
                    .limit(50)
                    .get()
                    .await()
                _users.value = snapshot.documents.mapNotNull { it.toObject(LeaderboardUser::class.java) }
            } catch (e: Exception) {
                Log.w(TAG, "fetchLeaderboard failed", e)
                FirebaseCrashlytics.getInstance().recordException(e)
                _error.value = e.message ?: "leaderboard"
            } finally {
                _isLoading.value = false
            }
        }
    }

    fun errorShown() {
        _error.value = null
    }

    companion object {
        private const val TAG = "LeaderboardViewModel"
    }
}
