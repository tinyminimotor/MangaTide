import { galleryNext, galleryPageIndex } from './Reader.ts';
import { normalizedPage } from './ReadingProgress.ts';

export const DOWNLOAD_BATCH = 50;

export function downloadWarning(remaining: number, used: number): string {
  const budget = used >= DOWNLOAD_BATCH ? DOWNLOAD_BATCH : DOWNLOAD_BATCH - used;
  return `${remaining} 页可能消耗图片额度，可能影响在线阅读。\n\n本批队列最多再尝试 ${budget} 次（含重试），到限自动暂停。次数不是账号余额。`;
}

export function downloadLimit(status: number, url: string = ''): string {
  if (status === 509 || /\/509\.(?:gif|png|jpe?g|webp)(?:[?#]|$)/i.test(url)) { return '站点提示图片额度已达上限，请等额度恢复后再继续'; }
  return status === 429 ? '站点请求过于频繁，请稍后再继续' : '';
}

export class DownloadJob {
  id: string = '';
  title: string = '';
  first: string = '';
  next: string = '';
  total: number = 0;
  done: number = 0;
  bytes: number = 0;
  state: string = '等待中';
  error: string = '';
}

export function newGalleryJob(first: string, title: string, total: number): DownloadJob | undefined {
  const id = /^https:\/\/exhentai\.org\/s\/[a-z0-9]+\/(\d+)-1\/?$/i.exec(first)?.[1];
  if (!id || !Number.isSafeInteger(total) || total < 1 || total > 10000) { return undefined; }
  const job = new DownloadJob();
  job.id = 'ex-' + id;
  job.first = normalizedPage(first); job.next = job.first; job.title = title.slice(0, 240); job.total = total;
  return job;
}

export function restoreJob(job: DownloadJob): boolean {
  if (!job || typeof job.title !== 'string' || !job.title || typeof job.first !== 'string' || typeof job.next !== 'string' ||
    newGalleryJob(job.first, job.title, job.total)?.id !== job.id ||
    !Number.isSafeInteger(job.done) || job.done < 0 || job.done > job.total ||
    !Number.isSafeInteger(job.bytes) || job.bytes < 0 || !/^ex-\d+$/.test(job.id)) { return false; }
  job.first = normalizedPage(job.first); job.next = normalizedPage(job.next);
  if (job.done === job.total) { job.state = '已完成'; job.next = ''; job.error = ''; return true; }
  if (galleryPageIndex(job.next) !== job.done || !job.next.endsWith(`/${job.id.slice(3)}-${job.done + 1}`) ||
    !job.next.startsWith('https://exhentai.org/')) { return false; }
  if (job.state !== '失败') { job.state = '已暂停'; }
  return true;
}

export function validDownloadStep(job: DownloadJob, current: string, next: string, total: number): boolean {
  if (normalizedPage(current) !== job.next || galleryPageIndex(current) !== job.done || job.done >= job.total ||
    (total > 0 && total !== job.total)) { return false; }
  return job.done + 1 === job.total || galleryNext(current, next);
}
