export class CatalogItem {
  favoriteIndex: number = -1;
  title: string = '';
  url: string = '';
  cover: string = '';
  cropX: number = 0;
  cropY: number = 0;
  cropW: number = 0;
  cropH: number = 0;
  readLabel: string = '';
  latestUrl: string = '';
  resumeUrl: string = '';
  subtitle: string = '';
  time: string = '';
  group: string = '';
  tags: string[] = [];
  pageCount: string = '';
  referrer: string = '';
}

export class GalleryField { label: string = ''; value: string = ''; }
export class CommentPart { kind: string = ''; text: string = ''; url: string = ''; preview: string = ''; }
export class GalleryComment {
  body: string = '';
  author: string = '';
  posted: string = '';
  score: string = '';
  parts: CommentPart[] = [];
}

export class CatalogPage {
  hiddenTags: string[] = [];
  favoriteIndex: number = -1;
  favoriteFolders: string[] = [];
  favoriteCounts: number[] = [];
  location: string = '';
  status: string = '';
  items: CatalogItem[] = [];
  title: string = '';
  cover: string = '';
  summary: string = '';
  tags: string[] = [];
  next: string = '';
  comments: GalleryComment[] = [];
  moreComments: string = '';
  resumeUrl: string = '';
  firstUrl: string = '';
  shelfAction: string = '';
  previous: string = '';
  total: number = 0;
  directory: string = '';
  imageWidth: number = 0;
  imageHeight: number = 0;
  chapters: string[] = [];
  readerCount: number = 0;
  readerIndex: number = 0;
  frames: string = '';
  pendingImage: string = '';
  pendingReady: boolean = false;
  guardMs: number = 0;
  networkMs: number = 0;
  domMs: number = 0;
  parseMs: number = 0;
  readyCount: number = 0;
  fields: GalleryField[] = [];
  rating: string = '';
  ratingCount: string = '';
}

// The current page counts toward the window. Zero disables speculative loading.
export function preloadCount(value: number): number {
  return Number.isInteger(value) && value >= 0 && value <= 40 ? value : 20;
}

export function windowEnd(current: number, count: number): number {
  return current + Math.max(1, preloadCount(count));
}

export function sameCatalogUrl(left: string, right: string): boolean {
  // Compare the same route/query, allowing only equivalent percent-escape spellings.
  const normalize = (value: string): string => value.split('#')[0]
    .replace(/%[\da-f]{2}/gi, (escaped: string) => {
      const character = String.fromCharCode(parseInt(escaped.slice(1), 16));
      return /^[A-Za-z0-9._~-]$/.test(character) ? character : escaped.toUpperCase();
    });
  return normalize(left) === normalize(right);
}

export const CATEGORIES: string[] = ['Misc', 'Doujinshi', 'Manga', 'Artist CG', 'Game CG', 'Image Set', 'Cosplay', 'Asian Porn', 'Non-H', 'Western'];

export class ExSearch {
  mask: number = 0;
  watched: boolean = false;
  favorites: boolean = false;
  folder: number = -1;
  minimum: string = '';
  maximum: string = '';
  rating: number = 1;
  language: string = '';
  flags: string[] = [];
}

export const EX_FLAGS: string[] = ['f_sto', 'f_sh', 'f_sfl', 'f_sfu', 'f_sft'];
export const EX_LANGS: string[] = ['', 'chinese', 'japanese', 'english', 'korean', 'french', 'spanish', 'german', 'russian'];

export function tagInput(query: string): string {
  // An explicit namespace may have a multiword value. A comma separates title from a bare multiword tag.
  const chunk = query.split(/[,，]/).pop()?.trim() ?? '';
  return chunk.match(/(?:^|\s)([a-z]+:[^:]+)$/i)?.[1] ?? (chunk === query.trim() ? (chunk.split(/\s+/).pop() ?? '') : chunk);
}

export function sortedTags(tags: string[], likes: string[]): string[] {
  const unique = Array.from(new Set(tags.filter(validExTag)));
  const liked = new Set(likes);
  return unique.filter((tag: string) => liked.has(tag)).concat(unique.filter((tag: string) => !liked.has(tag)));
}

export function searchUrl(source: string, title: string, tags: string[], exclude: string[], options: ExSearch = new ExSearch()): string {
  if (source === 'Rouman5') {
    if (tags.length > 0) {
      const first = encodeURIComponent(tags[0]);
      const rest = tags.slice(1).map((tag: string) => encodeURIComponent(tag)).join('%2C');
      return `https://rouman5.com/tags/${first}${rest ? '?with=' + rest : ''}`;
    }
    return `https://rouman5.com/search?term=${encodeURIComponent(title.trim())}`;
  }
  const tokens: string[] = [];
  if (title.trim()) { tokens.push(title.trim()); }
  for (const tag of tags) { tokens.push(exactTag(tag)); }
  for (const tag of exclude) { tokens.push('-' + exactTag(tag)); }
  if (options.favorites) {
    const folder = Number.isInteger(options.folder) && options.folder >= 0 && options.folder <= 9 ? '&favcat=' + options.folder : '';
    return 'https://exhentai.org/favorites.php?f_search=' + encodeURIComponent(tokens.join(' ')) + folder;
  }
  // A set bit excludes the corresponding category.
  const params: string[] = ['f_cats=' + (options.mask & 1023)];
  if (options.language && EX_LANGS.includes(options.language)) { tokens.push(exactTag('language:' + options.language)); }
  if (tokens.length) { params.push('f_search=' + encodeURIComponent(tokens.join(' '))); }
  if (/^[1-9]\d{0,4}$/.test(options.minimum)) { params.push('f_spf=' + options.minimum); }
  if (/^[1-9]\d{0,4}$/.test(options.maximum) && Number(options.maximum) >= Number(options.minimum)) { params.push('f_spt=' + options.maximum); }
  if ([2, 3, 4, 5].includes(options.rating)) { params.push('f_srdd=' + options.rating); }
  for (const flag of EX_FLAGS) { if (options.flags.includes(flag)) { params.push(flag + '=on'); } }
  return 'https://exhentai.org/' + (options.watched ? 'watched' : '') + '?' + params.join('&');
}

function exactTag(tag: string): string {
  const at = tag.indexOf(':');
  return `${tag.substring(0, at)}:"${tag.substring(at + 1)}$"`;
}

export function validExTag(tag: string): boolean {
  return /^(female|male|mixed|other|language|artist|group|parody|character|cosplayer|reclass|location|temp):[a-z0-9][a-z0-9 .&'!()\-]{0,100}$/i.test(tag);
}

// Runs in the same ArkWeb profile as the official login. Return display fields only.
export const CATALOG_SCRIPT = String.raw`(() => {
  const rm = /(^|\.)rouman5\.com$/.test(location.hostname);
  const path = location.pathname;
  const out = {favoriteIndex:-1,favoriteFolders:[],favoriteCounts:[],location:location.href, status:'unknown', items:[], title:'', cover:'', summary:'', tags:[], next:'', comments:[], moreComments:'', shelfAction:'', previous:'', readerCount:0, fields:[], rating:'', ratingCount:''};
  const text = el => (el?.textContent || '').replace(/\s+/g,' ').trim();
  const url = el => el?.href || '';
  const https = value => { try { const u=new URL(value,location.href); return u.protocol==='https:' && !u.username && !u.password ? u.href : ''; } catch { return ''; } };
  const img = el => { const raw=el?.getAttribute('data-src') || el?.currentSrc || el?.getAttribute('src'); return raw ? https(raw) : ''; };
  const background = el => { const raw=el?.style.backgroundImage.match(/url\(["']?([^"')]+)/)?.[1]; return raw ? https(raw) : ''; };
  const page = document.querySelector('main') || document.body;
  const chapterFor = (book, link) => link?.origin===location.origin && chapter.test(link.pathname) &&
    link.pathname.startsWith(book.replace(/\/$/,'')+'/') ? link.origin+link.pathname.replace(/\/$/,'') : '';
  const list = (root, selectors, pattern, group, limit = 60) => {
    const seen = new Set();
    for (const a of root.querySelectorAll(selectors)) {
      if (a.origin !== location.origin || !pattern.test(a.pathname) || seen.has(a.pathname)) continue;
      const row = a.closest('tr,.gl1t,.site-shelf-row,article,li') || a;
      const image = row.querySelector('.glthumb img,.gl1c img,.gl1m img,.gl3e img,.site-shelf-cover img') || row.querySelector('img');
      const pageNumber = /^\/s\/[a-z0-9]+\/\d+-(\d+)\/?$/i.exec(a.pathname)?.[1];
      const sprite = pageNumber ? a.querySelector('[style*="url("]') : undefined;
      const t = pageNumber ? '第 ' + pageNumber + ' 页' : text(row.querySelector('h3')) || text(row.querySelector('.glink,.site-shelf-title')) || text(a.querySelector('span')) || text(a) || image?.alt;
      if (!t) continue;
      const field = pattern => [...row.querySelectorAll('dt')].find(dt=>pattern.test(text(dt)))?.nextElementSibling;
      const updated=field(/更新/);
      const time = row.querySelector('time,[datetime],.site-shelf-time,.site-shelf-updated') || updated;
      const progress=field(/讀到|读到/);
      const latest=field(/最新/) || field(/^(?:章節|話數)/) || (row.matches('.site-shelf-row') ? [...row.querySelectorAll('dd')].find(dd=>dd!==updated && dd!==progress && /第\s*[\d.]+\s*[話话集章]/.test(text(dd))) : null);
      const cover=pageNumber ? img(a.querySelector('img')) || background(sprite) : img(image);
      const offset=pos=>Math.max(0,-(parseInt(pos,10)||0));
      const subtitle=text(latest || row.querySelector('.site-comic-chapter,.site-shelf-chapter'));
      const relative=subtitle.match(/\s*[（(]?((?:\d+\s*(?:分鐘|分钟|小時|小时|天|週|周|個月|个月|年)\s*前|剛剛|刚刚|\d{4}[-/]\d{1,2}[-/]\d{1,2}(?:[ T]\d{1,2}:\d{2})?)\s*(?:更新)?)\s*[）)]?\s*$/);
      const embeddedTime=relative?.[1]?.trim() || '';
      const tags=rm ? [...row.querySelectorAll('a[href^="/tags/"]')].map(text) : [...row.querySelectorAll('.gt[title],.gtl[title],.gtu[title],.gtw[title]')].map(n=>n.title.trim().toLowerCase().replace(/^:/,'temp:'));
      const metadata=rm || pageNumber ? [] : [...row.querySelectorAll('.gl4c > div,.gl3e > div,.gl5t > div > div,.gl2m [id],.gl2c [id]')].map(text);
      const posted=metadata.find(value=>/^\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}$/.test(value)) || '';
      const count=metadata.find(value=>/^[\d,]+\s+pages?$/i.test(value))?.split(/\s+/)[0] || '';
      const readLabel=rm ? text(progress).slice(0,120) : '';
      const latestUrl=rm && work.test(a.pathname) ? chapterFor(a.pathname,latest?.querySelector?.('a[href]')) : '';
      const resumeUrl=rm && work.test(a.pathname) && !/^(?:開始閱讀|开始阅读|未讀|未读|尚未閱讀|尚未阅读|未阅读|未閱讀)$/.test(readLabel) ? chapterFor(a.pathname,row.querySelector('.site-shelf-resume')) : '';
      const color=rm || pageNumber ? '' : row.querySelector('[id][style*="border-color"]')?.getAttribute('style')?.match(/border-color:\s*#([\da-f]{3})\b/i)?.[1]?.toLowerCase();
      const favoriteIndex=['000','f00','fa0','dd0','080','9f4','4bf','00f','508','e8e'].indexOf(color);
      out.items.push({favoriteIndex,resumeUrl,readLabel,latestUrl,title:t.slice(0,240),url:a.href,cover,subtitle:(relative ? subtitle.slice(0,relative.index).trim().replace(/\s*[·|：:-]\s*$/u,'') : subtitle).slice(0,240),time:embeddedTime || text(time) || time?.getAttribute('datetime') || posted,tags:[...new Set(tags.filter(Boolean))].slice(0,100),pageCount:count,referrer:location.href,group,cropX:offset(sprite?.style.backgroundPositionX),cropY:offset(sprite?.style.backgroundPositionY),cropW:parseInt(sprite?.style.width,10)||0,cropH:parseInt(sprite?.style.height,10)||0});
      seen.add(a.pathname);
      if (seen.size >= limit) break;
    }
  };
  const work = /^\/books\/[a-z0-9-]+\/?$/i;
  const chapter = /^\/books\/[a-z0-9-]+\/\d+\/?$/i;
  const gallery = /^\/g\/\d+\/[a-z0-9]+\/?$/i;
  const exPage = /^\/s\/[a-z0-9]+\/\d+-\d+\/?$/i;
  if (rm && path.startsWith('/auth/')) out.status='login';
  else if (rm) {
    if (path === '/home') {
      for (const h of page.querySelectorAll('.site-section-heading')) {
        const name = text(h.querySelector('h1,h2'));
        const group = /此刻|熱門推薦/.test(name) ? 'hot' : name === '本週熱門' ? 'week' : name === '最近更新' ? 'updated' : name === '今日最佳' ? 'best' : name === '一口氣讀完' ? 'done' : '';
        if (group && h.parentElement) list(h.parentElement,'a.site-comic[href]',work,group,12);
      }
      if (out.items.length) out.status='ok';
    } else if (work.test(path)) {
      const info=page.querySelector('.site-book-overview');
      out.title=text(info?.querySelector('h1'));
      out.cover=img(info?.querySelector('.site-detail-cover'));
      out.summary=[...page.querySelectorAll('.site-book-data dd,.site-book-synopsis')].map(text).filter(Boolean).join(' · ').slice(0,1000);
      const shelf=[...page.querySelectorAll('.site-book-actions button')].find(b=>/書架/.test(text(b)));
      out.shelfAction=/放入書架|加入書架/.test(text(shelf)) ? 'add' : /書架/.test(text(shelf)) ? 'saved' : '';
      list(page,'a.site-chapter-link[href]',chapter,'',1000);
      out.items=out.items.filter(item=>chapterFor(path,new URL(item.url)));
      const number=item=>Number(new URL(item.url).pathname.split('/').filter(Boolean).pop());
      out.items.sort((a,b)=>number(b)-number(a));
      out.firstUrl=out.items.at(-1)?.url || '';
      const resume=[...page.querySelectorAll('.site-book-actions a')].find(a=>/繼續|继续/.test(text(a)));
      out.resumeUrl=chapterFor(path,resume);
      if(out.shelfAction!=='saved')out.resumeUrl='';
      if (out.title) out.status='ok';
    } else if (path === '/my-book-shelf' || path === '/read-history') {
      list(page,'a[href^="/books/"]',path === '/read-history' ? chapter : work,'',1000);
      if (!out.items.length && path === '/read-history') list(page,'a[href^="/books/"]',work,'');
      if (/請先登入|尚未登入/.test(text(page)) || (!out.items.length && /登入後/.test(text(page)))) out.status='login';
      else if (out.items.length) out.status='ok';
      else if (/尚無|沒有|空空/.test(text(page))) out.status='empty';
    } else if (path === '/books' || path === '/search' || path.startsWith('/tags/')) {
      list(page,'a[href^="/books/"]',work,'');
      if (out.items.length) out.status='ok';
      else if (/找不到|沒有符合|沒有搜尋|無符合|沒有找到|查無|尚無/.test(text(page))) out.status='empty';
      else if (path === '/search' && !location.search && page.querySelector('form[action="/search"]')) out.status='empty';
    }
    const tags = [...page.querySelectorAll('a[href^="/tags/"]')].map(a=>{try{return decodeURIComponent(a.pathname.split('/')[2] || '');}catch{return '';}});
    out.tags=[...new Set(tags.filter(Boolean))].slice(0,150);
    out.next=url([...page.querySelectorAll('.site-pagination a')].find(a=>/下一頁/.test(text(a))));
  } else if (path === '/mytags') {
    if (document.querySelector('#tagset_outer,[id^="usertag_"]')) {
      out.hiddenTags=[];
      let complete=true;
      for(const row of document.querySelectorAll('[id^="usertag_"]')) {
        const id=row.id.slice(8);
        if(!/^\d+$/.test(id) || id==='0') continue;
        const name=row.querySelector('#tagpreview_'+id)?.title?.trim().toLowerCase() || '';
        const watch=row.querySelector('#tagwatch_'+id), hide=row.querySelector('#taghide_'+id);
        if(!name || !watch || !hide) {complete=false; continue;}
        const tag=name.includes(':') ? name.replace(/^:/,'temp:') : 'temp:'+name;
        if(hide.checked) out.hiddenTags.push(tag);
        else if(watch.checked) out.tags.push(tag);
      }
      if(complete && (out.tags.length || out.hiddenTags.length || document.querySelector('#usertags_outer'))) out.status='ok';
    }
  } else if (gallery.test(path)) {
    const offset=document.querySelector('#fav > .i')?.getAttribute('style')?.match(/background-position:\s*0(?:px)?\s+-(\d+)px/i);
    const index=(Number(offset?.[1])-2)/19;
    if(Number.isInteger(index) && index>=0 && index<10) out.favoriteIndex=index;
    out.title=text(document.querySelector('#gn')) || text(document.querySelector('#gj'));
    out.cover=img(document.querySelector('#gd1 img'));
    if (!out.cover) out.cover=background(document.querySelector('#gd1 [style*="url("]'));
    const labels={'Posted':'发布','Parent':'上级画廊','Visible':'可见性','Language':'语言','File Size':'文件大小','Length':'总页数','Favorited':'收藏次数'};
    const values={'None':'无','Yes':'可见','No':'不可见','Chinese':'中文','Japanese':'日语','English':'英语','Korean':'韩语','French':'法语','Spanish':'西班牙语','German':'德语','Russian':'俄语','Portuguese':'葡萄牙语','Thai':'泰语','Vietnamese':'越南语','Other':'其他'};
    out.fields=[...document.querySelectorAll('#gdd tr')].flatMap(row=>{
      const key=text(row.querySelector('.gdt1')).replace(/:$/,'');
      const value=text(row.querySelector('.gdt2'));
      return labels[key] && value ? [{label:labels[key],value:(values[value] || value.replace(/^([A-Za-z]+)(\s+TR)$/,(_,lang)=> (values[lang] || lang)+'（翻译）')).replace(/\s+pages?$/i,' 页').replace(/\s+times?$/i,' 次').replace(/^Never$/,'暂无')}] : [];
    });
    out.rating=text(document.querySelector('#rating_label')).match(/\d+(?:\.\d+)?/)?.[0] || '';
    out.ratingCount=text(document.querySelector('#rating_count'));
    out.tags=[...document.querySelectorAll('#taglist a[id^="ta_"]')].map(a=>a.id.substring(3).replaceAll('_',' ').toLowerCase().replace(/^:/,'temp:')).slice(0,180);
    list(document,'#gdt a[href],.gdtm a[href],.gdtl a[href]',exPage,'',100);
    out.next=url(document.querySelector('.ptt td.ptds + td a'));
    out.comments=[...document.querySelectorAll('#cdiv > .c1')].flatMap(row=>{
      const content=row.querySelector('.c6');
      const body=(content?.innerText || content?.textContent || '').trim();
      if (!body && !content?.querySelector('img')) return [];
      const header=row.querySelector('.c2 > .c3');
      const parts=[];
      const link=(raw,label)=>{
        let u;
        try { u=new URL(raw,location.href); } catch {}
        if(!u || !/^https?:$/.test(u.protocol) || u.username || u.password) { if(label) parts.push({kind:'text',text:label,url:''}); return; }
        const isGallery=/^(exhentai\.org|e-hentai\.org)$/.test(u.host) && gallery.test(u.pathname);
        parts.push({kind:isGallery ? 'gallery' : 'link',text:label || u.href,url:u.href,preview:isGallery ? 'https://'+u.host+u.pathname : ''});
      };
      const visit=n=>{
        if(n.nodeType===3){
          const value=n.textContent || '';
          let cursor=0;
          for(const m of value.matchAll(/https?:\/\/[^\s<>]+/ig)){
            const u=m[0].replace(/[.,;!?\)\]，。]+$/u,'');
            if(m.index>cursor) parts.push({kind:'text',text:value.slice(cursor,m.index),url:''});
            link(u,u); cursor=m.index+u.length;
          }
          if(cursor<value.length) parts.push({kind:'text',text:value.slice(cursor),url:''});
        }else if(n.tagName==='IMG'){
          const u=img(n); if(u) parts.push({kind:'image',text:n.alt || '',url:u});
        }else if(n.tagName==='A' && !n.querySelector('img')){
          if(n.href) link(n.href,n.textContent?.trim());
        }else if(n.tagName==='BR') parts.push({kind:'text',text:'\n',url:''});
        else if(!/^(SCRIPT|STYLE|IFRAME)$/.test(n.tagName || '')) for(const c of n.childNodes || []) visit(c);
      };
      if(content?.childNodes?.length) visit(content);
      const merged=[];
      for(const part of parts){const last=merged[merged.length-1];if(part.kind==='text' && last?.kind==='text') last.text+=part.text;else merged.push(part);}
      return [{body,parts:merged,author:text(header?.querySelector('a')),posted:text(header).match(/Posted on (.*?)(?: by:|$)/i)?.[1] || '',score:text(row.querySelector('.c2 > .c5.nosel > span'))}];
    });
    const show=[...document.querySelectorAll('#cdiv a[href],#chd a[href]')].find(a=>
      a.origin===location.origin && a.pathname===path && new URL(a.href).searchParams.get('hc')==='1' &&
      new URLSearchParams(location.search).get('hc')!=='1');
    out.moreComments=url(show);
    if (!out.items.length) {
      const first=[...document.querySelectorAll('a[href]')].find(a=>a.origin===location.origin && exPage.test(a.pathname));
      if (first) out.items.push({title:'开始阅读',url:first.href,cover:'',subtitle:'',time:'',group:''});
    }
    if (out.title) out.status='ok';
  } else {
    if(path==='/favorites.php') {
      const folders=[...document.querySelectorAll('.nosel > .fp')].slice(0,10);
      if(folders.length===10) {
        out.favoriteFolders=folders.map(f=>text(f.querySelector('div:last-child')).slice(0,100));
        out.favoriteCounts=folders.map(f=>{const n=text(f.querySelector('div:first-child')).replace(/,/g,'');return /^\d+$/.test(n)?Number(n):-1;});
      }
    }
    list(document,'.itg a[href],.gl1t a[href]',gallery,'',100);
    if (path === '/favorites.php' && /login to|log in to|not logged in|must be logged in/i.test(text(document.body))) out.status='login';
    else if (out.items.length) out.status='ok';
    else if (path === '/favorites.php' && document.querySelector('#favsel,.fp,.fps')) out.status='empty';
    else if (/no hits found|no unfiltered results|no favorites/i.test(text(document.body))) out.status='empty';
    else if (/login to|log in to|not logged in/i.test(text(document.body))) out.status='login';
    const next=document.querySelector('#dnext,#unext');
    if (next && next.getAttribute('href') !== '#') out.next=url(next);
  }
  return JSON.stringify(out);
})()`;
export const READER_SCRIPT = String.raw`(() => {
  const rm = location.hostname === 'rouman5.com';
  const out={location:location.href,status:'unknown',items:[],title:'',previous:'',next:'',readerCount:0};
  const imageUrl = img => {
    const raw=img?.currentSrc || img?.src || '';
    if (!raw.startsWith('https://')) return '';
    const u=new URL(raw);
    return /(?:^|\/)loading\.[a-z]+$/i.test(u.pathname) ? '' : u.href;
  };
  const nextLink = el => el?.origin===location.origin ? el.href : '';
  if(rm){
    // A chapter can mix plain pages and composed pages. Only emit ready page descriptions.
    const root=document.querySelector('.site-reader-canvas');
    const nodes=root ? [...root.querySelectorAll('img[id^="image_"]')] : [];
    if(nodes.length){
      const restore=()=>{
        for(const layer of root.querySelectorAll('[data-ms-warm]')){
          layer.removeAttribute('data-ms-warm');
          layer.style.removeProperty('--ms-offset');
        }
      };
      restore();
      if(!document.getElementById('ms-strip')){
        const style=document.createElement('style');
        style.id='ms-strip';
        style.textContent='html,body{margin:0!important;padding:0!important;background:#111720!important}'+
          'body *:has(.site-reader-canvas){margin:0!important;padding:0!important;max-width:none!important;width:100%!important}'+
          'body *:not(:has(.site-reader-canvas)):not(.site-reader-canvas):not(.site-reader-canvas *){display:none!important}'+
          '[data-ms-warm]{translate:0 var(--ms-offset)!important;opacity:0!important;pointer-events:none!important}'+
          '.site-reader-canvas{margin:0 auto!important;padding:0!important;gap:0!important;width:100%!important}';
        document.head.appendChild(style);
        document.addEventListener('scroll',restore,{passive:true,capture:true});
        nodes[0].scrollIntoView({block:'start'});
      }
      out.readerCount=nodes.length;
      if(typeof window==='undefined'|| (!window.msStart && !window.msChapterRead)){
        if(typeof window!=='undefined')window.msChapterRead=true;
        out.chapters=Array.from(document.querySelectorAll?.('a[href*="/books/"]')||[],a=>a.href).filter(Boolean).slice(0,2000);
      }
      const index=nodes.findIndex(n=>n.getBoundingClientRect().bottom>1);
      out.readerIndex=index<0 ? nodes.length-1 : index;
      const count=typeof window==='undefined' ? 1 : Math.min(40,Math.max(1,Number(window.msWindow)||1));
      if(typeof window!=='undefined' && Number.isInteger(window.msCurrent) && nodes[window.msCurrent]){
        const target=window.msStart<window.msCurrent+count ? nodes[window.msStart] : null;
        if(target && out.readerIndex!==window.msStart)target.scrollIntoView({block:'start'});
        out.readerIndex=window.msCurrent;
      }
      const batch=nodes.slice(out.readerIndex,out.readerIndex+count);
      // The official lazy loader observes intersection, not just img.loading. Give up to
      // three distant placeholders a short offscreen render pass without moving the scroll position.
      const now=Date.now(), paintGuard=2500;
      let queued=0;
      out.readyCount=0;
      for(const n of batch){
        if(n.loading!=='eager') n.loading='eager';
        const placeholder=!imageUrl(n) || (n.naturalWidth===880 && n.naturalHeight===464);
        if(n.complete && n.naturalWidth>0 && !placeholder){
          out.readyCount++;
          if(typeof window!=='undefined' && n.dataset && window.msLayouts &&
            (n.dataset.msLoaded!==imageUrl(n) || !(Number(n.dataset.msSince)>0) || Number(n.dataset.msSince)>now)){
            n.dataset.msLoaded=imageUrl(n); n.dataset.msSince=String(now);
          }
          continue;
        }
        if(n.dataset && n.dataset.msLoaded){delete n.dataset.msLoaded;delete n.dataset.msSince;}
        if(!placeholder || queued>=3 || count<2 || !n.parentElement || n.parentElement===root) continue;
        const layer=n.parentElement;
        const rect=layer.getBoundingClientRect();
        if(rect.top<innerHeight*1.1 || Number(layer.dataset.msRetry)>now)continue;
        layer.dataset.msRetry=String(now+4000);
        layer.dataset.msWarm='1';
        layer.style.setProperty('--ms-offset',Math.round(innerHeight/2-rect.top)+'px');
        queued++;
      }
      if(queued) setTimeout(restore,300);
      out.title=document.title;
      if(typeof window!=='undefined' && window.msLayouts && window.msStart>=0){
        const frames=[];
        for(let i=window.msStart;i<Math.min(nodes.length,out.readerIndex+count,window.msStart+8);i++){
          const n=nodes[i],url=imageUrl(n);
          if(!url || (n.naturalWidth===880 && n.naturalHeight===464))break;
          const ready=!!(n.complete && n.naturalWidth && n.dataset?.msLoaded===url && Number(n.dataset.msSince)>0);
          const remaining=ready ? Math.max(0,paintGuard-(now-Number(n.dataset.msSince))) : 0;
          if(i===window.msStart){
            out.pendingImage=url;out.pendingReady=ready;out.guardMs=remaining;
          }
          const frame=window.msLayouts.get(url);
          if(!frame){
            // Some pages are ordinary images. Wait for the site's async paint before deciding.
            if(!ready || remaining ||
              n.parentElement.querySelector('canvas') || getComputedStyle(n).opacity!=='1' || !n.getBoundingClientRect().height)break;
            frames.push({index:i,url,referrer:location.href,width:n.naturalWidth,height:n.naturalHeight,rects:[]});
            continue;
          }
          frames.push({index:i,url,referrer:location.href,width:frame.width,height:frame.height,rects:frame.rects});
        }
        out.frames=JSON.stringify(frames);
      }
      out.status='ok';
    }
  }else{
    const n=document.querySelector('#img');
    const cover=imageUrl(n);
    const number=Number(location.pathname.match(/-(\d+)\/?$/)?.[1])||1;
    out.title=document.title;
    out.readerCount=number;
    const total=Number(document.querySelector('#i2 .sn, .sn')?.textContent?.replace(/,/g,'').match(/\d+\s*\/\s*(\d+)/)?.[1]);
    out.total=Number.isSafeInteger(total)&&total>=number ? total : 0;
    out.directory=nextLink(document.querySelector('a[href*="/g/"]'));
    if(n?.width>0 && n.height>0){out.imageWidth=n.width;out.imageHeight=n.height;}
    if(cover){out.status='ok';out.items=[{title:'第 '+number+' 页',cover,url:String(number-1)}];}
    out.previous=nextLink(document.querySelector('#prev'));
    out.next=nextLink(document.querySelector('#next'));
  }
  return JSON.stringify(out);
})()`;

export class SearchTerms {
  query: string = '';
  tags: string[] = [];
  excluded: string[] = [];
}

export function encodeTerms(query: string, tags: string[], excluded: string[]): string {
  const v = new SearchTerms();
  v.query = typeof query === 'string' ? query.trim() : '';
  if (Array.isArray(tags)) { v.tags = Array.from(new Set(tags.filter((t: string) => typeof t === 'string' && validExTag(t)))); }
  if (Array.isArray(excluded)) { v.excluded = Array.from(new Set(excluded.filter((t: string) => typeof t === 'string' && validExTag(t)))); }
  return v.query || v.tags.length || v.excluded.length ? JSON.stringify(v) : '';
}

export function migrateHistory(records: string[]): string[] {
  const result = new Set<string>();
  for (const record of records) {
    try {
      const v = JSON.parse(record) as SearchTerms;
      const key = encodeTerms(v.query, v.tags, v.excluded);
      if (key) { result.add(key); }
    } catch (_) { continue; }
  }
  return Array.from(result);
}

export function decodeFilters(raw: string): ExSearch {
  const out = new ExSearch();
  try {
    const v = JSON.parse(raw) as ExSearch;
    if (Number.isInteger(v.mask) && v.mask >= 0 && v.mask < 1023) { out.mask = v.mask; }
    out.favorites = v.favorites === true;
    out.watched = !out.favorites && v.watched === true;
    if (Number.isInteger(v.folder) && v.folder >= 0 && v.folder <= 9) { out.folder = v.folder; }
    if ([2,3,4,5].includes(v.rating)) { out.rating = v.rating; }
    if (EX_LANGS.includes(v.language)) { out.language = v.language; }
    if (Array.isArray(v.flags)) { out.flags = EX_FLAGS.filter((flag: string) => v.flags.includes(flag)); }
    if (typeof v.minimum === 'string' && /^[1-9][0-9]{0,4}$/.test(v.minimum)) { out.minimum = v.minimum; }
    if (typeof v.maximum === 'string' && /^[1-9][0-9]{0,4}$/.test(v.maximum) && Number(v.maximum) >= Number(out.minimum)) { out.maximum = v.maximum; }
  } catch (_) { return new ExSearch(); }
  return out;
}
