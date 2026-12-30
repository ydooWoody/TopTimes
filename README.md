# Top Times 1.2

Top Times is an Openplanet plugin for **Trackmania Turbo** and **TrackMania 2 (ManiaPlanet 4)**. The same [TopTimes.op](TopTimes.op) runs in both games. Each game keeps its own map records.

![Top Times leaderboard and History on map 131 in ManiaPlanet 4](docs/TopTimes-screenshot.png)

This in-game test shows six sample finishes. Two tied runs share a leaderboard row and appear separately in History.

## Installation

1. Close the game. If upgrading, back up the game's `PluginStorage\TopTimesStorage` folder.
2. Move any old `TopTimes` or `TopTimesExperimental` source folder or package outside `Plugins`. Keep the backup until you have checked your history. An experimental installation may have separate settings.
3. Copy **TopTimes.op** to the appropriate folder below. If you play both games, copy the same file to both locations.
4. Launch the game and open **Openplanet > Settings > Top Times**. Enable the main window and load a map.

| Game | Default plugin folder |
| --- | --- |
| Turbo | `%USERPROFILE%\OpenplanetTurbo\Plugins` |
| TM2 | `%USERPROFILE%\Openplanet4\Plugins` |

slopMarket reports **Other build** for TopTimesExperimental and **Source folder** for a development checkout. Only one copy should be active per game. To roll back, close the game and swap the plugin file back. Keep any new history.

## Using Top Times

- **Main Window** sets the number of displayed times from 1 to 50. The fastest 50 remain available. Hide previous sessions or group equal times to simplify the table.
- **Personal best** shows the faster of the available game PB and your best stored time. Turbo can take a moment to supply a solo ghost after you enter a track. When its records have no solo label, Top Times uses a known session or stored best. If neither is available, the header stays hidden. The game PB alone never creates a finish in History.
- **Delta** compares a finish with the leader, personal best, target, visible median, visible average or session pace. The column header identifies the reference. A star marks a time logged in this session. Custom targets accept seconds, minutes and seconds, or hours, minutes and seconds, with up to three fractional digits.
- **Stats Footer** shows average and median for the rows on screen. Blank ranks do not count. Consistency uses the middle 50% of logged session times. Rolling pace uses the last 2 to 10 logged finishes.
- **History** lists logged runs by map and session. By default, a finish is logged when it enters the top 50. Enable **Experimental > Store ALL finishes to history** to include slower finishes. Files can grow large. The window uses the active map's in-memory history. Logged finishes and deletions update it immediately. Reload the map to pick up external changes.

Records are stored in `PluginStorage\TopTimesStorage\history_<mapUid>.json` under each game's Openplanet data directory. These are finish times and history, not replay recordings. Debug deletion controls modify saved data.

If a storage warning appears, back up the map file and check its contents and permissions. A failed save does not count as a logged finish. **Remove imported times** runs across maps in batches. Disabling the plugin stops further batches. Completed edits remain saved.

## Build and test

Use Windows PowerShell and Node.js 18 or newer. No package install is needed.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test.ps1
```

Edit [plugin/src](plugin/src). The build packages [info.toml](plugin/info.toml) and the AngelScript sources into one TopTimes.op. The test script extracts the archive, compares all files with source and checks the market metadata. The [offline harness](tests/harness.cjs) translates the packaged scripts to JavaScript and drives `Main`, `Render` and settings changes against synthetic game objects and in-memory records. It does not compile AngelScript, connect to a server or measure in-game frame rates.

### Offline performance checks

The [operation-count test](tests/performance.cjs) uses 50 rows, average deltas, consistency, rolling pace, History and saved window position. The 600-frame sample starts with one display rebuild. The v1.1 baseline used the same options and counted the History and main windows separately. Both engine branches produced the same counts.

| Work measured | v1.1 | v1.2 |
| --- | ---: | ---: |
| History file reads in 600 stationary frames | 600 | 0 |
| Position writes in those frames | 600 | 0 |
| Visible average calculations | 30,600 | 1 |
| Session sorts for consistency | 600 | 1 |
| Map reads / writes for a qualifying finish on an existing map | 2 / 2 | 1 / 1 |
| Map reads / writes when leaving the map | 1 / 1 | 0 / 0 |

Logged finishes still read and serialize the complete map document. Very large files and slow drives need in-game testing.

### Before release

- Load the package separately in Turbo and TM2. Check logs for compile errors. Verify a finish, map reload, session reset and history in each.
- On a test profile, leave **Show History Window** enabled on a map with an empty leaderboard for several minutes. Check the log for timeouts and UI stack errors. Log a finish, switch maps and return. Confirm the finish appears once and **Show only current session** hides it after reload. On a populated test map, verify scrolling with the history limit set to 0 and then 1.
- On a populated map before a session best exists, drag **Max Displayed Times** from 25 to 3 to 1 and back to 50, online and solo. Confirm the connection stays up and the hidden times return. Compare saved times and history without recording a new finish.
- Check grouped duplicates, session filtering and median/average deltas. Confirm a new finish persists after restarting.
- Verify a stationary window, a drag and restore at the screen edge. Check visibility with the HUD and Openplanet hidden. Test tied finishes in Turbo, delayed and multiple ghosts in MP4, and switching maps during a pending personal-best lookup.
- In Turbo, enter a solo campaign track with a known labeled PB from the main menu. Choose Next Track and check that the header updates without a plugin reload. On a track with only unlabeled records, check for a stored PB or an absent header.
- For slopMarket, run `./Test.ps1 -ReleaseTag v1.2` with the intended tag. Attach **TopTimes.op** with that exact filename and the reviewed **TopTimes-screenshot.png**. Keep [SLOPMARKET.md](SLOPMARKET.md) at the repository root on main.

See [release notes](CHANGELOG.md). Maintained by ydooWoody, based on Loupphok's original TM2 work. [MIT license](LICENSE).
