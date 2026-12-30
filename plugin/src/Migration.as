// Folder moves and MP4-only conversions run before the first map is loaded.
string StorageFileName(const string &in path) {
    string normal = path.Replace("\\", "/");
    return normal.SubStr(normal.LastIndexOf("/") + 1);
}

void MigrateStorageFolder(const string &in name) {
    string oldFolder = IO::FromDataFolder(name);
    if (!IO::FolderExists(oldFolder)) return;
    string folder = IO::FromDataFolder("PluginStorage\\" + name);
    if (IO::FolderExists(folder)) return;
    IO::CreateFolder(folder);
    string[] paths = IO::IndexFolder(oldFolder, false);
    for (uint i = 0; i < paths.Length; i++) {
        if (i > 0 && i % 8 == 0) yield();
        string target = folder + "\\" + StorageFileName(paths[i]);
        if (IO::FileExists(paths[i]) && !IO::FileExists(target)) IO::Move(paths[i], target);
    }
}

void MigrateFoldersToPluginStorage() {
    MigrateStorageFolder("TopTimesStorage");
    MigrateStorageFolder("LoupphoksPlugin");
}

#if MP4
Json::Value@ ConvertLegacyToNewFormat(Json::Value@ src) {
    if (src is null || src.GetType() != Json::Type::Object
        || !src.HasKey("times") || src.HasKey("history")) return null;
    uint[] times;
    if (!ReadTimes(src, times)) return null;
    WriteTimes(src, times);
    Json::Value history = Json::Array();
    for (uint i = 0; i < times.Length; i++) {
        Json::Value e = Json::Object();
        e["time"] = times[i];
        e["session"] = 0;
        e["runIndex"] = i;
        e["ts"] = Time::Stamp;
        e["source"] = "import";
        history.Add(e);
    }
    src["history"] = history;
    return src;
}

void MigrateLegacyFolder(const string &in folder, bool keepOriginal) {
    if (!IO::FolderExists(folder)) return;
    string[] paths = IO::IndexFolder(folder, false);
    for (uint i = 0; i < paths.Length; i++) {
        if (i > 0 && i % 32 == 0) yield();
        string path = paths[i];
        string name = StorageFileName(path);
        if (name.StartsWith("history_") || name == "_ui.json" || !name.EndsWith(".json") || name.Length <= 5)
            continue;
        string uid = name.SubStr(0, name.Length - 5);
        string target = GetStoragePath(uid);
        if (target == "" || IO::FileExists(target)) continue;
        try {
            Json::Value@ converted = ConvertLegacyToNewFormat(Json::FromFile(path));
            if (converted is null || !WriteMap(uid, converted)) continue;
            // Keep the original bytes. Never delete a duplicate, invalid source
            // or earlier backup, even when conversion or moving fails.
            if (!keepOriginal && IO::FileExists(target)) {
                string backup = folder + "\\_backup";
                if (!IO::FolderExists(backup)) IO::CreateFolder(backup);
                string archive = backup + "\\" + name;
                if (!IO::FileExists(archive)) IO::Move(path, archive);
            }
        } catch {
            warn("[TopTimes] Could not migrate a legacy file. Check the original and backup folders.");
        }
        yield();
    }
}

void MigrateLegacyTopTimesFiles() {
    MigrateLegacyFolder(IO::FromDataFolder(STORAGE_DIR), false);
    MigrateLegacyFolder(IO::FromDataFolder("PluginStorage\\LoupphoksPlugin"), true);
}
#else
void MigrateLegacyTopTimesFiles() { }
#endif
