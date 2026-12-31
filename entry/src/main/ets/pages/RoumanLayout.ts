export const PAGE_LAYOUT = String.raw`(() => {
  if(window!==top || location.hostname!=='rouman5.com' || !/^\/books\/[a-z0-9-]+\/\d+\/?$/i.test(location.pathname))return;
  if(window.msLayouts || typeof WeakRef!=='function')return;
  // Keep only geometry, never canvas contents or strong references to offscreen surfaces.
  const draw=CanvasRenderingContext2D.prototype.drawImage;
  const layouts=new Map();
  window.msLayouts=layouts;
  // Count the existing paint guard from the actual image load, not the next poll.
  if(typeof document!=='undefined')document.addEventListener('load',event=>{
    const img=event.target;
    if(!(img instanceof HTMLImageElement) || !img.id.startsWith('image_') || !img.complete ||
      !img.naturalWidth || (img.naturalWidth===880 && img.naturalHeight===464))return;
    img.dataset.msLoaded=img.currentSrc || img.src;
    img.dataset.msSince=String(Date.now());
  },true);
  CanvasRenderingContext2D.prototype.drawImage=function(img,...args){
    const result=draw.call(this,img,...args);
    if(img instanceof HTMLImageElement && args.length===8 && img.naturalWidth>0){
      const src=img.currentSrc || img.src;
      let frame=layouts.get(src);
      if(!frame || frame.owner.deref()!==this.canvas){
        frame={owner:new WeakRef(this.canvas),width:this.canvas.width,height:this.canvas.height,rects:[]};
        layouts.set(src,frame);
      }
      if(frame.rects.length<=128)frame.rects.push(args);
    }
    return result;
  };
})()`;
