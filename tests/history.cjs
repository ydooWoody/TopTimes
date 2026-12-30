const assert=require('node:assert/strict');
const harness=require('./harness.cjs');
const dir='PluginStorage\\TopTimesStorage\\';
for(const game of ['TURBO','MP4']){
    const options={deferMain:true,settings:{S_DebugDeletePBTrigger:true,S_DebugClearMapHistoryTrigger:true,
        S_DebugDeleteMostRecentHistoryTrigger:true,S_DebugRemoveImportedTrigger:true}};
    const h=harness(game,options),{ctx,counts,files,state}=h;
    const legacy={times:{0:4500,1:3500},extra:'keep'};
    files.set(dir+'old.json',legacy);
    files.set(dir+'broken.json',{times:[null]});
    files.set(dir+'duplicate.json',{times:[1200]});
    h.set('duplicate',{times:[2500],extra:7});
    ctx.OnSettingsChanged();h.frame();assert.equal(counts.writes,0);
    ctx.Main();h.map('duplicate');
    h.change('S_DisplayTopN',3);h.change('S_DisplayTopN',50);
    assert.deepEqual(h.get('duplicate'),{times:[2500],extra:7});
    assert.ok(files.has(dir+'duplicate.json'));
    assert.ok(files.has(dir+'broken.json'));assert.equal(h.get('broken'),undefined);
    if(game==='MP4'){
        assert.deepEqual(files.get(dir+'_backup\\old.json'),legacy);
        assert.deepEqual(h.get('old').times,[3500,4500]);
        assert.equal(h.get('old').history.length,2);
        assert.equal(h.get('old').extra,'keep');
    } else {
        assert.equal(h.get('old'),undefined);
        assert.ok(files.has(dir+'old.json'));
    }
    for(const key of Object.keys(options.settings))h.change(key,false);
    for(const [index,history] of [undefined,[],[{time:111}]].entries()){
        const id='map'+index;
        const doc={times:[100,200],extra:7};
        if(history)doc.history=history;
        h.set(id,doc);h.map(id);const before=counts.writes;
        h.finish(200);
        const stored=h.get(id);
        assert.equal(counts.writes,before+1);assert.deepEqual(stored.times,[100,200,200]);
        assert.equal(stored.extra,7);
        assert.deepEqual(stored.history.slice(0,-1),history||[]);assert.equal(stored.history.at(-1).time,200);
        h.map('');assert.equal(counts.writes,before+1);
    }
    for(const invalid of [null,[],{history:'broken'},{history:null},{times:null},{times:[0]},
        {times:[-1]},{times:[1.5]},{times:[null]},{times:{1:200}},{times:['100']}]){
        h.set('invalid',invalid);const before=counts.writes;
        h.map('invalid');h.finish(300);assert.ok(state.storageError);h.map('');
        assert.deepEqual(h.get('invalid'),invalid);assert.equal(counts.writes,before);
    }
    h.set('fail',{times:[300]});h.map('fail');
    options.failWrite=true;h.finish(100);options.failWrite=false;
    assert.equal(state.topTimes[0],300);assert.equal(state.sessionRunCounter,0);
    assert.deepEqual(h.get('fail'),{times:[300]});assert.ok(state.storageError);
    options.failRead=true;h.finish(200);options.failRead=false;
    assert.deepEqual(h.get('fail'),{times:[300]});
    h.finish(120);assert.equal(state.topTimes[0],120);assert.equal(state.sessionRunCounter,1);
    assert.ok(!state.storageError);
    h.debug('S_DebugDeletePBTrigger');assert.equal(state.personalBestTime,300);
    assert.equal(state.sessionAllTimes.length,0);
    assert.equal(h.get('fail').history.length,0);
    h.set('mixed',{times:[100,100,200],history:[{time:100,source:'import'},{time:100,source:'finish'}],extra:42});
    h.set('importOnly',{times:[700,800],history:[{time:700,source:'import'}],extra:1});
    for(let i=0;i<40;i++)h.set('other'+i,{times:[i+10]});
    h.map('mixed');h.debug('S_DebugRemoveImportedTrigger');
    assert.ok(counts.yields>=5);assert.equal(state.mapUid,'mixed');
    assert.deepEqual(Array.from(state.topTimes),[100,200]);assert.equal(state.personalBestTime,100);
    assert.deepEqual(h.get('mixed'),{times:[100,200],history:[{time:100,source:'finish'}],extra:42});
    assert.deepEqual(h.get('importOnly'),{times:[800],history:[],extra:1});
    h.map('');assert.deepEqual(h.get('mixed').times,[100,200]);
    h.map('mixed');h.debug('S_DebugClearMapHistoryTrigger');h.map('');
    assert.equal(h.get('mixed'),undefined);
    const full=Array.from({length:50},(_,i)=>i+100);
    h.set('full',{times:full});h.map('full');const ops=h.operations();
    h.finish(200);assert.deepEqual(h.operations(),ops);
    h.change('S_ExperimentalStoreAll',true);h.finish(200);
    assert.deepEqual(h.get('full').times,full);assert.equal(h.get('full').history.length,1);
    h.finish(1);assert.deepEqual(h.get('full').times,[1,...full.slice(0,49)]);
    assert.deepEqual(Array.from(state.sessionAllTimes),[200,1]);
    // Disable and re-enable between two batches. The pending job must stay cancelled.
    const batch=harness(game,{onYield(c) {
        c.S_Enabled=false;c.OnSettingsChanged();
        c.S_Enabled=true;c.OnSettingsChanged();
    }});
    for(let i=0;i<17;i++)batch.set('batch'+i,{times:[300],history:[{time:300,source:'import'}]});
    batch.map('batch16');batch.debug('S_DebugRemoveImportedTrigger');
    assert.equal(batch.counts.writes,8);
    assert.equal(batch.ctx.g_CleaningImports,false);
    assert.equal(batch.get('batch16').history.length,1);
    assert.equal(batch.state.topTimes[0],300);

    const setup=harness(game,{deferMain:true});
    setup.ctx.IO.FolderExists=()=>{throw Error('storage unavailable')};
    setup.ctx.Main();setup.set('ready',{times:[101]});setup.map('ready');
    assert.ok(setup.ctx.g_Ready);assert.equal(setup.state.topTimes[0],101);
    assert.equal(setup.warnings.length,1);
    // Never execute a local destructive setting against a map pending transition.
    setup.app[game==='TURBO'?'Challenge':'RootMap'].EdChallengeId='another';
    setup.debug('S_DebugClearMapHistoryTrigger');
    assert.deepEqual(setup.get('ready'),{times:[101]});
    console.log(game,'PASS legacy files, debug edges, corrupted data, failed I/O, import cleanup and top 50');
}
