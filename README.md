# Top Times 1.1

Top Times is an Openplanet plugin for **Trackmania Turbo** and **TrackMania 2 (ManiaPlanet 4)**. The same [TopTimes.op](TopTimes.op) runs in both games. Each game keeps its own map records.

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
- **Delta** compares a finish with the leader, personal best, target, visible median, visible average or session pace.
- **Stats Footer** shows average and median for the rows on screen. Blank ranks do not count. Consistency uses the middle 50% of logged session times. Rolling pace uses the last 2 to 10 logged finishes.
- **History** lists logged runs by map and session. By default, a finish is logged when it enters the top 50. Enable **Experimental > Store ALL finishes to history** to include slower finishes. Files can grow large.

Records are stored in `PluginStorage\TopTimesStorage\history_<mapUid>.json` under each game's Openplanet data directory. These are finish times and history, not replay recordings. Debug deletion controls modify saved data.

## Build and test

Use Windows PowerShell and Node.js 18 or newer. No package install is needed.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test.ps1
```

Edit [plugin/src](plugin/src). The build packages [info.toml](plugin/info.toml) and the AngelScript sources into one TopTimes.op. The test script extracts the archive, compares all files with source, checks the market metadata and runs simulated display, finish and history tests. The Node tests translate selected AngelScript bodies and mock the game APIs. They do not compile AngelScript or connect to a server.

### Before release

- Load the package separately in Turbo and TM2. Check logs for compile errors. Verify a finish, map reload, session reset and history in each.
- On a populated map before a session best exists, drag **Max Displayed Times** from 25 to 3 to 1 and back to 50, online and solo. Confirm the connection stays up and the hidden times return. Compare saved times and history without recording a new finish.
- Check grouped duplicates, session filtering and median/average deltas. Confirm a new finish persists after restarting.
- For slopMarket, use stable tag **v1.1** and attach **TopTimes.op** with that exact filename. Keep [SLOPMARKET.md](SLOPMARKET.md) at the repository root on main. A source ZIP alone is insufficient.

See [release notes](CHANGELOG.md). Maintained by ydooWoody, based on Loupphok's original TM2 work. [MIT license](LICENSE).
