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
void Render() {
    if (!S_Enabled) return;

    UpdateMapContext();
    if (g_State.mapUid == "") return;

    bool hiddenForLogic = ShouldHideUI() && !S_RunWhenHidden;

    if (!hiddenForLogic) {
        uint ft;
        if (TryGetFinishTime(ft))
            OnFinishDetected(ft);
    }

    RenderMainWindow();
    RenderDebugWindow();
    RenderHistoryWindow();

#if TURBO
    ProcessTurboPersonalBestFetch();
#endif
}


void Main() {
    RememberDebugToggles();
    // One-time startup init
    // First migrate folders to PluginStorage if needed (runs for both Turbo and MP4)
    MigrateFoldersToPluginStorage();
    EnsureStorageFolder();
    MigrateLegacyTopTimesFiles();
    LoadUIState();
}
