// Storage helpers: file management, legacy migration, load/save.

// Top list cap
const uint MAX_TOP_N = 50;


// Returns the history_<mapUid>.json path (or empty if mapUid invalid).
string GetStoragePath(const string &in mapUid) {
    if (mapUid == "") return "";
    return IO::FromDataFolder(STORAGE_DIR + "\\history_" + mapUid + ".json");
}

// Creates the storage folder if missing (including nested PluginStorage folder).
void EnsureStorageFolder() {
    string folder = IO::FromDataFolder(STORAGE_DIR);
    if (!IO::FolderExists(folder)) {
        // Create parent PluginStorage folder if needed
        string pluginStorageFolder = IO::FromDataFolder("PluginStorage");
        if (!IO::FolderExists(pluginStorageFolder)) {
            IO::CreateFolder(pluginStorageFolder);
        }
        IO::CreateFolder(folder);
    }
}

// Migrates folders from old location to PluginStorage if they exist in the old location.
// This runs for both Turbo and MP4.
void MigrateFoldersToPluginStorage() {
    // Ensure PluginStorage folder exists
    string pluginStorageFolder = IO::FromDataFolder("PluginStorage");
    if (!IO::FolderExists(pluginStorageFolder)) {
        IO::CreateFolder(pluginStorageFolder);
    }

    // Migrate TopTimesStorage
    string oldTopTimesStorage = IO::FromDataFolder("TopTimesStorage");
    string newTopTimesStorage = IO::FromDataFolder(STORAGE_DIR);
    
    if (IO::FolderExists(oldTopTimesStorage) && !IO::FolderExists(newTopTimesStorage)) {
        Log("Migrating TopTimesStorage folder to PluginStorage\\TopTimesStorage");
        // Move all files from old location to new location
        string[] files = IO::IndexFolder(oldTopTimesStorage, false);
        EnsureStorageFolder(); // Ensure new folder exists
        
        for (uint i = 0; i < files.Length; i++) {
            string oldPath = files[i];
            if (IO::FileExists(oldPath)) {
                // Extract filename
                string fileName = oldPath;
                int len = int(fileName.Length);
                int slash = -1;
                for (int c = len - 1; c >= 0; c--) {
                    uint idx = uint(c);
                    string ch = fileName.SubStr(idx, 1);
                    if (ch == "\\" || ch == "/") {
                        slash = c;
                        break;
                    }
                }
                if (slash >= 0)
                    fileName = fileName.SubStr(slash + 1);
                
                string newPath = newTopTimesStorage + "\\" + fileName;
                if (!IO::FileExists(newPath)) {
                    IO::Move(oldPath, newPath);
                    Log("Moved " + fileName + " to new location");
                }
            }
        }
        
        // Try to remove old folder if empty (or just leave it if not empty)
        Log("TopTimesStorage migration complete");
    }

    // Migrate LoupphoksPlugin
    string oldLoupphoksPlugin = IO::FromDataFolder("LoupphoksPlugin");
    string newLoupphoksPlugin = IO::FromDataFolder("PluginStorage\\LoupphoksPlugin");
    
    if (IO::FolderExists(oldLoupphoksPlugin) && !IO::FolderExists(newLoupphoksPlugin)) {
        Log("Migrating LoupphoksPlugin folder to PluginStorage\\LoupphoksPlugin");
        // Create new folder
        if (!IO::FolderExists(newLoupphoksPlugin)) {
            IO::CreateFolder(newLoupphoksPlugin);
        }
        
        // Move all files from old location to new location
        string[] files = IO::IndexFolder(oldLoupphoksPlugin, false);
        
        for (uint i = 0; i < files.Length; i++) {
            string oldPath = files[i];
            if (IO::FileExists(oldPath)) {
                // Extract filename
                string fileName = oldPath;
                int len = int(fileName.Length);
                int slash = -1;
                for (int c = len - 1; c >= 0; c--) {
                    uint idx = uint(c);
                    string ch = fileName.SubStr(idx, 1);
                    if (ch == "\\" || ch == "/") {
                        slash = c;
                        break;
                    }
                }
                if (slash >= 0)
                    fileName = fileName.SubStr(slash + 1);
                
                string newPath = newLoupphoksPlugin + "\\" + fileName;
                if (!IO::FileExists(newPath)) {
                    IO::Move(oldPath, newPath);
                    Log("Moved " + fileName + " to new location");
                }
            }
        }
        
        Log("LoupphoksPlugin migration complete");
    }
}

#if MP4
// Backs up a single file to the _backup subfolder if it doesn't already exist.
void BackupSingleFile(const string &in filePath, const string &in folderPath) {
    string backupPath = folderPath + "\\_backup";
    if (!IO::FolderExists(backupPath)) {
        IO::CreateFolder(backupPath);
    }

    // Extract filename
    string fileName = filePath;
    int len = int(fileName.Length);
    int slash = -1;
    for (int c = len - 1; c >= 0; c--) {
        uint idx = uint(c);
        string ch = fileName.SubStr(idx, 1);
        if (ch == "\\" || ch == "/") {
            slash = c;
            break;
        }
    }
    if (slash >= 0)
        fileName = fileName.SubStr(slash + 1);

    string backupFile = backupPath + "\\" + fileName;
    
    // Skip if already backed up (fast check to avoid reading/writing)
    if (IO::FileExists(backupFile))
        return;
    
    Json::Value@ src = Json::FromFile(filePath);
    if (src !is null) {
        Json::ToFile(backupFile, src);
    }
}

// Converts old format JSON to new format with history entries tagged "import".
// Old format: {"times": [...]} or {"times": {"0": 12345, ...}}
// New format: {"times": [...], "history": [{time, source: "import", ...}]}
Json::Value@ ConvertLegacyToNewFormat(Json::Value@ oldRoot, const string &in mapUid) {
    if (oldRoot is null || oldRoot.GetType() != Json::Type::Object)
        return null;

    Json::Value newRoot = Json::Object();
    
    // Extract times from old format
    uint[] times;
    Json::Value@ timesVal = oldRoot.Get("times");
    
    if (timesVal !is null) {
        // Array format: {"times": [12345, 13000, ...]}
        if (timesVal.GetType() == Json::Type::Array) {
            for (uint i = 0; i < timesVal.Length; i++) {
                Json::Value@ tVal = timesVal[i];
                if (tVal !is null && tVal.GetType() == Json::Type::Number)
                    times.InsertLast(uint(tVal));
            }
        }
        // Object format: {"times": {"0": 12345, "1": 13000, ...}}
        else if (timesVal.GetType() == Json::Type::Object) {
            for (uint i = 0; i < timesVal.Length; i++) {
                Json::Value@ v = timesVal.Get("" + i);
                if (v !is null) {
                    uint val = uint(Text::ParseInt(Json::Write(v)));
                    times.InsertLast(val);
                }
            }
        }
    }

    if (times.Length == 0) {
        // No times found, return minimal structure
        Json::Value emptyTimes = Json::Array();
        Json::Value emptyHistory = Json::Array();
        newRoot["times"] = emptyTimes;
        newRoot["history"] = emptyHistory;
        return newRoot;
    }

    // Sort times
    times.SortAsc();

    // Create times array for top list
    Json::Value timesArr = Json::Array();
    for (uint i = 0; i < times.Length; i++) {
        timesArr.Add(times[i]);
    }
    newRoot["times"] = timesArr;

    // Create history entries tagged "import"
    Json::Value historyArr = Json::Array();
    uint timestamp = Time::Stamp; // Use current timestamp for all imported entries
    
    for (uint i = 0; i < times.Length; i++) {
        Json::Value e = Json::Object();
        e["time"] = times[i];
        e["session"] = 0; // Unknown session for imports
        e["runIndex"] = i; // Use index as run index
        e["ts"] = timestamp;
        e["source"] = "import";
        // Note: mapName, title, author not available during migration
        historyArr.Add(e);
    }
    
    newRoot["history"] = historyArr;
    
    return newRoot;
}

// Migrates legacy files from a folder. If keepOriginals is true, copies files instead of moving/deleting them.
void MigrateLegacyTopTimesFilesFromFolder(const string &in folderPath, bool keepOriginals = false) {
    if (!IO::FolderExists(folderPath)) {
        Log("Legacy migration skipped; folder missing: " + folderPath);
        return;
    }

    Log("Migrating legacy files from: " + folderPath + (keepOriginals ? " (keeping originals)" : ""));

    string[] paths = IO::IndexFolder(folderPath, false);
    uint migrated = 0;
    uint skipped = 0;
    
    for (uint i = 0; i < paths.Length; i++) {
        string path = paths[i];
        if (!path.EndsWith(".json"))
            continue;

        // Skip backup folder
        string backupPath = folderPath + "\\_backup";
        if (path.Length >= backupPath.Length && path.SubStr(0, backupPath.Length) == backupPath)
            continue;

        // --- Turbo-safe filename extraction ---
        string fileName = path;
        int len = int(fileName.Length);
        int slash = -1;
        for (int c = len - 1; c >= 0; c--) {
            uint idx = uint(c);
            string ch = fileName.SubStr(idx, 1);
            if (ch == "\\" || ch == "/") {
                slash = c;
                break;
            }
        }
        if (slash >= 0)
            fileName = fileName.SubStr(slash + 1);

        // Skip history + UI files
        if (fileName.StartsWith("history_") || fileName == "_ui.json")
            continue;
        string mapUid = fileName.SubStr(0, fileName.Length - 5);
        string historyPath = IO::FromDataFolder(STORAGE_DIR + "\\history_" + mapUid + ".json");

        if (IO::FileExists(historyPath)) {
            if (keepOriginals) {
                // Back up before skipping (in case user wants to restore)
                BackupSingleFile(path, folderPath);
                Log("Legacy migration skipping duplicate (keeping original): " + fileName);
                skipped++;
            } else {
                // Back up before deleting
                BackupSingleFile(path, folderPath);
                Log("Legacy migration removing duplicate: " + fileName);
                IO::Delete(path);
                skipped++;
            }
        } else {
            // Back up before moving/copying
            BackupSingleFile(path, folderPath);
            
            Log("Legacy migration converting " + fileName + " -> " + historyPath);
            Json::Value@ src = Json::FromFile(path);
            if (src !is null) {
                // Convert old format to new format with history entries tagged "import"
                Json::Value@ converted = ConvertLegacyToNewFormat(src, mapUid);
                if (converted !is null) {
                    Json::ToFile(historyPath, converted);
                    migrated++;
                } else {
                    Log("Legacy migration failed to convert " + fileName);
                }
            }
            
            if (!keepOriginals) {
                IO::Delete(path);
            }
        }
    }
    
    Log("Migration complete: " + migrated + " migrated, " + skipped + " skipped from " + folderPath);
}

void MigrateLegacyTopTimesFiles() {
    EnsureStorageFolder();

    string currentFolder = IO::FromDataFolder(STORAGE_DIR);
    Log("Running legacy migration for current storage folder.");
    MigrateLegacyTopTimesFilesFromFolder(currentFolder, false);

    string siblingFolder = IO::FromDataFolder("PluginStorage\\LoupphoksPlugin");
    if (siblingFolder != currentFolder) {
        Log("Running legacy migration for LoupphoksPlugin folder.");
        MigrateLegacyTopTimesFilesFromFolder(siblingFolder, true);
    }
}
#else
void MigrateLegacyTopTimesFiles() { }
#endif

// Save current top times to disk, trimming to MAX_TOP_N.
void SaveTopTimes() {
    if (g_State.mapUid == "") {
        Log("SaveTopTimes skipped; no active map.");
        return;
    }

    EnsureStorageFolder();
    string path = GetStoragePath(g_State.mapUid);

    // Trim to limit
    if (g_State.topTimes.Length > MAX_TOP_N)
        g_State.topTimes.Resize(MAX_TOP_N);

    Json::Value@ root;

    if (IO::FileExists(path)) {
        @root = Json::FromFile(path);
        if (root is null || root.GetType() != Json::Type::Object) {
            @root = Json::Object();
        }
    } else {
        @root = Json::Object();
    }

    Json::Value arr = Json::Array();
    for (uint i = 0; i < g_State.topTimes.Length; i++)
        arr.Add(g_State.topTimes[i]);

    root["times"] = arr;

    Json::ToFile(path, root);
    Log("Saved " + g_State.topTimes.Length + " top times for map " + g_State.mapUid);
}


// Parses history_<uid>.json and extracts best/count summary.
bool LoadSummaryForMap(const string &in path, uint &out best, uint &out count) {
    best = MAX_UINT;
    count = 0;

    if (path == "" || !IO::FileExists(path))
        return false;

    Json::Value root = Json::FromFile(path);
    if (root is null || root.GetType() != Json::Type::Object)
        return false;

    // 1) Preferred: history[]
    Json::Value@ hist = root.Get("history");
    if (hist !is null && hist.GetType() == Json::Type::Array && hist.Length > 0) {
        count = hist.Length;

        for (uint i = 0; i < hist.Length; i++) {
            Json::Value@ e = hist[i];
            if (e is null || e.GetType() != Json::Type::Object)
                continue;

            Json::Value@ tVal = e.Get("time");
            if (tVal is null || tVal.GetType() != Json::Type::Number)
                continue;

            uint t = uint(tVal);
            if (t < best) best = t;
        }

        return count > 0;
    }

    // 2) Legacy: times[] array
    Json::Value@ times = root.Get("times");
    if (times is null)
        return false;

    if (times.GetType() == Json::Type::Array && times.Length > 0) {
        count = times.Length;

        for (uint i = 0; i < times.Length; i++) {
            Json::Value@ tVal = times[i];
            if (tVal is null || tVal.GetType() != Json::Type::Number)
                continue;

            uint t = uint(tVal);
            if (t < best) best = t;
        }

        return count > 0;
    }

    // 3) Old-old: times as object
    if (times.GetType() == Json::Type::Object && times.Length > 0) {
        for (uint i = 0; i < times.Length; i++) {
            Json::Value v = times.Get("" + i);
            if (v is null || v.GetType() != Json::Type::Number)
                continue;

            uint t = uint(v);
            if (t < best) best = t;
            count++;
        }

        return count > 0;
    }

    return false;
}

// Loads top times (multiple legacy formats supported) into g_State.
void LoadTopTimes(const string &in mapUid) {
    g_State.topTimes.Resize(0);

    if (mapUid == "") {
        Log("LoadTopTimes skipped; map UID empty.");
        return;
    }

    EnsureStorageFolder();
    string path = GetStoragePath(mapUid);

    if (!IO::FileExists(path)) {
        Log("No existing top times file for " + mapUid + ".");
        return;
    }

    Json::Value@ root = Json::FromFile(path);

    // --- HARD SAFETY CHECK ---
    if (root is null || root.GetType() != Json::Type::Object) {
        warn("[TopTimes] Invalid JSON for map: " + mapUid + ", resetting file.");
        IO::Delete(path);
        Log("Invalid top times file detected for " + mapUid + ", file deleted.");
        return;
    }

    Json::Value@ timesVal = root.Get("times");
    if (timesVal is null) return;

    if (timesVal.GetType() == Json::Type::Array) {
        for (uint i = 0; i < timesVal.Length; i++)
            g_State.topTimes.InsertLast(uint(timesVal[i]));
    } else if (timesVal.GetType() == Json::Type::Object) {
        // very old format: { "0": 12345, "1": 13000, ... }
        for (uint i = 0; i < timesVal.Length; i++) {
            Json::Value@ v = timesVal.Get("" + i);
            if (v is null) break;
            uint val = uint(Text::ParseInt(Json::Write(v)));
            g_State.topTimes.InsertLast(val);
        }
    }

    g_State.topTimes.SortAsc();

    if (g_State.topTimes.Length > MAX_TOP_N)
        g_State.topTimes.Resize(MAX_TOP_N);

    if (g_State.topTimes.Length > 0)
        ConsiderPersonalBest(g_State.topTimes[0]);

    Log("Loaded " + g_State.topTimes.Length + " top times for map " + mapUid + ".");
}

// Deletes current map history file and clears in-memory state.
void ClearCurrentMapHistoryFile() {
    if (g_State.mapUid == "")
        return;

    string path = GetStoragePath(g_State.mapUid);
    if (IO::FileExists(path)) {
        IO::Delete(path);
        Log("Deleted history file for current map: " + g_State.mapUid);
    }

    // Clear in-memory state too
    g_State.topTimes.Resize(0);
    g_State.sessionTopTimes.Resize(0);
    g_LastFinishTimeThisSession = MAX_UINT;
    ResetPersonalBest();
    Log("Cleared in-memory top times for current map.");
}
// Removes the PB at the given 1-based index from both memory and history.
void DeletePBByIndexForCurrentMap(uint oneBasedIndex) {
    if (g_State.mapUid == "") return;
    if (oneBasedIndex == 0) return;

    uint idx = oneBasedIndex - 1;
    if (idx >= g_State.topTimes.Length) return;

    uint timeToDelete = g_State.topTimes[idx];

    // Remove from top list (main view)
    g_State.topTimes.RemoveAt(idx);
    SaveTopTimes(); // update 'times' in history_<uid>.json

    // Remove from history[] in same file
    DeleteTimeFromHistory(g_State.mapUid, timeToDelete);
    Log("Deleted PB rank " + oneBasedIndex + " (" + FormatTime(timeToDelete) + ") for map " + g_State.mapUid);
}

// Removes all imported times (tagged "import") from all maps in the storage folder.
// Removes from both history and top times list for each map.
void RemoveImportedTimesFromCurrentMap() {
    EnsureStorageFolder();
    string folder = IO::FromDataFolder(STORAGE_DIR);
    
    if (!IO::FolderExists(folder)) {
        Log("RemoveImportedTimes skipped; storage folder missing.");
        return;
    }

    string[] paths = IO::IndexFolder(folder, false);
    uint totalRemoved = 0;
    uint mapsProcessed = 0;
    
    // Save current state
    string currentMapUid = g_State.mapUid;
    uint[] savedTopTimes;
    for (uint i = 0; i < g_State.topTimes.Length; i++)
        savedTopTimes.InsertLast(g_State.topTimes[i]);

    for (uint i = 0; i < paths.Length; i++) {
        string path = paths[i];
        if (!path.EndsWith(".json"))
            continue;

        // Extract filename
        string fileName = path;
        int len = int(fileName.Length);
        int slash = -1;
        for (int c = len - 1; c >= 0; c--) {
            uint idx = uint(c);
            string ch = fileName.SubStr(idx, 1);
            if (ch == "\\" || ch == "/") {
                slash = c;
                break;
            }
        }
        if (slash >= 0)
            fileName = fileName.SubStr(slash + 1);

        // Skip non-history files
        if (!fileName.StartsWith("history_") || fileName == "_ui.json")
            continue;

        // Extract mapUid (remove "history_" prefix and ".json" suffix)
        string mapUid = fileName.SubStr(8, fileName.Length - 13); // "history_".Length = 8, ".json".Length = 5
        
        if (mapUid == "")
            continue;

        // Check if file exists and load it to check contents
        string historyPath = GetStoragePath(mapUid);
        if (!IO::FileExists(historyPath))
            continue;

        Json::Value@ root = Json::FromFile(historyPath);
        if (root is null || root.GetType() != Json::Type::Object)
            continue;

        // Count total history entries and imported ones
        Json::Value@ histArr = root.Get("history");
        uint totalHistoryEntries = 0;
        uint importedHistoryEntries = 0;
        
        if (histArr !is null && histArr.GetType() == Json::Type::Array) {
            totalHistoryEntries = histArr.Length;
            for (uint j = 0; j < histArr.Length; j++) {
                Json::Value@ e = histArr[j];
                if (e !is null && e.GetType() == Json::Type::Object) {
                    Json::Value@ src = e.Get("source");
                    if (src !is null && src.GetType() == Json::Type::String && string(src) == "import")
                        importedHistoryEntries++;
                }
            }
        }

        // If all history entries are imported, delete the entire file
        if (totalHistoryEntries > 0 && importedHistoryEntries == totalHistoryEntries) {
            IO::Delete(historyPath);
            totalRemoved += importedHistoryEntries;
            mapsProcessed++;
            Log("Deleted file for map " + mapUid + " (all " + importedHistoryEntries + " times were imported)");
            continue;
        }

        // Otherwise, remove imported times normally
        uint[] removedTimes;
        uint count = RemoveHistoryEntriesTagged(mapUid, "import", removedTimes);
        
        if (count == 0)
            continue;

        // Load top times for this map
        uint[] originalTopTimes;
        for (uint j = 0; j < g_State.topTimes.Length; j++)
            originalTopTimes.InsertLast(g_State.topTimes[j]);
        
        g_State.mapUid = mapUid;
        g_State.topTimes.Resize(0);
        LoadTopTimes(mapUid);

        // Remove imported times from top times list
        bool modified = RemoveTimesFromTopList(mapUid, removedTimes);
        if (modified) {
            SaveTopTimes();
        }

        // Check if file is now empty and delete it if so
        Json::Value@ updatedRoot = Json::FromFile(historyPath);
        if (updatedRoot !is null && updatedRoot.GetType() == Json::Type::Object) {
            Json::Value@ updatedHist = updatedRoot.Get("history");
            Json::Value@ updatedTimes = updatedRoot.Get("times");
            uint remainingHistory = (updatedHist !is null && updatedHist.GetType() == Json::Type::Array) ? updatedHist.Length : 0;
            uint remainingTimes = (updatedTimes !is null && updatedTimes.GetType() == Json::Type::Array) ? updatedTimes.Length : 0;
            
            if (remainingHistory == 0 && remainingTimes == 0) {
                IO::Delete(historyPath);
                Log("Deleted empty file for map " + mapUid + " after removing imported times");
            }
        }

        totalRemoved += count;
        mapsProcessed++;
        
        Log("Removed " + count + " imported times from map " + mapUid);
    }

    // Restore original state
    g_State.mapUid = currentMapUid;
    g_State.topTimes.Resize(0);
    for (uint i = 0; i < savedTopTimes.Length; i++)
        g_State.topTimes.InsertLast(savedTopTimes[i]);

    if (totalRemoved > 0) {
        Log("Removed " + totalRemoved + " imported times from " + mapsProcessed + " map(s)");
    } else {
        Log("No imported times found in any map.");
    }
}

