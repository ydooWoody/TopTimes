// ===================== DebugWindow.as =====================
// Debug window and logging utilities.
// ==========================================================

// ----- LOGGING -----
void Log(const string &in msg) {
    print("[TopTimes] " + msg);
    g_State.AddDebug(msg);
}

void LogFinish(uint time) {
    Log("Finish detected: " + FormatTime(time));
}

void LogAdded(uint time, uint newIdx) {
    Log("Added " + FormatTime(time) + " at index " + newIdx);
}

void LogReplaced(uint oldTime, uint newTime) {
    Log("Replaced " + FormatTime(oldTime) + " with " + FormatTime(newTime));
}

void LogIgnored(uint time) {
    Log("Ignored (too slow): " + FormatTime(time));
}

void LogMapChange(const string &in newMap) {
    Log("Switched to map: " + newMap);
}

void LogSessionStart() {
    Log("New session started.");
}


// ----- DEBUG WINDOW -----
// Debug window showing recent log entries.
void RenderDebugWindow() {
    if (!S_ShowDebugWindow) return;

    if (!UI::Begin("TopTimes Debug", S_ShowDebugWindow)) {
        UI::End();
        return;
    }

    for (uint i = 0; i < g_State.debugLog.Length; i++)
        UI::Text(g_State.debugLog[i]);

    UI::End();
}
