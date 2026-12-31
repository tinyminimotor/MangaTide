import type { CatalogItem } from './Catalog.ts';
import { ReadingProgress, normalizedPage, workKey, isReader } from './ReadingProgress.ts';

export class HistoryRow {
  source: string = '';
  key: string = '';
  url: string = '';
  title: string = '';
  caption: string = '';
  cover: string = '';
  item?: CatalogItem;
}

// Site order is authoritative. There is no reliable common clock for the two feeds.
export function cloudRows(items: CatalogItem[], hidden: string[]): HistoryRow[] {
  const rows: HistoryRow[] = [];
  const seen = new Set<string>(hidden);
  for (const item of items) {
    if (typeof item.url !== 'string') { continue; }
    const url = normalizedPage(item.url);
    const key = isReader(url) ? workKey(url) : url;
    if (!/^https:\/\/rouman5\.com\/books\/[a-z0-9-]+$/i.test(key) || seen.has(key)) { continue; }
    seen.add(key);
    const row = new HistoryRow();
    row.source = 'Rouman5'; row.key = key; row.item = item;
    const resume = item.resumeUrl || '';
    row.url = isReader(url) ? url : isReader(resume) && workKey(resume) === key ? normalizedPage(resume) : key;
    row.title = item.title || '未命名作品';
    row.cover = item.cover || '';
    const label = item.readLabel || (isReader(row.url) ? '上次阅读章节' : '查看章节目录');
    row.caption = item.time && item.time !== label ? `${label} · ${item.time}` : label;
    rows.push(row);
  }
  return rows;
}

export function galleryRows(recent: ReadingProgress[]): HistoryRow[] {
  const rows: HistoryRow[] = [];
  for (const entry of recent) {
    const url = normalizedPage(entry.url);
    if (!isReader(url) || !url.startsWith('https://exhentai.org/')) { continue; }
    const page = Number(url.split('-').pop());
    if (!Number.isSafeInteger(page) || page <= 0) { continue; }
    const row = new HistoryRow();
    row.source = 'ExHentai'; row.key = workKey(url); row.url = url;
    row.title = entry.title || '画廊 ' + row.key.split('/').pop();
    row.caption = `第 ${page} 页`;
    rows.push(row);
  }
  return rows;
}

export function removeGallery(recent: ReadingProgress[], key: string): ReadingProgress[] {
  return recent.filter((entry: ReadingProgress) => {
    const work = workKey(entry.url);
    return !work.startsWith('exhentai.org/') || (!!key && key !== work);
  });
}
