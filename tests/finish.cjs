const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const root = process.argv[2] || require('node:path').join(__dirname, '../plugin');
const source = fs.readFileSync(root + '/src/FinishDetection.as', 'utf8');
for (const target of ['TURBO', 'MP4']) {
    // Run the branch body with simulated game objects. The out argument becomes a return value.
    const body = source.split(target === 'TURBO' ? '#if TURBO' : '#elif MP4')[1]
        .split(/#elif|#endif/)[0].replace(/\b(auto|uint) /g, 'let ')
        .replaceAll(' is null', ' === null').replaceAll('.Length', '.length')
        .replaceAll('return true;', 'return finishTime;');
    const player = { CurCheckpointRaceTime: 12345 };
    const pg = { PrevReplayRecord: null };
    const ctx = { GetGameApp: () => ({CurrentPlayground: pg}), GetPlayer: () => player,
        MAX_UINT: 4294967295, g_State: {alreadyAdded:false, runFinished:false, lastProcessedFinishTime:0} };
    vm.runInNewContext('function detect(){let finishTime;\n' + body + '\n}',ctx);
    function frame(state, expected=false) {
        player.RaceState = state;
        assert.equal(ctx.detect(),expected);
    }
    for (let run=0;run<2;run++) {
        frame(1); frame(0);
        if (target === 'TURBO') {
            frame(2,12345); frame(2);
        } else {
            pg.PrevReplayRecord = null;
            frame(2); frame(0);
            pg.PrevReplayRecord = {Ghosts:[]}; frame(0);
            pg.PrevReplayRecord.Ghosts.push(null); frame(0);
            pg.PrevReplayRecord.Ghosts[0] = {RaceTime:12345};
            frame(0,12345); frame(0);
        }
    }
    console.log(target, 'PASS two identical finishes without duplicate frames');
}
