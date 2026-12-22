// State.as
// --------
// Holds all shared runtime state: map info, top times, session tracking, UI state, and cached personal best.

class PluginState {
    // Current map EdChallengeId
    string mapUid = "";

    // Top-times list (1–50 best)
    uint[] topTimes;

    // Times that entered the top list during the current session
    uint[] sessionTopTimes;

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
#endif

    // Window states
    bool windowPosInitialized = false;
    vec2 windowPos;
    vec2 windowSize;

    // Debug
    string[] debugLog;

    void AddDebug(const string &in s) {
        debugLog.InsertLast(Time::FormatString("%H:%M:%S") + " — " + s);
        if (debugLog.Length > 500)
            debugLog.RemoveAt(0);
    }
}

PluginState g_State;

// Reset the cached PB (used when changing/clearing maps).
void ResetPersonalBest() {
    g_State.personalBestTime = MAX_UINT;
    g_State.hasPersonalBest = false;
}

// Set PB to a specific time (ignored for invalid values).
void SetPersonalBestTime(uint time) {
    if (time == 0 || time == MAX_UINT)
        return;
    g_State.personalBestTime = time;
    g_State.hasPersonalBest = true;
}

// Update PB only if the new time is better.
void ConsiderPersonalBest(uint time) {
    if (time == 0 || time == MAX_UINT)
        return;
    if (!g_State.hasPersonalBest || time < g_State.personalBestTime)
        g_State.personalBestTime = time;
    g_State.hasPersonalBest = true;
}
