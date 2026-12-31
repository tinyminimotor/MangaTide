export const ACCOUNT_HOME = 'https://e-hentai.org/home.php';
export const ACCOUNT_FUNDS = 'https://e-hentai.org/exchange.php?t=gp';
export const ACCOUNT_HATH = 'https://e-hentai.org/hathperks.php';
export const ACCOUNT_FORUM = 'https://forums.e-hentai.org/index.php';
export const ACCOUNT_URLS = [ACCOUNT_HOME, ACCOUNT_FUNDS, ACCOUNT_HATH, ACCOUNT_FORUM];

export class AccountInfo {
  name: string = '';
  used: number = -1;
  limit: number = -1;
  cost: number = -1;
  gp: string = '';
  credits: string = '';
  hath: string = '';
  ip: boolean = false;
  unrestricted: boolean = false;
  available: boolean = false;
}

export function quotaLeft(info: AccountInfo): number {
  if (!Number.isSafeInteger(info.limit) || info.limit <= 0 || !Number.isSafeInteger(info.used) || info.used < 0) { return -1; }
  return Math.max(0, info.limit - info.used);
}

export function quotaLabel(info: AccountInfo): string {
  if (info.ip) { return info.unrestricted ? '按 IP 限制 · 当前未受限' : '按 IP 限制 · 未提供余额'; }
  return info.available ? '站点未提供可用额度数字' : '未读到剩余额度';
}

export function planSummary(pages: number, cached: number, info: AccountInfo): string {
  const left = quotaLeft(info);
  const network = pages - cached;
  const balance = left < 0 ? quotaLabel(info) : `站点剩余 ${left} 点`;
  const estimate = network ? `预计联网 ${network} 页。${info.ip ? '站点未提供具体点数。' : `若按每页 1 点计需 ${network} 点，实际扣点以站点为准。`}` : '预计无需联网取图。缓存失效时会暂停。';
  const warning = network && left >= 0 && left <= network ? '\n额度可能不足，建议稍后下载。' : '';
  return `${balance} · 待保存 ${pages} 页\n预计复用缓存 ${cached} 页，${estimate}${warning}`;
}

// Read only the visible account fields; never return the document, credentials or form data.
export const ACCOUNT_SCRIPT = String.raw`(() => {
  const out = {used:-1,limit:-1,cost:-1,name:'',gp:'',credits:'',hath:'',available:false,ip:false,unrestricted:false};
  const text = n => (n?.textContent || '').replace(/\s+/g,' ').trim();
  const num = n => /^[\d,]+$/.test(text(n)) ? Number(text(n).replaceAll(',','')) : -1;
  if (location.pathname === '/home.php') {
    for (const box of document.querySelectorAll('.stuffbox > .homebox')) {
      const reset = box.querySelector('input[value="Reset Quota"]');
      if (!reset && !/image (limits?|quota)|image points/i.test(text(box))) continue;
      out.available=true;
      out.ip=/currently using IP-based limits/i.test(text(box));
      out.unrestricted=/No restrictions are currently in effect/i.test(text(box));
      if (out.ip) break;
      for (const p of box.querySelectorAll(':scope > p')) {
        const nums=[...p.querySelectorAll('strong')].map(num).filter(v=>v>=0);
        if(nums.length>=2 && /images?|points?|limit|quota/i.test(text(p))) {
          out.used=nums[0]; out.limit=nums[1];
        }
        if(reset && nums.length===1 && /\bGP\b/i.test(text(p))) out.cost=nums[0];
      }
    }
  } else if (location.pathname === '/exchange.php') {
    const balance = id => text(document.querySelector(id)?.parentElement?.nextElementSibling);
    out.gp=balance('#sellform').match(/Available:\s*([\d,.]+k?)/i)?.[1] || balance('#sellform').match(/([\d, .]+k?)\s*(?:GP|Gallery Points?)\b/i)?.[1]?.trim() || '';
    out.credits=balance('#buyform').match(/([\d, .]+k?)\s*Credits\b/i)?.[1]?.trim() || '';
  } else if (location.pathname === '/hathperks.php') {
    out.hath=text(document.body).match(/You currently have ([\d,.]+) Hath/i)?.[1] || '';
  } else if (location.hostname === 'forums.e-hentai.org') {
    out.name=text(document.querySelector('#userlinks a[href*="showuser="],#userlinksguest + div a[href*="showuser="]')).slice(0,60);
  }
  return JSON.stringify(out);
})()`;
