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