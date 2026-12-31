export const FAVORITE_COLORS: string[] = ['#858B96','#D85055','#DA832C','#C6A522','#258646','#86C647','#26A7AD','#437BD8','#9859C9','#DA5998'];

export function favoritesUrl(id: number): string {
  return 'https://exhentai.org/favorites.php' + (Number.isInteger(id) && id >= 0 && id < 10 ? '?favcat=' + id : '');
}

export function popupUrl(gallery: string): string {
  const match = /^https:\/\/exhentai\.org\/g\/(\d+)\/([a-z0-9]+)\/?(?:[?#].*)?$/i.exec(gallery);
  return match ? `https://exhentai.org/gallerypopups.php?gid=${match[1]}&t=${match[2]}&act=addfav` : '';
}

// The note stays inside the site document. Never retry a POST, even on a timeout.
export function favoriteScript(url: string, previous: number, target: number): string {
  if (!popupUrl(url) || ![previous,target].every((id: number) => Number.isInteger(id) && id >= -1 && id < 10) || previous === target) { return 'false'; }
  return String.raw`(() => {
    if(location.href!==${JSON.stringify(popupUrl(url))} || window.msFavorite) return false;
    const target=${target}, previous=${previous};
    const note=document.querySelector('textarea[name="favnote"]');
    const choices=[...document.querySelectorAll('input[name="favcat"]')];
    if(!note || !choices.some(c=>c.value===(target<0?'favdel':String(target))) ||
      (previous>=0 && !choices.some(c=>c.checked && c.value===String(previous))) ||
      (previous<0 && choices.some(c=>c.value==='favdel'))) return false;
    window.msFavorite='pending';
    const body=new URLSearchParams({favcat:target<0?'favdel':String(target),favnote:target<0?'':note.value,
      apply:previous<0?'Add to Favorites':'Apply Changes',update:'1'});
    (async()=>{
      const request=async (url,options)=>{
        const response=await fetch(url,{cache:'no-store',mode:'same-origin',redirect:'error',...options});
        if(!response.ok) throw Error();
        return response;
      };
      await request(location.href,{method:'POST',body});
      const result=await request(${JSON.stringify(url.split('?')[0].split('#')[0])},{});
      const doc=new DOMParser().parseFromString(await result.text(),'text/html');
      const offset=doc.querySelector('#fav > .i')?.getAttribute('style')?.match(/background-position:\s*0(?:px)?\s+-(\d+)px/i);
      const confirmed=target<0 ? /add to favorites/i.test(doc.querySelector('#fav')?.textContent||'') : offset && +offset[1]===2+19*target;
      window.msFavorite=confirmed?'ok':'failed';
    })().catch(()=>{window.msFavorite='failed'});
    return true;
  })()`;
}

// Only report form readiness and current category to ArkUI, not the note or gallery data.
export const FAVORITE_FORM = String.raw`(() => {
  if(document.readyState==='loading') return -3;
  const choices=[...document.querySelectorAll('input[name="favcat"]')];
  if(!document.querySelector('textarea[name="favnote"]') || !Array.from({length:10},(_,i)=>String(i)).every(v=>choices.some(c=>c.value===v))) return -2;
  if(!choices.some(c=>c.value==='favdel')) return -1;
  const selected=choices.find(c=>c.checked && /^\d$/.test(c.value));
  return selected ? Number(selected.value) : -2;
})()`;
