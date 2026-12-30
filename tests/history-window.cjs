const assert = require('node:assert/strict');
const harness = require('./harness.cjs');

for (const game of ['MP4','TURBO']) {
    const h = harness(game, {historyOnly:true}), {ctx, state, frame} = h;
    // The timeout map had only an empty times list. The old window opened it every frame.
    h.set('empty', {times:[]});
    h.map('empty');
    assert.deepEqual(h.operations(), {reads:1, writes:0, probes:2, pb:game==='MP4'?1:0});
    for (let i=0; i<600; i++) frame();
    assert.ok(h.text().includes('Total entries: 0'));
    h.collapse(true); h.collapse(false);
    h.change('S_ShowHistoryWindow',false);
    h.change('S_ShowHistoryWindow',true);
    assert.deepEqual(h.operations(), {reads:1, writes:0, probes:2, pb:1});

    // Never persist the cached projection over newer fields in the shared document.
    h.get('empty').extra = 7;
    assert.match(h.finish(3200)[0], /^3200 .*Session 1 .*Run 1 /);
    assert.equal(h.get('empty').extra, 7);
    assert.deepEqual(h.get('empty').times, [3200]);
    assert.equal(h.get('empty').history.length, 1);

    const history = Array.from({length:10000}, (_,i)=>({time:i+1, session:i===2 ? 9 : 4, ts:1}));
    history.push(null, 'invalid', {time:20000, session:2, source:'import'});
    h.set('long', {history});
    const rows = h.map('long');
    assert.equal(state.sessionId,10);
    assert.equal(rows.length,6);
    assert.equal(h.count(),10001);
    assert.match(rows[0], /^20000 .*import/);
    assert.match(rows[1], /^10000 .*13:02:03/);
    const before = h.operations();
    assert.match(h.scroll(10000)[0], /^1 /);
    h.scroll(0);
    h.change('S_History12HourFormat',true);
    assert.match(h.change('S_HistoryMaxEntries',2)[1], /^10000 .*1:02:03 PM/);
    assert.equal(h.count(),2);
    assert.deepEqual(h.change('S_HistoryOnlyCurrentSession',true), []);
    assert.deepEqual(h.operations(),before);
    assert.match(h.finish(30700)[0], /^30700 .*Session 10 .*Run 1 /);
    assert.equal(h.get('long').history.length,10004);
    ctx.S_ShowHistoryWindow = false; h.finish(30800);
    ctx.S_ShowHistoryWindow = true;
    assert.match(frame()[0], /^30800 .*Session 10 .*Run 2 /);
    assert.equal(h.count(),2);
    ctx.S_HistoryMaxEntries = 1;
    assert.match(frame()[0], /^30800 /);
    assert.equal(h.count(),1);
    assert.match(h.debug('S_DebugDeleteMostRecentHistoryTrigger')[0], /^30700 /);
    assert.deepEqual(h.debug('S_DebugDeletePBTrigger'),[]);
    ctx.S_HistoryOnlyCurrentSession = false;
    ctx.S_HistoryMaxEntries = 0;
    assert.match(frame()[0], /^20000 /);
    h.set('other',{times:[40,50],history:[{time:40,source:'import'},{time:50}]});
    assert.match(h.debug('S_DebugRemoveImportedTrigger')[0], /^10000 /);
    assert.equal(h.count(),10000);
    assert.equal(h.get('other').history.length,1);
    assert.deepEqual(h.debug('S_DebugClearMapHistoryTrigger'),[]);
    assert.equal(h.get('long'),undefined);
    h.map('');
    h.set('long',{history:[{time:42,session:3,source:'import'}]});
    assert.match(h.map('long')[0], /^42 /);
    assert.equal(state.sessionId,4);
    assert.deepEqual(h.debug('S_DebugRemoveImportedTrigger'),[]);
    assert.deepEqual(h.get('long'),{times:[],history:[]});
    assert.match(h.map('empty')[0], /^3200 /);
    assert.equal(state.sessionId,2);
    assert.deepEqual(h.map('missing'),[]);
    assert.match(h.finish(600)[0], /^600 /);
    h.get('missing').history.push({time:500,session:0,source:'import'});
    assert.match(h.finish(400)[1], /^500 /);
    assert.equal(h.count(),3);
    for (const [id,doc] of [['broken',null], ['array',[]], ['badHistory',{history:'broken'}]]) {
        h.set(id,doc);
        assert.deepEqual(h.map(id),[]);
        const ops = h.operations();
        frame(); frame();
        assert.deepEqual(h.operations(),ops);
        assert.deepEqual(h.get(id),doc);
    }
    console.log(game,'PASS History via Render: empty map, 600 idle frames, finishes, clipping, filters, edits and reload');
}
