import { imageNetwork } from '../../../../build/generated/NetworkPolicy';
import { readLocalPage } from './Library';
import { BusinessError } from '@kit.BasicServicesKit';
import { DEBUG } from 'BuildProfile';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { drawing, effectKit } from '@kit.ArkGraphics2D';
import { ReaderPage, completeLayout, StripLayoutCache } from './Reader';
import { http } from '@kit.NetworkKit';
import { artworkDisk, cacheDigest } from './DiskCache';
import { galleryArtworkUrl, imagePayload } from './CachePolicy';
import { image } from '@kit.ImageKit';

export class ImageTiming {
  transfer: number = 0;
  ttfb: number = -1;
  tls: number = -1;
  decode: number = 0;
  compose: number = 0;
  render: number = 0;
  size: number = 0;
  kind: string = 'network';
}

// Reuse encoded responses across navigation; keep decoded maps scoped to visible components.
const encodedImages: Map<string, ArrayBuffer> = new Map();
const layouts = new StripLayoutCache();

export function cachedStripFrame(chapter: string, index: number, url: string, proxy: boolean): ReaderPage | undefined {
  const bytes = encodedImages.get(`${proxy}:${url}`);
  return bytes ? layouts.lookup(bytes, chapter, index, url) : undefined;
}

let encodedSize: number = 0;
const CACHE_LIMIT = 64 * 1024 * 1024;
const inflight: Map<string, Promise<ArrayBuffer>> = new Map();
const readingRequests: Map<string, http.HttpRequest> = new Map();
const backgroundRequests: Set<string> = new Set();
let cacheEpoch: number = 0;
let imageScope: string = '';
let loggedDisk: boolean = false;

export function setImageScope(value: string): void {
  if (imageScope === value) { return; }
  imageScope = value;
  clearImages();
}

function diskImageKey(url: string, proxy: boolean): string {
  try { return imageScope ? cacheDigest(`${imageScope}:${proxy}:${url}`) : ''; }
  catch (_) { return ''; }
}

export function clearImages(): void {
  cacheEpoch++;
  stopPreload();
  encodedImages.clear();
  encodedSize = 0;
  // Do not let a new account join an earlier account's still-running cover request.
  inflight.clear();
}

export function stopPreload(): void {
  for (const key of readingRequests.keys()) {
    inflight.delete(key);
    readingRequests.get(key)?.destroy();
  }
  readingRequests.clear();
  backgroundRequests.clear();
}

export function hasImageBytes(url: string, proxy: boolean, scope: string = imageScope): boolean { return scope === imageScope && encodedImages.has(`${proxy}:${url}`); }
export function discardImageBytes(url: string, proxy: boolean): void {
  forget(`${proxy}:${url}`);
  artworkDisk.discard(diskImageKey(url, proxy));
}

export function cancelImageWarmup(url: string, proxy: boolean): void {
  const key = `${proxy}:${url}`;
  if (!backgroundRequests.delete(key)) { return; }
  const req = readingRequests.get(key);
  readingRequests.delete(key);
  inflight.delete(key);
  req?.destroy();
}

function forget(key: string): void {
  encodedSize -= encodedImages.get(key)?.byteLength ?? 0;
  encodedImages.delete(key);
}

// Foreground and background readers share one transfer. Only visible pages decode PixelMaps.
export function imageBytes(url: string, referer: string, proxy: boolean, full: boolean,
  timing?: ImageTiming, background: boolean = false): Promise<ArrayBuffer> {
  if (!/^https:\/\/[a-z0-9.-]+(?::[0-9]{1,5})?\//i.test(url)) { return Promise.reject(new Error('Invalid image URL')); }
  const key = `${proxy}:${url}`;
  const cached = encodedImages.get(key);
  if (cached) {
    if (timing) { timing.kind = 'memory'; }
    encodedImages.delete(key);
    encodedImages.set(key, cached);
    return Promise.resolve(cached);
  }
  const shared = inflight.get(key);
  if (shared) {
    if (!background) { backgroundRequests.delete(key); }
    if (timing) { timing.kind = 'shared'; }
    return shared;
  }
  const exCover = !full && isGalleryArtwork(referer);
  const epoch = cacheEpoch;
  const req = http.createHttp();
  if (full) {
    readingRequests.set(key, req);
    if (background) { backgroundRequests.add(key); }
  }
  const diskKey = diskImageKey(url, proxy);
  const current = (): boolean => epoch === cacheEpoch && (!full || readingRequests.get(key) === req);
  const remember = (bytes: ArrayBuffer): void => {
    forget(key);
    encodedImages.set(key, bytes);
    encodedSize += bytes.byteLength;
    while (encodedSize > CACHE_LIMIT) { forget(encodedImages.keys().next().value as string); }
  };
  const transfer = artworkDisk.get(diskKey).then(async (disk: ArrayBuffer | undefined): Promise<ArrayBuffer> => {
    if (!current()) { throw new Error('Image request canceled'); }
    if (disk && imagePayload(disk)) {
      if (timing) { timing.kind = 'disk'; }
      if (DEBUG && !loggedDisk) { loggedDisk = true; hilog.info(0x1010, 'MSCover', 'first image disk hit'); }
      remember(disk);
      return disk;
    }
    if (disk) { artworkDisk.discard(diskKey); }
    const preferred = galleryArtworkUrl(url, referer, full);
    if (DEBUG && preferred !== url) { hilog.info(0x1010, 'MSCover', 'thumbnail mapped from %{public}s', url.split('/')[2]); }
    let response: http.HttpResponse;
    try {
      response = await requestImage(req, preferred, preferred === url ? referer : 'https://e-hentai.org/', proxy, full, exCover);
    } catch (err) {
      if (preferred === url || !current()) { throw err as Error; }
      // A missing public thumbnail is not an expired login. Retry the site's original URL once.
      const original = http.createHttp();
      try { response = await requestImage(original, url, referer, proxy, false, true); }
      finally { original.destroy(); }
    }
    const bytes = response.result as ArrayBuffer;
    if (timing) {
      timing.ttfb = Math.round(response.performanceTiming?.firstReceiveTiming ?? -1);
      timing.tls = Math.round(response.performanceTiming?.tlsTiming ?? -1);
    }
    if (!current()) { throw new Error('Image request canceled'); }
    remember(bytes); artworkDisk.put(diskKey, bytes);
    return bytes;
  }).catch((error: Error) => {
    if (DEBUG && exCover) {
      hilog.warn(0x1010, 'MSCover', 'cover transfer rejected code=%{public}s', String((error as BusinessError).code ?? 'http'));
    }
    throw error;
  }).finally(() => {
    const currentBeforeCleanup = readingRequests.get(key) === req;
    if (inflight.get(key) === transfer) {
      inflight.delete(key);
      readingRequests.delete(key);
      backgroundRequests.delete(key);
    }
    if (!full || epoch === cacheEpoch && currentBeforeCleanup) { req.destroy(); }
  });
  inflight.set(key, transfer);
  return transfer;
}

async function requestImage(req: http.HttpRequest, url: string, referer: string, proxy: boolean,
  full: boolean, artwork: boolean): Promise<http.HttpResponse> {
  const host = url.split('/')[2];
  if (DEBUG && artwork) { hilog.info(0x1010, 'MSCover', 'request host=%{public}s', host); }
  const response = await req.request(url, {
    header: { Referer: referer },
    usingProxy: imageNetwork(proxy),
    expectDataType: http.HttpDataType.ARRAY_BUFFER,
    connectTimeout: 12000, readTimeout: 20000,
    maxLimit: full ? 24 * 1024 * 1024 : 8 * 1024 * 1024
  });
  if (response.responseCode !== 200 || !(response.result instanceof ArrayBuffer) || !imagePayload(response.result)) {
    throw new Error('Invalid image response ' + response.responseCode);
  }
  if (DEBUG && artwork) { hilog.info(0x1010, 'MSCover', 'image OK host=%{public}s', host); }
  return response;
}

let downloadRequest: http.HttpRequest | undefined;

export function cancelDownloadImage(): void {
  downloadRequest?.destroy(); downloadRequest = undefined;
}

export async function cachedDownloadImage(scope: string, url: string, proxy: boolean, key: string = ''): Promise<ArrayBuffer | undefined> {
  if (!scope) { return undefined; }
  const memoryKey = `${proxy}:${url}`;
  const diskKey = key || cacheDigest(`${scope}:${proxy}:${url}`);
  let bytes: ArrayBuffer | undefined;
  if (url && scope === imageScope) {
    bytes = encodedImages.get(memoryKey) ?? await inflight.get(memoryKey)?.catch(() => undefined);
  }
  if (!bytes) { bytes = await artworkDisk.get(diskKey); }
  if (!bytes) { return undefined; }
  try {
    if (!imagePayload(bytes)) { throw new Error('Invalid cached image'); }
    const source = image.createImageSource(bytes);
    try { await source.getImageInfo(); } finally { await source.release(); }
    return bytes;
  } catch (_) {
    if (scope === imageScope && url) { forget(memoryKey); }
    artworkDisk.discard(diskKey); return undefined;
  }
}

// Explicit downloads are not speculative reader requests. Reader navigation may cancel its own preloads.
export async function downloadImage(url: string, referer: string, proxy: boolean): Promise<ArrayBuffer> {
  if (!/^https:\/\/[a-z0-9.-]+(?::[0-9]{1,5})?\//i.test(url)) { throw new Error('Invalid URL'); }
  const req = http.createHttp(); downloadRequest = req;
  try {
    const response = await requestImage(req, url, referer, proxy, true, false);
    const bytes = response.result as ArrayBuffer;
    const source = image.createImageSource(bytes);
    try { await source.getImageInfo(); } finally { await source.release(); }
    return bytes;
  } finally {
    if (downloadRequest === req) { downloadRequest = undefined; req.destroy(); }
  }
}

function isGalleryArtwork(referer: string): boolean {
  return /^https:\/\/(?:www\.)?(?:exhentai|e-hentai)\.org\//i.test(referer);
}

// Gallery grids instantiate more items than fit onscreen. Limit cover transfers separately from the reader.
let artworkActive: number = 0;
const artworkQueue: (() => void)[] = [];
function requestArtwork(run: () => void): void {
  if (artworkActive >= 3) { artworkQueue.push(run); return; }
  artworkActive++;
  run();
}
function finishArtwork(): void {
  artworkActive--;
  const next = artworkQueue.shift();
  if (next) { requestArtwork(next); }
}

@Component
export struct RemoteImage {
  layout?: ReaderPage;
  onFailure: () => void = () => {};
  onRetry?: () => void;
  onReady: (timing: ImageTiming) => void = () => {};
  onTone?: (tone: string) => void;
  @Prop url: string;
  @Prop referer: string;
  @Prop proxy: boolean;
  @Prop cropX: number = 0;
  @Prop cropY: number = 0;
  @Prop cropW: number = 0;
  @Prop cropH: number = 0;
  @Prop fit: ImageFit = ImageFit.Contain;
  @Prop full: boolean = false;
  @Prop natural: boolean = false;
  @Prop naturalWidth: number = 0;
  @State pixels: image.PixelMap | undefined = undefined;
  @State ratio: number = 0;
  @State failed: boolean = false;
  private revision: number = 0;
  private timing: ImageTiming = new ImageTiming();
  private readyAt: number = 0;
  private reported: boolean = false;
  private visible: boolean = false;
  private artworkStarted: boolean = false;

  private isArtwork(): boolean { return !this.full && isGalleryArtwork(this.referer); }

  aboutToAppear(): void { if (!this.isArtwork() || hasImageBytes(this.url, this.proxy)) { this.load(); } }
  aboutToDisappear(): void {
    this.revision++;
    this.pixels?.release().catch(() => {});
  }

  private retry(id: number, attempt: number): void {
    if (this.full && attempt < 2) {
      setTimeout(() => { if (id === this.revision) { this.load(attempt + 1); } }, 650 * (attempt + 1));
    } else { this.failed = true; this.onFailure(); }
  }

  private load(attempt: number = 0): void {
    const id = ++this.revision;
    this.artworkStarted = true;
    if (this.isArtwork() && !hasImageBytes(this.url, this.proxy)) {
      requestArtwork(() => {
        if (id !== this.revision || !this.visible) {
          if (id === this.revision) { this.artworkStarted = false; }
          finishArtwork(); return;
        }
        this.transfer(id, attempt, true);
      });
      return;
    }
    this.transfer(id, attempt, false);
  }

  private transfer(id: number, attempt: number, artworkSlot: boolean): void {
    const started = Date.now();
    const timing = new ImageTiming();
    this.reported = false;
    this.failed = false;
    const local = this.referer === 'local' && this.full;
    const task = local ? readLocalPage(this.url) : imageBytes(this.url, this.referer, this.proxy, this.full, this.full ? timing : undefined);
    task.then(async (bytes: ArrayBuffer) => {
      if (id !== this.revision) { return; }
      timing.transfer = Date.now() - started;
      timing.size = bytes.byteLength;
      try { await this.decode(bytes, id, timing); }
      catch (_) {
        if (DEBUG && this.isArtwork()) { hilog.warn(0x1010, 'MSCover', 'cover decode failed'); }
        if (id === this.revision) { if (!local) { discardImageBytes(this.url, this.proxy); } this.retry(id, attempt); }
      }
    }).catch((error: Error) => {
      if (id !== this.revision) { return; }
      if (this.isArtwork() && attempt === 0 && galleryArtworkUrl(this.url, this.referer, this.full) === this.url && (error as BusinessError).code === 2300028 && this.visible) {
        setTimeout(() => {
          if (id !== this.revision) { return; }
          if (this.visible) { this.load(1); } else { this.artworkStarted = false; }
        }, 450);
      } else { this.retry(id, attempt); }
    }).finally(() => { if (artworkSlot) { finishArtwork(); } });
  }

  private compose(input: image.PixelMap, page: ReaderPage): image.PixelMap {
    const output = image.createPixelMapSync({ editable: true, pixelFormat: image.PixelMapFormat.RGBA_8888,
      size: { width: page.width, height: page.height } });
    try {
      const canvas = new drawing.Canvas(output);
      for (const r of page.rects) {
        canvas.drawImageRectWithSrc(input, { left: 0, top: r[1], right: r[2], bottom: r[1] + r[3] },
          { left: 0, top: r[5], right: r[6], bottom: r[5] + r[7] });
      }
      return output;
    } catch (_) {
      output.release().catch(() => {});
      throw new Error('Invalid page layout');
    }
  }

  private async decode(bytes: ArrayBuffer, id: number, timing: ImageTiming): Promise<void> {
      const started = Date.now();
      const source = image.createImageSource(bytes);
      try {
        const info = await source.getImageInfo();
        const w = Math.min(this.cropW, info.size.width - this.cropX);
        const h = Math.min(this.cropH, info.size.height - this.cropY);
        const options: image.DecodingOptions = {};
        if (w > 0 && h > 0) { options.desiredRegion = { x: this.cropX, y: this.cropY, size: { width: w, height: h } }; }
        else if (info.size.width > (this.full ? 1600 : 420) || info.size.width * info.size.height > 12000000) {
          const scale = Math.min(1, (this.full ? 1600 : 420) / info.size.width, Math.sqrt(12000000 / (info.size.width * info.size.height)));
          options.desiredSize = { width: Math.max(1, Math.round(info.size.width * scale)), height: Math.max(1, Math.round(info.size.height * scale)) };
        }
        const page = this.layout;
        if (page && page.rects.length && (!completeLayout(page) || page.width !== info.size.width || page.height !== info.size.height)) {
          throw new Error('Page dimensions changed');
        }
        let pixels = await source.createPixelMap(page && page.rects.length ? {} : options);
        timing.decode = Date.now() - started;
        if (id === this.revision && page && page.rects.length) {
          const input = pixels;
          const composeAt = Date.now();
          try { pixels = this.compose(input, page); } finally { await input.release(); }
          timing.compose = Date.now() - composeAt;
        }
        if (id === this.revision) {
          if (this.full && page && encodedImages.get(`${this.proxy}:${this.url}`) === bytes) {
            layouts.remember(bytes, page, info.size.width, info.size.height);
          }
          this.timing = timing;
          this.readyAt = Date.now();
          if (info.size.height > 0) { this.ratio = info.size.width / info.size.height; }
          this.pixels = pixels;
          // Only the lead cover opts in. Reuse the decoded bitmap, never fetch or decode a backdrop.
          if (this.onTone && !this.full) { this.pickTone(pixels, id); }
        } else { await pixels.release(); }
      } finally { await source.release(); }
  }

  private async pickTone(bitmap: image.PixelMap, id: number): Promise<void> {
    try {
      const picker = await effectKit.createColorPicker(bitmap);
      if (id !== this.revision) { return; }
      const color = await picker.getMainColor();
      if (id !== this.revision) { return; }
      const channels = [color.red, color.green, color.blue];
      if (Math.max(...channels) - Math.min(...channels) < 12) { return; }
      this.onTone?.(channels.map((v: number) => Math.round(v).toString(16).padStart(2, '0')).join(''));
    } catch (_) { /* Neutral fallback when a cover is unavailable or the component has gone away. */ }
  }

  build() {
    Stack() {
      if (this.pixels) {
        Image(this.pixels).width('100%').height('100%').objectFit(this.fit).draggable(false)
          .onComplete((event) => {
            if (!this.full || this.reported || event?.loadingStatus !== 1) { return; }
            this.reported = true;
            this.timing.render = Date.now() - this.readyAt;
            this.onReady(this.timing);
          })
          .accessibilityText(this.full ? '漫画图片' : '作品图片')
      } else if (this.failed) {
        Button(this.full ? '图片加载失败 · 重试' : '图片重试').fontSize(11).onClick(() => {
          if (this.onRetry) { this.onRetry(); } else { this.load(); }
        })
      } else {
        LoadingProgress().width(20).height(20).color('#9284AB')
      }
    }.width(this.natural && this.naturalWidth > 0 ? this.naturalWidth : '100%')
      .onVisibleAreaChange([0], (visible: boolean) => {
        this.visible = visible;
        if (visible && this.isArtwork() && !this.artworkStarted) { this.load(); }
      })
      .height(this.natural ? this.naturalWidth / (this.ratio || (this.layout?.height ? this.layout.width / this.layout.height : 0.7)) : '100%')

  }
}
