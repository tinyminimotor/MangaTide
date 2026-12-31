import { util } from '@kit.ArkTS';
import { artworkDisk, cacheDigest, pageIndexDisk } from './DiskCache';
import { galleryNext, galleryPageIndex } from './Reader';
import { normalizedPage } from './ReadingProgress';
import { DownloadJob, downloadLimit } from './Downloads';
import { cachedDownloadImage, hasImageBytes } from './RemoteImage';

// A page token identifies the image even when the signed image URL changes. Persist only
// the scoped image key and validated next page, not the temporary image URL.
class PageHint {
  key: string = '';
  next: string = '';
  total: number = 0;
  url: string = '';
}

export class SavedPage {
  next: string = '';
  bytes: ArrayBuffer;
  constructor(next: string, bytes: ArrayBuffer) { this.next = next; this.bytes = bytes; }
}

export class DownloadCache {
  private live: Map<string, PageHint> = new Map();

  clear(): void { this.live.clear(); }

  index(scope: string, proxy: boolean, ref: string, url: string, next: string, total: number): void {
    if (!scope || !ref.startsWith('https://exhentai.org/s/') || galleryPageIndex(ref) < 0 || downloadLimit(0, url)) { return; }
    const key = cacheDigest(`${scope}:${proxy}:page:${normalizedPage(ref)}`);
    if (!key) { return; }
    const hint = new PageHint();
    hint.key = cacheDigest(`${scope}:${proxy}:${url}`);
    hint.next = galleryNext(ref, next) ? normalizedPage(next) : '';
    hint.total = total;
    const data = new util.TextEncoder().encodeInto(JSON.stringify(hint));
    pageIndexDisk.put(key, data.buffer as ArrayBuffer);
    hint.url = url;
    this.live.delete(key); this.live.set(key, hint);
    if (this.live.size > 160) { this.live.delete(this.live.keys().next().value as string); }
  }

  private async lookup(scope: string, proxy: boolean, ref: string, total: number): Promise<PageHint | undefined> {
    if (!scope || !ref || galleryPageIndex(ref) < 0) { return undefined; }
    const key = cacheDigest(`${scope}:${proxy}:page:${normalizedPage(ref)}`);
    let hint = this.live.get(key);
    if (!hint) {
      const raw = await pageIndexDisk.get(key);
      if (!raw) { return undefined; }
      try {
        hint = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(raw))) as PageHint;
        hint.url = '';
      } catch (_) { return undefined; }
    }
    if (typeof hint.key !== 'string' || !/^[a-f0-9]{64}$/.test(hint.key) || (hint.total !== 0 && hint.total !== total) ||
      (galleryPageIndex(ref) + 1 !== total && (typeof hint.next !== 'string' || !hint.next.startsWith('https://exhentai.org/s/') || !galleryNext(ref, hint.next)))) { return undefined; }
    return hint;
  }

  async estimate(job: DownloadJob, scope: string, proxy: boolean, links: string[]): Promise<number> {
    let count = 0;
    let ref = job.next;
    for (let i = job.done; i < job.total && i < job.done + 1024; i++) {
      if (!ref) { ref = links.find((url: string) => galleryPageIndex(url) === i && url.endsWith(`/${job.id.slice(3)}-${i + 1}`)) || ''; }
      if (!ref) { if (!links.length || i > 100) { break; } continue; }
      const hint = await this.lookup(scope, proxy, ref, job.total);
      if (hint && ((hint.url && hasImageBytes(hint.url, proxy, scope)) || await artworkDisk.has(hint.key))) { count++; }
      ref = hint?.next || '';
    }
    return count;
  }

  async read(job: DownloadJob, scope: string, proxy: boolean): Promise<SavedPage | undefined> {
    const hint = await this.lookup(scope, proxy, job.next, job.total);
    if (!hint) { return undefined; }
    const bytes = await cachedDownloadImage(scope, hint.url, proxy, hint.key);
    return bytes ? new SavedPage(hint.next, bytes) : undefined;
  }
}
