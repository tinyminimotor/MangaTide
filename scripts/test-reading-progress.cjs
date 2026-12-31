const { test } = require('node:test');
const assert = require('node:assert/strict');
const { isReader, remember, encodeRecent, decodeRecent, MAX_RECENT } =
  require('../entry/src/main/ets/pages/ReadingProgress.ts');

const rm = (work, chapter) => `https://rouman5.com/books/${work}/${chapter}`;

test('only supported HTTPS reading pages are saved', () => {
  assert.ok(isReader(rm('title-a', 1) + '/?from=shelf#page'));
  assert.ok(isReader('https://www.e-hentai.org/s/token/100-2'));
  assert.ok(isReader('https://exhentai.org/s/token/100-2'));
  for (const url of [rm('title-a', 1).replace('https:', 'http:'),
    'https://rouman5.com.example.org/books/title-a/1', 'https://rouman5.com/read-history',
    'https://e-hentai.org/g/100/token/']) {
    assert.equal(isReader(url), false);
  }
});

test('same chapter reopening does not erase the offset; explicit scroll to top does', () => {
  const page = rm('a', 1);
  let recent = remember([], page, 450, true);
  assert.equal(remember(recent, page + '?x=1', 0, false), recent);
  recent = remember(recent, page.replace('rouman5.com', 'www.rouman5.com'), 0, false);
  assert.equal(recent[0].position, 450);
  recent = remember(recent, page, 0, true);
  assert.equal(recent[0].position, 0);
});

test('new chapter replaces only its own work; gallery page tokens are not work IDs', () => {
  let recent = remember([], rm('a', 1), 110, true);
  recent = remember(recent, rm('b', 1), 220, true);
  recent = remember(recent, rm('a', 2), 0, false);
  recent = remember(recent, 'https://e-hentai.org/s/aaa/100-1', 10, true);
  recent = remember(recent, 'https://exhentai.org/s/bbb/100-1', 20, true);
  recent = remember(recent, 'https://www.e-hentai.org/s/ccc/100-2', 30, true);
  assert.deepEqual(recent.map(({ url, position }) => [url, position]), [
    ['https://www.e-hentai.org/s/ccc/100-2', 30],
    ['https://exhentai.org/s/bbb/100-1', 20], [rm('a', 2), 0], [rm('b', 1), 220],
  ]);
});

test('storage round trip keeps order, is bounded and ignores invalid data', () => {
  let recent = [];
  for (let i = 0; i <= MAX_RECENT; i++) {
    recent = remember(recent, rm(`work-${i}`, 1), i, true);
  }
  assert.equal(recent.length, MAX_RECENT);
  assert.equal(recent[0].url, rm(`work-${MAX_RECENT}`, 1));
  assert.ok(!recent.some(({ url }) => url === rm('work-0', 1)));
  assert.deepEqual(decodeRecent(encodeRecent(recent)), recent);
  assert.deepEqual(decodeRecent(`${rm('a', 1)}\t-1\n${rm('b', 1)}\tInfinity\nnot a url\t1`), []);
});

test('gallery title remains attached to the work; old two-column history stays readable',()=>{
  const old=decodeRecent('https://exhentai.org/s/aaa/100-1\t0');
  const titled=remember(old,old[0].url,0,false,'Sample\tTitle');
  const next=remember(titled,'https://exhentai.org/s/bbb/100-3',0,false);
  assert.equal(decodeRecent(encodeRecent(next))[0].title,'Sample Title');
  assert.equal(remember([],rm('work',1),0,false,'ignored')[0].title,'');
});
