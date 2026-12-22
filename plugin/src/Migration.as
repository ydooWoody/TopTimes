// ===================== Migration.as =====================
// Legacy file migration utilities for converting old formats to new format.
// =========================================================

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

        // --- Turbo filename extraction ---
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
