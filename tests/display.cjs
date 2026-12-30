const assert=require('node:assert/strict');
const harness=require('./harness.cjs');
for(const game of ['TURBO','MP4']) {
    const h=harness(game), {ctx,state,ui,counts}=h;
    h.map('test');
    Object.assign(ctx,{S_EnableRankColors:false,S_EnableSessionHighlight:false,S_DeltaMode:0});
    const format=ctx.FormatTime;
    ctx.FormatTime=String;
    let frames=0;
    for(const stored of [0,1,4,17,50]){
        state.topTimes=Array.from({length:stored},(_,i)=>1000+10*i);
        const before=JSON.stringify(state);
        for(const n of [50,3,1,25,50,0,4294967295,...Array.from({length:50},(_,i)=>50-i)]){
            const limit=Math.min(50,Math.max(n,1)),len=Math.min(limit,stored);
            h.change('S_DisplayTopN',n); frames++;
            assert.equal(ui.rows,limit);
            assert.equal(ui.columns,2);
            assert.equal(h.text().filter(x=>x==='--.--.---').length,limit-len);
            for(const stat of ['Median','Average'])
                assert.ok(h.text().includes(stat+': '+(len?1000+5*(len-1):'--')),h.text().join(' '));
            assert.equal(JSON.stringify(state),before);
        }
    }
    state.topTimes=[1000,1100,1100,1200,1500,1500,2000];
    state.sessionAllTimes=[2000,1500,1100,1500];
    const before=JSON.stringify(state);
    Object.assign(ctx,{S_HideOldSessionPBs:true,S_CondenseDuplicateTimes:true,S_DeltaMode:5,S_ShowRollingAverageStat:true});
    h.change('S_DisplayTopN',2);
    for(const line of ['1100 [x2]','1500 [x2]','Average: 1300','Median: 1300','Duplicates: 2'])
        assert.ok(h.text().includes(line),h.text().join(' '));
    assert.ok(h.text().some(x=>x.includes('-200')));
    h.change('S_DeltaMode',4);h.change('S_DisplayTopN',3);
    assert.ok(h.text().includes('Median: 1500'));
    h.change('S_CondenseDuplicateTimes',false);h.change('S_DisplayTopN',2);
    assert.ok(h.text().includes('Average: 1100'));
    assert.equal(JSON.stringify(state),before);
    assert.equal(counts.pb,1);
    assert.equal(counts.writes,0);

    ctx.FormatTime=format;
    assert.equal(format(3600123),'01:00:00.123');
    for(const [input,ms] of [[' 1:02.1 ',62100],['01:02:03.005',3723005],['123.45',123450],
        ['1.2345',0],['1:60',0],['1:2:3:4',0],['-2',0],['1:xx',0],['',0],['1.',0],['1::2',0],['9999999',0]])
        assert.equal(ctx.ParseTimeToMs(input),ms,input);

    state.personalBestTime=950;state.hasPersonalBest=true;
    ctx.S_TargetTimeStr='1.200';
    h.change('S_RollingAverageWindow',1);
    assert.ok(h.text().includes('Rolling Avg (2): 00:01.300'));
    for(const [mode,title,delta] of [[1,'vs #1','+00:00.100'],[2,'vs PB','+00:00.150'],
        [3,'vs target','-00:00.100'],[4,'vs median','+00:00.000'],
        [5,'vs avg','+00:00.000'],[6,'vs pace','-00:00.200']]){
        h.change('S_DeltaMode',mode);
        assert.equal(h.headers[2],title);
        assert.ok(h.text().some(s=>s.includes(delta)),h.text().join(' '));
    }
    h.change('S_RollingAverageWindow',900);
    assert.ok(h.text().includes('Rolling Avg (10): 00:01.525'));
    h.change('S_ShowHistoryWindow',true);h.change('S_ShowDebugWindow',true);
    ui.visible=false;h.change('S_HideWithOP',true);
    assert.deepEqual(h.text(),[]);
    h.finish(510);assert.equal(h.get('test').history.length,1);
    h.change('S_RunWhenHidden',false);h.finish(490);assert.equal(h.get('test').history.length,1);
    ui.visible=true;ui.collapsed=true;h.frame();assert.deepEqual(h.text(),[]);
    console.log(game,'PASS',frames,'slider frames, duplicate/session filters, all delta modes, target parsing and visibility');
}
