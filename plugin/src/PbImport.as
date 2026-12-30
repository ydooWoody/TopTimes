// Personal records come from the engine. No HTTP or lookups on slider changes.
#if MP4
void CancelPersonalBestFetch() { }

void RefreshPersonalBestForCurrentMap() {
    auto app = GetGameApp();
    if (app is null || g_State.mapUid == "") return;
    auto network = cast<CTrackManiaNetwork>(app.Network);
    if (network !is null && network.PlayerInfo !is null && network.TmRaceRules !is null
        && network.TmRaceRules.ScoreMgr !is null) {
        uint record = network.TmRaceRules.ScoreMgr.Map_GetRecord(network.PlayerInfo.Id, g_State.mapUid, "");
        if (record != 0 && record != MAX_UINT) {
            AcceptGameBest(record);
            return;
        }
    }
    AcceptGameBest(GetSessionPersonalBest());
}
#elif TURBO
string g_PendingPBMap = "";
uint64 g_PBDeadline = 0;
uint64 g_NextPBPoll = 0;
bool g_PBRequested = false;
bool g_PBPlayerReady = false;

void CancelPersonalBestFetch() {
    g_PendingPBMap = "";
    g_PBRequested = false;
    g_PBPlayerReady = false;
}

void RefreshPersonalBestForCurrentMap() {
    CancelPersonalBestFetch();
    if (g_State.mapUid == "") return;
    g_PendingPBMap = g_State.mapUid;
    g_NextPBPoll = Time::Now;
    g_PBDeadline = Time::Now + 30000;
}

// The shared manager may still be busy with a previous request. Wait for
// readiness both before issuing ours and before inspecting the result.
void ProcessTurboPersonalBestFetch() {
    if (g_PendingPBMap == "") return;
    if (!S_Enabled || g_PendingPBMap != g_State.mapUid || Time::Now >= g_PBDeadline) {
        CancelPersonalBestFetch();
        return;
    }
    if (Time::Now < g_NextPBPoll) return;
    g_NextPBPoll = Time::Now + 100;
    // Turbo exposes Challenge well before the player joins. DataMgr can
    // report success with no solo record during that player's first frames.
    if (!g_PBPlayerReady) {
        if (GetPlayer() is null) return;
        g_PBPlayerReady = true;
        g_NextPBPoll = Time::Now + 750;
        g_PBDeadline = Time::Now + 5000;
        return;
    }
    auto app = GetGameApp();
    if (app is null || app.CurrentPlayground is null) return;
    if (!g_PBRequested) {
        uint best = GetSessionPersonalBest();
        if (best != 0 && best != MAX_UINT) {
            AcceptGameBest(best);
            CancelPersonalBestFetch();
            return;
        }
    }
    auto network = cast<CTrackManiaNetwork>(app.Network);
    if (network is null || network.PlayerInfo is null || network.TmRaceRules is null) return;
    auto dataMgr = network.TmRaceRules.DataMgr;
    if (dataMgr is null || !dataMgr.Ready) return;
    if (!g_PBRequested) {
        dataMgr.RetrieveRecordsNoMedals(g_PendingPBMap, network.PlayerInfo.Id);
        g_PBRequested = true;
        return;
    }

    // Ready also covers cancelled and failed requests, which may leave old records.
    if (int(dataMgr.LatestResult) != 3) { // EResult::Finished_Ok
        CancelPersonalBestFetch();
        return;
    }
    for (uint i = 0; i < dataMgr.Records.Length; i++) {
        auto rec = dataMgr.Records[i];
        if (rec is null || rec.GhostName != "Solo_BestGhost" || rec.Time == 0 || rec.Time == MAX_UINT)
            continue;
        AcceptGameBest(rec.Time);
        break;
    }
    CancelPersonalBestFetch();
}
#endif
