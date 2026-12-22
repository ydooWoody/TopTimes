// ===================== Settings.as =====================
// Settings for TopTimes plugin.
// Everything here is user-configurable from Openplanet settings.
// ========================================================
int g_DebugDeletePBIndex = 1;

// ----- BASIC TOGGLES -----
[Setting category="General" name="Plugin Enabled"]
bool S_Enabled = true;

[Setting category="General" name="Show Main Window"]
bool S_ShowMainWindow = true;


// ----- HIDE BEHAVIOR -----
[Setting category="Visibility" name="Hide when game HUD is hidden" description="If enabled, the TopTimes window hides when the in-game HUD is off (F11)."]
bool S_HideWithGame = false;

[Setting category="Visibility" name="Hide when Openplanet overlay is hidden" description="If enabled, the TopTimes window hides when the Openplanet overlay (F3) is not shown."]
bool S_HideWithOP = false;

[Setting category="Visibility" name="Keep tracking runs even when window is hidden" description="If disabled, the plugin stops tracking while hidden. Recommended: ON."]
bool S_RunWhenHidden = true;

[Setting category="Visibility" name="Keep Window Position Between Sessions"]
bool S_KeepWindowPosition = false;


// ----- VISUAL -----
[Setting category="Main Window" name="Max Displayed Times (1–50)" min=1 max=50]
uint S_DisplayTopN = 25;

[Setting category="Main Window" name="Highlight Top 1–4 Colors"]
bool S_EnableRankColors = true;

[Setting category="Main Window" name="Highlight Session Finishes"]
bool S_EnableSessionHighlight = true;

[Setting category="Main Window" name="Custom Rank Label Template" description="Use {rank}. Examples: 'Top {rank}', '#{rank}', '{rank}.'"]
string S_RankTemplate = "Top {rank}";

[Setting category="Main Window" name="Hide PBs from previous sessions"]
bool S_HideOldSessionPBs = false;

[Setting category="Main Window" name="Show PB header above list"]
bool S_ShowPersonalBestHeader = true;

[Setting category="Main Window" name="Condense duplicate times" description="Show duplicates as a single entry with an xN suffix instead of separate rows."]
bool S_CondenseDuplicateTimes = false;


// ----- STATS DISPLAY -----
[Setting category="Stats Footer" name="Show Median"]
bool S_ShowMedianStat = true;

[Setting category="Stats Footer" name="Show Average"]
bool S_ShowAverageStat = true;

[Setting category="Stats Footer" name="Show Consistency (IQR)" description="Interquartile range of logged session times. Lower is more consistent. Requires four finishes."]
bool S_ShowConsistencyStat = true;

[Setting category="Stats Footer" name="Show Duplicate Count"]
bool S_ShowDuplicatesStat = true;

[Setting category="Stats Footer" name="Show Rolling Average"]
bool S_ShowRollingAverageStat = false;

[Setting category="Stats Footer" name="Rolling Average Window" min=2 max=10]
uint S_RollingAverageWindow = 5;


// ----- DELTA SYSTEM -----
enum DeltaMode {
    Off = 0,
    ToTopTime = 1,
    ToPersonalBest = 2,
    ToTargetTime = 3,
    ToMedian = 4,
    ToAverage = 5,
    ToSessionPace = 6
}

[Setting category="Delta" name="Delta Display Mode"]
DeltaMode S_DeltaMode = DeltaMode::ToTopTime;

[Setting category="Delta" name="Custom Target Time" description="Format: SS.mmm, MM:SS.mmm, or HH:MM:SS.mmm"]
string S_TargetTimeStr = "00:00.000";


// ----- HISTORY -----
[Setting category="History" name="Show History Window"]
bool S_ShowHistoryWindow = false;

[Setting category="History" name="Show only current session in history window"]
bool S_HistoryOnlyCurrentSession = false;

[Setting category="History" name="History window max entries (0 = all)" min=0 max=500]
uint S_HistoryMaxEntries = 0;

[Setting category="History" name="Display 12-hour time format (AM/PM)" description="If enabled, history timestamps will show in 12-hour format with AM/PM. Storage remains 24-hour format."]
bool S_History12HourFormat = false;


// ----- DEBUG -----
[Setting category="Debug" name="Show Debug Window"]
bool S_ShowDebugWindow = false;

[Setting category="Debug" name="PB rank to delete (1 - 50)" min=1 max=50]
uint S_DebugDeletePBIndex = 1;

[Setting category="Debug" name="Delete selected PB on current map (toggle to run)" description="Set PB rank above, then toggle this from Off→On to delete that PB from both Main and History."]
bool S_DebugDeletePBTrigger = false;

[Setting category="Debug" name="Remove imported times (toggle to run)" description="Removes all times tagged 'import' from all maps in the storage folder (both history and top times). Toggle Off→On to execute. May take several runs to clear."]
bool S_DebugRemoveImportedTrigger = false;

[Setting category="Debug" name="Clear current map history (toggle to run)" description="Deletes the history file for the currently loaded map and clears all in-memory state. Toggle Off→On to execute."]
bool S_DebugClearMapHistoryTrigger = false;

[Setting category="Debug" name="Delete most recent finish from history (toggle to run)" description="Removes the most recently added entry from the current map's history. Toggle Off→On to execute."]
bool S_DebugDeleteMostRecentHistoryTrigger = false;

// ----- EXPERIMENTAL -----
[Setting category="Experimental" name="Store ALL finishes to history" description="Warning: this creates very large files over time."]
bool S_ExperimentalStoreAll = false;

// ----- INTERNAL HELPERS -----
bool g_PreviousDebugDeletePBTrigger = false;
bool g_PreviousDebugRemoveImportedTrigger = false;
bool g_PreviousDebugClearMapHistoryTrigger = false;
bool g_PreviousDebugDeleteMostRecentHistoryTrigger = false;

bool g_DebugTogglesReady = false;

// Settings can be restored with a toggle still on. Only a new rising edge is a command.
void RememberDebugToggles() {
    g_DebugTogglesReady = true;
    g_PreviousDebugDeletePBTrigger = S_DebugDeletePBTrigger;
    g_PreviousDebugRemoveImportedTrigger = S_DebugRemoveImportedTrigger;
    g_PreviousDebugClearMapHistoryTrigger = S_DebugClearMapHistoryTrigger;
    g_PreviousDebugDeleteMostRecentHistoryTrigger = S_DebugDeleteMostRecentHistoryTrigger;
}

void OnSettingsChanged() {
    if (!g_DebugTogglesReady) return;
    // PB retrieval belongs to map changes. A slider drag can fire this callback every frame.
    bool runDebugDeletePBTrigger = S_DebugDeletePBTrigger && !g_PreviousDebugDeletePBTrigger;
    bool runDebugRemoveImportedTrigger = S_DebugRemoveImportedTrigger && !g_PreviousDebugRemoveImportedTrigger;
    bool runDebugClearMapHistoryTrigger = S_DebugClearMapHistoryTrigger && !g_PreviousDebugClearMapHistoryTrigger;
    bool runDebugDeleteMostRecentHistoryTrigger = S_DebugDeleteMostRecentHistoryTrigger && !g_PreviousDebugDeleteMostRecentHistoryTrigger;
    RememberDebugToggles();
    RefreshThemeColors();

    // Debug: delete PB by rank when the trigger is turned on
    if (runDebugDeletePBTrigger && g_State.mapUid != "") {
        DeletePBByIndexForCurrentMap(S_DebugDeletePBIndex);

        // Optional: log something so you know it fired
        g_State.debugLog.InsertLast(
            "[DebugDelete] Deleted PB rank " + S_DebugDeletePBIndex
            + " on map " + g_State.mapUid
        );
    }

    // Debug: remove imported times when the trigger is turned on
    if (runDebugRemoveImportedTrigger) {
        RemoveImportedTimesFromCurrentMap();

        g_State.debugLog.InsertLast(
            "[DebugRemoveImported] Removed imported times from all maps in storage folder"
        );
    }

    // Debug: clear current map history when the trigger is turned on
    if (runDebugClearMapHistoryTrigger && g_State.mapUid != "") {
        ClearCurrentMapHistoryFile();

        g_State.debugLog.InsertLast(
            "[DebugClearHistory] Cleared history for map " + g_State.mapUid
        );
    }

    // Debug: delete most recent finish from history when the trigger is turned on
    if (runDebugDeleteMostRecentHistoryTrigger && g_State.mapUid != "") {
        DeleteMostRecentHistoryEntry(g_State.mapUid);

        g_State.debugLog.InsertLast(
            "[DebugDeleteRecent] Deleted most recent finish from history for map " + g_State.mapUid
        );
    }

}
