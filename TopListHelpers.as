// Helpers for manipulating the in-memory top times list.

bool AddFinishToTopList(uint time) {
    // Insert until we reach MAX_TOP_N
    if (g_State.topTimes.Length < MAX_TOP_N) {
        g_State.topTimes.InsertLast(time);
        g_State.topTimes.SortAsc();
        return true;
    }

    // After full — only add if better than worst
    uint worst = g_State.topTimes[g_State.topTimes.Length - 1];
    if (time < worst) {
        g_State.topTimes.RemoveAt(g_State.topTimes.Length - 1);
        g_State.topTimes.InsertLast(time);
        g_State.topTimes.SortAsc();
        return true;
    }

    return false;
}

uint FindIndexOf(uint time) {
    for (uint i = 0; i < g_State.topTimes.Length; i++)
        if (g_State.topTimes[i] == time)
            return i;
    return 99999;
}

bool RemoveTimesFromTopList(const string &in mapUid, const uint[] &in removedTimes) {
    if (mapUid == "")
        return false;
    if (removedTimes.Length == 0)
        return false;

    bool modified = false;
    for (uint i = 0; i < removedTimes.Length; i++) {
        uint time = removedTimes[i];
        uint idx = FindIndexOf(time);
        if (idx < g_State.topTimes.Length) {
            g_State.topTimes.RemoveAt(idx);
            modified = true;
        }
    }

    if (modified)
        g_State.topTimes.SortAsc();

    return modified;
}