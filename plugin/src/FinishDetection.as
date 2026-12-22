// Central finish detection – returns true exactly once per real finish.
bool TryGetFinishTime(uint &out finishTime) {
#if TURBO
    auto app = GetGameApp();
    if (app is null) return false;

    auto player = GetPlayer();
    if (player is null) {
        g_State.alreadyAdded = false;
        return false;
    }

    // Turbo: RaceState 0=driving, 1=start, 2=finish
    if (player.RaceState == 2) {
        uint ft = player.CurCheckpointRaceTime;
        if (ft != 0
            && ft != MAX_UINT
            && ft != g_State.lastProcessedFinishTime
            && !g_State.alreadyAdded)
        {
            finishTime = ft;
            g_State.lastProcessedFinishTime = ft;
            g_State.alreadyAdded = true;
            return true;
        }
    } else if (player.RaceState == 1) {
        // A different run may finish in exactly the same time.
        g_State.lastProcessedFinishTime = 0;
        g_State.alreadyAdded = false;
    }

    return false;

#elif MP4
    auto app = GetGameApp();
    if (app is null) return false;

    auto pg = app.CurrentPlayground;
    auto player = GetPlayer();

    if (pg is null || player is null) {
        g_State.alreadyAdded = false;
        g_State.runFinished = false;
        return false;
    }

    if (player.RaceState == 1)
        g_State.alreadyAdded = false;

    if (player.RaceState == 2)
        g_State.runFinished = true;

    // The replay may still be loading on the first frame after a finish.
    if (player.RaceState != 0 || g_State.alreadyAdded || !g_State.runFinished)
        return false;
    auto replay = pg.PrevReplayRecord;
    if (replay is null || replay.Ghosts.Length == 0 || replay.Ghosts[0] is null)
        return false;
    uint time = replay.Ghosts[0].RaceTime;
    if (time == MAX_UINT || time == 0) return false;

    finishTime = time;
    g_State.alreadyAdded = true;
    g_State.runFinished = false;
    return true;
#endif
}
