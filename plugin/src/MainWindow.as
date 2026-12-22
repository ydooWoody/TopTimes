// Main window rendering for the TopTimes overlay.

// ----- UI STATE PERSISTENCE -----
string GetUIStatePath() {
    return IO::FromDataFolder(STORAGE_DIR + "\\_ui.json");
}

// Load persisted window position if available.
void LoadUIState() {
    string path = GetUIStatePath();
    if (!IO::FileExists(path)) return;

    Json::Value root = Json::FromFile(path);
    if (root.HasKey("mainX") && root.HasKey("mainY")) {
        float x = float(root["mainX"]);
        float y = float(root["mainY"]);
        g_State.windowPos = vec2(x, y);
        g_State.windowPosInitialized = false; // next frame sets position.
    }
}

// Save the current window position.
void SaveUIState() {
    Json::Value root = Json::Object();
    root["mainX"] = g_State.windowPos.x;
    root["mainY"] = g_State.windowPos.y;
    Json::ToFile(GetUIStatePath(), root);
}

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
    DisplayRows rows;
    rows.Build();
    DrawTopTimesTable(rows);
    DrawStatsFooter(rows);

    UI::End();
}

// One read-only view of the sorted leaderboard per frame. Never resize stored times.
class DisplayRows {
    uint limit;
    uint[] times;
    uint[] ranks;
    uint[] counts;
    uint duplicates = 0;

    void Build() {
        limit = S_DisplayTopN;
        if (limit < 1) limit = 1;
        if (limit > MAX_TOP_N) limit = MAX_TOP_N;

        uint rank = 0;
        for (uint i = 0; i < g_State.topTimes.Length; i++) {
            uint time = g_State.topTimes[i];
            if (time == 0) continue;
            if (S_HideOldSessionPBs && !WasTimeFromCurrentSession(time)) continue;

            uint n = times.Length;
            bool repeatTime = n > 0 && times[n - 1] == time;
            // Include the full multiplicity of the last displayed group.
            if (repeatTime && S_CondenseDuplicateTimes) {
                counts[n - 1]++;
                duplicates++;
            } else {
                if (n >= limit) break;
                if (repeatTime) duplicates++;
                times.InsertLast(time);
                ranks.InsertLast(rank);
                counts.InsertLast(1);
            }
            rank++;
        }
    }
}

void DrawTopTimesTable(const DisplayRows &in rows) {
    if (!UI::BeginTable("TT_Table", 3)) return;

    for (uint i = 0; i < rows.times.Length; i++) {
        uint time = rows.times[i];
        uint rank = rows.ranks[i];
        UI::TableNextRow();
        UI::TableSetColumnIndex(0);
        string rankLabel = FormatRankLabel(rank, S_RankTemplate);
        string color = "";
        if (S_EnableRankColors) color = GetRankColor(rank);
        if (color.Length > 0) rankLabel = color + rankLabel + "\\$z";
        UI::Text(rankLabel);

        UI::TableSetColumnIndex(1);
        string timeStr = FormatTime(time);
        if (rows.counts[i] > 1) timeStr += " [x" + rows.counts[i] + "]";
        if (S_EnableSessionHighlight && WasTimeFromCurrentSession(time)) timeStr += "*";
        if (color.Length > 0) timeStr = color + timeStr + "\\$z";
        UI::Text(timeStr);

        UI::TableSetColumnIndex(2);
        UI::Text(GetDeltaString(rank, time, rows.times));
    }

    uint filled = rows.times.Length;
    uint nextRank = 0;
    if (filled > 0) nextRank = rows.ranks[filled - 1] + rows.counts[filled - 1];
    for (uint i = filled; i < rows.limit; i++) {
        UI::TableNextRow();
        UI::TableSetColumnIndex(0);
        UI::Text(FormatRankLabel(nextRank, S_RankTemplate));
        UI::TableSetColumnIndex(1);
        UI::Text("--.--.---");
        nextRank++;
        UI::TableSetColumnIndex(2);
        UI::Text("");
    }
    UI::EndTable();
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


// Calculates the delta value for a given time (used by both table rows and stats).
int CalculateDeltaForTime(uint time, const uint[] &in visibleTimes) {
    if (S_DeltaMode == DeltaMode::Off)
        return 0;

    int delta = 0;

    if (S_DeltaMode == DeltaMode::ToTopTime) {
        if (g_State.topTimes.Length == 0) return 0;
        delta = int(time) - int(g_State.topTimes[0]);
    } else if (S_DeltaMode == DeltaMode::ToTargetTime) {
        uint target = ParseTimeToMs(S_TargetTimeStr);
        if (target == 0) return 0;
        delta = int(time) - int(target);
    } else if (S_DeltaMode == DeltaMode::ToPersonalBest) {
        if (!g_State.hasPersonalBest || g_State.personalBestTime == MAX_UINT)
            return 0;
        delta = int(time) - int(g_State.personalBestTime);
    } else if (S_DeltaMode == DeltaMode::ToSessionPace) {
        float rolling = CalculateRollingAverage();
        if (rolling < 0.0f) return 0;
        delta = int(time) - int(uint(rolling));
    } else if (S_DeltaMode == DeltaMode::ToAverage) {
        uint average = GetAverage(visibleTimes);
        if (average == 0) return 0;
        delta = int(time) - int(average);
    } else if (S_DeltaMode == DeltaMode::ToMedian) {
        uint median = GetMedian(visibleTimes);
        if (median == 0) return 0;
        delta = int(time) - int(median);
    } else {
        return 0;
    }

    return delta;
}

// Builds the delta string (color-coded) for a table row.
string GetDeltaString(uint index, uint time, const uint[] &in visibleTimes) {
    if (S_DeltaMode == DeltaMode::Off)
        return "";

    // Best time has no delta when comparing to top time
    if (S_DeltaMode == DeltaMode::ToTopTime && index == 0)
        return "";

    // Check if we have valid reference before calculating
    if (S_DeltaMode == DeltaMode::ToTopTime && g_State.topTimes.Length == 0)
        return "";
    if (S_DeltaMode == DeltaMode::ToTargetTime && ParseTimeToMs(S_TargetTimeStr) == 0)
        return "";
    if (S_DeltaMode == DeltaMode::ToPersonalBest && (!g_State.hasPersonalBest || g_State.personalBestTime == MAX_UINT))
        return "";
    if (S_DeltaMode == DeltaMode::ToSessionPace && CalculateRollingAverage() < 0.0f)
        return "";
    if (S_DeltaMode == DeltaMode::ToAverage && visibleTimes.Length == 0)
        return "";
    if (S_DeltaMode == DeltaMode::ToMedian && visibleTimes.Length == 0)
        return "";

    int delta = CalculateDeltaForTime(time, visibleTimes);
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

// Gets all times from the current session.
// Returns cached sessionAllTimes array (updated on each finish).
// This avoids loading history JSON every frame for performance.
uint[] GetCurrentSessionTimes() {
    return g_State.sessionAllTimes;
}

// Returns a color code for IQR based on consistency (gradient from green to red).
// Lower IQR relative to median = better consistency = greener.
// Higher IQR relative to median = worse consistency = redder.
string GetIQRColor(uint iqr, uint median) {
    if (median == 0) return "";

    // Calculate IQR as percentage of median
    float iqrPercent = (float(iqr) / float(median)) * 100.0f;

    // Define thresholds for color gradient:
    // < 1% = excellent (green)
    // 1-2% = good (yellow-green)
    // 2-3% = okay (yellow)
    // 3-5% = poor (orange)
    // > 5% = bad (red)

    string color = "";

    if (iqrPercent < 1.0f) {
        // Excellent consistency - bright green
        color = "\\$0F0";
    } else if (iqrPercent < 2.0f) {
        // Good consistency - yellow-green
        // Interpolate between green (0F0) and yellow (FF0)
        float t = (iqrPercent - 1.0f) / 1.0f; // 0 to 1
        uint r = uint(0 + t * 15); // 0 -> F
        uint g = uint(15); // F stays constant
        uint b = uint(0);
        color = "\\$" + HexDigit(r) + HexDigit(g) + HexDigit(b);
    } else if (iqrPercent < 3.0f) {
        // Okay consistency - yellow
        color = "\\$FF0";
    } else if (iqrPercent < 5.0f) {
        // Poor consistency - orange
        // Interpolate between yellow (FF0) and red (F00)
        float t = (iqrPercent - 3.0f) / 2.0f; // 0 to 1
        uint r = uint(15); // F stays constant
        uint g = uint(15 - t * 15); // F -> 0
        uint b = uint(0);
        color = "\\$" + HexDigit(r) + HexDigit(g) + HexDigit(b);
    } else {
        // Bad consistency - red
        color = "\\$F00";
    }

    return color;
}

// Helper to convert 0-15 to hex digit
string HexDigit(uint n) {
    if (n < 10) return tostring(n);
    if (n == 10) return "A";
    if (n == 11) return "B";
    if (n == 12) return "C";
    if (n == 13) return "D";
    if (n == 14) return "E";
    return "F";
}


// Helper to know whether a time was earned during the current session.
// Checks both sessionTopTimes and sessionAllTimes (all times logged in current session).
bool WasTimeFromCurrentSession(uint time) {
    // First check if it's in the current session's top times (fast path)
    for (uint i = 0; i < g_State.sessionTopTimes.Length; i++) {
        if (g_State.sessionTopTimes[i] == time)
            return true;
    }

    // Also check sessionAllTimes - this includes all times logged to history in current session
    // This handles cases where a time was logged but didn't make the top list
    for (uint i = 0; i < g_State.sessionAllTimes.Length; i++) {
        if (g_State.sessionAllTimes[i] == time)
            return true;
    }

    // If not in either session array, it's from a previous session
    // (times from previous sessions that are still in topTimes won't be in either array)
    return false;
}

// Draws the stats footer (median/average/consistency/rolling average/dupes).
void DrawStatsFooter(const DisplayRows &in rows) {
    bool showMedian = S_ShowMedianStat;
    bool showAverage = S_ShowAverageStat;
    bool showConsistency = S_ShowConsistencyStat;
    bool showDuplicates = S_ShowDuplicatesStat;
    bool showRollingAvg = S_ShowRollingAverageStat;

    if (!showMedian && !showAverage && !showConsistency && !showDuplicates && !showRollingAvg)
        return;

    if (rows.times.Length == 0) {
        if (showMedian) UI::Text("Median: --");
        if (showAverage) UI::Text("Average: --");
        if (showConsistency) UI::Text("Consistency (IQR): --");
        if (showDuplicates) UI::Text("Duplicates: 0");
        return;
    }

    if (showMedian) {
        uint median = GetMedian(rows.times);
        UI::Text("Median: " + FormatTime(median));
    }

    if (showAverage) {
        uint average = GetAverage(rows.times);
        UI::Text("Average: " + FormatTime(average));
    }

    if (showConsistency) {
        // Use session runs for IQR calculation
        uint[] sessionTimes = GetCurrentSessionTimes();
        uint iqr = 0;
        string iqrStr = "Consistency (IQR): --";

        if (sessionTimes.Length >= 4) {
            // Sort session times for IQR calculation
            sessionTimes.SortAsc();
            iqr = GetConsistencyIQR(sessionTimes);
            iqrStr = "Consistency (IQR): " + FormatTime(iqr);

            // Colorize IQR based on consistency (lower IQR relative to median = better)
            uint median = GetMedian(sessionTimes);
            if (median > 0) {
                string color = GetIQRColor(iqr, median);
                if (color.Length > 0) {
                    iqrStr = "Consistency (IQR): " + color + FormatTime(iqr) + "\\$z";
                }
            }
        }

        UI::Text(iqrStr);
    }

    if (showRollingAvg) {
        float rolling = CalculateRollingAverage();
        if (rolling >= 0.0f)
            UI::Text("Rolling Avg (" + S_RollingAverageWindow + "): " + FormatTime(uint(rolling)));
        else
            UI::Text("Rolling Avg (" + S_RollingAverageWindow + "): --.--.---");
    }

    if (showDuplicates) {
        uint dupes = rows.duplicates;
        UI::Text("Duplicates: " + tostring(dupes));
    }
}

// Rolling average of the most recent finishes based on the configured window.
// Uses current session times (same source as IQR).
float CalculateRollingAverage() {
    uint[] sessionTimes = GetCurrentSessionTimes();

    if (sessionTimes.Length == 0)
        return -1.0f;

    uint window = S_RollingAverageWindow;
    if (window < 2) window = 2;
    if (window > 10) window = 10;

    // Get the most recent N times
    // Times from GetCurrentSessionTimes are in chronological order (oldest to newest from history)
    // So we want the last N entries
    uint count = sessionTimes.Length >= window ? window : sessionTimes.Length;
    uint sum = 0;
    uint startIdx = sessionTimes.Length >= count ? sessionTimes.Length - count : 0;
    for (uint i = startIdx; i < sessionTimes.Length; i++) {
        sum += sessionTimes[i];
    }

    return float(sum) / float(count);
}
