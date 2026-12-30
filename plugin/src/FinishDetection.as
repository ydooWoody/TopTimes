// Both games expose BeforeStart=0, Running=1, Finished=2, Eliminated=3.
// Only Turbo reads the checkpoint clock directly. MP4 needs the replay.
bool TryGetFinishTime(uint &out finishTime) {
    auto player = GetPlayer();
#if TURBO
    if (player is null) return false;
    if (player.RaceState == 1) {
        g_State.lastProcessedFinishTime = 0;
        g_State.alreadyAdded = false;
    }
    if (player.RaceState != 2 || g_State.alreadyAdded) return false;
    uint time = player.CurCheckpointRaceTime;
    if (time == 0 || time == MAX_UINT || time == g_State.lastProcessedFinishTime) return false;
    g_State.lastProcessedFinishTime = time;
#elif MP4
    auto app = GetGameApp();
    if (app is null || app.CurrentPlayground is null) {
        g_State.runFinished = false;
        return false;
    }
    // The terminal may briefly lose its player while a replay is being created.
    if (player is null) return false;
    if (player.RaceState == 1 || player.RaceState == 3) {
        g_State.alreadyAdded = false;
        g_State.runFinished = false;
        return false;
    }
    if (g_State.alreadyAdded) return false;
    if (player.RaceState == 2) {
        g_State.runFinished = true;
        g_State.replayDeadline = Time::Now + 5000;
        return false;
    }
    if (!g_State.runFinished || player.RaceState != 0) return false;
    if (Time::Now >= g_State.replayDeadline) {
        g_State.runFinished = false;
        return false;
    }

    auto replay = app.CurrentPlayground.PrevReplayRecord;
    if (replay is null || replay.Ghosts.Length == 0) return false;
    if (replay.Challenge !is null && replay.Challenge.EdChallengeId != ""
        && replay.Challenge.EdChallengeId != g_State.mapUid) return false;

    // Multiple ghosts can include opponents. Only accept an identified local
    // ghost in that case. Single-player replays can omit the login entirely.
    string localLogin = "";
    auto network = cast<CTrackManiaNetwork>(app.Network);
    if (network !is null && network.PlayerInfo !is null)
        localLogin = network.PlayerInfo.Login;
    uint time = 0;
    for (uint i = 0; i < replay.Ghosts.Length; i++) {
        auto ghost = replay.Ghosts[i];
        if (ghost is null || ghost.RaceTime == 0 || ghost.RaceTime == MAX_UINT) continue;
        if (localLogin == "" || ghost.GhostLogin == "") {
            if (replay.Ghosts.Length != 1) continue;
        } else if (ghost.GhostLogin != localLogin) continue;
        time = ghost.RaceTime;
        break;
    }
    if (time == 0) return false;
    g_State.runFinished = false;
#endif
    g_State.alreadyAdded = true;
    finishTime = time;
    return true;
}
