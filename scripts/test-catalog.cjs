const { test } = require('node:test');
const assert = require('node:assert/strict');
const { searchUrl, validExTag, sameCatalogUrl, CATALOG_SCRIPT, READER_SCRIPT } = require('../entry/src/main/ets/pages/Catalog.ts');

test('generated ArkWeb extraction script parses as JavaScript', () => {
  assert.doesNotThrow(() => new Function(CATALOG_SCRIPT));
  assert.doesNotThrow(() => new Function(READER_SCRIPT));
});

test('gallery comments preserve full text and only follow the same gallery’s expansion link', () => {
  const location = new URL('https://exhentai.org/g/123/abc/?p=1');
  const nodes = {
    '.c6': { innerText: 'First line\n' + 'x'.repeat(3500) },
    '.c2 > .c3': { textContent: 'Posted on 10 March 2022, 03:49 by: Alice', querySelector: () => ({ textContent: 'Alice' }) },
    '.c2 > .c5.nosel > span': { textContent: '+12' },
  };
  const row = { querySelector: selector => nodes[selector] };
  const document = {
    querySelector: selector => selector === '#gn' ? { textContent: 'Gallery' } : null,
    querySelectorAll: selector => ({
      '#cdiv > .c1': Array(55).fill(row),
      '#cdiv a[href],#chd a[href]': [new URL('https://other.test/g/123/abc/?hc=1'),
        new URL('/g/321/abc/?hc=1', location), new URL('?hc=1', location)],
    })[selector] ?? [],
  };
  const page = JSON.parse(new Function('location', 'document', `return ${CATALOG_SCRIPT}`)(location, document));
  assert.equal(page.comments.length, 55);
  assert.deepEqual(page.comments[0], { body: nodes['.c6'].innerText, author: 'Alice', posted: '10 March 2022, 03:49', score: '+12', parts: [] });
  assert.equal(page.moreComments, 'https://exhentai.org/g/123/abc/?hc=1');
  location.search = '?hc=1';
  assert.equal(JSON.parse(new Function('location', 'document', `return ${CATALOG_SCRIPT}`)(location, document)).moreComments, '');
});

test('ExHentai comment parts keep inline images, HTTP links, and canonical gallery previews', () => {
  const location = new URL('https://exhentai.org/g/123/abc/');
  const image = { tagName: 'IMG', alt: 'sample', getAttribute: name => name === 'src' ? 'https://cdn.example/image.png' : '' };
  const partText = { nodeType: 3, textContent: 'See https://exhentai.org/g/456/def/?p=1#c1, or http://example.test.' };
  const content = { innerText: partText.textContent, childNodes: [partText, image] };
  const row = { querySelector: selector => selector === '.c6' ? content : null };
  const document = { querySelector: () => null, querySelectorAll: selector => selector === '#cdiv > .c1' ? [row] : [] };
  const page = JSON.parse(new Function('location', 'document', `return ${CATALOG_SCRIPT}`)(location, document));
  assert.deepEqual(page.comments[0].parts.filter(p => p.kind !== 'text').map(p => [p.kind, p.url, p.preview || '']), [
    ['gallery', 'https://exhentai.org/g/456/def/?p=1#c1', 'https://exhentai.org/g/456/def/'],
    ['link', 'http://example.test/', ''],
    ['image', 'https://cdn.example/image.png', ''],
  ]);
});

test('ExHentai keeps tag namespaces and emits exact negative terms', () => {
  const url = new URL(searchUrl('ExHentai', ' example ', ['male:glasses'], ['female:glasses', 'other:full color']));
  assert.equal(url.searchParams.get('f_search'), 'example male:"glasses$" -female:"glasses$" -other:"full color$"');
  assert.ok(validExTag('female:glasses'));
  assert.ok(!validExTag('glasses'));
  assert.ok(!validExTag('male:glasses"'));
});

test('Rouman5 uses the source tag names and encodes title as data', () => {
  const tags = new URL(searchUrl('Rouman5', 'not sent', ['戀愛', '冒險'], []));
  assert.equal(decodeURIComponent(tags.pathname), '/tags/戀愛');
  assert.equal(tags.searchParams.get('with'), '冒險');
  const title = new URL(searchUrl('Rouman5', ' a&b ', [], []));
  assert.equal(title.searchParams.get('term'), 'a&b');
});

test('catalog completion only accepts the equivalent route and query', () => {
  const base = 'https://exhentai.org/?f_search=';
  assert.ok(sameCatalogUrl(base + '%61%3a%22#ignored', base + 'a%3A%22'));
  assert.ok(!sameCatalogUrl(base + 'a%26b', base + 'a&b'));
  assert.ok(!sameCatalogUrl(base + 'a', base + 'b'));
  assert.ok(!sameCatalogUrl(base + 'a', 'https://rouman5.com/home'));
});

const { CATEGORIES, ExSearch, sortedTags, tagInput } = require('../entry/src/main/ets/pages/Catalog.ts');

test('all categories default on; Manga and Doujinshi are one of 1023 selectable combinations', () => {
  const opt = new ExSearch();
  const url = () => new URL(searchUrl('ExHentai', '', [], [], opt));
  assert.equal(url().searchParams.get('f_cats'), '0');
  assert.equal(CATEGORIES.length, 10);
  assert.deepEqual(CATEGORIES.slice(1,3), ['Doujinshi','Manga']);
  for (let allowed = 1; allowed <= 1023; allowed++) {
    opt.mask = 1023 ^ allowed;
    assert.equal(Number(url().searchParams.get('f_cats')), 1023 - allowed);
  }
  opt.mask = 1023 ^ 6;
  assert.equal(url().searchParams.get('f_cats'), '1017');
});

test('watched advanced search and favorite folder search have separate parameters', () => {
  const opt = Object.assign(new ExSearch(), { watched: true, minimum:'12', maximum:'100', rating:4, language:'chinese', flags:['f_sto','f_sh','bogus'] });
  const url = () => new URL(searchUrl('ExHentai','title',['male:glasses'],[],opt));
  assert.equal(url().pathname, '/watched');
  assert.deepEqual(Object.fromEntries(url().searchParams), { f_cats:'0', f_search:'title male:"glasses$" language:"chinese$"', f_spf:'12', f_spt:'100', f_srdd:'4', f_sto:'on', f_sh:'on' });
  opt.favorites = true; opt.folder = 0;
  assert.equal(url().pathname, '/favorites.php');
  assert.deepEqual(Object.fromEntries(url().searchParams), { f_search:'title male:"glasses$"', favcat:'0' });
});

test('liked tags move first stably without mutating detail order or merging namespaces', () => {
  const tags = ['language:english','male:glasses','female:glasses','other:full color'];
  assert.deepEqual(sortedTags(tags, ['other:full color','female:glasses']), [tags[2],tags[3],tags[0],tags[1]]);
  assert.equal(tags[0], 'language:english');
  assert.equal(tagInput('title other:full color'), 'other:full color');
  assert.equal(tagInput('title，full color'), 'full color');
  assert.equal(tagInput('title 眼镜'), '眼镜');
});

test('my tags imports only watched, non-hidden tags from the selected set', () => {
  const rows = ['language:english','male:glasses','female:glasses'].map((title,i) => ({ id:`usertag_${i+1}`, querySelector: s => ({
    [`#tagpreview_${i+1}`]:{title}, [`#tagwatch_${i+1}`]:{checked:i!==2}, [`#taghide_${i+1}`]:{checked:i===1}
  })[s] }));
  const doc = {querySelector: () => ({}), querySelectorAll: () => rows};
  const result = JSON.parse(new Function('location','document',`return ${CATALOG_SCRIPT}`)(new URL('https://exhentai.org/mytags'),doc));
  assert.deepEqual(result.tags, ['language:english']);
});

test('Rouman5 reads rendered strip position, never returns raw layers or resets a second time', () => {
  const location = new URL('https://rouman5.com/books/sample/1');
  let style, starts=0;
  const nodes=[-25,480,760].map(bottom=>({src:'https://example.test/raw.jpg',getBoundingClientRect:()=>({bottom}),scrollIntoView:()=>{starts++;}}));
  const doc={addEventListener:()=>{},querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?nodes:[]}),getElementById:()=>style,createElement:()=>({}),head:{appendChild:s=>{style=s;}}};
  const read=()=>JSON.parse(new Function('location','document',`return ${READER_SCRIPT}`)(location,doc));
  assert.equal(read().readerIndex,1);
  assert.equal(read().readerCount,3);
  assert.deepEqual(read().items,[]);
  assert.equal(starts,1);
});

test('ExHentai preserves the explicit HTTPS port and next page',()=>{
  const location=new URL('https://exhentai.org/s/test/23-4');
  const doc={querySelector:s=>s==='#img'?{src:'https://example.test:2096/page.jpg'}:s==='#next'?new URL('/s/abc/23-5',location):null};
  const result=JSON.parse(new Function('location','document',`return ${READER_SCRIPT}`)(location,doc));
  assert.equal(result.items[0].cover,'https://example.test:2096/page.jpg');
  assert.equal(result.next,'https://exhentai.org/s/abc/23-5');
});

function roumanPage(path, lists) {
  const doc={querySelector:s=>s==='main'?doc:null,querySelectorAll:s=>lists[s]||[]};
  return JSON.parse(new Function('location','document',`return ${CATALOG_SCRIPT}`)(new URL(path,'https://rouman5.com'),doc));
}
function bookLink(path, resume, label='作品') {
  const link=new URL(path,'https://rouman5.com');
  const row={matches:()=>true,querySelector:s=>s==='.site-shelf-resume'?resume:null,
    querySelectorAll:s=>s==='dt'?[{textContent:'讀到',nextElementSibling:{textContent:'第3話'}},{textContent:'最新',nextElementSibling:{textContent:'第9話 2天前更新'}}]:[]};
  return Object.assign(link,{closest:()=>row,querySelector:()=>null,textContent:label});
}
test('account shelf beyond 60: separate read/latest/date and reject unrelated resume links',()=>{
  const links=Array.from({length:135},(_,i)=>bookLink('/books/b'+i,bookLink('/books/b'+i+'/3')));
  links[0]=bookLink('/books/a',bookLink('/books/a'));
  links[1]=bookLink('/books/b',bookLink('/books/b1/3'));
  links[2]=bookLink('/books/c',new URL('https://other.test/books/c/3'));
  const {items}=roumanPage('/my-book-shelf?tab=reading',{'a[href^="/books/"]':links});
  assert.equal(items.length,135);
  assert.deepEqual(items.slice(0,3).map(i=>i.resumeUrl),['','','']);
  assert.equal(items[134].resumeUrl,'https://rouman5.com/books/b134/3');
  assert.equal(items[134].readLabel,'第3話');
  assert.equal(items[134].subtitle,'第9話');
  assert.equal(items[134].time,'2天前更新');
});
test('detail: use actual earliest chapter link and do not resume unshelved books',()=>{
  const lists={'a.site-chapter-link[href]':[9,2,10].map(i=>bookLink('/books/b/'+i)),
    '.site-book-actions button':[{textContent:'已在書架'}],'.site-book-actions a':[bookLink('/books/b/9',null,'繼續閱讀')]};
  const page=roumanPage('/books/b',lists);
  assert.equal(page.firstUrl,'https://rouman5.com/books/b/2');
  assert.equal(page.resumeUrl,'https://rouman5.com/books/b/9');
  lists['.site-book-actions button'][0].textContent='加入書架';
  assert.equal(roumanPage('/books/b',lists).resumeUrl,'');
});

const { preloadCount, windowEnd } = require('../entry/src/main/ets/pages/Catalog.ts');

test('reader window includes current page and advances one at a time', () => {
  assert.equal(windowEnd(0,20),20);
  assert.equal(windowEnd(1,20),21);
  assert.equal(windowEnd(150,0),151);
  assert.equal(windowEnd(17,5),22);
  for (const value of [NaN,-2,41,0.3]) assert.equal(preloadCount(value),20);
});

test('strip loads within the selected window without scrolling or including placeholders', () => {
  let start = 0;
  const images = Array.from({length:23}, (_,i)=>({
    complete:true, naturalWidth:720, naturalHeight:800, src:`https://example.test/${i}.jpg`,
    getBoundingClientRect:()=>({bottom:(i-start+1)*800}),
    scrollIntoView:()=>assert.fail('must not scroll on window update'),
  }));
  const doc={getElementById:()=>true,querySelector:()=>({querySelectorAll:s=>s.startsWith('img')?images:[]})};
  const read=msWindow=>JSON.parse(new Function('location','document','window',`return ${READER_SCRIPT}`)(
    new URL('https://rouman5.com/books/sample/1'),doc,{msWindow}));
  assert.equal(read(20).readyCount,20);
  assert.equal(images[19].loading,'eager');
  assert.equal(images[20].loading,undefined);
  start=1;
  assert.equal(read(20).readyCount,20);
  assert.equal(images[20].loading,'eager');
  start=20;
  assert.equal(read(0).readyCount,1);
  assert.equal(images[21].loading,undefined);
  images[21].src='https://example.test/loading.jpg';
  assert.equal(read(20).readyCount,2);
});

test('login gates distinguish signed-out, empty account and unknown response',()=>{
  const status=(url,body)=>{
    const doc={body:{textContent:body,querySelectorAll:()=>[]},querySelector:()=>null,querySelectorAll:()=>[]};
    return JSON.parse(new Function('location','document',`return ${CATALOG_SCRIPT}`)(new URL(url),doc)).status;
  };
  const shelf='https://rouman5.com/my-book-shelf?tab=reading';
  const favorites='https://exhentai.org/favorites.php';
  assert.equal(status(shelf,'請先登入'),'login');
  assert.equal(status(shelf,'書架尚無作品'),'empty');
  assert.equal(status(favorites,'You must be logged in. No favorites'),'login');
  assert.equal(status(favorites,'No favorites'),'empty');
  for(const url of [shelf,favorites]) assert.equal(status(url,'Network unavailable'),'unknown');
});

const { encodeTerms, migrateHistory, decodeFilters } = require('../entry/src/main/ets/pages/Catalog.ts');
test('history migration deduplicates filters and skips blank searches', () => {
  const term = { query: ' name ', tags: ['artist:example'], excluded: ['other:full color'] };
  const records = [JSON.stringify({...term,mask:1017}), JSON.stringify({...term,language:'chinese'}), '{', 'null', '{"rating":3}'];
  assert.deepEqual(migrateHistory(records).map(JSON.parse), [{...term,query:'name'}]);
  assert.equal(encodeTerms(' ', [], []), '');
  assert.deepEqual(migrateHistory(migrateHistory(records)),migrateHistory(records));
});
test('filters survive restarts and apply to other terms without leaking the old query', () => {
  const options = decodeFilters(JSON.stringify({mask:1017,language:'chinese',query:'old',flags:['bad','f_sh']}));
  assert.equal('query' in options,false);
  const restored = decodeFilters(JSON.stringify(options));
  const url = decodeURIComponent(searchUrl('ExHentai','new',[],[],restored));
  assert.match(url,/f_cats=1017.*new.*chinese.*f_sh=on/);
  assert.doesNotMatch(url,/old|bad/);
  assert.equal(decodeFilters('{"mask":1023}').mask,0);
  assert.equal(decodeFilters('null').rating,1);
});
test('shelf separates absolute dates, links and start-reading actions',()=>{
  const a=bookLink('/books/a'),latest={textContent:'最終話 · 2026/12/04',querySelector:()=>new URL('https://rouman5.com/books/a/9')};
  a.closest=()=>({matches:()=>true,querySelector:s=>s==='.site-shelf-resume'?bookLink('/books/a/1'):null,
    querySelectorAll:s=>s==='dt'?[{textContent:'讀到',nextElementSibling:{textContent:'开始阅读'}},{textContent:'最新',nextElementSibling:latest}]:[]});
  const [item]=roumanPage('/my-book-shelf?tab=reading',{'a[href^="/books/"]':[a]}).items;
  assert.equal(item.time,'2026/12/04');assert.equal(item.subtitle,'最終話');assert.equal(item.resumeUrl,'');assert.equal(item.latestUrl,'https://rouman5.com/books/a/9');
});
