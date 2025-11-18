// Manages map transitions: saves the outgoing map, loads the new one,
// resets sessions, and refreshes PBs.
void UpdateMapContext() {
    // 1) Figure out what map we’re on right now (Turbo/MP4 safe)
    string newUid = GetCurrentMapUid();

    // 2) No valid map loaded
    if (newUid == "") {
        // Only save if we previously *had* a map
        if (g_State.mapUid != "") {
            SaveTopTimes();
            Log("Map cleared; previous map saved and state reset.");
        }

        // Clean reset
        g_State.mapUid = "";
        g_State.topTimes.Resize(0);
        g_State.sessionTopTimes.Resize(0);
        g_LastFinishTimeThisSession = MAX_UINT;
        ResetPersonalBest();
        return;
    }

    // 3) Same map as last frame → nothing to do
    if (newUid == g_State.mapUid)
        return;

    // 4) Real map change
    if (g_State.mapUid != "")
        SaveTopTimes();   // flush old map’s PBs

    g_State.mapUid = newUid;
    ResetPersonalBest();

    // Load PBs for the new map
    LoadTopTimes(newUid);
    ResetSessionOnMapChange();
    RefreshPersonalBestForCurrentMap();

    // Reset per-run flags
    g_State.alreadyAdded = false;
#if TURBO
    g_State.lastProcessedFinishTime = 0;
#endif
#if MP4
    g_State.runFinished = false;
#endif

    g_LastFinishTimeThisSession = MAX_UINT;

    LogMapChange(newUid);
}
