// Main window rendering for the TopTimes overlay.

bool ShouldHideUI() {
    return (S_HideWithGame && !UI::IsGameUIVisible())
        || (S_HideWithOP   && !UI::IsOverlayShown());
}

void RenderMainWindow() {
    if (!S_ShowMainWindow) return;
    if (!S_Enabled) return;

    if (ShouldHideUI())
        return;

    // Position restore
    if (S_KeepWindowPosition && !g_State.windowPosInitialized && g_State.windowPos.x != 0.0f && g_State.windowPos.y != 0.0f) {
        UI::SetNextWindowPos(int(g_State.windowPos.x), int(g_State.windowPos.y));
        g_State.windowPosInitialized = true;
    }

    if (!UI::Begin("Top Times", S_ShowMainWindow,
        UI::WindowFlags::NoCollapse
        | UI::WindowFlags::AlwaysAutoResize
    )) {
        UI::End();
        return;
    }

    // Track and persist position
    if (S_KeepWindowPosition) {
        g_State.windowPos = UI::GetWindowPos();
        SaveUIState();
    }

    DrawPersonalBestHeader();
    DrawTopTimesTable();
    DrawStatsFooter();

    UI::End();
}

// Renders the table of times respecting condensed-dupe and session filters.
void DrawTopTimesTable() {
    uint storedLen = GetVisibleTimesLength();
    uint limit = S_DisplayTopN;
    if (limit > storedLen) limit = storedLen;

    if (UI::BeginTable("TT_Table", 3)) {
        array<uint> condenseDedup;
        // existing entries
        for (uint i = 0; i < limit; i++) {
            uint time;
            uint dupes;
            GetVisibleTimeAt(i, time, dupes);
            if (time == 0)
                continue;
            if (S_CondenseDuplicateTimes && condenseDedup.Find(time) >= 0)
                continue;
            if (S_CondenseDuplicateTimes)
                condenseDedup.InsertLast(time);

            UI::TableNextRow();

            // Rank label
            UI::TableSetColumnIndex(0);
            string rankLabel = FormatRankLabel(i, S_RankTemplate);

            string color = "";
            if (S_EnableRankColors)
                color = GetRankColor(i);

            bool isSession = S_EnableSessionHighlight && WasTimeFromCurrentSession(time);

            if (color.Length > 0)
                rankLabel = color + rankLabel + "\\$z";

            UI::Text(rankLabel);

            // Time
            UI::TableSetColumnIndex(1);
            string timeStr = FormatTime(time);
            if (S_CondenseDuplicateTimes && dupes > 1)
                timeStr += " [x" + dupes + "]";
            if (isSession)
                timeStr += "*";     // session marker

            if (color.Length > 0)
                timeStr = color + timeStr + "\\$z";

            UI::Text(timeStr);


            // Delta
            UI::TableSetColumnIndex(2);
            string deltaStr = GetDeltaString(i, time);
            UI::Text(deltaStr);
        }

        // empty rows up to display N (purely visual)
        for (uint i = limit; i < S_DisplayTopN; i++) {
            UI::TableNextRow();

            UI::TableSetColumnIndex(0);
            UI::Text(FormatRankLabel(i, S_RankTemplate));

            UI::TableSetColumnIndex(1);
            UI::Text("--.--.---");

            UI::TableSetColumnIndex(2);
            UI::Text("");
        }

        UI::EndTable();
    }
}

// Shows a PB header above the table when enabled and a PB is known.
void DrawPersonalBestHeader() {
    if (!S_ShowPersonalBestHeader)
        return;
    if (!g_State.hasPersonalBest || g_State.personalBestTime == MAX_UINT)
        return;

    string label = "Personal Best: " + FormatTime(g_State.personalBestTime);
    UI::Text(label);
}


// Builds the delta string (color-coded) for a table row.
string GetDeltaString(uint index, uint time) {
    if (S_DeltaMode == DeltaMode::Off)
        return "";

    int delta = 0;

    if (S_DeltaMode == DeltaMode::ToTopTime) {
        if (g_State.topTimes.Length == 0) return "";
        if (index == 0) return ""; // best has no delta
        delta = int(time) - int(g_State.topTimes[0]);
    } else if (S_DeltaMode == DeltaMode::ToTargetTime) {
        uint target = ParseTimeToMs(S_TargetTimeStr);
        if (target == 0) return "";
        delta = int(time) - int(target);
    } else if (S_DeltaMode == DeltaMode::ToPersonalBest) {
        if (!g_State.hasPersonalBest || g_State.personalBestTime == MAX_UINT)
            return "";
        delta = int(time) - int(g_State.personalBestTime);
    } else if (S_DeltaMode == DeltaMode::ToSessionPace) {
        float rolling = CalculateRollingAverage();
        if (rolling < 0.0f) return "";
        delta = int(time) - int(uint(rolling));
    } else {
        return "";
    }

    string baseStr = FormatDelta(delta); // "+00:31.245" / "-00:00.052"

    if (delta > 0) {
        // slower than ref -> red
        return "\\$f00" + baseStr + "\\$z";
    } else if (delta < 0) {
        // faster than ref -> blue
        return "\\$39F" + baseStr + "\\$z";
    } else {
        // equal -> neutral
        return baseStr;
    }
}


// Helper to know whether a time was earned during the current session.
bool WasTimeFromCurrentSession(uint time) {
    for (uint i = 0; i < g_State.sessionTopTimes.Length; i++) {
        if (g_State.sessionTopTimes[i] == time)
            return true;
    }
    return false;
}

// Returns how many rows will be visible after applying the session filter.
uint GetVisibleTimesLength() {
    if (!S_HideOldSessionPBs)
        return g_State.topTimes.Length;

    uint count = 0;
    for (uint i = 0; i < g_State.topTimes.Length; i++) {
        uint t = g_State.topTimes[i];
        if (WasTimeFromCurrentSession(t))
            count++;
    }
    return count;
}

// Internal helper: fetches the actual time for the visible row.
uint GetVisibleTimeAtRaw(uint visibleIndex) {
    if (!S_HideOldSessionPBs)
        return g_State.topTimes[visibleIndex];

    uint count = 0;
    for (uint i = 0; i < g_State.topTimes.Length; i++) {
        uint t = g_State.topTimes[i];
        if (!WasTimeFromCurrentSession(t))
            continue;

        if (count == visibleIndex)
            return t;

        count++;
    }

    return 0;
}

// Outputs the time and duplicate count for the row. Duplicate count is >1
// only when condensed mode is on.
void GetVisibleTimeAt(uint visibleIndex, uint &out time, uint &out duplicateCount) {
    time = GetVisibleTimeAtRaw(visibleIndex);
    duplicateCount = 1;

    if (!S_CondenseDuplicateTimes || time == 0)
        return;

    duplicateCount = 0;
    for (uint i = 0; i < g_State.topTimes.Length; i++) {
        if (g_State.topTimes[i] == time)
            duplicateCount++;
    }
}


// Draws the stats footer (median/average/consistency/rolling average/dupes).
void DrawStatsFooter() {
    bool showMedian = S_ShowMedianStat;
    bool showAverage = S_ShowAverageStat;
    bool showConsistency = S_ShowConsistencyStat;
    bool showDuplicates = S_ShowDuplicatesStat;
    bool showRollingAvg = S_ShowRollingAverageStat;

    if (!showMedian && !showAverage && !showConsistency && !showDuplicates && !showRollingAvg)
        return;

    uint visible = GetVisibleCount();

    if (visible == 0) {
        if (showMedian) UI::Text("Median: --");
        if (showAverage) UI::Text("Average: --");
        if (showConsistency) UI::Text("Consistency (IQR): --");
        if (showDuplicates) UI::Text("Duplicates: 0");
        return;
    }

    uint[] visibleTimes;
    bool needTimes = showMedian || showAverage || showConsistency;
    if (needTimes) {
        visibleTimes.Resize(visible);
        for (uint i = 0; i < visible; i++) {
            visibleTimes[i] = g_State.topTimes[i];
        }
    }

    if (showMedian) {
        uint median = GetMedian(visibleTimes);
        UI::Text("Median: " + FormatTime(median));
    }

    if (showAverage) {
        uint average = GetAverage(visibleTimes);
        UI::Text("Average: " + FormatTime(average));
    }

    if (showConsistency) {
        uint iqr = GetConsistencyIQR(visibleTimes);
        UI::Text("Consistency (IQR): " + FormatTime(iqr));
    }

    if (showRollingAvg) {
        float rolling = CalculateRollingAverage();
        if (rolling >= 0.0f)
            UI::Text("Rolling Avg (" + S_RollingAverageWindow + "): " + FormatTime(uint(rolling)));
        else
            UI::Text("Rolling Avg (" + S_RollingAverageWindow + "): --.--.---");
    }

    if (showDuplicates) {
        uint dupes = CountVisibleDuplicates();
        UI::Text("Duplicates: " + tostring(dupes));
    }
}

// Number of rows shown (unfiltered) – used for duplicates + filler rows.
uint GetVisibleCount() {
    if (g_State.topTimes.Length == 0) return 0;

    uint n = S_DisplayTopN;
    if (n == 0) n = 1;
    if (n > g_State.topTimes.Length) n = g_State.topTimes.Length;
    return n;
}

// Counts duplicates within the visible range of topTimes.
uint CountVisibleDuplicates() {
    uint n = GetVisibleCount();
    if (n <= 1) return 0;

    uint dupes = 0;
    uint last = g_State.topTimes[0];

    for (uint i = 1; i < n; i++) {
        uint t = g_State.topTimes[i];
        if (t == last) dupes++;
        last = t;
    }
    return dupes;
}

// Rolling average of the most recent finishes based on the configured window.
float CalculateRollingAverage() {
    if (g_State.sessionTopTimes.Length == 0)
        return -1.0f;

    uint window = S_RollingAverageWindow;
    if (window < 2) window = 2;
    if (window > 10) window = 10;

    uint count = g_State.sessionTopTimes.Length >= window ? window : g_State.sessionTopTimes.Length;
    uint sum = 0;
    for (uint i = 0; i < count; i++) {
        sum += g_State.sessionTopTimes[g_State.sessionTopTimes.Length - 1 - i];
    }

    return float(sum) / float(count);
}
