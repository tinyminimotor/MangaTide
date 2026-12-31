const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {stripTypeScriptTypes} = require('node:module');
const {chapterEdge,readerRailSide}=require('../entry/src/main/ets/pages/Reader.ts');
const source=readFileSync(join(__dirname,'../entry/src/main/ets/pages/Index.ets'),'utf8');
// Exercise the shipped callbacks with a controllable clock instead of an ArkUI render surface.
const methods=source.slice(source.indexOf('  private settleRail('),source.indexOf('  private startGrip('));
const makeRail=new Function('chapterEdge','readerRailSide','Curve','setTimeout',
  stripTypeScriptTypes(`class TestRail {\n${methods}\n}`)+'\nreturn new TestRail();');
function setup(){
  const queue=[];
  const rail=makeRail(chapterEdge,readerRailSide,{EaseIn:1,EaseOut:2},cb=>queue.push(cb));
  Object.assign(rail,{railMotionId:0,railPreference:'auto',reader:'current',readerPage:1,readerTotal:80,seeking:-1,
    getUIContext:()=>({animateTo:(params,body)=>{body();queue.push(params.onFinish);}})});
  rail.settleRail(false);
  return {rail,change:left=>{rail.gripPending=left?'left':'right';rail.applyGrip();},
    step:()=>queue.shift()(),finish:()=>{while(queue.length)queue.shift()();}};
}
test('grip swaps anchors only at zero opacity and restores hit testing at the destination',()=>{
  const {rail,change,step,finish}=setup();
  for(const left of [true,false]){
    change(left);assert.equal(rail.railLeft,!left);assert.equal(rail.railAlpha,0);assert.equal(rail.railMoving,true);
    step();assert.equal(rail.railLeft,left);assert.equal(rail.railAlpha,0);assert.equal(rail.railShift,left?-9:9);
    finish();assert.equal(rail.railMoving,false);assert.equal(rail.railAlpha,1);assert.equal(rail.railShift,0);
  }
});
test('drag defers grip, reversal and exit invalidate asynchronous animation callbacks',()=>{
  const {rail,change,step,finish}=setup();
  rail.seeking=8;change(true);assert.equal(rail.railMoving,false);assert.equal(rail.gripPending,'left');
  rail.seeking=-1;rail.applyGrip();change(false);finish();assert.equal(rail.railLeft,false);assert.equal(rail.railAlpha,1);
  change(true);step();rail.reader='';rail.settleRail(false);finish();assert.equal(rail.railLeft,false);assert.equal(rail.railMoving,false);
});
test('hidden controls and reduced motion settle without scheduling animation',()=>{
  const {rail,change}=setup();
  rail.readerPage=20;change(true);assert.equal(rail.railLeft,true);assert.equal(rail.railMoving,false);
  rail.readerPage=0;rail.reducedMotion=true;change(false);assert.equal(rail.railLeft,false);assert.equal(rail.railAlpha,1);
});
