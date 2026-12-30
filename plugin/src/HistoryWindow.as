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

    UI::Text(Text::StripFormatCodes(GetCurrentMapName()));
    string author = Text::StripFormatCodes(GetCurrentMapAuthor());
    UI::TextDisabled((author == "" ? "" : author + "  |  ") + GetCurrentTitleId());
    UI::Separator();

    // Never open the map file from the window, including on empty or invalid maps.
    Json::Value@ arr = g_HistoryView.entries;
    if (g_HistoryView.mapUid != g_State.mapUid || arr is null) {
        UI::Text("No history saved for this map.");
        UI::End();
        return;
    }

    UI::Text("Total entries: " + tostring(arr.Length));
    if (S_HistoryOnlyCurrentSession)
        UI::TextDisabled("Current session: " + tostring(g_HistoryView.sessionRows.Length));
    UI::Separator();

    if (S_HistoryOnlyCurrentSession)
        DrawHistoryRows(arr, g_HistoryView.sessionRows);
    else
        DrawHistoryRows(arr, g_HistoryView.rows);

    UI::End();
}

void DrawHistoryRows(Json::Value@ arr, const uint[] &in rows) {
    uint count = rows.Length;
    if (S_HistoryMaxEntries > 0 && count > S_HistoryMaxEntries)
        count = S_HistoryMaxEntries;
    if (count == 0) {
        UI::TextDisabled(arr.Length == 0 ? "No logged finishes yet." : "No finishes this session.");
        return;
    }

    // Keep the entire filtered list scrollable, formatting only visible rows.
    UI::ListClipper clipper;
    clipper.Begin(int(count));
    while (clipper.Step()) {
        for (int i = clipper.DisplayStart; i < clipper.DisplayEnd; i++) {
            uint index = rows[rows.Length - 1 - uint(i)];
            Json::Value@ e = arr[index];
            uint sess = HistoryNumber(e, "session");
            uint run  = HistoryNumber(e, "runIndex");
            uint t    = HistoryNumber(e, "time");
            uint ts   = HistoryNumber(e, "ts");
            Json::Value@ tag = e.Get("source");
            string src = tag !is null && tag.GetType() == Json::Type::String ? string(tag) : "finish";
            UI::Text(FormatTime(t)
                + "  |  Session " + tostring(sess)
                + "  |  Run "  + tostring(run)
                + "  |  " + src.Replace("\n", " ").Replace("\r", " ")
                + "  |  " + FormatHistoryTimestamp(ts));
        }
    }
}
