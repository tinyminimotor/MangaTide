const {test}=require('node:test');
const assert=require('node:assert/strict');
const {highlights,blockedRow,preferenceRows,toggleRule}=require('../entry/src/main/ets/pages/TagRules.ts');
const {CATALOG_SCRIPT}=require('../entry/src/main/ets/pages/Catalog.ts');
const a='language:chinese',b='other:full color',c='male:glasses',d='female:glasses';
test('quiet watched tags do not imply a block; explicit likes override quiet, never hidden or blocked',()=>{
  assert.deepEqual(highlights([a,c,d],[a,b,c],[a,b],[c],[d]),[a]);
  assert.deepEqual(highlights([a],[a,b],[],[],[]),[a,b]);
});
test('local block is exact, namespace-aware, reversible and leaves missing metadata visible',()=>{
  const state=toggleRule([],c), rules=new Set(state);
  assert.ok(blockedRow([c.toUpperCase()],rules));
  assert.ok(!blockedRow([d,'male:glasses frame'],rules));assert.ok(!blockedRow([],rules));
  assert.deepEqual(toggleRule(state,c),[]);assert.deepEqual(state,[c]);
});
test('tag lookup accepts Chinese and English and caps results',()=>{
  const names=new Map([[a,'中文'],[b,'全彩'],[c,'眼镜'],[d,'眼镜']]);
  assert.deepEqual(preferenceRows([...names.keys()],'眼镜',names,1),[c]);
  assert.deepEqual(preferenceRows([...names.keys()],' GLASSES ',names,3),[c,d]);
});
function parse(rows){
  const doc={querySelector:()=>({}),querySelectorAll:()=>rows};
  return JSON.parse(new Function('location','document',`return ${CATALOG_SCRIPT}`)(new URL('https://exhentai.org/mytags'),doc));
}
test('site tag readback distinguishes hidden tags from watched, ignores template and normalizes missing namespaces',()=>{
  const rows=[a,b,c,':sample'].map((title,i)=>({id:`usertag_${i}`,querySelector:s=>s.startsWith('#tagpreview')?{title}:{checked:s.startsWith('#tagwatch')||i===2}}));
  const page=parse(rows);assert.equal(page.status,'ok');assert.deepEqual(page.hiddenTags,[c]);assert.deepEqual(page.tags,[b,'temp:sample']);
});
test('partial site form is not a valid empty tag set',()=>{
  assert.equal(parse([{id:'usertag_22',querySelector:()=>null}]).status,'unknown');assert.equal(parse([]).status,'ok');
});
