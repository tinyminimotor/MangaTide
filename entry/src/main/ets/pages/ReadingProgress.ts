export const MAX_RECENT = 60;

export class ReadingProgress {
  url: string;
  position: number;
  title: string = '';

  constructor(url: string, position: number) {
    this.url = url;
    this.position = position;
  }
}

export function readingUrl(url: string): string {
  return url.split(/[?#]/)[0].replace(/\/$/, '');
}

export function normalizedPage(url: string): string {
  const page = readingUrl(url);
  const authority = /^https:\/\/[^/]+/i.exec(page)?.[0];
  if (!authority) {
    return page;
  }
  return authority.toLowerCase().replace(/^https:\/\/www\./, 'https://') + page.substring(authority.length);
}

export function isReader(url: string): boolean {
  const page = readingUrl(url);
  return /^https:\/\/(www\.)?rouman5\.com\/books\/[a-z0-9-]+\/\d+$/i.test(page) ||
    /^https:\/\/(www\.)?(e-hentai\.org|exhentai\.org)\/s\/[a-z0-9]+\/\d+-\d+$/i.test(page);
}

export function workKey(url: string): string {
  const page = normalizedPage(url);
  if (page.startsWith('https://rouman5.com/')) {
    return page.substring(0, page.lastIndexOf('/'));
  }
  const parts = page.split('/');
  return `${parts[2]}/${parts[5].split('-')[0]}`;
}

export function remember(recent: ReadingProgress[], url: string, position: number,
  observedScroll: boolean, title: string = ''): ReadingProgress[] {
  const page = readingUrl(url);
  if (!isReader(page) || page.length > 512 || !Number.isFinite(position) || position < 0) {
    return recent;
  }
  const key = workKey(page);
  const existing = recent.find((item: ReadingProgress) => workKey(item.url) === key);
  // Page-load and history events report no scroll, so reopening the same page must not erase its offset.
  const offset = !observedScroll && existing && normalizedPage(existing.url) === normalizedPage(page)
    ? existing.position : position;
  const label = key.startsWith('https://rouman5.com/') ? '' : (title || existing?.title || '').replace(/[\r\n\t]+/g, ' ').slice(0, 160);
  if (recent.length > 0 && recent[0].url === page && recent[0].position === offset && recent[0].title === label) {
    return recent;
  }
  const next: ReadingProgress[] = [new ReadingProgress(page, offset)];
  next[0].title = label;
  for (const item of recent) {
    if (workKey(item.url) !== key && next.length < MAX_RECENT) {
      next.push(item);
    }
  }
  return next;
}

export function encodeRecent(recent: ReadingProgress[]): string {
  return recent.map((item: ReadingProgress) => `${item.url}\t${item.position}` + (item.title ? `\t${item.title}` : "")).join('\n');
}

export function decodeRecent(value: string): ReadingProgress[] {
  let recent: ReadingProgress[] = [];
  for (const line of value.split('\n').slice(0, MAX_RECENT).reverse()) {
    const parts = line.split('\t');
    if ((parts.length === 2 || parts.length === 3) && parts[1].length > 0) {
      recent = remember(recent, parts[0], Number(parts[1]), true, parts[2] || '');
    }
  }
  return recent;
}
