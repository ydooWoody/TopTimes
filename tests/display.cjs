/* Node 18+. Run with node tests/display.cjs [plugin folder]. No dependencies or game files.
   Interpret the relevant AngelScript bodies as JS with mock host services.
   This is not a native compiler or a live network test. */
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const folder=process.argv[2] || require('node:path').join(__dirname,'../plugin');
function harness(game){
 const read=name=>fs.readFileSync(folder+'/src/'+name+'.as','utf8').replaceAll('\r','');
 const settings=read('Settings'), window=read('MainWindow');
 const triggers=[...settings.matchAll(/bool (S_Debug\w+Trigger) =/g)].map(m=>m[1]);
 const calls=[],text=[],state={mapUid:'test',topTimes:[],sessionTopTimes:[],sessionAllTimes:[],debugLog:[],history:[1234,2345]};
 let rows=0;
 const noop=()=>{},yes=()=>true;
 const ctx={g_State:state,MAX_TOP_N:50,MAX_UINT:4294967295,
   UI:{IsGameUIVisible:yes,IsOverlayShown:yes,Begin:yes,End:noop,WindowFlags:{},BeginTable:yes,EndTable:noop,
       TableNextRow:()=>rows++,TableSetColumnIndex:noop,Text:v=>text.push(v)},
   DeltaMode:{Off:0,ToAverage:5,ToMedian:4},S_DeltaMode:0,
   FormatTime:String,FormatRankLabel:i=>'#'+(i+1),FormatDelta:String,tostring:String,
   uint:Math.trunc,int:Math.trunc,float:Number,GetRankColor:()=>'',
   RefreshThemeColors:noop,MigrateFoldersToPluginStorage:noop,EnsureStorageFolder:noop,
   MigrateLegacyTopTimesFiles:noop,LoadUIState:noop,UpdateMapContext:noop,TryGetFinishTime:()=>false,
   RenderDebugWindow:noop,RenderHistoryWindow:noop,ProcessTurboPersonalBestFetch:noop,
   TryFetchPersonalBest:()=>false,
   GetGameApp:()=>({Network:{PlayerInfo:{Id:7},TmRaceRules:{DataMgr:{
     RetrieveRecordsNoMedals:(uid,id)=>{assert.equal(uid,'test');assert.equal(id,7);calls.push('PB')}
   }}}}),
   DeletePBByIndexForCurrentMap:()=>calls.push('rank'),RemoveImportedTimesFromCurrentMap:()=>calls.push('import'),
   ClearCurrentMapHistoryFile:()=>calls.push('clear'),DeleteMostRecentHistoryEntry:()=>calls.push('recent')};
 for(const [,name,value] of settings.matchAll(/^(?:bool|uint|string) (S_\w+) = (.*?);/gm))
    ctx[name]=JSON.parse(value);
 Object.assign(ctx,{S_EnableSessionHighlight:false,S_KeepWindowPosition:false,S_ShowDuplicatesStat:true,
   S_ShowConsistencyStat:true,S_ShowMedianStat:true,S_ShowAverageStat:true});
 for(const t of triggers)ctx[t]=true; // simulate persisted debug settings
 let src=settings.slice(settings.indexOf('// ----- INTERNAL HELPERS'))+'\n'+read('Main').split('// MAIN LOOP')[1];
 if(game==='TURBO'){
 const turbo=read('PbImport').split('#elif TURBO')[1].split('void ProcessTurboPersonalBestFetch')[0];
 src+='\n'+turbo.replace('const uint','uint').replace('auto app','let app')
    .replace('CTrackManiaNetwork@ network = cast<CTrackManiaNetwork>(app.Network)','let network = app.Network')
    .replace('CGameDataManagerScript@ dataMgr','let dataMgr').replaceAll(' is null',' === null');
 } else {
   src=src.replace(/#if TURBO[^]*?#endif/g,'');
   ctx.RefreshPersonalBestForCurrentMap=()=>calls.push('PB');
 }
 src+='\n'+window.slice(window.indexOf('bool ShouldHideUI'))+'\n'+read('MathHelpers');
 src=src.replace(/\/\/.*$/gm,'').replace(/^#.*$/gm,'')
   .replace(/class DisplayRows[^]*?\n}/,block=>block
     .replace('void Build()', 'Build()')
     .replace(/uint\[\] (\w+);/g,'$1 = [];').replace('uint limit;', 'limit;').replace('uint duplicates','duplicates')
     .replace(/\b(limit|counts|times|ranks|duplicates)\b/g,(v,_,i,s)=>i>s.indexOf('Build()')?'this.'+v:v))
   .replace(/^(?:uint\[\]|uint|bool|void|int|float|string) (\w+)\((.*)\) \{/gm,
     (_,name,args)=>'function '+name+'('+args.replace(/(?:const )?(?:uint\[\]|uint|int|DisplayRows|string) (?:&in )?/g,'')+') {')
   .replace(/DisplayRows rows;/g,'let rows = new DisplayRows();')
   .replace(/\b(?:uint\[\]|uint64|uint|float|string|bool|int) (\w+)/g,'let $1')
   .replaceAll('::','.').replaceAll('.Length','.length').replaceAll('.InsertLast(','.push(')
   .replace(/(\d\.\d+)f/g,'$1').replace('return g_State.sessionAllTimes;', 'return g_State.sessionAllTimes.slice();')
   .replace('.SortAsc()', '.sort((a,b)=>a-b)').replace(/let (mid|start|upperLen) = (.*);/g,'let $1 = Math.trunc($2);')
   .replace(/\[([^\]\n]*?\/ 2.*?)\]/g,'[Math.trunc($1)]');
 vm.runInNewContext(src,ctx,{filename:folder});
 {
   ctx.OnSettingsChanged();assert.deepEqual(calls,[]);
   ctx.RefreshPersonalBestForCurrentMap();assert.deepEqual(calls,['PB']);calls.length=0;
 }
 ctx.Main();
 return {ctx,calls,triggers,state,text,change(n){
   text.length=0;rows=0;ctx.S_DisplayTopN=n;ctx.OnSettingsChanged();ctx.Render();return rows;
 }};
}
for(const game of ['TURBO','MP4']){
 const {ctx,state,text,change,calls,triggers}=harness(game);
 let frames=0;
 for(const stored of [0,1,4,17,50]){
   state.topTimes=Array.from({length:stored},(_,i)=>1000+10*i);
   const before=JSON.stringify(state);
   for(const n of [50,3,1,25,50,0,4294967295,...Array.from({length:50},(_,i)=>50-i)]){
     const limit=Math.min(50,Math.max(n,1)),len=Math.min(limit,stored);
     assert.equal(change(n),limit);frames++;
     assert.equal(text.filter(x=>x==='--.--.---').length,limit-len);
     for(const stat of ['Median','Average'])assert.ok(text.includes(stat+': '+(len?1000+5*(len-1):'--')),text.join(' '));
     assert.equal(JSON.stringify(state),before);
   }
 }
 state.topTimes=[1000,1100,1100,1200,1500,1500,2000];
 state.sessionTopTimes=[1100,1500,2000];state.sessionAllTimes=[2000,1500,1100,1500];
 const before=JSON.stringify(state);
 ctx.S_HideOldSessionPBs=true;ctx.S_CondenseDuplicateTimes=true;
 ctx.S_DeltaMode=5;
 assert.equal(change(2),2);
 for(const line of ['1100 [x2]','1500 [x2]','Average: 1300','Median: 1300','Duplicates: 2'])assert.ok(text.includes(line),text.join(' '));
 if(ctx.S_DeltaMode===5){assert.ok(text.some(x=>x.includes('-200')));ctx.S_DeltaMode=4;}
 assert.equal(change(3),3);assert.ok(text.includes('Median: 1500'));
 ctx.S_CondenseDuplicateTimes=false;change(2);assert.ok(text.includes('Average: 1100'));
 assert.equal(JSON.stringify(state),before);assert.deepEqual(calls,[]);
 for(const t of triggers){
   const k=calls.length;ctx[t]=false;change(5);ctx[t]=true;change(5);change(1);
   assert.equal(calls.length,k+1);assert.ok(!calls.includes('PB'));
 }
 console.log(game,'PASS',frames,'slider frames plus filtered, duplicate and trigger checks');
}
