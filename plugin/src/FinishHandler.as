// Both lists share a file. Commit once, then publish the successful change.
void OnFinishDetected(uint time) {
    if (time == 0 || time == MAX_UINT || g_State.mapUid == "") return;
    if (!S_ExperimentalStoreAll && g_State.topTimes.Length == MAX_TOP_N
        && time >= g_State.topTimes[MAX_TOP_N - 1]) return;

    Json::Value@ root = ReadMap(g_State.mapUid);
    uint[] times;
    if (!ReadTimes(root, times)) {
        ReportStorageError();
        return;
    }

    bool added = times.Length < MAX_TOP_N || time < times[MAX_TOP_N - 1];
    if (added) {
        times.InsertLast(time);
        times.SortAsc();
        if (times.Length > MAX_TOP_N) times.Resize(MAX_TOP_N);
        WriteTimes(root, times);
    } else if (!S_ExperimentalStoreAll) {
        ApplyTimes(times);
        return;
    }

    if (!root.HasKey("history")) root["history"] = Json::Array();
    Json::Value@ entry = MakeFinishEntry(time);
    root["history"].Add(entry);
    if (!WriteMap(g_State.mapUid, root)) {
        ReportStorageError();
        return;
    }
    g_State.sessionRunCounter++;
    ApplyTimes(times);
    PublishFinish(root, entry, time);
    Log("Logged session finish " + g_State.sessionRunCounter + ".");
}
