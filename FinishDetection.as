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
        g_State.alreadyAdded = false;
    }

    return false;

#elif MP4
    auto app = GetGameApp();
    if (app is null) return false;

    auto pg = app.CurrentPlayground;
    auto player = GetPlayer();

    if (pg is null || player is null || pg.PrevReplayRecord is null) {
        g_State.alreadyAdded = false;
        g_State.runFinished = false;
        return false;
    }

    uint NewRun = pg.PrevReplayRecord.Ghosts[0].RaceTime;

    if (player.RaceState == 1)
        g_State.alreadyAdded = false;

    if (player.RaceState == 2)
        g_State.runFinished = true;

    // detect end-of-finish when gameplay transitions back to RaceState=0
    if (NewRun != MAX_UINT
        && NewRun != 0
        && player.RaceState == 0
        && !g_State.alreadyAdded
        && g_State.runFinished)
    {
        finishTime = NewRun;
        g_State.alreadyAdded = true;
        g_State.runFinished = false;
        return true;
    }

    return false;
#endif
}
