// UI position is captured once on release, outside the window's Begin/End pair.
string GetUIStatePath() {
    return IO::FromDataFolder(STORAGE_DIR + "\\_ui.json");
}

bool g_PositionWritable = true;

void LoadUIState() {
    try {
        string path = GetUIStatePath();
        if (!IO::FileExists(path)) return;
        Json::Value@ root = Json::FromFile(path);
        if (root is null || root.GetType() != Json::Type::Object) {
            g_PositionWritable = false;
            return;
        }
        Json::Value@ x = root.Get("mainX");
        Json::Value@ y = root.Get("mainY");
        if (x is null || y is null || x.GetType() != Json::Type::Number || y.GetType() != Json::Type::Number) return;
        g_State.windowPos = vec2(float(x), float(y));
        g_State.hasWindowPos = true;
    } catch {
        g_PositionWritable = false;
    }
}

void SaveUIState(const vec2 &in pos) {
    if (!g_PositionWritable) return;
    if (g_State.hasWindowPos && pos.x == g_State.windowPos.x && pos.y == g_State.windowPos.y) return;
    try {
        Json::Value root = Json::Object();
        root["mainX"] = pos.x;
        root["mainY"] = pos.y;
        Json::ToFile(GetUIStatePath(), root);
        g_State.windowPos = pos;
        g_State.hasWindowPos = true;
    } catch {
        g_PositionWritable = false;
        warn("[TopTimes] Window position could not be saved.");
    }
}

bool ShouldHideUI() {
    return (S_HideWithGame && !UI::IsGameUIVisible())
        || (S_HideWithOP && !UI::IsOverlayShown());
}

// Reuse formatted output until the underlying records, game PB or settings change.
class DisplayRows {
    string[] ranks;
    string[] times;
    string[] deltas;
    string[] footer;
    string pb;
    string comparison;
}

DisplayRows g_Display;
bool g_DisplayDirty = true;

void RenderMainWindow() {
    if (!S_ShowMainWindow) return;
    if (g_DisplayDirty) {
        BuildDisplay(g_Display);
        g_DisplayDirty = false;
    }
    if (S_KeepWindowPosition && !g_State.windowPosInitialized) {
        if (g_State.hasWindowPos)
            UI::SetNextWindowPos(int(g_State.windowPos.x), int(g_State.windowPos.y));
        g_State.windowPosInitialized = true;
    }

    if (!UI::Begin("Top Times", S_ShowMainWindow,
        UI::WindowFlags::NoCollapse | UI::WindowFlags::AlwaysAutoResize)) {
        UI::End();
        return;
    }

    if (g_State.storageError) UI::Text("\\$F94Check map storage. Records may be incomplete.");
    if (g_Display.pb != "") UI::Text(g_Display.pb);
    DrawTopTimesTable(g_Display);
    if (g_Display.footer.Length > 0) UI::Separator();
    for (uint i = 0; i < g_Display.footer.Length; i++)
        UI::Text(g_Display.footer[i]);

    bool save = S_KeepWindowPosition && !UI::IsMouseDown();
    vec2 pos;
    if (save) pos = UI::GetWindowPos();
    UI::End();
    if (save) SaveUIState(pos);
}

void DrawTopTimesTable(const DisplayRows &in rows) {
    bool deltas = S_DeltaMode != DeltaMode::Off;
    if (!UI::BeginTable("TT_Table", deltas ? 3 : 2, UI::TableFlags::RowBg | UI::TableFlags::SizingFixedFit)) return;
    UI::TableSetupColumn("Rank");
    UI::TableSetupColumn("Time");
    if (deltas) UI::TableSetupColumn(rows.comparison);
    UI::TableHeadersRow();
    for (uint i = 0; i < rows.ranks.Length; i++) {
        UI::TableNextRow();
        UI::TableSetColumnIndex(0);
        UI::Text(rows.ranks[i]);
        UI::TableSetColumnIndex(1);
        if (i < rows.times.Length) {
            UI::Text(rows.times[i]);
            if (S_EnableSessionHighlight && UI::IsItemHovered())
                UI::SetTooltip("* marks a time logged this session.");
        } else {
            UI::TextDisabled("--.--.---");
        }
        if (deltas && i < rows.deltas.Length) {
            UI::TableSetColumnIndex(2);
            UI::Text(rows.deltas[i]);
        }
    }
    UI::EndTable();
}

uint RollingWindow() {
    if (S_RollingAverageWindow < 2) return 2;
    if (S_RollingAverageWindow > 10) return 10;
    return S_RollingAverageWindow;
}

uint CalculateRollingAverage() {
    uint n = g_State.sessionAllTimes.Length;
    if (n == 0) return 0;
    uint count = RollingWindow();
    if (count > n) count = n;
    uint64 sum = 0;
    for (uint i = n - count; i < n; i++)
        sum += g_State.sessionAllTimes[i];
    return uint(sum / count);
}

uint DeltaReference(DisplayRows &inout rows, uint median, uint average, uint pace) {
    rows.comparison = "";
    if (S_DeltaMode == DeltaMode::ToTopTime) {
        rows.comparison = "vs #1";
        if (g_State.topTimes.Length > 0) return g_State.topTimes[0];
    } else if (S_DeltaMode == DeltaMode::ToPersonalBest) {
        rows.comparison = "vs PB";
        if (g_State.hasPersonalBest) return g_State.personalBestTime;
    } else if (S_DeltaMode == DeltaMode::ToTargetTime) {
        rows.comparison = "vs target";
        return ParseTimeToMs(S_TargetTimeStr);
    } else if (S_DeltaMode == DeltaMode::ToMedian) {
        rows.comparison = "vs median";
        return median;
    } else if (S_DeltaMode == DeltaMode::ToAverage) {
        rows.comparison = "vs avg";
        return average;
    } else if (S_DeltaMode == DeltaMode::ToSessionPace) {
        rows.comparison = "vs pace";
        return pace;
    }
    return 0;
}

string DeltaLabel(uint time, uint reference, uint rank) {
    if (reference == 0 || reference == MAX_UINT) return "";
    if (S_DeltaMode == DeltaMode::ToTopTime && rank == 0 && time == reference) return "";
    int delta = int(time) - int(reference);
    string label = FormatDelta(delta);
    if (delta > 0) return "\\$F66" + label + "\\$z";
    if (delta < 0) return "\\$5BF" + label + "\\$z";
    return label;
}

void BuildDisplay(DisplayRows &inout rows) {
    rows.ranks.Resize(0);
    rows.times.Resize(0);
    rows.deltas.Resize(0);
    rows.footer.Resize(0);
    rows.pb = "";
    if (S_ShowPersonalBestHeader && g_State.hasPersonalBest)
        rows.pb = "Personal Best: " + FormatTime(g_State.personalBestTime);

    uint limit = S_DisplayTopN;
    if (limit < 1) limit = 1;
    if (limit > MAX_TOP_N) limit = MAX_TOP_N;

    uint[] visible;
    uint[] counts;
    bool[] recent;
    uint duplicates = 0;
    for (uint i = 0; i < g_State.topTimes.Length; i++) {
        uint time = g_State.topTimes[i];
        if (time == 0 || time == MAX_UINT) continue;
        bool current = (S_HideOldSessionPBs || S_EnableSessionHighlight)
            && g_State.sessionAllTimes.Find(time) >= 0;
        if (S_HideOldSessionPBs && !current) continue;
        uint n = visible.Length;
        bool repeatTime = n > 0 && visible[n - 1] == time;
        if (repeatTime && S_CondenseDuplicateTimes) {
            counts[n - 1]++;
            duplicates++;
        } else {
            if (n >= limit) break;
            if (repeatTime) duplicates++;
            visible.InsertLast(time);
            counts.InsertLast(1);
            recent.InsertLast(current);
        }
    }

    uint median = GetMedian(visible);
    uint average = GetAverage(visible);
    uint pace = CalculateRollingAverage();
    uint reference = DeltaReference(rows, median, average, pace);
    if (S_DeltaMode == DeltaMode::ToTargetTime && reference == 0)
        rows.footer.InsertLast("Set a target time in Delta settings.");
    uint rank = 0;
    for (uint i = 0; i < limit; i++) {
        string label = FormatRankLabel(rank, S_RankTemplate);
        if (i >= visible.Length) {
            rows.ranks.InsertLast(label);
            rank++;
            continue;
        }
        string timeStr = FormatTime(visible[i]);
        if (counts[i] > 1) timeStr += " [x" + counts[i] + "]";
        if (S_EnableSessionHighlight && recent[i]) timeStr += "*";
        string color = S_EnableRankColors ? GetRankColor(rank) : "";
        rows.ranks.InsertLast(color == "" ? label : color + label + "\\$z");
        rows.times.InsertLast(color == "" ? timeStr : color + timeStr + "\\$z");
        rows.deltas.InsertLast(DeltaLabel(visible[i], reference, rank));
        rank += counts[i];
    }

    if (S_ShowMedianStat) rows.footer.InsertLast("Median: " + (median == 0 ? "--" : FormatTime(median)));
    if (S_ShowAverageStat) rows.footer.InsertLast("Average: " + (average == 0 ? "--" : FormatTime(average)));
    if (S_ShowConsistencyStat) {
        string result = "--";
        if (g_State.sessionAllTimes.Length >= 4) {
            uint[] sorted = g_State.sessionAllTimes;
            sorted.SortAsc();
            uint iqr = GetConsistencyIQR(sorted);
            result = GetIQRColor(iqr, GetMedian(sorted)) + FormatTime(iqr) + "\\$z";
        }
        rows.footer.InsertLast("Consistency (IQR): " + result);
    }
    if (S_ShowRollingAverageStat)
        rows.footer.InsertLast("Rolling Avg (" + RollingWindow() + "): " + (pace == 0 ? "--" : FormatTime(pace)));
    if (S_ShowDuplicatesStat) rows.footer.InsertLast("Duplicates: " + tostring(duplicates));
}

string GetIQRColor(uint iqr, uint median) {
    if (median == 0) return "";
    float percent = 100.0f * float(iqr) / float(median);
    if (percent < 1.0f) return "\\$5E8";
    if (percent < 2.0f) return "\\$BD6";
    if (percent < 3.0f) return "\\$FD5";
    if (percent < 5.0f) return "\\$FA5";
    return "\\$F66";
}
