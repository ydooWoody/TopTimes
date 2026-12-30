// Offline integration harness. Execute the packaged AngelScript bodies as JS,
// including both engine guards. No game, external files or HTTP in the mocks.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const root = process.argv[2] || require('node:path').join(__dirname, '../plugin');

function script(game) {
    const src = fs.readdirSync(root + '/src').filter(f=>f.endsWith('.as')).sort()
        .map(file=>fs.readFileSync(root+'/src/'+file,'utf8')).join('\n').replaceAll('\r','');
    // The plugin uses non-nested game switches.
    let active = true, matched;
    const code = src.split('\n').filter(line=>{
        const directive = /^#(if|elif|else|endif)\b\s*(\w*)/.exec(line);
        if (!directive) return active;
        const [,kind,target] = directive;
        if (kind==='if') matched = false;
        active = kind==='endif' || (!matched && (kind==='else'||target===game));
        matched ||= active;
        return false;
    }).join('\n');
    assert.doesNotMatch(code, game==='MP4' ? /RetrieveRecordsNoMedals|\.DataMgr\b|app\.Challenge\b/ :
        /Map_GetRecord|\.ScoreMgr\b|\.GUIPlayer|\.RootMap\b|PrevReplayRecord/);
    const js = code.replace(/\/\/.*$/gm,'').replace(/^\[Setting.*$/gm,'')
        .replace(/enum DeltaMode \{([^]*?)\}/,(_,values)=>'var DeltaMode = {' + values.replaceAll('=',':') + '};')
        .replace('uint ft;', '').replace('TryGetFinishTime(ft)', 'TryGetFinishTime()')
        .replace('OnFinishDetected(ft)', 'OnFinishDetected(finishTime)')
        .replace('TryGetFinishTime(uint &out finishTime)', 'TryGetFinishTime()')
        .replace(/^(?:\w+|Json::Value)@? (\w+)\((.*?)\) \{/gm,
            (_,name,args)=>'function '+name+'('+args.replace(/(?:const )?(?:\w+|Json::Value)(?:\[\]|@)? (?:&(?:inout|in|out) )?/g,'')+') {')
        .replace(/cast<\w+>\(/g,'(')
        .replace('void AddDebug(const string &in s)', 'AddDebug(s)')
        .replace(/(?<!\.)\bdebugLog\./g,'this.debugLog.')
        .replaceAll('UI::ListClipper clipper;', 'let clipper = new UI.ListClipper();')
        .replace(/^(PluginState|HistoryView|DisplayRows) (\w+);/gm,'var $2 = new $1();')
        .replace(/(?:uint|bool|string)\[\] (\w+);/g,'let $1 = [];')
        .replace('uint[] sorted = g_State.sessionAllTimes;', 'let sorted = g_State.sessionAllTimes.slice();')
        .replace(/string (\w+);/g,'let $1 = "";')
        .replace(/(?:const )?\b(?:uint(?:32|64)?|int|auto|vec2|float|string(?:\[\])?|bool|DeltaMode|Json::Value@?|C\w+@) +(\w+)/g,'let $1')
        .replace(/class \w+ \{[^]*?\n\}/g, s=>s.replace(/^    let /gm,'    '))
        .replace(/^let /gm,'var ').replace(/@(?=\w)/g,'').replaceAll('::','.')
        .replaceAll(' !is null',' != null').replaceAll(' is null',' == null')
        .replace(/(\w+)\.GetType\(\)/g,'typeOf($1)').replace(/(\w+)\.Get\((.*?)\)/g,'get($1,$2)')
        .replace(/(\w+)\.HasKey\(/g,'Object.hasOwn($1,')
        .replaceAll('list.GetKeys()', 'Object.keys(list)')
        .replaceAll('.Length','.length').replaceAll('.Resize(','.length = (')
        .replaceAll('.SortAsc()', '.sort((a,b)=>a-b)').replaceAll('.InsertLast(','.push(')
        .replaceAll('.Add(','.push(').replace(/\.(?:RemoveAt|Remove)\((.*?)\);/g,'.splice($1,1);')
        .replaceAll('.Find(','.indexOf(').replaceAll('.IndexOf(','.indexOf(').replaceAll('.LastIndexOf(','.lastIndexOf(')
        .replaceAll('.EndsWith(','.endsWith(').replaceAll('.StartsWith(','.startsWith(')
        .replaceAll('.Replace(','.replaceAll(').replaceAll('.SubStr(','.substr(').replaceAll('.Contains(','.includes(')
        .replaceAll('.Trim()', '.trim()').replaceAll('.Split(','.split(').replace('Math.Abs','Math.abs')
        .replace(/(\d\.\d+)f/g,'$1').replace(/let (seconds|minutes|hours|mid|start|upperLen) += (.*);/g,'let $1 = Math.trunc($2);')
        .replace(/\[([^\]\n]*?\/ 2.*?)\]/g,'[Math.trunc($1)]')
        .replace('return (arr[mid - 1] + arr[mid]) / 2;', 'return Math.trunc((arr[mid - 1] + arr[mid]) / 2);')
        .replace(/(q[13] = )(\(.*\) \/ 2);/g,'$1Math.trunc($2);')
        .replace('sorted.sort(', 'metrics.sorts++; sorted.sort(');
    return js;
}

function harness(game, options={}) {
    const noop=()=>{}, yes=()=>true;
    const files=new Map(), windows=[], text=[], headers=[], warnings=[], jobs=[];
    const path=id=>'PluginStorage\\TopTimesStorage\\history_'+id+'.json';
    const player={RaceState:1,Score:{BestTime:0}};
    const pg={GameTerminals:[{ControlledPlayer:player,GUIPlayer:player}],PrevReplayRecord:null};
    const counts={reads:0,writes:0,positions:0,probes:0,pb:0,sorts:0,average:0,rolling:0,
        builds:0,formatted:0,yields:0,ioInUI:0};
    const data={Ready:true,LatestResult:3,Records:[],RetrieveRecordsNoMedals:()=>counts.pb++};
    const rules=game==='TURBO' ? {DataMgr:data} : {ScoreMgr:{Map_GetRecord:()=>{counts.pb++;return options.pb||0}}};
    const app={CurrentPlayground:pg,Network:{PlayerInfo:{Login:'local',Id:1},TmRaceRules:rules}};
    const ui={pos:{x:0,y:30}, down:false, visible:true, collapsed:false, rows:0, columns:0, clipped:0, start:0};
    const io=()=>{if (windows.length) counts.ioInUI++;};
    const ctx={
        metrics:counts,GetApp:()=>app, Time:{Now:0,Stamp:1,FormatString:()=> '2026-01-01 13:02:03'},
        uint:v=>Math.trunc(v)>>>0,int:v=>v|0,string:String,tostring:String,double:Number,float:Number,
        vec2:(x,y)=>({x,y}),typeOf:v=>Array.isArray(v)?'array':typeof v,get:(v,k)=>v[k]??null,
        Text:{ParseInt:Number,StripFormatCodes:String}, warn:s=>warnings.push(s),
        startnew:fn=>jobs.push(fn),yield:()=>{counts.yields++;options.onYield?.(ctx)},
        IO:{
            FromDataFolder:s=>s, FolderExists:s=>s==='PluginStorage\\TopTimesStorage', CreateFolder:noop,
            IndexFolder:folder=>[...files.keys()].filter(k=>k.endsWith('.json') && k.slice(0,k.lastIndexOf('\\'))===folder),
            FileExists:p=>{io();counts.probes++;return files.has(p)},
            Delete:p=>{io();counts.writes++;files.delete(p)},
            Move:(a,b)=>{io();assert.ok(!files.has(b));files.set(b,files.get(a));files.delete(a)}
        },
        Json:{
            Object:()=>({}),Array:()=>[],Type:{Object:'object',Array:'array',Number:'number',String:'string'},
            FromFile:p=>{io();counts.reads++;if(options.failRead)throw Error('read');return structuredClone(files.get(p))},
            ToFile:(p,v)=>{io();if(options.failWrite)throw Error('write');
                if(p.endsWith('_ui.json')) counts.positions++; else counts.writes++;
                files.set(p,structuredClone(v))}
        },
        UI:{
            WindowFlags:{},TableFlags:{RowBg:64,SizingFixedFit:8192},IsItemHovered:()=>false,SetTooltip:noop,
            IsGameUIVisible:()=>ui.visible,IsOverlayShown:()=>ui.visible, IsMouseDown:()=>ui.down,
            GetWindowPos:()=>({...ui.pos}),SetNextWindowPos:(x,y)=>ui.pos={x,y},
            Begin:name=>{windows.push(name);return !ui.collapsed}, End:()=>assert.ok(windows.pop()),
            BeginTable:(_,n)=>{ui.columns=n;return true},EndTable:noop,TableHeadersRow:noop,
            TableSetupColumn:title=>headers.push(title),TableNextRow:()=>ui.rows++,TableSetColumnIndex:yes,
            Text:s=>text.push(s),TextDisabled:s=>text.push(s),Separator:noop,
            ListClipper:class {
                Begin(n){ui.clipped=n;this.DisplayStart=ui.start;this.DisplayEnd=Math.min(ui.start+6,n)}
                Step(){if(this.done)return false;this.done=true;return this.DisplayStart<this.DisplayEnd}
            }
        }
    };
    vm.runInNewContext(script(game),ctx,{filename:'TopTimes-'+game});
    for(const [key,name] of Object.entries({average:'GetAverage',rolling:'CalculateRollingAverage',builds:'BuildDisplay',formatted:'FormatTime'})){
        const orig=ctx[name]; ctx[name]=(...args)=>{counts[key]++;return orig(...args)};
    }
    if (options.historyOnly) Object.assign(ctx,{S_ShowMainWindow:false,S_ShowHistoryWindow:true,FormatTime:String});
    Object.assign(ctx,options.settings);
    if (!options.deferMain) ctx.Main();
    function frame(ms=16) {
        text.length=0;headers.length=0;ui.rows=ui.clipped=0;
        ctx.Time.Now+=ms;
        ctx.Render();
        assert.equal(windows.length,0,'unbalanced UI');
        assert.equal(counts.ioInUI,0,'file access inside a window');
        return text.filter(s=>s.includes('  |  Session '));
    }
    function flush(){while(jobs.length)jobs.shift()()}
    return {
        ctx,frame,flush,state:ctx.g_State,counts,files,app,pg,player,data,ui,warnings,headers,
        set:(id,v)=>files.set(path(id),v),get:id=>files.get(path(id)), text:()=>text,count:()=>ui.clipped,
        map(id){app[game==='TURBO'?'Challenge':'RootMap']=id?{EdChallengeId:id,MapName:id,AuthorLogin:''}:null;
            player.RaceState=1; return frame()},
        scroll(i){ui.start=i;return frame()},collapse(v){ui.collapsed=v;return frame()},
        change(key,value){ctx[key]=value;ctx.OnSettingsChanged();flush();return frame()},
        debug(key){this.change(key,true);return this.change(key,false)},
        operations:()=>({reads:counts.reads,writes:counts.writes,probes:counts.probes,pb:counts.pb}),
        finish(time){
            player.RaceState=1;frame();
            player.RaceState=2;player.CurCheckpointRaceTime=time;
            let rows=frame();
            if(game==='MP4'){
                player.RaceState=0;pg.PrevReplayRecord=null;frame();
                pg.PrevReplayRecord={Ghosts:[{RaceTime:time,GhostLogin:''}]};rows=frame();
            }
            const after=this.operations();
            frame();assert.deepEqual(this.operations(),after);
            return rows;
        }
    };
}
module.exports=harness;
