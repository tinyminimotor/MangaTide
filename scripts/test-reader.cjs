const {test} = require('node:test');
const assert = require('node:assert/strict');
const {completeLayout, galleryPageIndex, galleryNext, GalleryPageCache} = require('../entry/src/main/ets/pages/Reader.ts');
const {PAGE_LAYOUT} = require('../entry/src/main/ets/pages/RoumanLayout.ts');
const {READER_SCRIPT} = require('../entry/src/main/ets/pages/Catalog.ts');
const location = new URL('https://rouman5.com/books/sample/1');
const rects = [[0,40,20,60,0,0,20,60],[0,0,20,40,0,60,20,40]];
const gallery = (page, id=123, host='exhentai.org') => `https://${host}/s/token${page}/${id}-${page}`;
const readerPage = (page) => ({index:page-1, referrer:gallery(page), url:`https://images.example.test/${page}.jpg`});
test('gallery hops must be adjacent and remain in the same gallery and source',()=>{
  assert.equal(galleryPageIndex(gallery(5)+'/'),4);
  assert.equal(galleryPageIndex(gallery(0)),-1);
  assert.equal(galleryPageIndex(location.href),-1);
  assert.equal(galleryNext(gallery(1),gallery(2)),true);
  for(const next of [gallery(1),gallery(3),gallery(2,124),gallery(2,123,'e-hentai.org'),location.href]){
    assert.equal(galleryNext(gallery(1),next),false);
  }
});
test('gallery cache only serves fresh resolutions with resident image bytes',()=>{
  const cache=new GalleryPageCache();
  const page=readerPage(4);
  cache.put(page,'test',gallery(5),true,0);
  assert.equal(cache.take(page.referrer,false,20,()=>true),undefined);
  assert.equal(cache.take(page.referrer+'#note',true,20,url=>url===page.url).next,gallery(5));
  assert.equal(cache.take(page.referrer,true,21,()=>false),undefined);
  assert.equal(cache.take(page.referrer,true,22,()=>true),undefined);
  cache.put(page,'test',gallery(6),true,0);
  assert.equal(cache.take(page.referrer,true,299999,()=>true).next,'');
  assert.equal(cache.take(page.referrer,true,300000,()=>true),undefined);
  cache.put({...page,referrer:location.href},'test','',true,0);
  assert.equal(cache.take(location.href,true,20,()=>true),undefined);
});
test('gallery cache is bounded, supports explicit invalidation and updates recency',()=>{
  const cache=new GalleryPageCache();
  for(let i=1;i<=96;i++){cache.put(readerPage(i),'','',false,0);}
  assert.ok(cache.take(gallery(1),false,0,()=>true));
  cache.put(readerPage(97),'','',false,0);
  assert.equal(cache.take(gallery(2),false,0,()=>true),undefined);
  assert.ok(cache.take(gallery(1),false,0,()=>true));
  cache.remove(gallery(1),false);
  assert.equal(cache.take(gallery(1),false,0,()=>true),undefined);
  cache.clear();
  assert.equal(cache.take(gallery(97),false,0,()=>true),undefined);
});
test('native layouts require exact source and destination coverage',()=>{
  const frame = {width:20,height:100,rects};
  assert.equal(completeLayout(frame),true);
  for(const bands of [[],rects.slice(0,1),rects.slice().reverse(),[rects[0],rects[0]],[[0,0,20,100,0,0,20,99]]]){
    assert.equal(completeLayout({...frame,rects:bands}),false);
  }
  for (let i=0;i<8;i++) {
    const altered = structuredClone(frame); altered.rects[1][i]++;
    assert.equal(completeLayout(altered),false);
  }
});
test('chapter layout adapter forwards draws, exports geometry, and ignores other routes',()=>{
  class Image {}
  let calls=0;
  class Context {drawImage(){calls++;}}
  const ctx=new Context();ctx.canvas={width:20,height:100};
  const window={};
  const init=new Function('window','top','location','CanvasRenderingContext2D','HTMLImageElement',PAGE_LAYOUT);
  init(window,window,new URL('/',location),Context,Image);
  assert.equal(window.msLayouts,undefined);
  init(window,window,location,Context,Image);
  const img=Object.assign(new Image(),{src:'https://example.test/1.jpg',naturalWidth:20});
  for(const r of rects)ctx.drawImage(img,...r);
  assert.equal(calls,2);
  assert.deepEqual(window.msLayouts.get(img.src).rects,rects);
});
test('mixed chapter waits for stable plain pages, never skips gaps or exceeds window',()=>{
  const nodes=Array.from({length:4},(_,i)=>({src:`https://example.test/${i}.jpg`,dataset:{},naturalWidth:20,naturalHeight:100,complete:true,
    getBoundingClientRect:()=>({height:100,bottom:100}),parentElement:{querySelector:()=>null},scrollIntoView(){}}));
  const doc={getElementById:()=>true,querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?nodes:[]})};
  const window={msStart:0,msCurrent:0,msWindow:2,msLayouts:new Map([[nodes[0].src,{width:20,height:100,rects}]])};
  const run=new Function('location','document','window','getComputedStyle',`return ${READER_SCRIPT}`);
  const read=()=>JSON.parse(JSON.parse(run(location,doc,window,()=>({opacity:'1'}))).frames);
  assert.deepEqual(read().map(p=>p.index),[0]);
  nodes[1].dataset.msSince='1';
  assert.deepEqual(read().map(p=>p.index),[0,1]);
  nodes[1].parentElement.querySelector=()=>({});
  assert.deepEqual(read().map(p=>p.index),[0]);
  window.msStart=1;
  assert.deepEqual(read(),[]);
});

test('chapter controls follow real neighboring links, not guessed numbers',()=>{
  const {chapterNeighbor}=require('../entry/src/main/ets/pages/Reader.ts');
  const url=n=>new URL(String(n),location).href;
  const links=[url(9),url(1),url(4),url(7),url(2),'https://rouman5.com/books/other/5','https://example.test/books/sample/3'];
  assert.equal(chapterNeighbor(url(4),links,1),url(7));
  assert.equal(chapterNeighbor(url(4),links,-1),url(2));
  assert.equal(chapterNeighbor(url(9),links,1),'');
  assert.equal(chapterNeighbor(url(1),links,-1),'');
});
test('seek and cache metadata stay bound to the original gallery and host',()=>{
  const {galleryDirectory,pageInGallery}=require('../entry/src/main/ets/pages/Reader.ts');
  const dir='https://exhentai.org/g/123/abc/';
  assert.equal(galleryDirectory(gallery(1),dir+'?p=2'),dir);
  assert.equal(galleryDirectory(gallery(1),dir.replace('123','124')),'');
  assert.equal(galleryDirectory(gallery(1),dir.replace('exhentai','e-hentai')),'');
  assert.equal(pageInGallery(gallery(1),[gallery(3,124),gallery(3,123,'e-hentai.org'),gallery(4)],2),'');
  assert.equal(pageInGallery(gallery(1),[gallery(3)],2),gallery(3));
  const cache=new GalleryPageCache();
  cache.put(readerPage(8),'',gallery(9),false,0,140,dir);
  const entry=cache.take(gallery(8),false,100,()=>true);
  assert.equal(entry.total,140);assert.equal(entry.directory,dir);
});
test('reader DOM distinguishes current page from total and captures intrinsic placeholder',()=>{
  const loc=new URL(gallery(5));
  const doc={querySelector:s=>s==='#img'?{src:'https://example.test/5.jpg',width:800,height:1200}:s.includes('.sn')?{textContent:'5 / 1,200'}:s.includes('/g/')?new URL('/g/123/abc/',loc):null};
  const page=JSON.parse(new Function('location','document',`return ${READER_SCRIPT}`)(loc,doc));
  assert.equal(page.total,1200);assert.equal(page.readerCount,5);
  assert.equal(page.directory,'https://exhentai.org/g/123/abc/');assert.equal(page.imageHeight,1200);
});
test('strip seek uses absolute page numbers even when earlier frames are absent',()=>{
  const nodes=Array.from({length:12},(_,i)=>({src:`https://example.test/${i}.jpg`,dataset:{},naturalWidth:20,naturalHeight:100,complete:true,
    getBoundingClientRect:()=>({height:100,bottom:100}),parentElement:{querySelector:()=>null},scrollIntoView(){}}));
  const doc={getElementById:()=>true,querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?nodes:[]})};
  const window={msStart:10,msCurrent:10,msWindow:1,msLayouts:new Map([[nodes[10].src,{width:20,height:100,rects}]])};
  const run=new Function('location','document','window','getComputedStyle',`return ${READER_SCRIPT}`);
  const page=JSON.parse(run(location,doc,window,()=>({opacity:'1'})));
  assert.equal(page.readerCount,12);assert.deepEqual(JSON.parse(page.frames).map(p=>p.index),[10]);
});

test('detail resume requires the same gallery and source, skips page one and invalid history',()=>{
  const {galleryResume}=require('../entry/src/main/ets/pages/Reader.ts');
  const dir='https://exhentai.org/g/123/abc/';
  assert.equal(galleryResume(dir,[gallery(9,124),gallery(12,123,'e-hentai.org'),gallery(1),location.href]),'');
  assert.equal(galleryResume(dir,[gallery(8,111),gallery(245),gallery(10)]),gallery(245));
  assert.equal(galleryResume('https://rouman5.com/books/sample',[gallery(3)]),'');
});

test('page cache retains only consecutive previous links for this book and host', () => {
  for (const previous of [gallery(4),gallery(3),gallery(4,999),gallery(4,123,'e-hentai.org')]) {
    const cache=new GalleryPageCache();
    cache.put(readerPage(5),'',gallery(6),false,100,10,'',previous);
    assert.equal(cache.take(gallery(5),false,110,()=>true).previous,previous===gallery(4)?previous:'');
  }
});
test('first strip image may warm while its layout is pending, but must not render', () => {
  const node={src:'https://example.test/image.jpg',dataset:{},naturalWidth:20,naturalHeight:100,complete:true,
    getBoundingClientRect:()=>({height:100,bottom:100}),parentElement:{querySelector:()=>null}};
  const doc={getElementById:()=>true,querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?[node]:[]})};
  const win={msStart:0,msCurrent:0,msWindow:1,msLayouts:new Map()};
  const run=new Function('location','document','window',`return ${READER_SCRIPT}`);
  const initial=JSON.parse(run(location,doc,win));
  assert.equal(initial.pendingImage,node.src);
  assert.deepEqual(JSON.parse(initial.frames),[]);
  node.naturalWidth=880;node.naturalHeight=464;
  assert.equal(JSON.parse(run(location,doc,win)).pendingImage,undefined);
});

test('verified strip cache binds the exact bytes, chapter, index and URL',()=>{
  const {StripLayoutCache}=require('../entry/src/main/ets/pages/Reader.ts');
  const cache=new StripLayoutCache(), bytes=new ArrayBuffer(16);
  const page={index:0,url:'https://example.test/image.jpg',referrer:location.href,width:20,height:100,rects:structuredClone(rects)};
  cache.remember(bytes,page,20,100);
  page.rects.length=0;
  assert.deepEqual(cache.lookup(bytes,location.href,0,page.url).rects,rects);
  assert.equal(cache.lookup(bytes.slice(0),location.href,0,page.url),undefined);
  assert.equal(cache.lookup(bytes,location.href,1,page.url),undefined);
  assert.equal(cache.lookup(bytes,location.href,0,page.url+'?changed'),undefined);
  assert.equal(cache.lookup(bytes,new URL('2',location).href,0,page.url),undefined);
  const plain=new ArrayBuffer(12);
  cache.remember(plain,page,20,101);
  assert.equal(cache.lookup(plain,location.href,0,page.url),undefined);
  cache.remember(plain,{...page,rects:[rects[0]]},20,100);
  assert.equal(cache.lookup(plain,location.href,0,page.url),undefined);
  cache.remember(plain,page,20,100);
  assert.deepEqual(cache.lookup(plain,location.href,0,page.url).rects,[]);
});

test('strip paint guard starts on load, resets on replacement and blocks delayed canvas',()=>{
  let clock=10000, listener, canvas=null;
  class Image {}
  class Context { drawImage(){} }
  const node=Object.assign(new Image(),{id:'image_0',src:'https://example.test/first.jpg',complete:true,naturalWidth:20,naturalHeight:100,
    dataset:{},parentElement:{querySelector:()=>canvas},getBoundingClientRect:()=>({height:100,bottom:100})});
  const win={msCurrent:0,msStart:0,msWindow:1};
  const doc={addEventListener:(type,fn)=>{if(type==='load')listener=fn},getElementById:()=>true,
    querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?[node]:[]})};
  const time={now:()=>clock};
  new Function('window','top','location','CanvasRenderingContext2D','HTMLImageElement','document','Date',PAGE_LAYOUT)(win,win,location,Context,Image,doc,time);
  const run=new Function('location','document','window','getComputedStyle','Date',`return ${READER_SCRIPT}`);
  const read=()=>JSON.parse(run(location,doc,win,()=>({opacity:'1'}),time));
  listener({target:node});clock+=1200;
  assert.equal(read().guardMs,1300);
  clock+=1299;assert.deepEqual(JSON.parse(read().frames),[]);
  clock++;canvas={};assert.deepEqual(JSON.parse(read().frames),[]);
  canvas=null;assert.equal(JSON.parse(read().frames).length,1);
  node.src='https://example.test/changed.jpg';assert.equal(read().guardMs,2500);
  node.dataset.msSince='bad';clock+=3000;assert.deepEqual(JSON.parse(read().frames),[]);
  node.naturalWidth=880;node.naturalHeight=464;clock+=3000;
  assert.deepEqual(JSON.parse(read().frames),[]);assert.equal(node.dataset.msLoaded,undefined);
});

const { chapterEdge, readerRailSide } = require('../entry/src/main/ets/pages/Reader.ts');
test('strip controls show in three pages at each edge, including short chapters', () => {
  assert.deepEqual(Array.from({length: 9}, (_, i) => chapterEdge(i, 9)),
    [true, true, true, false, false, false, true, true, true]);
  assert.ok(Array.from({length: 6}, (_, i) => chapterEdge(i, 6)).every(Boolean));
  assert.equal(chapterEdge(0, 0), false);
  assert.equal(chapterEdge(9, 9), false);
});
test('manual rail placement outranks grip and auto defaults right', () => {
  assert.equal(readerRailSide('auto', 'left'), 'left');
  assert.equal(readerRailSide('auto', ''), 'right');
  assert.equal(readerRailSide('right', 'left'), 'right');
  assert.equal(readerRailSide('left', 'right'), 'left');
});
