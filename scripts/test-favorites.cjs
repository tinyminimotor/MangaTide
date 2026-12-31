const {test}=require('node:test');
const assert=require('node:assert/strict');
const {favoritesUrl,popupUrl,favoriteScript,FAVORITE_FORM}=require('../entry/src/main/ets/pages/Favorites.ts');
const {CATALOG_SCRIPT}=require('../entry/src/main/ets/pages/Catalog.ts');
const gallery='https://exhentai.org/g/42/abc/';
const location=new URL(popupUrl(gallery));
function form(current){
  const choices=Array.from({length:10},(_,i)=>({value:String(i),checked:i===current}));
  if(current>=0) choices.push({value:'favdel'});
  return {readyState:'complete',querySelector:()=>({value:'测试 & +\n备注'}),querySelectorAll:()=>choices};
}
test('favorite category zero is not all; popup only accepts canonical EX galleries',()=>{
  assert.equal(new URL(favoritesUrl(0)).search,'?favcat=0');
  assert.equal(favoritesUrl(10),favoritesUrl(-1));
  assert.equal(popupUrl('https://exhentai.org.other/g/42/abc/'),'');
  assert.equal(favoriteScript(gallery,0,10),'false');
  assert.equal(favoriteScript(gallery,0,0),'false');
});
test('favorite parser keeps ten ordered names, comma counts, zero, unknown and excludes aggregate',()=>{
  const folders=Array.from({length:11},(_,i)=>({querySelector:s=>({textContent:s.includes('last')?'F'+i:['1,234','0','?'][i]||'2'})}));
  const document={querySelector:()=>null,querySelectorAll:s=>s==='.nosel > .fp'?folders:[]};
  const page=JSON.parse(new Function('document','location',`return ${CATALOG_SCRIPT}`)(document,new URL(favoritesUrl(-1))));
  assert.equal(page.favoriteFolders.length,10);assert.equal(page.favoriteFolders[9],'F9');
  assert.deepEqual(page.favoriteCounts.slice(0,3),[1234,0,-1]);
});
test('form distinguishes new, saved in folder zero and missing form',()=>{
  const parse=new Function('document',`return ${FAVORITE_FORM}`);
  assert.equal(parse(form(-1)),-1);assert.equal(parse(form(0)),0);assert.equal(parse({...form(4),querySelector:()=>null}),-2);
});
async function run(old,target,observed,actual=old,ok=true){
  const window={},calls=[];
  const fetch=async(url,options)=>{calls.push({url,options});return {ok,text:async()=>''}};
  class Parser {parseFromString(){return {querySelector:s=>s==='#fav'?{textContent:observed<0?'Add to Favorites':'Saved'}:observed<0?null:{getAttribute:()=>`background-position:0px -${2+observed*19}px`}}}}
  const submit=new Function('location','document','window','fetch','DOMParser',`return ${favoriteScript(gallery,old,target)}`);
  submit(location,form(actual),window,fetch,Parser);
  assert.equal(submit(location,form(actual),window,fetch,Parser),false);
  await new Promise(r=>setImmediate(r));
  return {calls,status:window.msFavorite};
}
test('add, move and remove submit once, preserve existing note on move, and verify exact gallery',async()=>{
  for(const [old,target] of [[-1,0],[0,9],[9,-1]]){
    const {calls,status}=await run(old,target,target);
    assert.equal(status,'ok');assert.equal(calls.length,2);assert.equal(calls[1].url,gallery);
    assert.equal(calls[0].options.body.get('favcat'),target<0?'favdel':String(target));
    assert.equal(calls[0].options.body.get('favnote'),target<0?'':'测试 & +\n备注');
  }
});
test('no automatic retry or false confirmation on stale state, HTTP error or mismatched readback',async()=>{
  assert.equal((await run(1,3,3,2)).calls.length,0);
  const failure=await run(1,3,3,1,false);assert.equal(failure.status,'failed');assert.equal(failure.calls.length,1);
  assert.equal((await run(1,3,1)).status,'failed');assert.equal((await run(1,-1,1)).status,'failed');
});
