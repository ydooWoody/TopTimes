// Shared constants + helpers used across the plugin.

const string STORAGE_DIR = "PluginStorage\\TopTimesStorage";
const uint MAX_UINT = 4294967295;

#if TURBO
CTrackMania@ GetGameApp() {
    return cast<CTrackMania>(GetApp());
}
#elif MP4
CGameCtnApp@ GetGameApp() {
    return cast<CGameCtnApp>(GetApp());
}
#endif

CTrackManiaPlayer@ GetPlayer() {
    auto app = GetGameApp();
    if (app is null) return null;

    auto pg = app.CurrentPlayground;
    if (pg is null || pg.GameTerminals.Length == 0) return null;

    return cast<CTrackManiaPlayer>(pg.GameTerminals[0].ControlledPlayer);
}

string GetCurrentMapUid() {
    auto app = GetGameApp();
    if (app is null) return "";

#if TURBO
    if (app.Challenge is null) return "";
    return app.Challenge.EdChallengeId;
#elif MP4
    if (app.RootMap is null) return "";
    return app.RootMap.EdChallengeId;
#endif
}

uint GetSessionPersonalBest() {
#if TURBO
    auto player = GetPlayer();
    if (player is null || player.Score is null) return MAX_UINT;
    uint best = uint(player.Score.BestTime);
    return best == 0 ? MAX_UINT : best;
#elif MP4
    auto app = GetGameApp();
    if (app is null || app.CurrentPlayground is null) return MAX_UINT;

    auto terminals = app.CurrentPlayground.GameTerminals;
    if (terminals.Length == 0 || terminals[0].GUIPlayer is null) return MAX_UINT;

    CTrackManiaPlayer@ player = cast<CTrackManiaPlayer>(terminals[0].GUIPlayer);
    if (player is null || player.Score is null) return MAX_UINT;

    uint best = uint(player.Score.BestTime);
    return best == 0 ? MAX_UINT : best;
#else
    return MAX_UINT;
#endif
}

string GetCurrentMapName() {
    auto app = GetGameApp();
    if (app is null) return "";
#if TURBO
    if (app.Challenge is null) return "";
    string name = string(app.Challenge.MapName);
    if (name == "" && app.Challenge.MapInfo !is null)
        name = string(app.Challenge.MapInfo.NameForUi);
    if (name == "") name = string(app.Challenge.IdName);
    return name;
#elif MP4
    if (app.RootMap is null) return "";
    string name = string(app.RootMap.MapName);
    if (name == "" && app.RootMap.MapInfo !is null)
        name = string(app.RootMap.MapInfo.NameForUi);
    if (name == "") name = string(app.RootMap.IdName);
    return name;
#else
    return "";
#endif
}

string GetCurrentTitleId() {
#if TURBO
    return "TURBO";
#elif MP4
    // MP4 exposes title info via CTrackMania.LoadedManiaTitle.
    CTrackMania@ tm = cast<CTrackMania>(GetApp());
    if (tm !is null && tm.LoadedManiaTitle !is null) {
        // Prefer the human name; fall back to BaseTitleId if name is empty.
        string name = string(tm.LoadedManiaTitle.Name);
        if (name != "") return name;
        return string(tm.LoadedManiaTitle.BaseTitleId);
    }
    return "MP4";
#else
    return "";
#endif
}

string SanitizeForFile(const string &in s) {
    const string invalid = "\\/:*?\"<>|";
    string outStr = "";
    for (uint i = 0; i < uint(s.Length); i++) {
        string ch = s.SubStr(i, 1);
        bool bad = false;
        for (uint j = 0; j < uint(invalid.Length); j++) {
            if (ch == invalid.SubStr(j, 1)) {
                bad = true;
                break;
            }
        }
        outStr += (bad ? "_" : ch);
    }
    return outStr;
}

string GetHistoryKeyForCurrentMap() {
    string name = GetCurrentMapName();
    string title = GetCurrentTitleId();
    if (name == "" && title == "")
        return g_State.mapUid;
    return SanitizeForFile(name) + "@" + SanitizeForFile(title);
}

// Returns best-effort author identifier (login is safest across engines).
string GetCurrentMapAuthor() {
    auto app = GetGameApp();
    if (app is null) return "";
#if TURBO
    if (app.Challenge is null) return "";
    // Prefer nickname from MapInfo when available; fallback to login.
    if (app.Challenge.MapInfo !is null) {
        string nickMI = string(app.Challenge.MapInfo.AuthorNickName);
        if (nickMI != "") return nickMI;
        string loginMI = string(app.Challenge.MapInfo.AuthorLogin);
        if (loginMI != "") return loginMI;
    }
    return string(app.Challenge.AuthorLogin);
#elif MP4
    if (app.RootMap is null) return "";
    // Prefer MapInfo author nickname/login; fallback to RootMap author login.
    if (app.RootMap.MapInfo !is null) {
        string nickMI = string(app.RootMap.MapInfo.AuthorNickName);
        if (nickMI != "") return nickMI;
        string loginMI = string(app.RootMap.MapInfo.AuthorLogin);
        if (loginMI != "") return loginMI;
    }
    return string(app.RootMap.AuthorLogin);
#else
    return "";
#endif
}
