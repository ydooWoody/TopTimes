// =============================================================
//  TopTimes — Turbo + TM2/MP4 cross-compatible PB tracker,
//  with persistent Top-50, session tracking, deltas,
//  optional full-history, stats, and UI windows.
//
//  Architecture:
//  The heavy lifting for the ORIGINAL TM2 logic was
//  done by Loupphok — this version modernizes, rebuilds,
//  and unifies everything for both engines with a polished,
//  extensible architecture.
//
//  Author: Woody
//  Credit: Loupphok (original TM2 foundation)
// =============================================================

// MAIN LOOP
bool g_Ready = false;

void Render() {
    if (!g_Ready || !S_Enabled) return;

    UpdateMapContext();
    if (g_State.mapUid == "") return;
    bool hidden = ShouldHideUI();
    if (!hidden || S_RunWhenHidden) {
        uint ft;
        if (TryGetFinishTime(ft))
            OnFinishDetected(ft);
    }
#if MP4
    else {
        g_State.runFinished = false;
    }
#elif TURBO
    ProcessTurboPersonalBestFetch();
#endif

    if (hidden) return;
    RenderMainWindow();
    RenderDebugWindow();
    RenderHistoryWindow();
}

void Main() {
    RememberDebugToggles();
    try {
        MigrateFoldersToPluginStorage();
        EnsureStorageFolder();
        MigrateLegacyTopTimesFiles();
    } catch {
        warn("[TopTimes] Storage setup was interrupted. Check the current and legacy storage folders.");
    }
    LoadUIState();
    g_Ready = true;
}
