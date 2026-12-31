const {test}=require('node:test');
const assert=require('node:assert/strict');
const {cloudRows,galleryRows,removeGallery}=require('../entry/src/main/ets/pages/History.ts');
const {remember,decodeRecent,encodeRecent}=require('../entry/src/main/ets/pages/ReadingProgress.ts');
const base='https://rouman5.com/books/',gallery='https://exhentai.org/s/abc/';
test('cloud rows keep newest per book in site order and hide whole books, not chapters',()=>{
  const items=[{url:base+'a/7?from=history',title:'A',time:'今天'},{url:base+'a/2'},{url:base+'b/1'}];
  const before=JSON.stringify(items);const rows=cloudRows(items,[]);
  assert.deepEqual(rows.map(r=>r.url),[base+'a/7',base+'b/1']);
  assert.deepEqual(cloudRows(items,[base+'a']).map(r=>r.key),[base+'b']);
  assert.equal(JSON.stringify(items),before);
});
test('directory fallback rejects off-site and unrelated chapter targets',()=>{
  const items=[{url:base+'a',resumeUrl:base+'b/2'},{url:base+'b/',resumeUrl:base+'b/4'},
    {url:base+'c',resumeUrl:gallery+'1-3'},{url:'https://other.test/books/x/4'},{url:base+'d/1/1'}];
  assert.deepEqual(cloudRows(items,[]).map(r=>r.url),[base+'a',base+'b/4',base+'c']);
});
test('gallery history shows real page numbers and deleting one or all leaves other sources alone',()=>{
  let saved=remember([],base+'a/4',0,false);
  saved=remember(saved,gallery+'12-1',0,false,'Book');saved=remember(saved,gallery+'22-9',0,false);
  saved=remember(saved,gallery+'12-14',0,false);
  const rows=galleryRows(saved);assert.equal(rows.length,2);assert.equal(rows[0].title,'Book');assert.equal(rows[0].caption,'第 14 页');
  assert.deepEqual(galleryRows(removeGallery(saved,rows[0].key)),rows.slice(1));
  assert.deepEqual(removeGallery(saved,'').map(r=>r.url),[base+'a/4']);
});
test('expanded local history persists 60 distinct galleries and retains v1 records',()=>{
  let entries=decodeRecent(gallery+'17-2\t0\tOld title');
  for(let n=0;n<59;n++)entries=remember(entries,gallery+(n+100)+'-1',0,false,'Title '+n);
  assert.equal(galleryRows(decodeRecent(encodeRecent(entries))).length,60);
  assert.equal(entries.at(-1).title,'Old title');
});
const source=require('node:fs').readFileSync(require('node:path').join(__dirname,'../entry/src/main/ets/pages/Index.ets'),'utf8');
const {stripTypeScriptTypes}=require('node:module');
function method(from,to){return source.slice(source.indexOf('  private '+from+'('),source.indexOf('  private '+to+'('))}
test('history routing selects the correct signed-in reader, not the current site; no speculative chapter visits',()=>{
  const build=new Function('RM','EX','isReader',stripTypeScriptTypes(`class Worker {${method('openHistory','syncHistory')}}`)+';return new Worker()');
  const w=build({name:'Rouman5'},{name:'ExHentai'},require('../entry/src/main/ets/pages/ReadingProgress.ts').isReader);
  const opened=[];
  Object.assign(w,{source:'Rouman5',tab:3,phase:'main',hiddenBooks:[],rmAccount:'已登录',changeSource:name=>{w.source=name},isRm:()=>w.source==='Rouman5',account:()=>w.status,status:'已登录',useSiteCache:()=>{},startReader:url=>opened.push([w.source,url]),followItem:()=>assert.fail('unexpected detail'),checkAccount:()=>{w.loadId=15}});
  const ex=galleryRows(remember([],gallery+'12-7',0,false))[0],rm=cloudRows([{url:base+'a/4'}],[])[0];
  w.openHistory(ex);w.openHistory(rm);w.manageRecent=true;w.openHistory(ex);w.manageRecent=false;
  w.status='未检查';w.openHistory(ex);assert.equal(w.pendingGalleryLoad,15);assert.equal(w.pendingGallery,ex.url);
  assert.deepEqual(opened,[['ExHentai',ex.url],['Rouman5',rm.url]]);
});
test('clearing local records writes an explicit empty version and does not resurrect the old list',()=>{
  const w=new Function('encodeRecent',stripTypeScriptTypes(`class Worker {${method('persistRecent','commitPendingScroll')}}`)+';return new Worker()')(encodeRecent);
  const state=new Map([['recentReading',gallery+'12-7\t0']]);
  w.store={putSync:(k,v)=>state.set(k,v),deleteSync:k=>state.delete(k),flush:async()=>{}};
  w.recent=[];w.persistRecent();assert.deepEqual(state.get('readingHistoryV2'),['v2']);assert.ok(!state.has('recentReading'));
});

