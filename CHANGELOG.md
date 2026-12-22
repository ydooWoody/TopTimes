# Release notes

## 1.1

One TopTimes.op supports Trackmania Turbo and TrackMania 2.

- Changing the row count no longer triggers a personal-best lookup. Map changes still refresh records.
- The display limit leaves saved times and history intact. Grouped and session-filtered rows drive the visible average, median and corresponding deltas.
- Debug actions run once when switched on. Restoring settings or changing another option does not repeat a deletion.
- The first history entry preserves existing leaderboard data. Invalid map documents are left in place for recovery.
- Turbo can record identical times on consecutive starts. TM2 waits for a replay ghost before reading its finish time.

### Upgrading from TopTimesExperimental

Back up your storage and move the experimental build outside the Plugins folder before installing TopTimes.op. The storage path is unchanged. Check your display settings after the switch.
