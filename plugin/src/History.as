// A single active-map snapshot. The root owns the array used by the History window.
class HistoryView {
    string mapUid;
    Json::Value@ root;
    Json::Value@ entries;
    uint[] rows;
    uint[] sessionRows;
}

HistoryView g_HistoryView;

uint HistoryNumber(Json::Value@ entry, const string &in key) {
    if (entry is null || entry.GetType() != Json::Type::Object) return 0;
    Json::Value@ value = entry.Get(key);
    return value !is null && value.GetType() == Json::Type::Number ? uint(value) : 0;
}

// Build both row indexes during the session scan. Rebuild after destructive
// edits so the footer and session filter cannot show deleted finishes.
uint IndexHistory(Json::Value@ root, bool startingSession) {
    @g_HistoryView.entries = null;
    @g_HistoryView.root = root;
    g_HistoryView.mapUid = g_State.mapUid;
    g_HistoryView.rows.Resize(0);
    g_HistoryView.sessionRows.Resize(0);
    g_State.sessionAllTimes.Resize(0);
    g_DisplayDirty = true;
    if (root is null) return 0;

    Json::Value@ arr = root.Get("history");
    if (arr is null) @arr = Json::Array();
    @g_HistoryView.entries = arr;
    uint maxSessionId = 0;
    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object) continue;
        g_HistoryView.rows.InsertLast(i);
        uint session = HistoryNumber(e, "session");
        if (session > maxSessionId && session != MAX_UINT) maxSessionId = session;
        if (!startingSession && session == g_State.sessionId) {
            g_HistoryView.sessionRows.InsertLast(i);
            uint t = HistoryNumber(e, "time");
            if (t > 0 && t != MAX_UINT) g_State.sessionAllTimes.InsertLast(t);
        }
    }
    return maxSessionId;
}

// Normal finishes extend the snapshot in constant script work. If another
// writer changed the history length, rebuild from the document just committed.
void PublishFinish(Json::Value@ root, Json::Value@ entry, uint time) {
    Json::Value@ arr = root.Get("history");
    if (g_HistoryView.entries is null || g_HistoryView.mapUid != g_State.mapUid
        || arr.Length != g_HistoryView.entries.Length + 1) {
        IndexHistory(root, false);
        return;
    }
    g_HistoryView.entries.Add(entry);
    g_HistoryView.rows.InsertLast(arr.Length - 1);
    g_HistoryView.sessionRows.InsertLast(arr.Length - 1);
    g_State.sessionAllTimes.InsertLast(time);
}

Json::Value@ MakeFinishEntry(uint time) {
    Json::Value e = Json::Object();
    e["time"] = time;
    e["session"] = g_State.sessionId;
    e["runIndex"] = g_State.sessionRunCounter + 1;
    e["ts"] = Time::Stamp;
    e["source"] = "finish";
    string mapName = Text::StripFormatCodes(GetCurrentMapName());
    string title = GetCurrentTitleId();
    string author = GetCurrentMapAuthor();
    if (mapName != "") e["mapName"] = mapName;
    if (title != "") e["title"] = title;
    if (author != "") e["author"] = author;
    return e;
}
