// State.as
// --------
// Holds all shared runtime state: map info, top times, session tracking, UI state, and cached personal best.

class PluginState {
    // Current map EdChallengeId
    string mapUid = "";

    // Top-times list (1–50 best)
    uint[] topTimes;

    bool storageError = false;
    uint gameBest = MAX_UINT;

    // All times logged to history during the current session (cached for performance)
    uint[] sessionAllTimes;

    // Latest known personal best pulled from the game
    bool hasPersonalBest = false;
    uint personalBestTime = MAX_UINT;

    // Session tracking
    uint sessionId = 0;
    uint sessionRunCounter = 0; // how many finishes since map load

    // Per-run guards
    bool alreadyAdded = false;

#if TURBO
    uint lastProcessedFinishTime = 0;
#endif

#if MP4
    bool runFinished = false;
    uint64 replayDeadline = 0;
#endif

    // Window states
    bool windowPosInitialized = false;
    vec2 windowPos;
    bool hasWindowPos = false;

    // Debug
    string[] debugLog;

    void AddDebug(const string &in s) {
        debugLog.InsertLast(Time::FormatString("%H:%M:%S") + " — " + s);
        if (debugLog.Length > 500)
            debugLog.RemoveAt(0);
    }
}

PluginState g_State;

// Game PBs may arrive after a faster local run. Keep the two sources separate.
void RecomputePersonalBest() {
    uint best = g_State.gameBest;
    if (g_State.topTimes.Length > 0 && g_State.topTimes[0] < best)
        best = g_State.topTimes[0];
    g_State.personalBestTime = best;
    g_State.hasPersonalBest = best != MAX_UINT;
    g_DisplayDirty = true;
}

void ResetPersonalBest() {
    g_State.gameBest = MAX_UINT;
    RecomputePersonalBest();
}

void AcceptGameBest(uint time) {
    if (time == 0 || time == MAX_UINT) return;
    g_State.gameBest = time;
    RecomputePersonalBest();
}
