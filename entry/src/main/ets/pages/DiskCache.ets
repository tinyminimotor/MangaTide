import { fileIo } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { cacheVictims, CacheEntry } from './CachePolicy';

export function cacheDigest(value: string): string {
  if (!canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) { return ''; }
  try {
    const md = cryptoFramework.createMd('SHA256');
    md.updateSync({ data: new util.TextEncoder().encodeInto(value) });
    return Array.from(md.digestSync().data).map((byte: number) => byte.toString(16).padStart(2, '0')).join('');
  } catch (_) { return ''; }
}

// Serialized asynchronous IO. Temporary files are never visible as cache entries.
export class DiskCache {
  private dir: string = '';
  private ready: boolean = false;
  private pending: number = 0;
  private queue: Promise<void> = Promise.resolve();
  private rows: Map<string, CacheEntry> = new Map();
  private used: number = 0;
  private limit: number;
  private count: number;
  private maxItem: number;
  constructor(limit: number, count: number, maxItem: number) {
    this.limit = limit; this.count = count; this.maxItem = maxItem;
  }

  init(dir: string): void { this.dir = dir; }

  private run<T>(work: () => Promise<T>): Promise<T> {
    this.pending++;
    const job = this.queue.then(work);
    this.queue = job.then(() => { this.pending--; }, () => { this.pending--; });
    return job;
  }

  private async setup(): Promise<void> {
    if (this.ready) { return; }
    let names: string[] = [];
    try {
      if (!await fileIo.access(this.dir)) { await fileIo.mkdir(this.dir); }
      names = await fileIo.listFile(this.dir);
    } catch (_) { throw new Error('Cache directory unavailable'); }
    this.rows.clear(); this.used = 0;
    // Batch stat calls to avoid one sequential IPC round-trip per entry at cold start.
    for (let i = 0; i < names.length; i += 32) {
      await Promise.all(names.slice(i, i + 32).map(async (name: string) => {
        if (!/^[a-f0-9]{64}(?:\.tmp)?$/.test(name)) { return; }
        const path = `${this.dir}/${name}`;
        try {
          const stat = await fileIo.stat(path);
          if (!stat.isFile()) { return; }
          if (name.endsWith('.tmp') || stat.size <= 0 || stat.size > this.maxItem) {
            await fileIo.unlink(path); return;
          }
          this.rows.set(name, new CacheEntry(name, stat.size, stat.mtime * 1000));
          this.used += stat.size;
        } catch (_) { /* OS may purge the sandbox cache at any time. */ }
      }));
    }
    this.ready = true;
    await this.trim(0, 0);
  }

  private async remove(key: string): Promise<void> {
    try { await fileIo.unlink(`${this.dir}/${key}`); }
    catch (error) { if (error.code !== 13900002) { throw new Error('Cache removal failed'); } }
    this.used -= this.rows.get(key)?.size ?? 0;
    this.rows.delete(key);
  }

  private async trim(bytes: number, entries: number, replaceKey: string = ''): Promise<void> {
    const previous = this.rows.get(replaceKey);
    const used = this.used + bytes - (previous?.size ?? 0);
    const count = this.rows.size + entries - (previous ? 1 : 0);
    if (used <= this.limit && count <= this.count) { return; }
    const keys = cacheVictims(Array.from(this.rows.values()).filter((entry: CacheEntry) => entry.key !== replaceKey),
      used, count, this.limit, this.count);
    for (const key of keys) { await this.remove(key); }
  }

  has(key: string): Promise<boolean> {
    if (!this.dir || !/^[a-f0-9]{64}$/.test(key)) { return Promise.resolve(false); }
    return this.run(async (): Promise<boolean> => {
      await this.setup();
      return this.rows.has(key) && await fileIo.access(`${this.dir}/${key}`);
    }).catch(() => false);
  }

  get(key: string): Promise<ArrayBuffer | undefined> {
    if (!this.dir || !/^[a-f0-9]{64}$/.test(key)) { return Promise.resolve(undefined); }
    return this.run(async (): Promise<ArrayBuffer | undefined> => {
      await this.setup();
      const row = this.rows.get(key);
      if (!row) { return undefined; }
      const path = `${this.dir}/${key}`;
      let file: fileIo.File | undefined;
      try {
        file = await fileIo.open(path, fileIo.OpenMode.READ_ONLY);
        const bytes = new ArrayBuffer(row.size);
        if (await fileIo.read(file.fd, bytes) !== row.size) { return undefined; }
        const now = Date.now();
        if (now - row.touched > 60000) {
          try { fileIo.utimes(path, now); } catch (_) {}
        }
        row.touched = now;
        return bytes;
      } catch (_) { return undefined; }
      finally { if (file) { await fileIo.close(file).catch(() => {}); } }
    }).catch(() => undefined);
  }

  put(key: string, bytes: ArrayBuffer): Promise<void> {
    if (!this.dir || !/^[a-f0-9]{64}$/.test(key) || !bytes.byteLength || bytes.byteLength > this.maxItem || this.pending >= 10) {
      return Promise.resolve();
    }
    return this.run(async (): Promise<void> => {
      await this.setup();
      const old = this.rows.get(key);
      await this.trim(bytes.byteLength, 1, key);
      const path = `${this.dir}/${key}`;
      const tmp = path + '.tmp';
      try {
        const file = await fileIo.open(tmp, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        try {
          if (await fileIo.write(file.fd, bytes) !== bytes.byteLength) { throw new Error('Cache write incomplete'); }
        } finally { await fileIo.close(file); }
        await fileIo.rename(tmp, path);
        this.rows.set(key, new CacheEntry(key, bytes.byteLength, Date.now()));
        this.used += bytes.byteLength - (old?.size ?? 0);
      } catch (_) {
        // A storage-pressure purge can remove the whole directory while running.
        this.ready = false;
        await fileIo.unlink(tmp).catch(() => {});
      }
    }).catch(() => { /* Cache writes must never fail reading. */ });
  }

  discard(key: string): Promise<void> {
    if (!this.dir || !/^[a-f0-9]{64}$/.test(key)) { return Promise.resolve(); }
    return this.run(async (): Promise<void> => { await this.setup(); await this.remove(key); }).catch(() => {});
  }

  clear(): Promise<void> {
    if (!this.dir) { return Promise.resolve(); }
    return this.run(async (): Promise<void> => {
      // rmdir only sees the dedicated cache subdirectory, not WebView or preferences.
      if (await fileIo.access(this.dir)) { await fileIo.rmdir(this.dir); }
      this.rows.clear(); this.used = 0; this.ready = false;
    });
  }
}

const MiB = 1024 * 1024;
export const artworkDisk = new DiskCache(256 * MiB, 1024, 24 * MiB);
export const catalogDisk = new DiskCache(12 * MiB, 64, MiB);
export const pageIndexDisk = new DiskCache(MiB, 1024, 1024);
