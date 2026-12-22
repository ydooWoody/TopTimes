// History storage (per-map) for finishes: history_<mapUid>.json files.

string GetHistoryPath(const string &in mapUid) {
    if (mapUid == "") return "";
    return IO::FromDataFolder(STORAGE_DIR + "\\history_" + mapUid + ".json");
}

Json::Value LoadHistory(const string &in mapUid) {
    Json::Value root = Json::Object();
    Json::Value arr  = Json::Array();
    root["history"]  = arr;

    string path = GetHistoryPath(mapUid);
    if (path == "" || !IO::FileExists(path))
        return root;

    Json::Value fileRoot = Json::FromFile(path);
    // The leaderboard and history share a document. Initialize only the missing key.
    if (fileRoot is null || fileRoot.GetType() != Json::Type::Object)
        return Json::Object(); // No history key signals an unreadable file.
    if (!fileRoot.HasKey("history"))
        fileRoot["history"] = Json::Array();
    return fileRoot;
}

void SaveHistory(const string &in mapUid, Json::Value &in root) {
    string path = GetHistoryPath(mapUid);
    if (path == "") return;

    string folder = IO::FromDataFolder(STORAGE_DIR);
    if (!IO::FolderExists(folder)) {
        IO::CreateFolder(folder);
    }

    Json::ToFile(path, root);
}

// Gets the last sessionId from history for the current map.
// Returns 0 if no history exists or if there's an error.
uint GetLastHistorySessionId(const string &in mapUid) {
    if (mapUid == "") return 0;

    string path = GetHistoryPath(mapUid);
    if (path == "" || !IO::FileExists(path))
        return 0;

    Json::Value@ root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object)
        return 0;

    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.GetType() != Json::Type::Array || arr.Length == 0)
        return 0;

    // Find the highest session ID in history
    uint maxSessionId = 0;
    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object)
            continue;

        Json::Value@ sessVal = e.Get("session");
        if (sessVal !is null && sessVal.GetType() == Json::Type::Number) {
            uint sessId = uint(sessVal);
            if (sessId > maxSessionId)
                maxSessionId = sessId;
        }
    }

    return maxSessionId;
}

// Append a single history entry using current session info.
void AppendToHistory(uint time) {
    if (g_State.mapUid == "") return;
    AppendHistoryEntry(g_State.mapUid, time, g_State.sessionId, g_State.sessionRunCounter, "finish");
}

// Append an entry to the specified map history with optional source tag.
void AppendHistoryEntry(const string &in mapUid, uint time, uint sessionId, uint runIndex, const string &in sourceTag = "") {
    if (mapUid == "") return;

    Json::Value root = LoadHistory(mapUid);
    if (!root.HasKey("history") || root["history"].GetType() != Json::Type::Array) {
        warn("[TopTimes] History was not saved. Check " + GetHistoryPath(mapUid));
        return;
    }
    Json::Value arr  = root["history"];

    Json::Value e = Json::Object();
    e["time"]     = time;
    e["session"]  = sessionId;
    e["runIndex"] = runIndex;
    e["ts"]       = Time::Stamp; // seconds since epoch
    e["source"]   = (sourceTag == "" ? "finish" : sourceTag);
    string mapName = StripManiaFormatting(GetCurrentMapName());
    string titleId = GetCurrentTitleId();
    string author = GetCurrentMapAuthor();
    if (mapName != "") e["mapName"] = mapName;
    if (titleId != "") e["title"]   = titleId;
    if (author  != "") e["author"]  = author;

    arr.Add(e);
    root["history"] = arr;

    SaveHistory(mapUid, root);
    Log("History entry added for " + mapUid + ": " + FormatTime(time) + " (session " + sessionId + ", run " + runIndex + ")" + (sourceTag != "" ? " [" + sourceTag + "]" : ""));
}

bool HistoryContainsTime(const string &in mapUid, uint time) {
    if (mapUid == "") return false;

    string path = GetHistoryPath(mapUid);
    if (path == "" || !IO::FileExists(path))
        return false;

    Json::Value@ root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object)
        return false;

    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.GetType() != Json::Type::Array || arr.Length == 0)
        return false;

    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object)
            continue;

        Json::Value@ tVal = e.Get("time");
        if (tVal is null || tVal.GetType() != Json::Type::Number)
            continue;

        if (uint(tVal) == time)
            return true;
    }

    return false;
}

// Remove entries tagged with sourceTag; returns count and times removed.
uint RemoveHistoryEntriesTagged(const string &in mapUid, const string &in sourceTag, uint[] &out removedTimes) {
    if (mapUid == "" || sourceTag == "")
        return 0;

    removedTimes.Resize(0);

    string path = GetHistoryPath(mapUid);
    if (path == "" || !IO::FileExists(path))
        return 0;

    Json::Value@ root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object)
        return 0;

    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.GetType() != Json::Type::Array || arr.Length == 0)
        return 0;

    bool modified = false;
    Json::Value newArr = Json::Array();

    uint removed = 0;
    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object) {
            newArr.Add(e);
            continue;
        }

        Json::Value@ src = e.Get("source");
        if (src !is null && src.GetType() == Json::Type::String && string(src) == sourceTag) {
            Json::Value@ tVal = e.Get("time");
            if (tVal !is null && tVal.GetType() == Json::Type::Number)
                removedTimes.InsertLast(uint(tVal));
            removed++;
            modified = true;
            continue;
        }

        newArr.Add(e);
    }

    if (modified) {
        root["history"] = newArr;
        Json::ToFile(path, root);
        Log("Removed " + removed + " history entries tagged '" + sourceTag + "' for map " + mapUid);
    }

    return removed;
}
// Remove the first entry whose time matches the supplied value.
void DeleteTimeFromHistory(const string &in mapUid, uint time) {
    if (mapUid == "") return;

    string path = GetHistoryPath(mapUid);
    if (!IO::FileExists(path)) return;

    Json::Value@ root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object)
        return;

    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.GetType() != Json::Type::Array || arr.Length == 0)
        return;

    int removeIndex = -1;
    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e is null || e.GetType() != Json::Type::Object)
            continue;

        Json::Value@ tVal = e.Get("time");
        if (tVal is null || tVal.GetType() != Json::Type::Number)
            continue;

        if (uint(tVal) == time) {
            removeIndex = int(i);
            break;
        }
    }

    if (removeIndex < 0)
        return;

    arr.Remove(uint(removeIndex));
    root["history"] = arr;
    Json::ToFile(path, root);
    Log("History entry removed for " + mapUid + ": " + FormatTime(time));
}

// Remove the most recent entry from history (last entry in the array).
void DeleteMostRecentHistoryEntry(const string &in mapUid) {
    if (mapUid == "") return;

    string path = GetHistoryPath(mapUid);
    if (!IO::FileExists(path)) {
        Log("No history file found for " + mapUid);
        return;
    }

    Json::Value@ root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object) {
        Log("Invalid history file for " + mapUid);
        return;
    }

    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.GetType() != Json::Type::Array || arr.Length == 0) {
        Log("No history entries found for " + mapUid);
        return;
    }

    // Get info about the entry we're about to delete
    uint removedTime = 0;
    Json::Value@ lastEntry = arr[arr.Length - 1];
    if (lastEntry !is null && lastEntry.GetType() == Json::Type::Object) {
        Json::Value@ tVal = lastEntry.Get("time");
        if (tVal !is null && tVal.GetType() == Json::Type::Number) {
            removedTime = uint(tVal);
        }
    }

    // Remove the last entry
    arr.Remove(arr.Length - 1);
    root["history"] = arr;
    Json::ToFile(path, root);

    if (removedTime > 0) {
        Log("Most recent history entry removed for " + mapUid + ": " + FormatTime(removedTime));
    } else {
        Log("Most recent history entry removed for " + mapUid);
    }
}
