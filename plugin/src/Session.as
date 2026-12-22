// Session management helpers.

void StartNewSession() {
    g_State.sessionId++;
    g_State.sessionRunCounter = 0;
    LogSessionStart();
}

void ResetSessionOnMapChange() {
    // Get the last session ID from history for this map, then start a new session
    if (g_State.mapUid != "") {
        uint lastSessionId = GetLastHistorySessionId(g_State.mapUid);
        // Start from the last session ID + 1, or 1 if no history exists
        g_State.sessionId = lastSessionId;
    }
    StartNewSession();
    g_State.sessionTopTimes.Resize(0);
    g_State.sessionAllTimes.Resize(0);
}

void AdvanceSessionRunCounter() {
    g_State.sessionRunCounter++;
}
