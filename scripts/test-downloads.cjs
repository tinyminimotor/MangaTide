const {test}=require('node:test');
const assert=require('node:assert/strict');
const {newGalleryJob:newJob,restoreJob,validDownloadStep:step}=require('../entry/src/main/ets/pages/Downloads.ts');
const first='https://exhentai.org/s/abc/42-1', next='https://exhentai.org/s/def/42-2';
test('accept first pages only and deduplicate by gallery',()=>{
  const job=newJob(first+'/', 'Test',2);
  assert.equal(job.id,newJob(first.replace('abc','def'),'Other',2).id);
  assert.equal(job.next,first);
  for(const u of [next,first.replace('exhentai','example'),first+'?x'])assert.equal(newJob(u,'Test',2),undefined);
  for(const n of [0,NaN,10001,2.5])assert.equal(newJob(first,'Test',n),undefined);
});
test('reject skipped, stale and cross-gallery links and total changes; allow final page',()=>{
  const job=newJob(first,'Test',2);
  assert.ok(step(job,first+'/',next,2));
  for(const u of [first,next.replace('42-','43-'),next.replace('-2','-3'),''])assert.ok(!step(job,first,u,2));
  assert.ok(!step(job,first,next,3));job.done=1;job.next=next;
  assert.ok(!step(job,first,next,2)); assert.ok(step(job,next,'',2));
});
test('restart pauses interrupted jobs and rejects inconsistent manifests',()=>{
  const job={...newJob(first,'Test',2),done:1,next,bytes:42,state:'下载中'};
  assert.ok(restoreJob(job));assert.equal(job.state,'已暂停');
  for(const bad of [{bytes:-1},{id:'../42'},{next:first},{done:3},{title:1},{next:null}])assert.ok(!restoreJob({...job,...bad}));
  job.done=2;assert.ok(restoreJob(job));assert.equal(job.state,'已完成');assert.equal(job.next,'');
});
test('library persists pages atomically, supports offline reads and detects missing files',async t=>{
  const fs=require('node:fs'), path=require('node:path');
  const base=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'ms-library-'));
  t.after(()=>fs.rmSync(base,{recursive:true,force:true}));
  const io={OpenMode:{WRITE_ONLY:1,READ_ONLY:0,CREATE:2,TRUNC:4},access:fs.existsSync,mkdir:fs.promises.mkdir,
    readText:p=>fs.promises.readFile(p,'utf8'),listFile:fs.promises.readdir,rename:fs.promises.rename,
    open:(p,mode)=>({fd:fs.openSync(p,mode?'w':'r')}),stat:fs.fstatSync,close:f=>fs.closeSync(f.fd),
    read:(fd,b)=>fs.readSync(fd,new Uint8Array(b)),write:(fd,b)=>fs.writeSync(fd,new Uint8Array(b))};
  const src=fs.readFileSync(path.join(__dirname,'../entry/src/main/ets/pages/Library.ets'),'utf8').replace(/^import .*$/gm,'').replace(/^export /gm,'');
  const {library,readLocalPage}=new Function('fs','util','restoreJob',require('node:module').stripTypeScriptTypes(src)+';return {library,readLocalPage}')(io,{TextEncoder:class{encodeInto(x){return new TextEncoder().encode(x)}}},restoreJob);
  const job=newJob(first,'Test',1);await library.open(base);await library.save(job);
  const data=Uint8Array.from([1,2,3,4]).buffer;
  await library.savePage(job.id,0,data);job.done=1;job.bytes=4;job.next='';await library.save(job);
  const file=library.folder(job.id)+'/0.img';io.write=()=>0;
  await assert.rejects(library.savePage(job.id,0,data));assert.deepEqual(await readLocalPage(file),data);
  await assert.rejects(readLocalPage(library.root+'/../0.img'));
  assert.equal((await library.open(base))[0].state,'已完成');fs.unlinkSync(file);
  const lost=(await library.open(base))[0];assert.equal(lost.state,'失败');assert.equal(lost.next,first);
});
const {DOWNLOAD_BATCH,downloadWarning,downloadLimit}=require('../entry/src/main/ets/pages/Downloads.ts');
test('quota warning distinguishes attempts from balance and detects limit signals',()=>{
  assert.match(downloadWarning(60,49),/再尝试 1 次/);assert.match(downloadWarning(60,50),/再尝试 50 次/);
  assert.ok(downloadLimit(429));assert.ok(downloadLimit(509));assert.ok(downloadLimit(0,'https://example.org/g/509.gif?x'));
  assert.equal(downloadLimit(200,'https://example.org/1509.png'),'');
});
const {normalizedPage}=require('../entry/src/main/ets/pages/ReadingProgress.ts');
function makeWorker(library,fetch,cache=async()=>undefined){
  const source=require('node:fs').readFileSync(require('node:path').join(__dirname,'../entry/src/main/ets/pages/Index.ets'),'utf8');
  const body=source.slice(source.indexOf('  private async runDownload('),source.indexOf('  private pauseDownload('));
  const build=new Function('library','downloadLimit','DOWNLOAD_BATCH','downloadImage','cachedDownloadImage','CatalogPage','normalizedPage',require('node:module').stripTypeScriptTypes(`class Worker {${body}}`)+';return new Worker()');
  const worker=build(library,downloadLimit,DOWNLOAD_BATCH,fetch,cache,class {},normalizedPage);
  return Object.assign(worker,{downloadAttempts:0,downloadEpoch:1,waitDownload:async()=>{},updateDownloads:()=>{},
    downloadCache:{read:async()=>undefined},cacheOnly:new Set(),exScope:'test',proxyOn:false});
}
test('queue pauses before attempt 51 even on retry and never retries 509 or 429',async()=>{
  for(const code of [500,509,429]){
    let calls=0,reason='';const worker=makeWorker({save:async()=>{}},async()=>{calls++;throw Error('Invalid image response '+code)});
    Object.assign(worker,{downloadAttempts:code===500?49:0,downloadEpoch:1,waitDownload:async()=>{},resolveDownload:async()=>({items:[{cover:'x'}]}),stopForLimit:r=>{reason=r}});
    await worker.runDownload(newJob(first,'Test',2),1);assert.equal(calls,1);assert.ok(reason);assert.equal(worker.downloadAttempts,code===500?50:1);
  }
});
test('cache first: offline at batch cap, mixed pages, secondary URL hit',async()=>{
  for(const mode of ['offline','mixed','url']){
    const job=newJob(first,'Test',2),writes=[],requests=[];let fetches=0;
    const worker=makeWorker({save:async()=>{},savePage:async(_,i,b)=>writes.push([i,b.byteLength])},
      async()=>{fetches++;return new ArrayBuffer(2)},async()=>mode==='url'?new ArrayBuffer(2):undefined);
    if(mode==='offline'){worker.cacheOnly.add(job.id);worker.downloadAttempts=50;}
    worker.downloadCache.read=async j=>!j.done||mode==='offline'?{next,bytes:new ArrayBuffer(j.done+1)}:undefined;
    worker.resolveDownload=async j=>{requests.push(j.next);return {items:[{cover:'x'}],next:''}};
    await worker.runDownload(job,1);
    assert.deepEqual(writes,[[0,1],[1,2]]);assert.equal(job.state,'已完成');assert.equal(worker.cacheOnly.size,0);
    assert.deepEqual(requests,mode==='offline'?[]:[next]);assert.equal(fetches,mode==='mixed'?1:0);
    assert.equal(worker.downloadAttempts,mode==='offline'?50:1);
  }
});
test('expired offline plan and cancellation during cache read never fetch or commit',async()=>{
  const job=newJob(first,'Test',2),worker=makeWorker({save:async()=>{}});worker.cacheOnly.add(job.id);
  await assert.rejects(worker.runDownload(job,1),/expired/);
  worker.downloadCache.read=async()=>{worker.downloadEpoch++;return {next,bytes:new ArrayBuffer(1)}};
  await worker.runDownload(job,1);assert.equal(job.done,0);assert.equal(worker.downloadAttempts,0);
});
test('page index is partitioned, survives restart without signed URLs and rejects stale links',async()=>{
  const raw=new Map(),images=new Map(),util={TextEncoder:class{encodeInto(s){return new TextEncoder().encode(s)}},TextDecoder:{create:()=>({decodeToString:b=>new TextDecoder().decode(b)})}};
  const src=require('node:fs').readFileSync(require('node:path').join(__dirname,'../entry/src/main/ets/pages/DownloadCache.ets'),'utf8').replace(/^import .*$/gm,'').replace(/^export /gm,'');
  const deps={util,normalizedPage,downloadLimit,...require('../entry/src/main/ets/pages/Reader.ts'),cacheDigest:s=>require('node:crypto').createHash('sha256').update(s).digest('hex'),pageIndexDisk:{put:(k,b)=>raw.set(k,b),get:k=>raw.get(k)},artworkDisk:{has:k=>images.has(k)},hasImageBytes:()=>false,cachedDownloadImage:async(s,u,p,k)=>images.get(k)};
  const cache=new Function(...Object.keys(deps),require('node:module').stripTypeScriptTypes(src)+';return new DownloadCache()')(...Object.values(deps));
  const job=newJob(first,'Test',2);cache.index('a',false,first,'temporary-url',next,2);cache.clear();
  const [[key,buf]]=[...raw],str=new TextDecoder().decode(buf),hint=JSON.parse(str);assert.ok(!str.includes('temporary-url'));
  assert.equal(await cache.estimate(job,'a',false,[]),0);images.set(hint.key,new ArrayBuffer(8));
  assert.equal(await cache.estimate(job,'a',false,[]),1);assert.equal((await cache.read(job,'a',false)).next,next);
  for(const args of [['b',false],['a',true]])assert.equal(await cache.read(job,...args),undefined);
  for(const value of ['{','null',JSON.stringify({...hint,total:3}),JSON.stringify({...hint,next:next.replace('42-','43-')})]){
    raw.set(key,new TextEncoder().encode(value));assert.equal(await cache.read(job,'a',false),undefined);
  }
});
test('quota plans distinguish IP limits, unknown, exhausted and cache-only',()=>{
  const {ACCOUNT_SCRIPT,quotaLeft,planSummary}=require('../entry/src/main/ets/pages/Account.ts');
  const parse=(text,rows)=>JSON.parse(new Function('location','document','return '+ACCOUNT_SCRIPT)({pathname:'/home.php'}, {querySelectorAll:()=>[{textContent:text,querySelector:()=>true,querySelectorAll:()=>rows.map(([textContent,...nums])=>({textContent,querySelectorAll:()=>nums.map(textContent=>({textContent}))}))}]}));
  const info=parse('Image limits',[['images','998','1,000'],['GP','20']]);assert.equal(info.cost,20);assert.equal(quotaLeft(info),2);
  assert.match(planSummary(10,7,info),/预计联网 3 页.*\n额度可能不足/);info.used=1001;assert.equal(quotaLeft(info),0);
  assert.match(planSummary(10,10,info),/无需联网取图/);assert.equal(quotaLeft({}),-1);
  assert.match(planSummary(10,1,parse('currently using IP-based limits. No restrictions are currently in effect',[])),/按 IP 限制 · 当前未受限/);
});
