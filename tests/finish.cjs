const assert=require('node:assert/strict');
const harness=require('./harness.cjs');
for(const game of ['TURBO','MP4']){
    const h=harness(game),{pg,player,frame,app,ctx,data,state}=h;
    const terminal=pg.GameTerminals[0];
    pg.GameTerminals=[null];app.Network.PlayerInfo=null;
    h.map('nulls');frame();assert.equal(h.counts.pb,0);
    pg.GameTerminals=[];frame();
    pg.GameTerminals=[terminal];app.Network.PlayerInfo={Id:1,Login:'local'};
    h.map('test');
    h.finish(12345);h.finish(12345);
    assert.deepEqual(h.get('test').times,[12345,12345]);
    player.RaceState=1;frame();
    if(game==='MP4'){
        const replay=(ghosts,id='test')=>{
            pg.PrevReplayRecord={Ghosts:ghosts,Challenge:{EdChallengeId:id}};
            player.RaceState=0;frame();
        };
        const local={GhostLogin:'local',RaceTime:5000}, other={GhostLogin:'other',RaceTime:10};
        player.RaceState=2;frame();
        for(const ghosts of [[],[null],[{RaceTime:0}],[{RaceTime:4294967295}],[other],[other,null]])
            replay(ghosts);
        replay([local],'unrelated');
        assert.equal(h.counts.writes,2);
        pg.GameTerminals=[null];frame();pg.GameTerminals=[terminal];
        replay([other,null,local]);frame();assert.equal(h.counts.writes,3);
        assert.equal(h.get('test').history.at(-1).time,5000);
        player.RaceState=1;frame();player.RaceState=2;frame();
        replay([]);frame(5001);replay([local]);assert.equal(h.counts.writes,3);
        player.RaceState=2;frame();player.RaceState=1;frame();replay([local]);
        assert.equal(h.counts.writes,3);
        player.RaceState=2;frame();h.map('next');replay([local]);
        assert.equal(h.counts.writes,3);
    } else {
        player.RaceState=2;player.CurCheckpointRaceTime=0;frame();
        player.CurCheckpointRaceTime=4294967295;frame();assert.equal(h.counts.writes,2);
        player.CurCheckpointRaceTime=5100;frame();frame();assert.equal(h.counts.writes,3);
        // On a cold Turbo load the shared manager can report Ready before
        // the new map's records are available. An immediate query loses the PB.
        const cold=h.counts.pb;
        data.Records=[];h.map('preview');frame(150);
        app.CurrentPlayground=null;h.map('abandoned');frame(30001);
        assert.equal(ctx.g_PendingPBMap,'');
        h.map('cold');frame(1200);
        app.CurrentPlayground=pg;pg.GameTerminals=[null];frame(100);
        pg.GameTerminals=[terminal];frame(180); // player finally joins at 1.48s
        frame(500);
        assert.equal(h.counts.pb,cold,'queried records during track initialization');
        data.Records=[{GhostName:'Solo_BestGhost',Time:4800}];
        frame(250);frame(100);assert.equal(state.personalBestTime,4800);
        assert.equal(h.counts.pb,cold+1);
        assert.equal(h.get('cold'),undefined);
        // The game also returns unnamed records on some solo tracks. They
        // can belong to other modes. Never choose one by position or time.
        data.Records=[{GhostName:'',Time:5},{GhostName:'',Time:4000},
            {GhostName:'DoubleDriver_BestGhost',Time:2000}];
        h.map('unnamed');frame(750);frame(100);
        assert.equal(state.hasPersonalBest,false);
        assert.equal(h.get('unnamed'),undefined);
        h.set('saved',{times:[4500]});
        h.map('saved');frame(750);frame(100);
        assert.equal(state.personalBestTime,4500);
        const afterUnnamed=h.counts.pb;
        assert.equal(afterUnnamed,cold+3);
        h.map('local');player.Score.BestTime=4000;frame(750);
        assert.equal(state.personalBestTime,4000);
        assert.equal(h.counts.pb,afterUnnamed);
        player.Score.BestTime=0;data.Ready=false;h.map('pending');frame(750);
        const before=h.counts.pb;
        data.Ready=true;frame(100);assert.equal(h.counts.pb,before+1);
        data.Records=[null,{GhostName:'Solo_BestGhost',Time:42}];
        data.LatestResult=2;frame(100);assert.equal(state.hasPersonalBest,false);
        data.LatestResult=3;
        h.map('next');frame(750);assert.equal(ctx.g_PBRequested,true);
        h.map('');frame(300);
        assert.equal(ctx.g_PendingPBMap,'');assert.equal(state.hasPersonalBest,false);
        h.map('disabled');frame(750);assert.equal(ctx.g_PBRequested,true);
        h.change('S_Enabled',false);frame(300);
        assert.equal(ctx.g_PendingPBMap,'');h.change('S_Enabled',true);assert.equal(state.hasPersonalBest,false);
        h.map('late');frame(6000);assert.equal(state.hasPersonalBest,false);
        h.set('best',{times:[3000]});h.map('best');frame(750);
        data.Records=[null,{GhostName:'Solo_BestGhost',Time:0},{GhostName:'Solo_BestGhost',Time:3500}];
        frame(100);assert.equal(state.personalBestTime,3000);
        h.map('success');frame(750);frame(100);assert.equal(state.personalBestTime,3500);
        data.Ready=false;h.map('wait');frame(800);
        const idle=h.counts.pb;
        h.map('switched');data.Ready=true;frame(750);
        assert.equal(h.counts.pb,idle+1);assert.equal(state.hasPersonalBest,false);
        data.Records=[];frame(100);assert.equal(state.hasPersonalBest,false);
    }
    console.log(game,'PASS equal finishes, replay/clock validity, null terminals, map changes and PB guards');
}
