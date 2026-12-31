const {test} = require('node:test');
const assert = require('node:assert/strict');
const {CacheEntry, cacheVictims, validSnapshot, imagePayload} = require('../entry/src/main/ets/pages/CachePolicy.ts');
const rows = () => [new CacheEntry('keep', 200, 30), new CacheEntry('a', 120, 5), new CacheEntry('b', 80, 8)];
test('disk eviction uses oldest access and respects both independent limits', () => {
  assert.deepEqual(cacheVictims(rows(), 400, 3, 401, 3), []);
  assert.deepEqual(cacheVictims(rows(), 400, 3, 300, 3), ['a']);
  assert.deepEqual(cacheVictims(rows(), 400, 3, 402, 1), ['a', 'b']);
  assert.deepEqual(cacheVictims(rows(), 400, 3, 215, 2), ['a', 'b']);
});
test('directory snapshots expire after seven days and reject invalid or future timestamps', () => {
  const week = 7 * 86400000;
  assert.equal(validSnapshot(0, week - 1), true);
  assert.equal(validSnapshot(0, week), false);
  assert.equal(validSnapshot(week, 0), false);
  assert.equal(validSnapshot(NaN, 0), false);
});
test('cache rejects empty data and HTML gateways, accepts common cover image signatures', () => {
  const buf = (x) => Uint8Array.from(x).buffer;
  assert.equal(imagePayload(new ArrayBuffer(0)), false);
  assert.equal(imagePayload(new TextEncoder().encode('<html>proxy timeout</html>').buffer), false);
  assert.equal(imagePayload(buf([255,216,255,0,0,0,0,0,0,0,0,0])), true);
  assert.equal(imagePayload(buf([137,80,78,71,0,0,0,0,0,0,0,0])), true);
  assert.equal(imagePayload(new TextEncoder().encode('RIFF....WEBP').buffer), true);
});

// Run the real ArkTS cache queue with a host fileIo adapter. Never use the application sandbox.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { stripTypeScriptTypes } = require('node:module');
const source = fs.readFileSync(path.join(__dirname,'../entry/src/main/ets/pages/DiskCache.ets'),'utf8');
const cacheBody = source.slice(source.indexOf('export class DiskCache'), source.indexOf('const MiB')).replace('export class','class');
const DiskCache = new Function('fileIo','CacheEntry','cacheVictims', stripTypeScriptTypes(cacheBody) + '\nreturn DiskCache;');
function sandbox(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'mangashelf-cache-'));
  const handles = new Map();
  const io = {
    OpenMode: {CREATE:1, WRITE_ONLY:2, TRUNC:4, READ_ONLY:0}, access:fs.existsSync,
    mkdir:fs.promises.mkdir, listFile:fs.promises.readdir, rename:fs.promises.rename, unlink:fs.promises.unlink,
    stat:async p => {const x=await fs.promises.stat(p); return {isFile:()=>x.isFile(),size:x.size,mtime:x.mtimeMs/1000};},
    utimes:(p,ms)=>fs.utimesSync(p,ms/1000,ms/1000),
    open:async (p,mode)=>{const f=await fs.promises.open(p,mode?'w':'r');handles.set(f.fd,f);return f;},
    write:async (fd,b)=>(await handles.get(fd).write(new Uint8Array(b))).bytesWritten,
    read:async (fd,b)=>(await handles.get(fd).read(new Uint8Array(b))).bytesRead,
    close:async f=>{handles.delete(f.fd);await f.close();},
    rmdir:async p=>{assert.equal(p,dir);await fs.promises.rm(dir,{recursive:true});}
  };
  t.after(()=>{fs.rmSync(dir,{recursive:true,force:true});assert.equal(handles.size,0);});
  const Store = DiskCache(io,CacheEntry,cacheVictims);
  return {dir,io,open:()=>{const c=new Store(12,2,10); c.init(dir); return c;}};
}
const a='a'.repeat(64), b='b'.repeat(64), c='c'.repeat(64);
test('cache restarts, isolates distinct keys, rejects bad paths and clears queued writes',async t=>{
  const {open,dir}=sandbox(t); const cache=open();
  await cache.put(a,new ArrayBuffer(8)); await cache.put('../escape',new ArrayBuffer(4));
  assert.deepEqual(fs.readdirSync(dir),[a]);
  const next=open(); assert.equal((await next.get(a)).byteLength,8); assert.equal(await next.get(b),undefined);
  await Promise.all([next.put(b,new ArrayBuffer(4)),next.clear()]);
  assert.equal(await next.get(a),undefined); assert.equal(await open().get(b),undefined);
});
test('failed replacement keeps previous bytes, short reads miss, resized entries count only once',async t=>{
  const {open,io,dir}=sandbox(t); const cache=open();
  await cache.put(a,new ArrayBuffer(8)); const write=io.write; io.write=async()=>0;
  await cache.put(a,new ArrayBuffer(3)); io.write=write;
  assert.equal((await cache.get(a)).byteLength,8);
  await cache.put(a,new ArrayBuffer(2)); await cache.put(b,new ArrayBuffer(10));
  assert.equal((await cache.get(a)).byteLength,2);
  fs.truncateSync(path.join(dir,b),1); assert.equal(await cache.get(b),undefined);
  await cache.put(c,new ArrayBuffer(11)); assert.equal(await cache.get(c),undefined);
});
test('cache evicts oldest after restart and recovers after OS purges its directory',async t=>{
  const {open,dir}=sandbox(t); const cache=open();
  await cache.put(a,new ArrayBuffer(4)); await cache.put(b,new ArrayBuffer(5));
  fs.utimesSync(path.join(dir,b),1,1);
  const next=open(); await next.put(c,new ArrayBuffer(7));
  assert.equal(await next.get(b),undefined); assert.equal((await next.get(a)).byteLength,4);
  fs.rmSync(dir,{recursive:true}); await next.put(c,new ArrayBuffer(3)); await next.put(a,new ArrayBuffer(2));
  assert.equal((await next.get(a)).byteLength,2);
});

const indexSource=fs.readFileSync(path.join(__dirname,'../entry/src/main/ets/pages/Index.ets'),'utf8');
function methods(from,to){return indexSource.slice(indexSource.indexOf('  private '+from+'('),indexSource.indexOf('  private '+to+'('));}
test('verified source partitions persist and rotate before account changes, without exporting credentials',()=>{
  const store=new Map(); let n=0;
  const build=new Function('setImageScope','util','cacheDigest','CatalogPage',stripTypeScriptTypes(`class Scope {${methods('retireCacheScope','restoreSnapshot')}}`)+';return new Scope();');
  function start(){const x=build(()=>{},{generateRandomUUID:()=>String(++n)},v=>v,class {});
    Object.assign(x,{account:()=>x.status,isRm:()=>x.source==='rm',status:'已登录',source:'rm',cacheGeneration:0,proxyOn:false,
      store:{getSync:(k,d)=>store.get(k)??d,putSync:(k,v)=>store.set(k,v),deleteSync:k=>store.delete(k),flush:async()=>{}}});
    x.useSiteCache();return x;}
  const first=start().cacheKey('list');const x=start();assert.equal(x.cacheKey('list'),first);
  const history='https://rouman5.com/read-history', favorites='https://exhentai.org/favorites.php';
  x.favoriteRevision=0;const before=x.cacheKey(favorites);x.favoriteRevision=1;
  assert.notEqual(x.cacheKey(favorites),before);assert.equal(x.cacheKey(history),`${x.cacheScope}:false:${history}`);
  store.set('shelfMarksV1',[x.cacheScope,'a|2|话|2|1']);store.set('rmDirectories',[x.cacheScope,'hint']);
  const restarted=start();assert.deepEqual(restarted.shelfMarks,['a|2|话|2|1']);assert.deepEqual(restarted.directoryHints,['hint']);
  store.set('shelfMarksV1',['other','a|2|话|2|1']);assert.deepEqual(start().shelfMarks,[]);
  x.source='ex';x.useSiteCache();assert.notEqual(x.cacheKey('list'),first);
  x.source='rm';x.retireCacheScope();x.status='待验证';x.useSiteCache();assert.equal(x.cacheKey('list'),'');
  assert.ok(!store.has('shelfMarksV1')&&!store.has('rmDirectories'));
  x.status='已登录';x.useSiteCache();assert.notEqual(x.cacheKey('list'),first);
});
test('only the current foreground opening gets a single retry, never the next page',()=>{
  const timers=[]; const calls=[];
  const build=new Function('setTimeout',stripTypeScriptTypes(`class Worker {${methods('navigateWeb','openComments')}}`)+';return new Worker();');
  const x=build((fn,ms)=>{if(ms===19000)timers.push(fn);return 0;});
  Object.assign(x,{loadId:1,hostOf:()=> 'rouman5.com',catalogController:{loadUrl:t=>calls.push(t)},perf:()=>{},
    cancelCatalog:()=>{x.loadId++;},catalogFailure:()=>{x.busy=false;},reader:'chapter',readerRows:[],phase:'main'});
  x.fetchCatalog('chapter');timers.shift()();timers.shift()();assert.deepEqual(calls,['chapter','chapter']);assert.equal(x.busy,false);
  x.retryingOpening=false;x.fetchCatalog('chapter');x.cancelCatalog();timers.shift()();assert.equal(calls.length,3);
  x.backgroundAt=1;x.fetchCatalog('chapter');timers.shift()();assert.equal(calls.length,4);
  x.backgroundAt=0;x.readerRows=[{}];x.fetchCatalog('next');timers.shift()();assert.equal(calls.length,5);
});
test('late disk fallback preserves old results on network failure but cannot overwrite a later navigation',async()=>{
  const build=new Function(stripTypeScriptTypes(`class Worker {${methods('catalogFailure','retryProbe')}}`)+';return new Worker();');
  const x=build();const old={status:'ok',items:[{}]};const empty={status:'',items:[]};
  Object.assign(x,{phase:'main',catalog:empty,loadId:0,webTarget:'list',cacheGeneration:1,requestCacheGeneration:1,
    perf:()=>{},cancelCatalog:()=>{x.loadId++;},cacheKey:k=>k,restoreSnapshot:async()=>old});
  x.catalogFailure();await Promise.resolve();assert.equal(x.catalog,old);
  x.catalog=empty;x.catalogFailure();x.cancelCatalog();await Promise.resolve();assert.equal(x.catalog,empty);
  x.catalog=old;x.catalogFailure();assert.equal(x.catalog,old);assert.match(x.catalogError,/已保留/);
});
test('ArkWeb omits optional headers on ordinary navigation, refresh uses only no-cache',()=>{
  const worker = new Function(stripTypeScriptTypes(`class Worker {${methods('navigateWeb','fetchCatalog')}}`)+';return new Worker();')();
  const calls=[]; const controller={loadUrl:(...args)=>calls.push(args)};
  worker.navigateWeb(controller,'detail',false); worker.navigateWeb(controller,'list',true);
  assert.deepEqual(calls,[['detail'],['list',[{headerKey:'Cache-Control',headerValue:'no-cache'}]]]);
});
test('alternate artwork host is restricted to unsigned EX thumbnail paths',()=>{
  const {galleryArtworkUrl:map}=require('../entry/src/main/ets/pages/CachePolicy.ts');
  const ref='https://exhentai.org/', url='https://s.exhentai.org/w/a.jpg';
  assert.equal(map(url,ref,false),'https://ehgt.org/w/a.jpg');
  assert.equal(map(ref+'t/1/a.png',ref,false),'https://ehgt.org/t/1/a.png');
  for(const u of [url+'?key=x',url+'#x',ref+'w/../a.jpg',ref+'s/123/1-1','https://example.org/t/a.jpg'])assert.equal(map(u,ref,false),u);
  assert.equal(map(url,ref,true),url);assert.equal(map(url,'',false),url);
});
