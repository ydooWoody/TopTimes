const fs = require('node:fs'), vm = require('node:vm'), assert = require('node:assert/strict');
const root = process.argv[2] || require('node:path').join(__dirname, '../plugin');
const source = fs.readFileSync(root + '/src/History.as','utf8').replaceAll('\r','');
const body = name => source.split(name + '(')[1].split('\n}')[0].split('{').slice(1).join('{');
const code = ('function LoadHistory(mapUid){' + body('Json::Value LoadHistory') +
    '\n}\nfunction append(mapUid,time,sessionId,runIndex,sourceTag){' + body('void AppendHistoryEntry') + '\n}')
    .replace(/Json::Value |string /g,'let ').replaceAll('::','.')
    .replaceAll(' is null',' === null').replaceAll('.Add(','.push(')
    .replace(/(fileRoot|root)\.HasKey\("history"\)/g,'Object.hasOwn($1,"history")')
    .replace('fileRoot.GetType()', 'typeOf(fileRoot)').replace('root["history"].GetType()', 'typeOf(root.history)');
let stored, writes;
const empty = () => '';
const ctx = {Json:{Object:()=>({}), Array:()=>[], FromFile:()=>structuredClone(stored),
    Type:{Object:'object',Array:'array'}},typeOf:v=>Array.isArray(v)?'array':typeof v,
    IO:{FileExists:()=>stored!==undefined},Time:{Stamp:123},GetHistoryPath:()=> 'map.json',
    SaveHistory:(_,r)=>{stored=structuredClone(r);writes++},warn:empty,Log:empty,FormatTime:String,
    GetCurrentMapName:empty,GetCurrentMapAuthor:empty,StripManiaFormatting:empty,GetCurrentTitleId:empty};
vm.runInNewContext(code,ctx);
for(const history of [undefined,[],[{time:111}]]){
    stored={times:[100,200],extra:7}; writes=0;
    if(history)stored.history=history;
    ctx.append('test',200,1,2,'finish');
    assert.equal(writes,1);assert.deepEqual(stored.times,[100,200]);assert.equal(stored.extra,7);
    assert.deepEqual(stored.history.slice(0,-1),history||[]);assert.equal(stored.history.at(-1).time,200);
}
for(const invalid of [null,[],{history:'broken'}]){
    stored=invalid;writes=0;ctx.append('test',200,1,2,'finish');assert.equal(writes,0);
}
console.log('PASS first and subsequent history writes, invalid document checks');
