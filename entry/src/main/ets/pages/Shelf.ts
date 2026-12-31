import type { CatalogItem } from './Catalog.ts';
import { isReader, normalizedPage, workKey } from './ReadingProgress.ts';

export const SHELF_FILTERS: string[] = ['全部', '有更新', '未开始', '已追平', '待确认'];

// A chapter URL is a navigation target, not necessarily a displayed episode number.
export function shelfState(item: CatalogItem): string {
  const read = (item.readLabel || '').trim();
  if (/^(?:開始閱讀|开始阅读|尚未(?:開始|开始)?(?:閱讀|阅读)|未閱讀|未阅读|未讀|未读|未開始|未开始|從未閱讀|从未阅读)$/.test(read)) { return '未开始'; }
  if (item.latestUrl && item.resumeUrl && isReader(item.latestUrl) && isReader(item.resumeUrl) &&
    workKey(item.latestUrl) === normalizedPage(item.url) && workKey(item.resumeUrl) === normalizedPage(item.url)) {
    if (normalizedPage(item.latestUrl) === normalizedPage(item.resumeUrl)) { return '已追平'; }
    if (Number(normalizedPage(item.latestUrl).split('/').pop()) > Number(normalizedPage(item.resumeUrl).split('/').pop())) { return '有更新'; }
    return '待确认';
  }
  const pattern = /^第\s*(\d+(?:\.\d+)?)\s*([話话章集])/;
  const current = pattern.exec(read.replace('話', '话'));
  const latest = pattern.exec((item.subtitle || '').trim().replace('話', '话'));
  if (!current || !latest || current[2] !== latest[2]) { return '待确认'; }
  if (Number(current[1]) < Number(latest[1])) { return '有更新'; }
  if (Number(current[1]) !== Number(latest[1])) { return '待确认'; }
  const a = read.slice(current[0].length).trim();
  const b = item.subtitle.trim().slice(latest[0].length).trim();
  return a === b ? '已追平' : '待确认';
}

function updateAge(label: string, now: number): number {
  if (/刚刚|剛剛/.test(label)) { return 0; }
  const match = /(\d+)\s*(分鐘|分钟|小時|小时|天|週|周|個月|个月|年)\s*前/.exec(label);
  if (match) {
    const minutes = [1, 1, 60, 60, 1440, 10080, 10080, 43200, 43200, 525600];
    const i = ['分鐘', '分钟', '小時', '小时', '天', '週', '周', '個月', '个月', '年'].indexOf(match[2]);
    return Number(match[1]) * minutes[i] * 60000;
  }
  const date = /(\d{4})[-/](\d{1,2})[-/](\d{1,2})(?:[ T](\d{1,2}):(\d{2}))?/.exec(label);
  if (!date) { return Infinity; }
  const stamp = new Date(Number(date[1]), Number(date[2])-1, Number(date[3]), Number(date[4] || 0), Number(date[5] || 0));
  return stamp.getMonth() === Number(date[2])-1 && stamp.getDate() === Number(date[3]) ? now - stamp.getTime() : Infinity;
}

export function shelfRows(items: CatalogItem[], filter: string, order: number, history: string[]): CatalogItem[] {
  const rows = items.filter((item: CatalogItem) => filter === '全部' || shelfState(item) === filter);
  if (!order) { return rows; }
  const ranks = new Map<string, number>();
  if (order === 1) {
    const now = Date.now();
    for (const item of rows) { ranks.set(item.url, updateAge(item.time || '', now)); }
  } else {
    for (const url of history) {
      const key = isReader(url) ? workKey(url) : normalizedPage(url);
      if (!ranks.has(key)) { ranks.set(key, ranks.size); }
    }
  }
  const rank = (url: string): number => ranks.get(order === 1 ? url : normalizedPage(url)) ?? Number.MAX_SAFE_INTEGER;
  return rows.sort((a: CatalogItem, b: CatalogItem) => rank(a.url) - rank(b.url));
}

// Resolve an unnumbered ending only against an already loaded, matching directory.
// An older cached directory must not turn a newly published chapter into "caught up".
export function directoryLatest(item: CatalogItem, chapters: CatalogItem[]): string {
  if (item.latestUrl || !item.subtitle || !chapters.length) { return item.latestUrl || ''; }
  const first = chapters[0];
  if (!isReader(first.url) || workKey(first.url) !== normalizedPage(item.url)) { return ''; }
  const label = (text: string): string => text.trim().replace(/\s+/g, '').replace(/話/g, '话').replace(/終/g, '终');
  const expected = label(item.subtitle);
  if (label(first.title) !== expected || chapters.slice(1).some((row: CatalogItem) => label(row.title) === expected)) { return ''; }
  return normalizedPage(first.url);
}

// Store only work IDs and comparable ordinal high-water marks, never titles or relative dates.
export class ShelfChanges {
  records: string[] = [];
  pending: string[] = [];
}

export function shelfChanges(items: CatalogItem[], before: string[], enabled: boolean): ShelfChanges {
  const result = new ShelfChanges();
  const previous = new Map<string, string[]>();
  for (const line of before) {
    if (typeof line !== 'string' || !/^[a-z0-9-]{1,128}\|\d+\|[话章集-]\|\d+(?:\.\d+)?\|[01]$/i.test(line)) { continue; }
    const fields = line.split('|');
    previous.set(fields[0], fields);
  }
  for (const item of items.slice(0, 1000)) {
    const book = normalizedPage(item.url);
    const id = /^https:\/\/rouman5\.com\/books\/([a-z0-9-]{1,128})$/i.exec(book)?.[1];
    if (!id) { continue; }
    const old = previous.get(id);
    const link = item.latestUrl && isReader(item.latestUrl) && workKey(item.latestUrl) === book ?
      Number(normalizedPage(item.latestUrl).split('/').pop()) : 0;
    const label = /^第\s*(\d+(?:\.\d+)?)\s*([话章集])/.exec((item.subtitle || '').trim().replace('話', '话'));
    const unit = label?.[2] || old?.[2] || '-';
    const lastLink = Number(old?.[1] || 0);
    const lastNumber = unit === old?.[2] ? Number(old[3]) : 0;
    const chapter = Number(label?.[1] || 0);
    const advanced = link && lastLink ? link > lastLink : !!lastNumber && chapter > lastNumber;
    const stale = link && lastLink ? link < lastLink : !!chapter && chapter < lastNumber;
    const pending = enabled && (old?.[4] === '1' || advanced) && (stale || shelfState(item) !== '已追平');
    if (pending) { result.pending.push(book); }
    result.records.push(`${id}|${Math.max(lastLink, link)}|${unit}|${Math.max(lastNumber, chapter)}|${pending ? 1 : 0}`);
  }
  return result;
}
