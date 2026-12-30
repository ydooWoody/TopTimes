// Operation counts are deterministic in the mock host. They are not FPS estimates.
const assert=require('node:assert/strict');
const harness=require('./harness.cjs');
for(const game of ['MP4','TURBO']){
    const h=harness(game,{deferMain:true, settings:{
        S_DisplayTopN:50,S_DeltaMode:5,S_KeepWindowPosition:true,S_ShowRollingAverageStat:true,
        S_ShowHistoryWindow:true,S_ShowConsistencyStat:true
    }});
    const {ctx,counts,ui}=h;
    h.files.set('PluginStorage\\TopTimesStorage\\_ui.json',{mainX:0,mainY:17});
    h.set('a',{times:Array.from({length:50},(_,i)=>1000+i)});
    ctx.Main();h.map('a');
    h.frame(750);h.frame(100); // let the one-time map lookup complete
    assert.deepEqual(ui.pos,{x:0,y:17});
    for(const n of [1001,1000,1002,1003]) h.finish(n);
    function measure(fn){
        const old={...counts};fn();
        return Object.fromEntries(Object.keys(counts).map(k=>[k,counts[k]-old[k]]));
    }
    // Include the first display build in the 600-frame sample.
    ctx.OnSettingsChanged();
    const sample=measure(()=>{for(let i=0;i<600;i++)h.frame()});
    for(const k of ['reads','writes','positions','probes','pb','ioInUI']) assert.equal(sample[k],0,k);
    for(const k of ['sorts','average','rolling','builds']) assert.equal(sample[k],1,k);
    const drag=measure(()=>{
        ui.down=true;
        for(let i=0;i<100;i++){ui.pos.x++;h.frame()}
        ui.down=false;h.frame();h.frame();
    });
    assert.equal(drag.positions,1);
    const record=measure(()=>h.finish(777));
    assert.equal(record.reads,1);assert.equal(record.writes,1);
    assert.equal(record.builds,1);
    h.get('a').metadata='keep';
    const leave=measure(()=>h.map(''));
    assert.equal(leave.reads+leave.writes,0);
    assert.equal(h.get('a').metadata,'keep');
    assert.equal(ctx.g_HistoryView.root,null);
    assert.equal(ctx.g_HistoryView.entries,null);
    console.log(game,'PASS 600 frames: 0 file operations, 1 build/average/rolling/sort. Drag: 1 write. Finish: 1 read + 1 write. Leave: no I/O.');
}
