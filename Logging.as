// ===================== Logging.as =====================
// Console + debug window logging utilities.
// ======================================================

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
