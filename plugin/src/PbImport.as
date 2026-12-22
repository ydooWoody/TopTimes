// Personal best fetching (per-engine). Keeps g_State.personalBestTime current
// so UI and delta logic always know the latest PB without touching history.

#if MP4

void RefreshPersonalBestForCurrentMap() {
    string mapUid = g_State.mapUid;
    if (mapUid == "")
        return;

    uint pb;
    if (TryFetchPersonalBest(mapUid, pb))
        SetPersonalBestTime(pb);
}

bool TryFetchPersonalBest(const string &in mapUid, uint &out pbTime) {
    pbTime = uint(-1);
    auto app = GetGameApp();
    if (app is null || app.Network is null)
        return false;

    CTrackManiaNetwork@ network = cast<CTrackManiaNetwork>(app.Network);
    if (network is null)
        return false;

    if (network.TmRaceRules !is null && network.TmRaceRules.ScoreMgr !is null) {
        CGameScoreAndLeaderBoardManagerScript@ scoreMgr = network.TmRaceRules.ScoreMgr;
        if (scoreMgr is null)
            return false;

        uint record = scoreMgr.Map_GetRecord(network.PlayerInfo.Id, mapUid, "");
        if (record == 0 || record == uint(-1))
            return false;

        pbTime = record;
        return true;
    }

    // Fallback to session PB when on servers.
    pbTime = GetSessionPersonalBest();
    return pbTime != MAX_UINT;
}

void ProcessTurboPersonalBestFetch() { }

#elif TURBO

const uint TURBO_PB_FETCH_MAX_ATTEMPTS = 200;
bool g_TurboPbFetchActive = false;
string g_TurboPbFetchMapUid = "";
uint g_TurboPbFetchAttempts = 0;

void RefreshPersonalBestForCurrentMap() {
    string mapUid = g_State.mapUid;
    if (mapUid == "")
        return;

    uint pb;
    if (TryFetchPersonalBest(mapUid, pb)) {
        SetPersonalBestTime(pb);
        g_TurboPbFetchActive = false;
        return;
    }

    // Fallback: query DataMgr and poll each frame for Solo_BestGhost.
    auto app = GetGameApp();
    if (app is null || app.Network is null)
        return;

    CTrackManiaNetwork@ network = cast<CTrackManiaNetwork>(app.Network);
    if (network is null || network.TmRaceRules is null || network.TmRaceRules.DataMgr is null)
        return;

    CGameDataManagerScript@ dataMgr = network.TmRaceRules.DataMgr;
    dataMgr.RetrieveRecordsNoMedals(mapUid, network.PlayerInfo.Id);

    g_TurboPbFetchActive = true;
    g_TurboPbFetchMapUid = mapUid;
    g_TurboPbFetchAttempts = 0;
}

void ProcessTurboPersonalBestFetch() {
    if (!g_TurboPbFetchActive)
        return;

    if (g_State.mapUid != g_TurboPbFetchMapUid) {
        g_TurboPbFetchActive = false;
        return;
    }

    auto app = GetGameApp();
    if (app is null || app.Network is null) {
        g_TurboPbFetchActive = false;
        return;
    }

    CTrackManiaNetwork@ network = cast<CTrackManiaNetwork>(app.Network);
    if (network is null || network.TmRaceRules is null || network.TmRaceRules.DataMgr is null) {
        g_TurboPbFetchActive = false;
        return;
    }

    CGameDataManagerScript@ dataMgr = network.TmRaceRules.DataMgr;
    for (uint i = 0; i < dataMgr.Records.Length; i++) {
        auto rec = dataMgr.Records[i];
        if (rec.GhostName != "Solo_BestGhost")
            continue;

        uint recordTime = uint(rec.Time);
        SetPersonalBestTime(recordTime);
        g_TurboPbFetchActive = false;
        return;
    }

    g_TurboPbFetchAttempts++;
    if (g_TurboPbFetchAttempts > TURBO_PB_FETCH_MAX_ATTEMPTS) {
        Log("PB fetch could not load Turbo record for map " + g_TurboPbFetchMapUid);
        g_TurboPbFetchActive = false;
    }
}

bool TryFetchPersonalBest(const string &in mapUid, uint &out pbTime) {
    pbTime = GetSessionPersonalBest();
    return pbTime != MAX_UINT;
}

#else

void RefreshPersonalBestForCurrentMap() { }
void ProcessTurboPersonalBestFetch() { }

#endif
