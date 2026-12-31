export class CacheEntry {
  key: string;
  size: number;
  touched: number;
  constructor(key: string, size: number, touched: number) {
    this.key = key; this.size = size; this.touched = touched;
  }
}

export function cacheVictims(rows: CacheEntry[], bytes: number, count: number,
  byteLimit: number, countLimit: number): string[] {
  const victims: string[] = [];
  for (const entry of rows.sort((a: CacheEntry, b: CacheEntry) => a.touched - b.touched)) {
    if (bytes <= byteLimit && count <= countLimit) { break; }
    victims.push(entry.key);
    bytes -= entry.size;
    count--;
  }
  return victims;
}

export function validSnapshot(saved: number, now: number): boolean {
  return Number.isFinite(saved) && now >= saved && now - saved < 7 * 86400000;
}

export function imagePayload(data: ArrayBuffer): boolean {
  const b = new Uint8Array(data, 0, Math.min(16, data.byteLength));
  if (b.length < 12) { return false; }
  return (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) ||
    (b[0] === 0x89 && b[1] === 80 && b[2] === 78 && b[3] === 71) ||
    (b[0] === 71 && b[1] === 73 && b[2] === 70) ||
    (b[0] === 82 && b[1] === 73 && b[2] === 70 && b[3] === 70 &&
      b[8] === 87 && b[9] === 69 && b[10] === 66 && b[11] === 80) ||
    (b[4] === 102 && b[5] === 116 && b[6] === 121 && b[7] === 112);
}

// Only public thumbnail paths; never rewrite reader pages, comment links or signed URLs.
export function galleryArtworkUrl(url: string, referer: string, full: boolean): string {
  if (full || !/^https:\/\/(?:www\.)?exhentai\.org\//i.test(referer)) { return url; }
  const path = /^https:\/\/(?:s\.)?exhentai\.org(\/[tw]\/[a-z0-9_./-]+)$/i.exec(url)?.[1];
  if (!path || path.includes('..')) { return url; }
  return 'https://ehgt.org' + path;
}
