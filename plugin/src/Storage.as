// One document contains both the fastest 50 and the complete logged history.
const uint MAX_TOP_N = 50;

string GetStoragePath(const string &in mapUid) {
    if (mapUid == "" || mapUid.Contains("\\") || mapUid.Contains("/") || mapUid.Contains(":"))
        return "";
    return IO::FromDataFolder(STORAGE_DIR + "\\history_" + mapUid + ".json");
}

void EnsureStorageFolder() {
    string folder = IO::FromDataFolder(STORAGE_DIR);
    if (!IO::FolderExists(folder)) IO::CreateFolder(folder);
}

// Read the latest document before an edit. Never use the display cache for writes.
Json::Value@ ReadMap(const string &in mapUid) {
    string path = GetStoragePath(mapUid);
    if (path == "") return null;
    try {
        if (!IO::FileExists(path)) return Json::Object();
        Json::Value@ root = Json::FromFile(path);
        if (root is null || root.GetType() != Json::Type::Object) return null;
        if (root.HasKey("history")) {
            Json::Value@ arr = root.Get("history");
            if (arr is null || arr.GetType() != Json::Type::Array) return null;
        }
        return root;
    } catch {
        return null;
    }
}

// Accept the legacy numbered object as well as the current array. A malformed
// leaderboard must never be silently replaced with just the next finish.
bool ReadTimes(Json::Value@ root, uint[] &out times) {
    times.Resize(0);
    if (root is null) return false;
    if (!root.HasKey("times")) return true;
    Json::Value@ list = root.Get("times");
    if (list is null) return false;
    bool numbered = list.GetType() == Json::Type::Object;
    if (!numbered && list.GetType() != Json::Type::Array) return false;
    uint length = numbered ? list.GetKeys().Length : list.Length;
    for (uint i = 0; i < length; i++) {
        Json::Value@ v;
        if (numbered) @v = list.Get(tostring(i));
        else @v = list[i];
        if (v is null || v.GetType() != Json::Type::Number || int(v) <= 0 || double(v) != double(int(v)))
            return false;
        times.InsertLast(uint(v));
    }
    times.SortAsc();
    return true;
}

void WriteTimes(Json::Value@ root, const uint[] &in times) {
    Json::Value arr = Json::Array();
    for (uint i = 0; i < times.Length; i++)
        arr.Add(times[i]);
    root["times"] = arr;
}

bool WriteMap(const string &in mapUid, Json::Value@ root) {
    string path = GetStoragePath(mapUid);
    if (path == "" || root is null) return false;
    try {
        EnsureStorageFolder();
        Json::ToFile(path, root);
        return true;
    } catch {
        return false;
    }
}

void ReportStorageError() {
    if (!g_State.storageError)
        warn("[TopTimes] Could not read or save records. Check the current map file and storage permissions.");
    g_State.storageError = true;
}

void ApplyTimes(const uint[] &in times) {
    g_State.topTimes = times;
    if (g_State.topTimes.Length > MAX_TOP_N) g_State.topTimes.Resize(MAX_TOP_N);
    g_State.storageError = false;
    RecomputePersonalBest();
    g_DisplayDirty = true;
}

Json::Value@ LoadTopTimes(const string &in mapUid) {
    Json::Value@ root = ReadMap(mapUid);
    uint[] times;
    if (!ReadTimes(root, times)) {
        ReportStorageError();
        return null;
    }
    ApplyTimes(times);
    return root;
}

// All explicit edits publish their changes only after the shared file was saved.
bool CommitEdit(const string &in mapUid, Json::Value@ root, const uint[] &in times) {
    if (!WriteMap(mapUid, root)) {
        if (mapUid == g_State.mapUid) ReportStorageError();
        return false;
    }
    if (mapUid == g_State.mapUid) {
        ApplyTimes(times);
        IndexHistory(root, false);
    }
    return true;
}

void ClearCurrentMapHistoryFile() {
    string path = GetStoragePath(g_State.mapUid);
    if (path == "") return;
    try {
        if (IO::FileExists(path)) IO::Delete(path);
        if (IO::FileExists(path)) {
            ReportStorageError();
            return;
        }
    } catch {
        ReportStorageError();
        return;
    }
    CancelPersonalBestFetch();
    ResetPersonalBest();
    uint[] empty;
    ApplyTimes(empty);
    IndexHistory(Json::Object(), false);
    g_State.sessionRunCounter = 0;
    Log("Cleared records for the current map.");
}

void DeletePBByIndexForCurrentMap(uint oneBasedIndex) {
    if (oneBasedIndex == 0 || oneBasedIndex > g_State.topTimes.Length) return;
    uint idx = oneBasedIndex - 1;
    Json::Value@ root = ReadMap(g_State.mapUid);
    uint[] times;
    if (!ReadTimes(root, times) || idx >= times.Length || times[idx] != g_State.topTimes[idx]) {
        ReportStorageError();
        return;
    }
    uint time = times[idx];
    times.RemoveAt(idx);
    WriteTimes(root, times);
    Json::Value@ arr = root.Get("history");
    if (arr !is null) {
        for (uint i = 0; i < arr.Length; i++) {
            if (HistoryNumber(arr[i], "time") == time) {
                arr.Remove(i);
                break;
            }
        }
    }
    if (CommitEdit(g_State.mapUid, root, times))
        Log("Deleted PB rank " + oneBasedIndex + ".");
}

void DeleteMostRecentHistoryEntry(const string &in mapUid) {
    Json::Value@ root = ReadMap(mapUid);
    uint[] times;
    if (!ReadTimes(root, times)) {
        ReportStorageError();
        return;
    }
    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.Length == 0) return;
    arr.Remove(arr.Length - 1);
    if (CommitEdit(mapUid, root, times)) Log("Deleted the last history entry.");
}

// Work on local arrays. Never swap another map into the running player's state.
int RemoveImports(const string &in mapUid) {
    Json::Value@ root = ReadMap(mapUid);
    uint[] times;
    if (!ReadTimes(root, times)) return -1;
    Json::Value@ arr = root.Get("history");
    if (arr is null || arr.Length == 0) return 0;

    uint[] removed;
    for (uint i = 0; i < arr.Length; i++) {
        Json::Value@ e = arr[i];
        if (e !is null && e.GetType() == Json::Type::Object) {
            Json::Value@ source = e.Get("source");
            if (source !is null && source.GetType() == Json::Type::String && string(source) == "import") {
                int idx = times.Find(HistoryNumber(e, "time"));
                if (idx >= 0) times.RemoveAt(uint(idx));
                removed.InsertLast(i);
            }
        }
    }
    if (removed.Length == 0) return 0;
    Json::Value kept = Json::Array();
    uint cursor = 0;
    for (uint i = 0; i < arr.Length; i++) {
        if (cursor < removed.Length && removed[cursor] == i) cursor++;
        else kept.Add(arr[i]);
    }
    root["history"] = kept;
    WriteTimes(root, times);
    // Even an empty document may have unrelated metadata or a legacy source.
    return CommitEdit(mapUid, root, times) ? int(removed.Length) : -1;
}

bool g_CleaningImports = false;
bool g_CancelImportCleanup = false;

void StartImportCleanup() {
    if (g_CleaningImports || !S_Enabled) return;
    g_CleaningImports = true;
    g_CancelImportCleanup = false;
    startnew(CleanImportedTimes);
}

void CleanImportedTimes() {
    uint removed = 0;
    uint skipped = 0;
    try {
        string[] paths = IO::IndexFolder(IO::FromDataFolder(STORAGE_DIR), false);
        uint64 sliceStart = Time::Now;
        for (uint i = 0; i < paths.Length; i++) {
            if (i > 0 && (i % 8 == 0 || Time::Now - sliceStart >= 4)) {
                yield();
                sliceStart = Time::Now;
            }
            if (!S_Enabled || g_CancelImportCleanup) break;
            string name = StorageFileName(paths[i]);
            if (!name.StartsWith("history_") || !name.EndsWith(".json") || name.Length <= 13) continue;
            int count = RemoveImports(name.SubStr(8, name.Length - 13));
            if (count < 0) skipped++;
            else removed += uint(count);
        }
    } catch {
        warn("[TopTimes] Import cleanup interrupted.");
    }
    g_CleaningImports = false;
    Log("Imported entries removed: " + removed + ". Unreadable maps skipped: " + skipped + ".");
}
