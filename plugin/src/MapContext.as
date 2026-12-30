// All recorded changes are saved at the point of mutation. An idle map
// transition must never create a file or overwrite a newer external edit.
void UpdateMapContext() {
    string uid = GetCurrentMapUid();
    if (uid == g_State.mapUid) return;

    CancelPersonalBestFetch();
    g_State.mapUid = uid;
    g_State.topTimes.Resize(0);
    g_State.storageError = false;
    ResetPersonalBest();
    g_State.alreadyAdded = false;
#if TURBO
    g_State.lastProcessedFinishTime = 0;
#elif MP4
    g_State.runFinished = false;
#endif

    if (uid == "") {
        IndexHistory(null, true);
        return;
    }
    Json::Value@ root = LoadTopTimes(uid);
    ResetSessionOnMapChange(root);
    RefreshPersonalBestForCurrentMap();
}
