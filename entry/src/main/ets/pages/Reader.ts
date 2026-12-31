import { isReader, normalizedPage, workKey } from './ReadingProgress.ts';

// Source-neutral page. A plain image needs no layout. Coordinates are in source pixels.
export class ReaderPage {
  revision: number = 0;
  index: number = 0;
  url: string = '';
  referrer: string = '';
  width: number = 0;
  height: number = 0;
  rects: number[][] = [];
}

export function galleryPageIndex(url: string): number {
  if (!isReader(url) || !/^https:\/\/(?:www\.)?(?:exhentai|e-hentai)\.org\//i.test(url)) { return -1; }
  const page = Number(/-(\d+)$/.exec(normalizedPage(url))?.[1]);
  return Number.isSafeInteger(page) && page > 0 ? page - 1 : -1;
}

export function galleryNext(current: string, next: string): boolean {
  const index = galleryPageIndex(current);
  return index >= 0 && galleryPageIndex(next) === index + 1 && workKey(current) === workKey(next);
}

export function chapterNeighbor(current: string, links: string[], direction: number): string {
  if (!isReader(current) || !normalizedPage(current).startsWith('https://rouman5.com/') || Math.abs(direction) !== 1) { return ''; }
  const book = workKey(current);
  const here = Number(normalizedPage(current).split('/').pop());
  let distance = Infinity;
  let result = '';
  for (const link of links) {
    if (!isReader(link) || workKey(link) !== book) { continue; }
    const step = direction * (Number(normalizedPage(link).split('/').pop()) - here);
    if (step > 0 && step < distance) { result = normalizedPage(link); distance = step; }
  }
  return result;
}

export function galleryDirectory(current: string, link: string): string {
  const match = /^https:\/\/(exhentai\.org|e-hentai\.org)\/g\/(\d+)\/([a-z0-9]+)\/?$/i.exec(normalizedPage(link));
  return match && galleryPageIndex(current) >= 0 && `${match[1]}/${match[2]}` === workKey(current) ? normalizedPage(link) + '/' : '';
}

// Match the original site and gallery, including when the saved page is beyond the first thumbnail batch.
export function galleryResume(directory: string, history: string[]): string {
  return history.find((url: string) => galleryPageIndex(url) > 0 && !!galleryDirectory(url, directory)) ?? '';
}

export function pageInGallery(current: string, links: string[], index: number): string {
  if (galleryPageIndex(current) < 0 || index < 0) { return ''; }
  return links.find((url: string) => galleryPageIndex(url) === index && workKey(url) === workKey(current)) ?? '';
}

export class GalleryPageEntry {
  page: ReaderPage = new ReaderPage();
  title: string = '';
  previous: string = '';
  next: string = '';
  expires: number = 0;
  total: number = 0;
  directory: string = '';
}

// Only use a recent resolution together with its encoded image. Never replay Rouman5 chapter visits.
export class GalleryPageCache {
  private entries: Map<string, GalleryPageEntry> = new Map();

  put(page: ReaderPage, title: string, next: string, proxy: boolean, now: number, total: number = 0, directory: string = '', previous: string = ''): void {
    if (galleryPageIndex(page.referrer) < 0 || galleryPageIndex(page.referrer) !== page.index || !page.url) { return; }
    const key = `${proxy}:${normalizedPage(page.referrer)}`;
    const entry = new GalleryPageEntry();
    entry.page = page;
    entry.title = title;
    entry.total = total;
    entry.directory = galleryDirectory(page.referrer, directory);
    entry.previous = galleryNext(previous, page.referrer) ? previous : '';
    entry.next = galleryNext(page.referrer, next) ? next : '';
    entry.expires = now + 5 * 60 * 1000;
    this.entries.delete(key);
    this.entries.set(key, entry);
    if (this.entries.size > 96) { this.entries.delete(this.entries.keys().next().value as string); }
  }

  take(url: string, proxy: boolean, now: number, hasImage: (url: string) => boolean): GalleryPageEntry | undefined {
    const key = `${proxy}:${normalizedPage(url)}`;
    const entry = this.entries.get(key);
    if (!entry) { return undefined; }
    this.entries.delete(key);
    if (entry.expires <= now || !hasImage(entry.page.url)) { return undefined; }
    this.entries.set(key, entry);
    return entry;
  }

  remove(url: string, proxy: boolean): void { this.entries.delete(`${proxy}:${normalizedPage(url)}`); }
  clear(): void { this.entries.clear(); }
}

// Accept only complete, non-overlapping, 1:1 horizontal bands. Never show a partial frame.
export function completeLayout(page: ReaderPage): boolean {
  const w = page.width;
  const h = page.height;
  if (!Number.isInteger(w) || !Number.isInteger(h) || w <= 0 || h <= 0 || w * h > 12000000 ||
    !Array.isArray(page.rects) || !page.rects.length || page.rects.length > 128) { return false; }
  let bottom = 0;
  const starts = new Set<number>();
  for (const r of page.rects) {
    if (!Array.isArray(r) || r.length !== 8 || !r.every((v: number) => Number.isInteger(v)) ||
      r[0] !== 0 || r[4] !== 0 || r[2] !== w || r[6] !== w || r[3] <= 0 || r[3] !== r[7] ||
      r[1] < 0 || r[1] + r[3] > h || r[5] !== bottom || starts.has(r[1])) { return false; }
    starts.add(r[1]);
    bottom += r[7];
  }
  let source = 0;
  for (const r of page.rects.slice().sort((a: number[], b: number[]) => a[1] - b[1])) {
    if (r[1] !== source) { return false; }
    source += r[3];
  }
  return bottom === h;
}

// Entries live only as long as the exact encoded response. A URL alone is not a layout key.
export class StripLayoutCache {
  private frames: WeakMap<ArrayBuffer, ReaderPage> = new WeakMap();

  remember(bytes: ArrayBuffer, page: ReaderPage, width: number, height: number): void {
    if (!isReader(page.referrer) || !page.referrer.startsWith('https://rouman5.com/') ||
      page.width !== width || page.height !== height || width <= 0 || height <= 0 ||
      (page.rects.length && !completeLayout(page))) { return; }
    const copy = new ReaderPage();
    copy.referrer = page.referrer; copy.url = page.url; copy.index = page.index;
    copy.width = width; copy.height = height;
    copy.rects = page.rects.map((band: number[]) => band.slice());
    this.frames.set(bytes, copy);
  }

  lookup(bytes: ArrayBuffer, chapter: string, index: number, url: string): ReaderPage | undefined {
    const page = this.frames.get(bytes);
    return page && page.referrer === chapter && page.index === index && page.url === url ? page : undefined;
  }
}

// Short chapters can stay docked throughout when their edge windows overlap.
export function chapterEdge(index: number, total: number): boolean {
  return total > 0 && index >= 0 && index < total && (index < 3 || index >= total - 3);
}

export function readerRailSide(preference: string, grip: string): string {
  if (preference === 'left' || preference === 'right') { return preference; }
  return grip === 'left' ? 'left' : 'right';
}
