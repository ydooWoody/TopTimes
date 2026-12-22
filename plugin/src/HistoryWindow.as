// Formats a timestamp (seconds since epoch) for display in history.
// Uses 12-hour format with AM/PM if S_History12HourFormat is enabled, otherwise 24-hour format.
string FormatHistoryTimestamp(uint ts) {
    if (ts == 0) return "(unknown)";

    if (S_History12HourFormat) {
        // Format in 12-hour format with AM/PM
        // Get the date/time components
        string dateTime24 = Time::FormatString("%Y-%m-%d %H:%M:%S", ts);

        // Parse the hour from the formatted string
        // Format is: "YYYY-MM-DD HH:MM:SS"
        // Hour is at position 11-12 (0-indexed)
        if (dateTime24.Length >= 19) {
            string datePart = dateTime24.SubStr(0, 10); // "YYYY-MM-DD"
            string hourStr = dateTime24.SubStr(11, 2);  // "HH"
            string minuteSec = dateTime24.SubStr(13, 6); // ":MM:SS"

            uint hour24 = Text::ParseInt(hourStr);
            uint hour12 = hour24;
            string ampm = "AM";

            if (hour24 == 0) {
                hour12 = 12; // midnight
                ampm = "AM";
            } else if (hour24 == 12) {
                hour12 = 12; // noon
                ampm = "PM";
            } else if (hour24 > 12) {
                hour12 = hour24 - 12;
                ampm = "PM";
            } else {
                hour12 = hour24;
                ampm = "AM";
            }

            string hour12Str = tostring(hour12); // no padding for 12-hour format (standard)
            return datePart + " " + hour12Str + minuteSec + " " + ampm;
        }

        // Fallback to 24-hour if parsing fails
        return dateTime24;
    } else {
        // Use 24-hour format
        return Time::FormatString("%Y-%m-%d %H:%M:%S", ts);
    }
}

// Renders the history window (per-map list of finishes).
void RenderHistoryWindow() {
    if (!S_ShowHistoryWindow)
        return;

    if (!UI::Begin("TopTimes History", S_ShowHistoryWindow)) {
        UI::End();
        return;
    }

    // No map loaded yet
    if (g_State.mapUid == "") {
        UI::Text("No map loaded.");
        UI::End();
        return;
    }

    // Header
    string mapKey = g_State.mapUid;
    string displayName = EscapeManiaFormatting(GetCurrentMapName());
    string author = GetCurrentMapAuthor();
    string header = "Map: " + displayName;
    if (author != "") header += " by " + author;
    header += " @ " + GetCurrentTitleId();
    UI::Text(header);

    UI::Separator();

    // Load history JSON for this map
    Json::Value root = LoadHistory(mapKey);
    if (root is null || !root.HasKey("history") || root["history"].GetType() != Json::Type::Array) {
        UI::Text("No history saved for this map.");
        UI::End();
        return;
    }

    Json::Value arr = root["history"];
    uint total = arr.Length;

    UI::Text("Total entries: " + tostring(total));
    UI::Separator();

    // Filters
    bool hasSessionFilter = (total > 0);
    uint shown = 0;
    const uint maxEntries = (S_HistoryMaxEntries > 0 ? S_HistoryMaxEntries : uint(0xFFFFFFFF));

    // Draw newest -> oldest
    for (int i = int(arr.Length) - 1; i >= 0; i--) {
        Json::Value e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object)
            continue;

        uint sess = e.HasKey("session")  ? uint(e["session"])  : 0;
        uint run  = e.HasKey("runIndex") ? uint(e["runIndex"]) : 0;
        uint t    = e.HasKey("time")     ? uint(e["time"])     : 0;
        uint ts   = e.HasKey("ts")       ? uint(e["ts"])       : 0;
        string src = e.HasKey("source") ? string(e["source"]) : "finish";

        if (S_HistoryOnlyCurrentSession && hasSessionFilter && sess != g_State.sessionId)
            continue;

        // ts is stored as seconds since epoch
        string tsStr = FormatHistoryTimestamp(ts);
        string line = FormatTime(t)
            + "  |  Sess " + tostring(sess)
            + "  |  Run "  + tostring(run)
            + "  |  " + src
            + "  |  " + tsStr;

        UI::Text(line);

        shown++;
        if (shown >= maxEntries)
            break;
    }

    if (shown == 0) {
        UI::Text("No history entries match the current filters.");
    }

    UI::End();
}
