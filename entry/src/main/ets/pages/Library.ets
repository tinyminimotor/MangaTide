import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { DownloadJob, restoreJob } from './Downloads';

// Explicit downloads live outside the OS-evictable response cache. Only numeric IDs become paths.
export class Library {
  root: string = '';
  private queue: Promise<void> = Promise.resolve();

  private serial(work: () => Promise<void>): Promise<void> {
    const pending = this.queue.then(work);
    this.queue = pending.catch(() => {});
    return pending;
  }

  folder(id: string): string {
    if (!this.root || !/^ex-\d+$/.test(id)) { throw new Error('Invalid book'); }
    return `${this.root}/${id}`;
  }

  async open(base: string): Promise<DownloadJob[]> {
    this.root = `${base}/downloads-v1`;
    if (!await fs.access(this.root)) { await fs.mkdir(this.root); }
    const jobs: DownloadJob[] = [];
    for (const id of await fs.listFile(this.root)) {
      if (!/^ex-\d+$/.test(id)) { continue; }
      try {
        const raw = await fs.readText(this.folder(id) + '/book.json');
        const job = JSON.parse(raw) as DownloadJob;
        if (job.id !== id || !restoreJob(job)) { continue; }
        if (job.done > 0) {
          const files = new Set<string>(await fs.listFile(this.folder(id)));
          for (let i = 0; i < job.done; i++) {
            if (files.has(`${i}.img`)) { continue; }
            // Page links are not derivable from an index. Only restart after explicit confirmation.
            job.state = '失败'; job.error = '本地页面缺失，重试将从第一页重新下载';
            job.done = 0; job.bytes = 0; job.next = job.first; break;
          }
        }
        jobs.push(job);
      } catch (_) { /* A single interrupted first write must not hide the library. */ }
    }
    return jobs;
  }

  private async write(path: string, bytes: ArrayBuffer): Promise<void> {
    const temp = path + '.part';
    const file = await fs.open(temp, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    try {
      if (await fs.write(file.fd, bytes) !== bytes.byteLength) { throw new Error('Incomplete file'); }
    } finally { await fs.close(file); }
    await fs.rename(temp, path);
  }

  save(job: DownloadJob): Promise<void> {
    const folder = this.folder(job.id);
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(job));
    return this.serial(async () => {
      if (!await fs.access(folder)) { await fs.mkdir(folder); }
      await this.write(folder + '/book.json', bytes.buffer as ArrayBuffer);
    });
  }

  savePage(id: string, index: number, bytes: ArrayBuffer): Promise<void> {
    return this.serial(() => this.write(`${this.folder(id)}/${index}.img`, bytes));
  }

  remove(id: string): Promise<void> {
    return this.serial(async () => {
      const folder = this.folder(id);
      if (await fs.access(folder)) { await fs.rmdir(folder); }
    });
  }
}

export async function readLocalPage(path: string): Promise<ArrayBuffer> {
  if (!library.root || !path.startsWith(library.root + '/') || !/^ex-\d+\/\d+\.img$/.test(path.slice(library.root.length + 1))) {
    throw new Error('Invalid page');
  }
  const file = await fs.open(path, fs.OpenMode.READ_ONLY);
  try {
    const size = (await fs.stat(file.fd)).size;
    if (size <= 0 || size > 24 * 1024 * 1024) { throw new Error('Invalid size'); }
    const data = new ArrayBuffer(size);
    if (await fs.read(file.fd, data) !== size) { throw new Error('Incomplete page'); }
    return data;
  } finally { await fs.close(file); }
}

export const library = new Library();
