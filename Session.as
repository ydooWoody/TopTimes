// Session management helpers.

void StartNewSession() {
    g_State.sessionId++;
    g_State.sessionRunCounter = 0;
    LogSessionStart();
}

void ResetSessionOnMapChange() {
    StartNewSession();
    g_State.sessionTopTimes.Resize(0);
}

void AdvanceSessionRunCounter() {
    g_State.sessionRunCounter++;
}
