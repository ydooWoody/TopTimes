// Finish detection handler: updates deltas, top list, history, stats.

// Tracks previous finish time within the current session.
uint g_LastFinishTimeThisSession = MAX_UINT;

void OnFinishDetected(uint time) {
    LogFinish(time);

    // Compute deltas (local)
    uint deltaBest = 0;
    int  deltaPrev = 0;

    if (g_State.topTimes.Length > 0)
        deltaBest = time - g_State.topTimes[0];

    if (g_LastFinishTimeThisSession != MAX_UINT)
        deltaPrev = int(time) - int(g_LastFinishTimeThisSession);

    g_LastFinishTimeThisSession = time;

    // Top list insertion / stats bookkeeping
    uint oldBottom = 0;
    if (g_State.topTimes.Length >= MAX_TOP_N)
        oldBottom = g_State.topTimes[g_State.topTimes.Length - 1];

    bool added = AddFinishToTopList(time);
    if (added) {
        // remember this time as a "session top time"
        g_State.sessionTopTimes.InsertLast(time);

        uint idx = FindIndexOf(time);
        if (idx < MAX_TOP_N)
            LogAdded(time, idx);

        if (g_State.topTimes.Length >= MAX_TOP_N && time < oldBottom)
            Log("Pushed out slowest time: " + FormatTime(oldBottom));

        SaveTopTimes();
        ConsiderPersonalBest(time);
    } else {
        LogIgnored(time);
    }

    // HISTORY LOGGING:
    // - Always log entries that made Top list
    // - Additionally log ALL finishes when experimental is on
    if (added || S_ExperimentalStoreAll) {
        // Advance session counter only when we actually log to history
        AdvanceSessionRunCounter();
        AppendToHistory(time);
        // Cache this time in sessionAllTimes for performance (used by IQR and rolling average)
        g_State.sessionAllTimes.InsertLast(time);
    }
}
