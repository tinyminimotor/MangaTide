const {test}=require('node:test');
const assert=require('node:assert/strict');
const {shelfState,shelfRows}=require('../entry/src/main/ets/pages/Shelf.ts');
const base='https://rouman5.com/books/';
const row=(id,time,readLabel='第3話',subtitle='第5话')=>({url:base+id,time,readLabel,subtitle});
test('cloud shelf: ambiguous, unread, caught up, and decimal chapters',()=>{
  for(const [read,latest,state] of [['第3話','第3话','已追平'],['第3話','第3.5话','有更新'],['第3話','第3章','待确认'],
    ['第4话','第3話','待确认'],['第1話 上','第1話 下','待确认'],['','第5话','待确认'],['開始閱讀','最終話','未开始'],['第2話','最終話','待确认']]){
    assert.equal(shelfState({...row('a','',read,latest),resumeUrl:base+'a/1'}),state);
  }
});
test('chapter links must belong to the same work; resume alone is not a chapter number',()=>{
  const item={...row('a','','第1話','最終話'),resumeUrl:base+'a/7',latestUrl:base+'a/7/'};
  assert.equal(shelfState(item),'已追平');item.latestUrl=base+'a/9';assert.equal(shelfState(item),'有更新');
  item.latestUrl=base+'b/9';assert.equal(shelfState(item),'待确认');
});
test('stable sorting by update time and synced history never changes server order or cloud progress',()=>{
  const items=[row('a','2週前'),row('b','2天前'),row('c','30分钟前'),row('d','', '未读'),row('e','2小時前'),row('f','2000/1/1')];
  const saved=JSON.stringify(items),ids=rows=>rows.map(i=>i.url.at(-1)).join('');
  assert.equal(ids(shelfRows(items,'有更新',1,[])),'cebaf');
  assert.equal(ids(shelfRows(items,'全部',1,[])),'cebafd');
  assert.equal(ids(shelfRows(items,'全部',2,[base+'e/7',base+'c',base+'e/1'])),'ecabdf');
  assert.equal(ids(shelfRows(items,'全部',0,[])),'abcdef');assert.equal(JSON.stringify(items),saved);
});
const {shelfChanges,directoryLatest}=require('../entry/src/main/ets/pages/Shelf.ts');
test('baseline ignores existing backlog, new books, time and title changes; detects a real advance',()=>{
  const initial=shelfChanges([row('a','2天前')],[],true);assert.deepEqual(initial.pending,[]);
  const renamed=shelfChanges([row('a','3天前','第3話','第5話 修订'),row('b','刚刚')],initial.records,true);
  assert.deepEqual(renamed.pending,[]);
  const updated=shelfChanges([row('a','刚刚','第3話','第6話')],renamed.records,true);
  assert.deepEqual(updated.pending,[base+'a']);assert.ok(!updated.records.join('').includes('刚刚'));
  const stale=shelfChanges([row('a','','第5話','第5話')],updated.records,true);
  assert.deepEqual(stale,updated);
  const caughtUp=shelfChanges([row('a','','第6話','第6話')],updated.records,true);
  assert.deepEqual(caughtUp.pending,[]);
  assert.deepEqual(shelfChanges([row('a','','第3話','第6話')],caughtUp.records,true).pending,[]);
});
test('disabled alerts advance silently; malformed baselines, missing numbers and different units do not alert',()=>{
  const initial=shelfChanges([row('a','')],['wrong',null],true);
  for(const label of ['最終話','第6章','第6集'])assert.deepEqual(shelfChanges([row('a','','第3話',label)],initial.records,true).pending,[]);
  const items=[row('a','','第3話','第7話')];const silent=shelfChanges(items,initial.records,false);
  assert.deepEqual(silent.pending,[]);assert.deepEqual(shelfChanges(items,silent.records,true).pending,[]);
});
test('same-work directory confirms final chapter only on a unique title match',()=>{
  const book={...row('a','','第3話','最終話 - 完結'),resumeUrl:base+'a/3'};
  const first={title:'最终话-完結',url:base+'a/7'};
  assert.equal(directoryLatest(book,[first]),first.url);
  assert.equal(directoryLatest(book,[first,first]),'');
  assert.equal(directoryLatest(book,[{...first,url:base+'b/7'}]),'');
  assert.equal(directoryLatest(book,[{...first,title:'第3話'}]),'');
  const marks=shelfChanges([{...book,latestUrl:base+'a/6'}],[],true).records;
  assert.deepEqual(shelfChanges([{...book,latestUrl:first.url}],marks,true).pending,[book.url]);
  assert.deepEqual(shelfChanges([{...book,latestUrl:first.url,resumeUrl:first.url}],marks,true).pending,[]);
});
