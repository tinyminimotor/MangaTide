import { restoreNetwork, networkLabel, changeNetwork } from '../../../../build/generated/NetworkPolicy';
import { highlights, blockedRow, preferenceRows, toggleRule } from './TagRules';
import { favoritesUrl, FAVORITE_COLORS, favoriteScript, popupUrl, FAVORITE_FORM } from './Favorites';
import { HistoryRow, cloudRows, galleryRows, removeGallery } from './History';
import { SHELF_FILTERS, shelfState, shelfRows, shelfChanges, directoryLatest } from './Shelf';
import { DownloadCache } from './DownloadCache';
import { ACCOUNT_URLS, ACCOUNT_HOME, ACCOUNT_FORUM, ACCOUNT_FUNDS, ACCOUNT_HATH, ACCOUNT_SCRIPT, AccountInfo, quotaLeft, quotaLabel, planSummary } from './Account';
import { DOWNLOAD_BATCH, downloadWarning, downloadLimit, DownloadJob, newGalleryJob, validDownloadStep } from './Downloads';
import { library } from './Library';
import { cachedDownloadImage, downloadImage, cancelDownloadImage } from './RemoteImage';
import motion from '@ohos.multimodalAwareness.motion';
import { SearchTerms, encodeTerms, migrateHistory, decodeFilters } from './Catalog';
import { PAGE_LAYOUT } from './RoumanLayout';
import { ReaderPage, chapterNeighbor, galleryResume, galleryDirectory, pageInGallery, completeLayout, galleryPageIndex, galleryNext, GalleryPageCache, chapterEdge, readerRailSide } from './Reader';
import { PageStream } from './PageStream';
import { RemoteImage, ImageTiming, cachedStripFrame, imageBytes, hasImageBytes, discardImageBytes, cancelImageWarmup, stopPreload, clearImages, setImageScope } from './RemoteImage';
import { artworkDisk, catalogDisk, pageIndexDisk, cacheDigest } from './DiskCache';
import { validSnapshot } from './CachePolicy';
import { util } from '@kit.ArkTS';
import { LengthMetrics } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { preferences } from '@kit.ArkData';
import { pasteboard } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { preloadCount, windowEnd, CATEGORIES, EX_FLAGS, EX_LANGS, ExSearch, tagInput, sortedTags, CatalogItem, CatalogPage, GalleryComment, GalleryField, CommentPart, CATALOG_SCRIPT, READER_SCRIPT, sameCatalogUrl, searchUrl, validExTag } from './Catalog';
import { DEBUG } from 'BuildProfile';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ReadingProgress, decodeRecent, encodeRecent, isReader, normalizedPage, workKey, remember } from './ReadingProgress';

class Source {
  name: string;
  host: string;
  home: string;
  constructor(name: string, host: string, path: string) {
    this.name = name;
    this.host = host;
    this.home = `https://${host}${path}`;
  }
}

const RM = new Source('Rouman5', 'rouman5.com', '/my-book-shelf?tab=reading');
const EH = new Source('E-Hentai', 'e-hentai.org', '/');
const EX = new Source('ExHentai', 'exhentai.org', '/');
const SHELF = RM.home;
const HISTORY = 'https://rouman5.com/read-history';
const LOGIN = 'https://rouman5.com/auth/email-signin';
const RM_AUTH_HOST = 'auth.rou.one';
const EH_FORUM_HOST = 'forums.e-hentai.org';
const EH_LOGIN = `https://${EH_FORUM_HOST}/index.php?act=Login&CODE=00`;
const SURFACE = '#111720';
const PANEL = '#202933';
const MINT = '#92E3CA';
const WHITE = '#F2F7FA';
const MUTED = '#AAB9C7';

const BG =  $r('app.color.ms_bg');
const INK =  $r('app.color.ms_ink');
const SUB =  $r('app.color.ms_sub');
const ACCENT =  $r('app.color.ms_accent');
const TINT =  $r('app.color.ms_tint');
const CARD =  $r('app.color.ms_card');
const RIM = $r('app.color.ms_rim');
const SHEEN = $r('app.color.ms_sheen');
const LENS = $r('app.color.ms_lens');
const FOCUS_INK = $r('app.color.ms_focus');

// Live backdrop sampling is reserved for the small surfaces above moving content.
@Extend(Row) function readerGlass() {
  .backgroundEffect({ radius: 32, saturation: 1.28, color: '#C9EDF7FF' })
  .linearGradient({ angle: 150, colors: [['#70FFFFFF', 0], ['#00FFFFFF', 0.50], ['#2564B9DB', 1]] })
  .borderRadius(26).border({ width: 0.8, color: '#C9FFFFFF' })
  .shadow({ radius: 10, color: '#260F324A', offsetY: 3 })
}

const READER_INK = '#172E40';
const READER_SUB = '#36586C';

@Extend(Column) function surfaceCard() {
  .width('100%').padding(16).borderRadius(22).backgroundColor(CARD)
  .linearGradient({ angle: 145, colors: [['#1663ABFF', 0], ['#0063ABFF', 0.65], ['#0D52D9C8', 1]] })
  .border({ width: 0.8, color: RIM })
}

@Extend(Button) function glassKey(active: boolean) {
  .backgroundColor(active ? LENS : $r('app.color.ms_glass'))
  .linearGradient({ angle: 155, colors: [[SHEEN, 0], ['#08FFFFFF', 0.48], ['#18639EFF', 1]] })
  .border({ width: 0.8, color: RIM }).fontColor(active ? FOCUS_INK : INK)
  .shadow({ radius: active ? 12 : 7, color: active ? '#332B79D8' : '#14244776', offsetY: 3 })
}

const GROUPS: string[] = ['hot', 'week', 'updated', 'best', 'done'];
const GROUP_LABELS: string[] = ['热门推荐', '本周热门', '最近更新', '今日最佳', '已完结'];
const EX_TAGS: string[] = ['male:glasses', 'female:glasses', 'language:chinese', 'language:japanese', 'other:full color'];

const FLAG_LABELS: string[] = ['仅有种子', '已删除画廊', '忽略语言过滤', '忽略上传者过滤', '忽略标签过滤'];
const LANG_LABELS: string[] = ['不限语言', '中文', '日语', '英语', '韩语', '法语', '西班牙语', '德语', '俄语'];
const TYPES: Map<string, string> = new Map<string, string>([['female','女性'], ['male','男性'], ['mixed','混合'], ['other','其他'], ['language','语言'], ['artist','作者'], ['group','社团'], ['parody','原作'], ['character','角色'], ['cosplayer','扮演者'], ['reclass','重分类'], ['location','地点'], ['temp','临时']]);

class SourceView {
  page?: CatalogPage;
  list?: CatalogPage;
  listError: string = '';
  listOffset: number = 0;
  extraPages: boolean = false;
  listExtraPages: boolean = false;
  offset: number = 0;
  tab: number = 0;
  group: string = 'hot';
  query: string = '';
  tags: string[] = [];
  excluded: string[] = [];
  draft: string = '';
  excluding: boolean = false;
  submitted: string = '';
  detail: string = '';
}

class CatalogSnapshot {
  saved: number = 0;
  page: CatalogPage = new CatalogPage();
}

class ShelfVerification {
  location: string = '';
  saved: boolean = false;
}

@Entry
@Component
struct Index {
  @State source: string = RM.name;
  @State tab: number = 0;
  @State group: string = 'hot';
  @State query: string = '';
  @State tags: string[] = [];
  @State excluded: string[] = [];
  @State draft: string = '';
  @State excluding: boolean = false;
  @State submitted: string = '';
  @State detail: string = '';
  @State drawer: boolean = false;
  @State settings: boolean = false;
  @State rmAccount: string = '未检查';
  @State exAccount: string = '未检查';
  @State rmWindow: number = 20;
  @State exWindow: number = 20;
  @State buffered: number = 0;
  private firstSourceMs: number = -1;
  private firstReadyMs: number = -1;
  private guardMs: number = 0;
  private initialWarm: string = '';
  private previousLink: string = '';
  @State pulling: boolean = false;
  @State jumpId: number = 0;
  @State previewIndex: number = -1;
  private previewTimer: number = -1;
  private readerEpoch: number = 0;
  private autoEnter: boolean = true;
  @State advanced: boolean = false;
  @State historyOpen: boolean = false;
  @State options: ExSearch = new ExSearch();
  @State history: string[] = [];
  @State pinned: string[] = [];

  @State liked: string[] = [];
  @State watched: string[] = [];
  @State muted: string[] = [];
  @State feed: number = 0;
  @State resume: string = '';
  @State narrow: boolean = true;
  @State compatibility: boolean = false;
  private stripGeneration: number = 0;
  private stalled: number = 0;
  private requested: number = 0;
  private syncAttempted: boolean = false;
  @State candidates: string[] = [];
  private shelfIntent: string = '';
  private stripTimer: number = -1;
  @State reader: string = '';
  @State readerTotal: number = 0;
  @State seeking: number = -1;
  @State railPreference: string = 'auto';
  @State railLeft: boolean = false;
  @State railAlpha: number = 1;
  @State railShift: number = 0;
  @State railMoving: boolean = false;
  private railMotionId: number = 0;
  private railTarget: boolean = false;
  @State railManual: boolean = false;
  private gripActive: boolean = false;
  private gripUnavailable: boolean = false;
  private gripSide: string = 'right';
  private gripTimer: number = -1;
  private gripPending: string = '';
  private railTimer: number = -1;
  private gripListener: (status: motion.HoldingHandStatus) => void = (status: motion.HoldingHandStatus) => {
    clearTimeout(this.gripTimer);
    this.gripPending = '';
    if (status !== motion.HoldingHandStatus.LEFT_HAND_HELD && status !== motion.HoldingHandStatus.RIGHT_HAND_HELD) { return; }
    const side = status === motion.HoldingHandStatus.LEFT_HAND_HELD ? 'left' : 'right';
    this.gripTimer = setTimeout(() => {
      if (!this.gripActive) { return; }
      this.gripPending = side;
      if (this.seeking < 0) { this.applyGrip(); }
    }, 400);
  };
  @State prevChapter: string = '';
  @State nextChapter: string = '';
  private readerScroll: Scroller = new Scroller();
  private directory: string = '';
  private seekTarget: number = -1;
  private stripBase: number = 0;
  private chapterLinks: string[] = [];
  @State readerPage: number = 0;
  @State readerData: CatalogPage = new CatalogPage();
  @State readerError: boolean = false;
  @State readerRows: ReaderPage[] = [];
  private warming: Map<number, ReaderPage> = new Map();
  private warmFailures: Map<number, number> = new Map();
  private galleryPages: GalleryPageCache = new GalleryPageCache();
  private cachedGalleryStart: boolean = false;
  private readerResumeUrl: string = '';
  @State shelfAlerts: boolean = true;
  @State pendingBooks: string[] = [];
  private shelfMarks: string[] = [];
  private directoryHints: string[] = [];
  private markScope: string = '';
  @State shelfFilter: string = '全部';
  @State shelfOrder: number = 0;
  @State shelfHistory: string[] = [];
  @State shelfMessage: string = '';
  @State shelfBusy: boolean = false;
  private dictionary: string[] = [];
  private translated: Map<string, string> = new Map();
  private shellScroll: Scroller = new Scroller();
  private listPage?: CatalogPage;
  private listOffset: number = 0;
  private listExtraPages: boolean = false;
  private listError: string = '';
  private detailCache: Map<string, CatalogPage> = new Map();
  private navigationStart: number = 0;
  private probeTimer: number = -1;
  private parsingLoad: number = -1;
  private readerOpenAt: number = 0;
  private firstImageReported: boolean = false;
  private scrollRestoreId: number = 0;
  @State embeds: Map<string, CatalogPage> = new Map();
  private embedQueue: string[] = [];
  @State catalog: CatalogPage = new CatalogPage();
  @State commentsOpen: boolean = false;
  @State fullComments: GalleryComment[] = [];
  @State commentsError: boolean = false;
  @State readingMoreComments: boolean = false;
  @State shelfPreview: CatalogItem[] = [];
  @State busy: boolean = false;
  @State catalogError: string = '';
  @State vocabulary: string[] = [];
  @State webTarget: string = SHELF;
  @State oldestFirst: boolean = false;
  @State tagsExpanded: boolean = false;
  @State summaryExpanded: boolean = false;
  @State floatingRead: boolean = false;
  @State heroTone: string = '79AFF6';
  @State leadTone: string = '75B6FA';
  @State wide: boolean = false;
  @State reducedMotion: boolean = false;
  @State contentShift: number = 0;
  @State dockHidden: boolean = false;
  private dockTravel: number = 0;
  @State pressedCard: string = '';
  private catalogController: webview.WebviewController = new webview.WebviewController();
  private rmView: SourceView = new SourceView();
  private exView: SourceView = new SourceView();
  private loadId: number = 0;
  private timer: number = -1;
  private phase: string = 'main';
  private append: boolean = false;
  private backgroundAt: number = 0;
  private cacheDisabled: boolean = false;
  private cacheScope: string = '';
  private cacheGeneration: number = 0;
  private requestCacheGeneration: number = 0;
  private retryAppend: string = '';
  private shelfLoadedAt: number = 0;
  @State readerFailureHint: string = '';
  @State retryingOpening: boolean = false;
  private hasExtraPages: boolean = false;
  @State catalogRefreshing: boolean = false;
  private catalogNetworkHint: string = '';
  @State active: string = '';
  @State input: string = '';
  @State message: string = '';
  @State current: string = '';
  @State start: string = '';
  @State recent: ReadingProgress[] = [];
  private pendingGallery: string = '';
  private pendingGalleryLoad: number = -1;
  @State historyLimit: number = 20;
  @State historySource: string = '全部';
  @State manageRecent: boolean = false;
  @State hiddenBooks: string[] = [];
  @State cloudHistory: CatalogPage = new CatalogPage();
  @State loading: boolean = false;
  @State failed: boolean = false;
  @State controls: boolean = true;
  @State title: string = '';
  @State proxyOn: boolean = false;
  @State switching: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private store?: preferences.Preferences;
  private readingOffset: number = 0;
  private observedScroll: boolean = false;
  private saveTimer: number = -1;
  private restoreTimer: number = -1;
  private restoreUrl: string = '';
  private restorePosition: number = 0;
  private lastExReconnect: number = 0;

  @State downloadsOpen: boolean = false;
  @State downloadsReady: boolean = false;
  @State downloads: DownloadJob[] = [];
  @State downloadFilter: number = 0;
  @State offlineTitle: string = '';
  @State offlinePages: ReaderPage[] = [];
  @State offlineIndex: number = 0;
  @State offlineTools: boolean = true;
  private offlineScroll: Scroller = new Scroller();
  private downloadController: webview.WebviewController = new webview.WebviewController();
  private downloadEpoch: number = 0;
  @State downloadAttempts: number = 0;
  private runningId: string = '';
  @State downloadWorkerActive: boolean = false;
  private serialBusy: boolean = false;

  private async loadDownloads(base: string): Promise<void> {
    try {
      this.downloads = await library.open(base);
      this.downloadsReady = true;
    } catch (_) { this.toast('无法读取本地下载目录'); }
  }

  private updateDownloads(): void { this.downloads = this.downloads.slice(); }

  private downloadCache: DownloadCache = new DownloadCache();
  private cacheOnly: Set<string> = new Set();
  private async confirmPlan(job: DownloadJob, resume: boolean): Promise<void> {
    if (this.planning) { return; }
    const scope = this.exScope;
    const origin = this.detail;
    const links = resume ? [] : this.catalog.items.map((item: CatalogItem) => normalizedPage(item.url));
    this.planning = true;
    let cached = 0;
    try {
      const scan = this.downloadCache.estimate(job, scope, this.proxyOn, links).catch(() => 0);
      if (Date.now() - this.quotaAt > 30000) { await this.refreshProfile(false); }
      cached = await scan;
    } finally { this.planning = false; }
    if (scope !== this.exScope || this.exAccount !== '已登录' || this.backgroundAt ||
      (resume ? !this.downloadsOpen : this.detail !== origin || this.isRm() || this.reader !== '')) { return; }
    const remaining = job.total - job.done;
    const offline = cached === remaining;
    const unavailable = !offline && quotaLeft(this.quota) === 0;
    if (unavailable) { this.toast('站点剩余 0 点，请待额度恢复后再下载'); return; }
    this.getUIContext().showAlertDialog({ title: offline ? '从缓存保存' : '下载与图片额度',
      message: planSummary(remaining, cached, this.quota) + (offline ? '' : '\n\n' + downloadWarning(remaining - cached, this.downloadAttempts)),
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: resume ? '继续下载' : '加入队列', action: () => {
        if (scope !== this.exScope || this.exAccount !== '已登录') { return; }
        if (offline) { this.cacheOnly.add(job.id); } else { this.cacheOnly.delete(job.id); }
        if (resume) { this.enqueueResume(job); } else { this.enqueueGallery(job); }
      } }
    });
  }

  private queueGallery(): void {
    if (!this.downloadsReady || this.exAccount !== '已登录') { this.toast('下载目录或账号尚未就绪'); return; }
    const count = parseInt(this.catalog.fields.find((entry: GalleryField) => entry.label === '总页数')?.value.replace(/,/g, '') || '0');
    const first = this.catalog.items.find((item: CatalogItem) => galleryPageIndex(item.url) === 0)?.url || '';
    const job = newGalleryJob(first, this.catalog.title, count);
    if (!job || !galleryDirectory(first, this.detail)) { this.toast('无法确认第一页或总页数，请刷新详情'); return; }
    if (this.downloads.some((item: DownloadJob) => item.id === job.id)) {
      this.downloadFilter = 0; this.downloadsOpen = true; return;
    }
    this.confirmPlan(job, false);
  }

  private enqueueGallery(job: DownloadJob): void {
    if (this.downloads.some((item: DownloadJob) => item.id === job.id)) { return; }
    if (this.downloadAttempts >= DOWNLOAD_BATCH && !this.serialBusy) { this.downloadAttempts = 0; }
    this.downloads = this.downloads.concat([job]);
    library.save(job).catch(() => {
      if (job.state !== '等待中') { return; }
      job.state = '失败'; job.error = '无法保存任务，请检查剩余空间'; this.updateDownloads();
    });
    this.downloadFilter = 0; this.downloadsOpen = true;
    this.startDownloads();
  }

  private stopForLimit(reason: string): void {
    for (const entry of this.downloads) {
      if (entry.state === '下载中' || entry.state === '等待中') { entry.error = reason; }
    }
    this.suspendDownloads();
    this.toast(reason);
  }

  private startDownloads(): void {
    if (this.serialBusy || this.backgroundAt || this.active || this.exAccount !== '已登录') { return; }
    const job = this.downloads.find((item: DownloadJob) => item.state === '等待中');
    if (!job) { this.downloadWorkerActive = false; return; }
    this.serialBusy = true;
    this.downloadWorkerActive = true;
    this.runningId = job.id;
    const epoch = ++this.downloadEpoch;
    job.state = '下载中'; job.error = ''; this.updateDownloads();
    this.runDownload(job, epoch).catch((err: Error) => {
      if (epoch !== this.downloadEpoch) { return; }
      job.state = '失败'; job.error = err.message === 'expired' ? '缓存已失效，请重试并确认联网下载' : err.message === 'storage' ? '写入失败，请检查剩余空间' : '未能获取有效图片，请检查网络或站点配额';
      library.save(job).catch(() => {});
    }).finally(() => {
      this.runningId = ''; this.serialBusy = false; this.updateDownloads();
      this.startDownloads();
    });
  }

  private waitDownload(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => { setTimeout(resolve, ms); });
  }

  private async resolveDownload(job: DownloadJob, epoch: number): Promise<CatalogPage> {
    const target = job.next;
    this.downloadController.loadUrl(target);
    for (let attempt = 0; attempt < 45 && epoch === this.downloadEpoch; attempt++) {
      await this.waitDownload(400);
      if (epoch !== this.downloadEpoch) { break; }
      try {
        const value = await this.downloadController.runJavaScript(READER_SCRIPT);
        const data = JSON.parse(value) as string | CatalogPage;
        const page = typeof data === 'string' ? JSON.parse(data) as CatalogPage : data;
        if (page.status === 'ok' && page.items[0]?.cover && Number(page.items[0].url) === job.done &&
          validDownloadStep(job, page.location, normalizedPage(page.next), page.total)) { return page; }
      } catch (_) { /* ArkWeb can still be committing the new document. */ }
    }
    throw new Error('page');
  }

  private async runDownload(job: DownloadJob, epoch: number): Promise<void> {
    try { await library.save(job); } catch (_) { throw new Error('storage'); }
    await this.waitDownload(450);
    while (epoch === this.downloadEpoch && job.done < job.total) {
      let page: CatalogPage | undefined;
      let bytes: ArrayBuffer | undefined;
      const saved = await this.downloadCache.read(job, this.exScope, this.proxyOn);
      if (epoch !== this.downloadEpoch) { return; }
      if (saved) {
        page = new CatalogPage(); page.next = saved.next; bytes = saved.bytes;
      } else if (this.cacheOnly.has(job.id)) { throw new Error('expired'); }
      for (let attempt = 0; !bytes && attempt < 2 && epoch === this.downloadEpoch; attempt++) {
        if (this.downloadAttempts >= DOWNLOAD_BATCH) {
          this.stopForLimit(`本批已尝试 ${DOWNLOAD_BATCH} 次，队列已暂停。请确认额度后继续`); return;
        }
        this.downloadAttempts++;
        try {
          page = await this.resolveDownload(job, epoch);
          if (epoch !== this.downloadEpoch) { return; }
          const warning = downloadLimit(0, page.items[0].cover);
          if (warning) { this.stopForLimit(warning); return; }
          bytes = await cachedDownloadImage(this.exScope, page.items[0].cover, this.proxyOn);
          if (epoch !== this.downloadEpoch) { return; }
          if (!bytes) { bytes = await downloadImage(page.items[0].cover, job.next, this.proxyOn); }
          break;
        } catch (err) {
          if (epoch !== this.downloadEpoch) { return; }
          const status = Number(/^Invalid image response (\d+)$/.exec((err as Error).message)?.[1]);
          const warning = downloadLimit(status);
          if (warning) { this.stopForLimit(warning); return; }
          if (attempt === 0) { await this.waitDownload(1200); }
        }
      }
      if (epoch !== this.downloadEpoch) { return; }
      if (!page || !bytes) { throw new Error('page'); }
      try {
        await library.savePage(job.id, job.done, bytes);
        if (epoch !== this.downloadEpoch) { return; }
        job.done++; job.bytes += bytes.byteLength;
        job.next = job.done === job.total ? '' : normalizedPage(page.next);
        if (!job.next) { job.state = '已完成'; this.cacheOnly.delete(job.id); }
        await library.save(job);
      } catch (_) { throw new Error('storage'); }
      this.updateDownloads();
      if (!saved && job.done < job.total) { await this.waitDownload(650); }
    }
  }

  private pauseDownload(job: DownloadJob): void {
    if (job.id === this.runningId) {
      this.downloadEpoch++;
      cancelDownloadImage();
      try { this.downloadController.stop(); } catch (_) {}
    }
    job.state = '已暂停'; this.updateDownloads();
    library.save(job).catch(() => this.toast('未能保存暂停状态'));
  }

  private suspendDownloads(): void {
    for (const job of this.downloads) {
      if (job.state === '下载中' || job.state === '等待中') { this.pauseDownload(job); }
    }
    this.downloadWorkerActive = false;
  }

  private resumeDownload(job: DownloadJob): void {
    if (this.exAccount !== '已登录') { this.toast('请先切换到 ExHentai 验证账号'); return; }
    this.confirmPlan(job, true);
  }

  private enqueueResume(job: DownloadJob): void {
    if (job.state !== '失败' && job.state !== '已暂停') { return; }
    if (this.downloadAttempts >= DOWNLOAD_BATCH && !this.serialBusy) { this.downloadAttempts = 0; }
    job.state = '等待中'; job.error = ''; this.updateDownloads(); this.startDownloads();
  }

  private removeDownload(job: DownloadJob): void {
    this.getUIContext().showAlertDialog({ title: '删除本机下载？', message: '已下载的页面和任务将被删除，站点收藏不受影响。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', action: () => {
        if (job.state === '下载中' || job.state === '等待中') { this.pauseDownload(job); }
        this.cacheOnly.delete(job.id); job.state = '删除中'; this.updateDownloads();
        library.remove(job.id).then(() => { this.downloads = this.downloads.filter((item: DownloadJob) => item.id !== job.id); })
          .catch(() => { job.state = '失败'; job.error = '删除失败'; this.updateDownloads(); });
      } }
    });
  }

  private openOffline(job: DownloadJob): void {
    const rows: ReaderPage[] = [];
    for (let i = 0; i < job.done; i++) {
      const row = new ReaderPage(); row.index = i; row.referrer = 'local';
      row.url = `${library.folder(job.id)}/${i}.img`; rows.push(row);
    }
    this.offlinePages = rows; this.offlineIndex = 0; this.offlineTools = true;
    this.offlineTitle = job.title;
  }

  private filteredJobs(): DownloadJob[] {
    return this.downloads.filter((job: DownloadJob) => this.downloadFilter === 0 ||
      (this.downloadFilter === 1 && ['下载中', '已暂停', '等待中'].includes(job.state)) ||
      (this.downloadFilter === 2 && job.state === '已完成') || (this.downloadFilter === 3 && job.state === '失败'));
  }

  @Builder
  downloadWorker() {
    Web({ src: 'about:blank', controller: this.downloadController })
      .width(1).height(1).opacity(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .onlineImageAccess(false).javaScriptAccess(true).domStorageAccess(true).fileAccess(false).mixedMode(MixedMode.None)
      .onHttpErrorReceive((event) => {
        if (!event.request.isMainFrame()) { return; }
        const warning = downloadLimit(event.response.getResponseCode());
        if (warning && this.downloads.some((job: DownloadJob) => job.state === '下载中' &&
          job.next === event.request.getRequestUrl())) { this.stopForLimit(warning); }
      })
      .onLoadIntercept((event) => {
        if (!event.data.isMainFrame()) { return false; }
        const target = event.data.getRequestUrl();
        return target !== 'about:blank' && !this.downloads.some((job: DownloadJob) => job.id === this.runningId &&
          job.state === '下载中' && job.next === target && target.startsWith('https://exhentai.org/s/'));
      })
  }

  @Builder
  downloadCenter() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        this.iconAction($r('app.media.ms_back'), '关闭下载中心', () => { this.downloadsOpen = false; })
        Text('下载中心').fontSize(24).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
        Text(`${(this.downloads.reduce((sum: number, job: DownloadJob) => sum + job.bytes, 0) / 1048576).toFixed(1)} MB`)
          .fontSize(14).fontColor(SUB)
      }.width('100%')
      Row({ space: 6 }) {
        ForEach(['全部', '任务', '已完成', '失败'], (name: string, i: number) => {
          this.chip(name, this.downloadFilter === i, () => { this.downloadFilter = i; })
        })
      }.width('100%')
      Text(`额度保护 · 本批已尝试 ${this.downloadAttempts} / ${DOWNLOAD_BATCH} 次（非账号余额）`)
        .fontSize(14).fontColor(ACCENT).width('100%')
      Text('离开应用自动暂停。下载保存在本机，切换账号后仍可离线阅读。').fontSize(13).fontColor(SUB).width('100%')
      List({ space: 12 }) {
        if (!this.filteredJobs().length) {
          ListItem() { this.notice(this.downloads.length ? '这个分组暂无任务' : '在 ExHentai 画廊详情点「下载」保存整本', $r('app.media.ms_download')) }
        }
        ForEach(this.filteredJobs(), (job: DownloadJob) => {
          ListItem() {
            Column({ space: 10 }) {
              Text(job.title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`${job.state} · ${job.done} / ${job.total} 页 · ${(job.bytes / 1048576).toFixed(1)} MB`).fontColor(SUB).fontSize(13)
              Progress({ value: job.done, total: job.total, type: ProgressType.Linear }).color(ACCENT).width('100%')
              if (job.error) { Text(job.error).fontSize(13).fontColor(SUB) }
              Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(4) } }) {
                if (job.done && job.state !== '删除中') { this.chip('阅读', true, () => this.openOffline(job)) }
                if (job.state === '下载中' || job.state === '等待中') { this.chip('暂停', false, () => this.pauseDownload(job)) }
                if (job.state === '已暂停' || job.state === '失败') {
                  this.chip(job.state === '失败' ? '重试' : '继续', true, () => this.resumeDownload(job))
                }
                if (job.state !== '删除中') { this.chip('删除', false, () => this.removeDownload(job)) }
              }
            }.alignItems(HorizontalAlign.Start).surfaceCard()
          }
        }, (job: DownloadJob) => `${job.id}:${job.state}:${job.done}:${job.error}`)
      }.layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%').backgroundColor(BG).transition(this.layerMotion(0, 24))
  }

  @Builder
  offlineReader() {
    Stack({ alignContent: Alignment.Top }) {
      PageStream({ scroller: this.offlineScroll, pages: $offlinePages, proxy: false, pending: false, limit: 760,
        onTap: (center: boolean) => { if (center) { this.offlineTools = !this.offlineTools; } },
        onPage: (row: ReaderPage) => { this.offlineIndex = row.index; } })
      if (this.offlineTools) {
        Row({ space: 10 }) {
          Text(this.offlineTitle).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(READER_INK)
          Text(`离线 · ${this.offlineIndex + 1} / ${this.offlinePages.length}`).fontColor(READER_SUB).fontSize(12)
        }.height(44).width('94%').padding({ left: 15, right: 15 }).readerGlass().margin({ top: 10 }).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height('100%').backgroundColor(SURFACE).transition(this.layerMotion(0, 24))
  }


  aboutToAppear(): void {
    if (!DEBUG) { webview.WebviewController.initializeWebEngine(); }
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      this.loadDownloads(ctx.filesDir);
      pageIndexDisk.init(`${ctx.cacheDir}/page-hints-v1`);
      artworkDisk.init(`${ctx.cacheDir}/artwork-v1`);
      catalogDisk.init(`${ctx.cacheDir}/catalog-v1`);
      ctx.resourceManager.getRawFileContent('eh-tags.tsv').then((data: Uint8Array) => {
        this.dictionary = util.TextDecoder.create('utf-8').decodeToString(data).split('\n');
        if (!this.isRm()) { this.candidates = this.suggestions(); }
        for (const row of this.dictionary) {
          const at = row.indexOf('\t');
          if (at > 0) { this.translated.set(row.slice(0, at), row.slice(at + 1).trim()); }
        }
        this.ruleDictionary = Array.from(this.translated.keys()).filter(validExTag);
        if (this.tagPanelOpen) { this.ruleMatches = this.ruleRows(); }
      }).catch(() => {});
      try {
        this.store = preferences.getPreferencesSync(ctx, { name: 'mangashelf' });
        this.favoriteRevision = this.store.getSync('favoriteRevision', 0) as number;
        this.history = this.store.getSync('searchHistory', []) as string[];
        this.shelfAlerts = this.store.getSync('shelfAlerts', true) as boolean;
        this.pinned = this.store.getSync('pinnedSearch', []) as string[];
        this.options = decodeFilters(this.store.getSync('exFilters', '{}') as string);
        const migrated = migrateHistory(this.history).slice(0, 30);
        const fixed = migrateHistory(this.pinned);
        if (JSON.stringify(migrated) !== JSON.stringify(this.history)) { this.saveArray('searchHistory', migrated); }
        if (JSON.stringify(fixed) !== JSON.stringify(this.pinned)) { this.saveArray('pinnedSearch', fixed); }
        this.history = migrated; this.pinned = fixed;
        this.liked = this.store.getSync('liked', []) as string[];
        this.blocked = (this.store.getSync('blockedTags', []) as string[]).filter(validExTag);
        const previous = this.store.getSync('cachePeriod:ExHentai', '') as string;
        if (previous && !this.store.hasSync('quietTagsV2')) {
          const quiet = this.store.getSync('muted', []) as string[];
          this.saveArray('quietTagsV2', ['ExHentai:' + previous].concat(quiet.filter(validExTag)));
        }
        this.refreshHighlights();
        this.rmWindow = preloadCount(Number(this.store.getSync('rmWindow', 20)));
        this.exWindow = preloadCount(Number(this.store.getSync('exWindow', 20)));
        this.railPreference = this.store.getSync('railSide', 'auto') as string;
        this.updateRailSide();
        this.narrow = this.store.getSync('narrow', true) as boolean;
        this.reducedMotion = this.store.getSync('reducedMotion', false) as boolean;
        const entries = this.store.getSync('readingHistoryV2', []) as string[];
        const saved = this.store.getSync('recentReading', '') as string;
        const migratedHistory = Array.isArray(entries) && entries[0] === 'v2';
        this.recent = decodeRecent(migratedHistory ? entries.slice(1).join('\n') : saved);
        if (!migratedHistory && !saved) {
          const legacyUrl = this.store.getSync('resume', '') as string;
          const legacyOffset = Number(this.store.getSync('position', 0));
          this.recent = remember([], legacyUrl, legacyOffset, true);
          if (this.recent.length > 0) {
            this.persistRecent();
          }
        }
      } catch (_) {
        this.message = '无法读取本机进度。';
      }
    }
    if (DEBUG && restoreNetwork(this.store)) { this.toggleProxy(); }
    else { this.checkAccount(true); }
  }

  private account(): string { return this.isRm() ? this.rmAccount : this.exAccount; }

  private setAccount(status: string): void {
    if (this.isRm()) { this.rmAccount = status; } else { this.exAccount = status; }
  }

  // A local namespace belongs to one verified login period. Opening the interactive
  // site can change accounts, so retire it before navigation. No cookie inspection.
  private retireCacheScope(): void {
    this.cacheGeneration++;
    if (!this.isRm()) { this.folderNames = []; this.folderCounts = []; this.folderId = -1; }
    if (this.isRm()) {
      this.pendingBooks = []; this.shelfMarks = []; this.markScope = ''; this.directoryHints = [];
      this.cloudHistory = new CatalogPage(); this.hiddenBooks = [];
      try { this.store?.deleteSync('hiddenBooks'); } catch (_) {}
      try { this.store?.deleteSync('rmDirectories'); } catch (_) {}
      try { this.store?.deleteSync('shelfMarksV1'); } catch (_) {}
    }
    this.cacheScope = '';
    setImageScope('');
    try {
      this.store?.deleteSync(`cachePeriod:${this.source}`);
      this.store?.flush().catch(() => {});
    } catch (_) { this.cacheDisabled = true; }
  }

  private useSiteCache(): void {
    let scope = '';
    try {
      if (!this.cacheDisabled && this.store && this.account() === '已登录') {
        const key = `cachePeriod:${this.source}`;
        let period = this.store.getSync(key, '') as string;
        if (!period) {
          period = util.generateRandomUUID();
          this.store.putSync(key, period);
          this.store.flush().catch(() => {});
        }
        scope = `${this.source}:${period}`;
      }
    } catch (_) { /* Only use memory if persistent preferences are unavailable. */ }
    if (this.source === 'ExHentai' && scope !== this.exScope) { this.exScope = scope; this.restoreTagSet(scope); }
    if (this.isRm() && scope !== this.markScope) {
      this.markScope = scope; this.shelfMarks = []; this.pendingBooks = []; this.directoryHints = [];
      this.cloudHistory = new CatalogPage(); this.hiddenBooks = [];
      try {
        const hidden = this.store?.getSync('hiddenBooks', []) as string[];
        this.hiddenBooks = scope && Array.isArray(hidden) && hidden[0] === scope ? hidden.slice(1, 1001) : [];
        const directories = this.store?.getSync('rmDirectories', []) as string[];
        if (scope && Array.isArray(directories) && directories[0] === scope) { this.directoryHints = directories.slice(1, 129); }
        const marks = this.store?.getSync('shelfMarksV1', []) as string[];
        if (scope && Array.isArray(marks) && marks[0] === scope) { this.shelfMarks = marks.slice(1, 1001); }
      } catch (_) {}
    }
    this.cacheScope = scope;
    setImageScope(scope);
  }

  private cacheKey(target: string): string {
    const revision = target.startsWith('https://exhentai.org/') ? `fav:${this.favoriteRevision}:` : '';
    try { return this.cacheScope ? cacheDigest(`${this.cacheScope}:${this.proxyOn}:${revision}${target}`) : ''; }
    catch (_) { return ''; }
  }

  private restoreSnapshot(target: string, key: string): Promise<CatalogPage | undefined> {
    return catalogDisk.get(key).then((raw: ArrayBuffer | undefined) => {
      if (!raw) { return undefined; }
      try {
        const saved = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(raw))) as CatalogSnapshot;
        if (!validSnapshot(saved.saved, Date.now()) || !sameCatalogUrl(saved.page.location, target) ||
          (saved.page.status !== 'ok' && saved.page.status !== 'empty')) { return undefined; }
        return saved.page;
      } catch (_) { catalogDisk.discard(key); return undefined; }
    });
  }

  private saveSnapshot(target: string, page: CatalogPage): void {
    if (page.status !== 'ok' && page.status !== 'empty') { return; }
    if (!sameCatalogUrl(page.location, target)) { return; }
    const key = this.cacheKey(target);
    if (!key) { return; }
    const snapshot = new CatalogSnapshot();
    snapshot.saved = Date.now(); snapshot.page = page;
    const encoded = new util.TextEncoder().encodeInto(JSON.stringify(snapshot));
    catalogDisk.put(key, encoded.buffer as ArrayBuffer);
  }

  private checkAccount(enter: boolean): void {
    this.cancelCatalog();
    this.autoEnter = enter;
    this.phase = 'account';
    if (this.account() !== '已登录') { this.setAccount('检查中…'); }
    this.fetchCatalog(this.isRm() ? SHELF : EX.home + 'favorites.php', true);
  }

  private requireLogin(status: string = '请登录'): void {
    this.tagPanelOpen = false;
    this.suspendDownloads();
    this.cancelCatalog();
    this.busy = false;
    this.phase = 'main';
    this.setAccount(status);
    this.retireCacheScope();
    this.retryAppend = '';
    this.invalidateSource();
    this.accountPanel = this.source;
    this.settings = true;
    this.drawer = false;
    this.commentsOpen = false;
    this.stopStrip();
    this.invalidateReader();
    stopPreload();
    this.stopGrip(); this.closeManualRail();
    this.reader = '';
    this.readerRows = [];
    this.catalog = new CatalogPage();
    this.listPage = undefined;
    this.detailCache.clear();
    this.embeds = new Map(); this.fullComments = [];
    this.shelfIntent = '';
    this.resume = '';
    clearImages();
  }

  private invalidateSource(): void {
    const view = this.isRm() ? this.rmView : this.exView;
    view.page = undefined; view.list = undefined;
    if (this.isRm()) { this.cloudHistory = new CatalogPage(); this.shelfHistory = []; this.shelfOrder = 0; this.shelfFilter = '全部'; this.rmSummary = ''; this.rmTime = ''; this.shelfPreview = []; this.shelfLoadedAt = 0; }
    else {
      this.profileEpoch++; this.profileBusy = false; this.profileName = ''; this.profileFunds = new AccountInfo();
      this.quota = new AccountInfo(); this.quotaAt = 0; this.quotaTime = ''; this.profileHath = ''; this.exScope = '';
      this.syncAttempted = false; this.restoreTagSet(''); this.galleryPages.clear();
    }
    this.scrollRestoreId++;
  }

  private clearReaderCaches(): void { this.galleryPages.clear(); clearImages(); }

  private setWindow(rm: boolean, value: number): void {
    const size = preloadCount(value);
    if (rm) { this.rmWindow = size; } else { this.exWindow = size; }
    try {
      this.store?.putSync(rm ? 'rmWindow' : 'exWindow', size);
      this.store?.flush().catch(() => this.toast('保存失败'));
    } catch (_) { this.toast('保存失败'); }
  }

  private toggleNarrow(): void {
    this.narrow = !this.narrow;
    try { this.store?.putSync('narrow', this.narrow); this.store?.flush().catch(() => this.toast('保存失败')); } catch (_) {}
  }

  private settleRail(left: boolean): void {
    this.railMotionId++;
    this.railTarget = left;
    this.railLeft = left;
    this.railMoving = false;
    this.railAlpha = 1;
    this.railShift = 0;
  }

  private railShown(): boolean {
    return !!this.reader && !this.compatibility && this.readerTotal > 0 &&
      (chapterEdge(this.readerPage, this.readerTotal) || this.railManual || this.seeking >= 0);
  }

  private updateRailSide(): void {
    const left = readerRailSide(this.railPreference, this.gripSide) === 'left';
    if (this.reducedMotion || !this.railShown()) { this.settleRail(left); return; }
    if (left === this.railTarget) { return; }
    this.railTarget = left;
    const id = ++this.railMotionId;
    this.railMoving = true;
    const enter = (): void => {
      this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut, onFinish: () => {
        if (id === this.railMotionId) { this.railMoving = false; }
      } }, () => { this.railAlpha = 1; this.railShift = 0; });
    };
    if (left === this.railLeft) { enter(); return; }
    this.getUIContext().animateTo({ duration: 100, curve: Curve.EaseIn, onFinish: () => {
      if (id !== this.railMotionId) { return; }
      if (!this.railShown()) { this.settleRail(left); return; }
      this.railLeft = left;
      this.railShift = left ? -9 : 9;
      setTimeout(() => { if (id === this.railMotionId) { enter(); } }, 16);
    } }, () => {
      this.railAlpha = 0;
      this.railShift = this.railLeft ? -9 : 9;
    });
  }

  private applyGrip(): void {
    if (!this.gripPending || this.seeking >= 0) { return; }
    this.gripSide = this.gripPending;
    this.gripPending = '';
    this.updateRailSide();
  }

  private startGrip(): void {
    if (this.gripActive || this.gripUnavailable || this.railPreference !== 'auto' ||
      !this.reader || this.compatibility) { return; }
    if (!canIUse('SystemCapability.MultimodalAwareness.Motion')) { this.gripUnavailable = true; return; }
    try {
      this.gripActive = true;
      motion.on('holdingHandChanged', this.gripListener);
    } catch (_) {
      this.gripActive = false;
      this.gripUnavailable = true;
    }
  }

  private stopGrip(): void {
    clearTimeout(this.gripTimer);
    this.gripPending = '';
    this.settleRail(readerRailSide(this.railPreference, this.gripSide) === 'left');
    if (!this.gripActive) { return; }
    this.gripActive = false;
    try { motion.off('holdingHandChanged', this.gripListener); } catch (_) {}
  }

  private setRailPreference(side: string): void {
    this.stopGrip();
    this.railPreference = side;
    this.updateRailSide();
    this.startGrip();
    try { this.store?.putSync('railSide', side); this.store?.flush().catch(() => this.toast('保存失败')); }
    catch (_) { this.toast('保存失败'); }
  }

  private closeManualRail(): void {
    clearTimeout(this.railTimer); this.railTimer = -1; this.railManual = false;
  }

  private armRailTimer(): void {
    clearTimeout(this.railTimer);
    this.railTimer = setTimeout(() => {
      if (this.seeking < 0) { this.getUIContext().animateTo(this.motion(180), () => this.closeManualRail()); }
    }, 5000);
  }

  private toggleRail(): void {
    if (chapterEdge(this.readerPage, this.readerTotal) || this.seeking >= 0) { return; }
    this.getUIContext().animateTo(this.motion(180), () => {
      if (this.railManual) { this.closeManualRail(); }
      else { this.railManual = true; this.armRailTimer(); }
    });
  }

  onPageShow(): void {
    const paused = this.backgroundAt;
    this.backgroundAt = 0;
    if (paused > 0 && Date.now() - paused >= 60000 && !this.busy && !this.reader && !this.active &&
      !this.detail && !this.settings && this.tab !== 3 && this.account() === '已登录') { this.loadCatalog(); }
    this.startGrip();
    if (this.hasStrip()) { this.trackStrip(); }
  }

  onPageHide(): void {
    this.suspendDownloads();
    this.backgroundAt = Date.now();
    this.stopGrip(); this.closeManualRail();
    this.commitPendingScroll();
    this.stopStrip();
    if (this.reader && this.readerRows.length) { this.storeReaderPosition(); }
    if (this.active) { this.flushSiteSession(); }
  }

  aboutToDisappear(): void {
    this.suspendDownloads();
    this.stopGrip(); this.closeManualRail();
    this.commitPendingScroll();
    this.cancelRestore();
    this.stopStrip();
    this.invalidateReader();
    stopPreload();
    this.cancelCatalog();
  }

  private hostOf(url: string): string {
    const match = /^https:\/\/([a-z0-9.-]+)(?=[/?#]|$)/i.exec(url);
    return match ? match[1].toLowerCase() : '';
  }

  private sourceOf(url: string): Source | undefined {
    const host = this.hostOf(url);
    for (const source of [RM, EH, EX]) {
      if (host === source.host || host === `www.${source.host}`) {
        return source;
      }
    }
    return undefined;
  }

  private allowed(url: string): boolean {
    const host = this.hostOf(url);
    // Rouman5's official email sign-in redirects here. This is not an importable source.
    return this.sourceOf(url) !== undefined || host === EH_FORUM_HOST ||
      (this.active === RM.name && host === RM_AUTH_HOST);
  }

  private flushSiteSession(): void {
    // Let ArkWeb save its own cookie store; never read or export cookie values.
    try {
      webview.WebCookieManager.saveCookieAsync().catch(() => {
        hilog.warn(0x0000, 'MangaShelf', 'ArkWeb session storage flush failed');
      });
    } catch (_) {
      hilog.warn(0x0000, 'MangaShelf', 'ArkWeb session storage flush could not start');
    }
  }

  private toggleProxy(): void {
    if (DEBUG && !this.switching) {
      this.suspendDownloads();
      this.switching = true;
      this.message = '';
      const enable = !this.proxyOn;
      const done = (): void => {
        this.proxyOn = enable;
        this.switching = false;
        this.checkAccount(!this.settings || this.account() !== '已登录');
      };
      try {
        changeNetwork(enable, this.store, done);
      } catch (_) {
        this.switching = false;
        this.message = '网络切换失败，请检查 ArkWeb。';
        if (this.account() === '未检查') { this.checkAccount(true); }
      }
    }
  }

  private open(url: string, position: number = 0): void {
    const source = this.sourceOf(url);
    if (!source) {
      this.message = '请输入 Rouman5、E-Hentai 或 ExHentai 的 HTTPS 链接。';
      return;
    }
    if (!this.active && source.name !== this.source && !(source === EH && !this.isRm())) { this.toast('请先切换到对应来源'); return; }
    if (isReader(url) && !this.active) { this.settings = false; this.startReader(url); return; }
    this.openSource(source, url, position);
  }

  private reconnectExHentai(): void {
    const now = Date.now();
    if (this.active !== EX.name || now - this.lastExReconnect < 1500) { return; }
    this.lastExReconnect = now;
    // Request a fresh homepage through ArkWeb, which handles the site's redirects and Set-Cookie.
    this.openSource(EX, EX.home, 0, true);
  }

  private openSource(source: Source, url: string, position: number = 0, revalidate: boolean = false): void {
    this.suspendDownloads();
    if (this.switching) { return; }
    this.clearReaderCaches();
    if (!this.active) {
      this.retireCacheScope();
      this.detailCache.clear(); this.listPage = undefined;
      this.catalog = new CatalogPage(); this.catalogError = '';
      this.embeds = new Map(); this.fullComments = [];
      this.setAccount('待验证'); this.invalidateSource();
    }
    this.cancelCatalog();
    this.busy = false;
    this.commitPendingScroll();
    this.cancelRestore();
    this.readingOffset = 0;
    this.observedScroll = false;
    if (position > 0) {
      this.restoreUrl = normalizedPage(url);
      this.restorePosition = position;
    }
    this.message = '';
    this.failed = false;
    this.loading = true;
    this.current = url;
    this.title = '';
    if (this.active.length > 0) {
      this.active = source.name;
      try {
        this.navigateWeb(this.controller, url, revalidate);
      } catch (_) {
        this.loading = false;
        this.failed = true;
        this.cancelRestore();
      }
    } else {
      this.controller = new webview.WebviewController();
      this.start = url;
      this.active = source.name;
    }
  }

  private leave(): void {
    this.commitPendingScroll();
    this.flushSiteSession();
    this.cancelRestore();
    this.active = '';
    this.invalidateSource();
    this.shelfIntent = '';
    this.detailCache.clear();
    this.listPage = undefined;
    this.checkAccount(true);
    this.controls = true;
    this.failed = false;
    this.loading = false;
  }

  private back(): void {
    try {
      if (this.controller.accessBackward()) {
        this.commitPendingScroll();
        this.cancelRestore();
        this.controller.backward();
        return;
      }
    } catch (_) {}
    this.leave();
  }

  onBackPress(): boolean {
    if (this.tagPanelOpen) { this.tagPanelOpen = false; return true; }
    if (this.favoriteOpen) { this.closeFavorite(); return true; }
    if (this.offlineTitle) { this.offlineTitle = ''; this.offlinePages = []; return true; }
    if (this.downloadsOpen) { this.downloadsOpen = false; return true; }
    if (this.reader) { this.closeReader(); return true; }
    if (this.active.length > 0) { this.back(); return true; }
    if (this.settings) {
      if (this.account() !== '已登录') { return false; }
      this.settings = false; return true;
    }
    if (this.drawer) { this.drawer = false; return true; }
    if (this.tab === 3 && !this.detail && this.manageRecent) { this.manageRecent = false; return true; }
    if (!this.isRm() && !this.detail && this.tab === 1 && (this.historyOpen || this.advanced)) {
      this.historyOpen = false; this.advanced = false; return true;
    }
    if (this.commentsOpen) { this.closeComments(); return true; }
    if (this.detail) { this.returnToList(); return true; }
    if (this.tab !== 0) { this.navigate(0); return true; }
    return false;
  }

  private save(): void {
    if (this.loading || this.failed || this.restoreUrl.length > 0) {
      return;
    }
    if (normalizedPage(this.current).startsWith('https://rouman5.com/')) { return; }
    const next = remember(this.recent, this.current, this.readingOffset, this.observedScroll);
    if (next !== this.recent) {
      this.recent = next;
      this.persistRecent();
    }
  }

  private persistRecent(): void {
    try {
      if (this.store) {
        this.store.putSync('readingHistoryV2', ['v2'].concat(encodeRecent(this.recent).split('\n').filter((line: string) => !!line)));
        this.store.deleteSync('recentReading');
        this.store.flush().catch(() => this.toast('阅读记录未能保存'));
      }
    } catch (_) { this.toast('阅读记录未能保存'); }
  }

  private commitPendingScroll(): void {
    if (this.saveTimer !== -1) {
      clearTimeout(this.saveTimer);
      this.saveTimer = -1;
      this.save();
    }
  }

  private cancelRestore(): void {
    if (this.restoreTimer !== -1) {
      clearTimeout(this.restoreTimer);
      this.restoreTimer = -1;
    }
    this.restoreUrl = '';
  }

  private restoreAfterLoad(attempt: number = 0): void {
    if (!this.restoreUrl || normalizedPage(this.current) !== this.restoreUrl || this.failed) {
      this.cancelRestore();
      return;
    }
    if (this.restoreTimer !== -1) {
      clearTimeout(this.restoreTimer);
    }
    this.restoreTimer = setTimeout(() => {
      this.restoreTimer = -1;
      if (this.failed || normalizedPage(this.current) !== this.restoreUrl) {
        this.cancelRestore();
        return;
      }
      try {
        if (this.controller.getPageHeight() > this.restorePosition) {
          this.controller.scrollTo(0, this.restorePosition, 0);
          this.readingOffset = this.restorePosition;
          this.cancelRestore();
          this.save();
          return;
        }
      } catch (_) {}
      if (attempt < 5) {
        this.restoreAfterLoad(attempt + 1);
      } else {
        this.cancelRestore();
      }
    }, 400);
  }

  private trackUrl(url: string): void {
    if (!this.allowed(url) || normalizedPage(this.current) === normalizedPage(url)) {
      return;
    }
    this.commitPendingScroll();
    this.current = url;
    this.readingOffset = 0;
    this.observedScroll = false;
  }

  @Builder
  action(label: string, run: () => void, primary: boolean = false) {
    Button(label).fontSize(14).fontColor(primary ? SURFACE : WHITE)
      .backgroundColor(primary ? MINT : PANEL).height(42).borderRadius(12).onClick(run)
  }

  private isRm(): boolean { return this.source === RM.name; }

  private motion(ms: number): AnimateParam {
    return { duration: this.reducedMotion ? 0 : ms, curve: Curve.EaseOut };
  }

  private layerMotion(x: number, y: number): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.translate({ x: x, y: y }).combine(TransitionEffect.OPACITY).animation(this.motion(260)),
      TransitionEffect.translate({ x: x, y: y }).combine(TransitionEffect.OPACITY).animation(this.motion(180)));
  }

  // Only animate the viewport transform, never the catalog, Web controller or image list layout.
  private revealContent(distance: number): void {
    if (this.reducedMotion) { return; }
    this.contentShift = distance;
    this.getUIContext().animateTo(this.motion(230), () => { this.contentShift = 0; });
  }

  private resetDetailStyle(): void {
    this.oldestFirst = false; this.tagsExpanded = false; this.summaryExpanded = false;
    this.floatingRead = false; this.heroTone = '79AFF6';
  }

  private changeSource(value: string, verify: boolean = true): void {
    this.dockHidden = false; this.dockTravel = 0;
    this.drawer = false;
    this.shelfIntent = '';
    if (value === this.source) { return; }
    this.retryAppend = '';
    const old = this.isRm() ? this.rmView : this.exView;
    old.page = this.account() === '已登录' && !this.shelfBusy && this.catalog.status !== '' &&
      (!this.busy || this.catalogRefreshing || this.phase === 'likes' || this.phase === 'preview' || this.phase === 'progress') ?
      this.catalog : undefined;
    old.extraPages = this.hasExtraPages;
    old.offset = old.page ? this.shellScroll.currentOffset().yOffset : 0;
    old.list = this.listPage; old.listError = this.listError;
    old.listOffset = this.listOffset; old.listExtraPages = this.listExtraPages;
    this.cancelCatalog(); this.phase = 'main'; this.busy = false;
    this.historyOpen = false; this.advanced = false; this.catalogError = ''; this.shelfMessage = ''; this.shelfBusy = false;
    this.scrollRestoreId++;
    old.tab = this.tab;
    old.group = this.group;
    old.query = this.query;
    old.submitted = this.submitted;
    old.tags = this.tags;
    old.excluded = this.excluded;
    old.draft = this.draft;
    old.excluding = this.excluding;
    old.detail = this.detail;
    this.leadTone = '75B6FA'; this.source = value;
    this.listPage = undefined;
    const next = this.isRm() ? this.rmView : this.exView;
    this.tab = next.tab;
    this.group = next.group;
    this.query = next.query;
    this.submitted = next.submitted;
    this.tags = next.tags;
    this.excluded = next.excluded;
    this.draft = next.draft;
    this.excluding = next.excluding;
    if (!this.isRm()) { this.candidates = this.suggestions(); }
    this.resetDetailStyle();
    this.detail = next.detail;
    this.resume = '';
    this.catalog = new CatalogPage();
    if (!verify) { return; }
    if (this.account() !== '已登录') { this.checkAccount(true); return; }
    if (!next.page) { this.loadCatalog(); return; }
    this.catalog = next.page; this.hasExtraPages = next.extraPages; this.listPage = next.list; this.listError = next.listError; this.listOffset = next.listOffset; this.listExtraPages = next.listExtraPages;
    this.useSiteCache();
    this.loadResume(); this.revealContent(16);
    if (!this.detail && this.tab !== 3) { this.loadCatalog(); }
    this.perf('source-resume', 0);
    const restoreId = this.scrollRestoreId;
    setTimeout(() => {
      if (restoreId === this.scrollRestoreId && !this.reader) {
        this.shellScroll.scrollTo({ xOffset: 0, yOffset: next.offset });
      }
    }, 50);
  }

  private navigate(tab: number): void {
    this.dockHidden = false; this.dockTravel = 0;
    if (tab === this.tab && !this.detail && this.phase === 'main' && !this.catalogError && tab !== 1) {
      this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0, animation: !this.reducedMotion });
      return;
    }
    this.manageRecent = false; this.historyLimit = 20;
    if (tab === 3 && this.tab !== 3) { this.historySource = '全部'; }
    this.historyOpen = false; this.advanced = false;
    const direction = tab < this.tab ? -18 : 18;
    this.listPage = undefined;
    this.tab = tab;
    this.shelfIntent = '';
    this.detail = '';
    this.loadCatalog();
    this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0 });
    this.revealContent(direction);
  }

  private cancelCatalog(): void {
    this.loadId++;
    this.catalogRefreshing = false;
    if (this.probeTimer !== -1) { clearTimeout(this.probeTimer); this.probeTimer = -1; }
    if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
  }

  private catalogHome(): string {
    return this.isRm() ? 'https://rouman5.com/home' : EX.home + ['', 'watched', 'popular'][this.feed];
  }

  private loadCatalog(next: string = '', preview?: CatalogItem): void {
    if (this.account() !== '已登录') { this.checkAccount(true); return; }
    this.scrollRestoreId++;
    this.cancelCatalog();
    this.catalogError = '';
    this.shelfMessage = '';
    this.shelfBusy = false;
    this.phase = 'main';
    this.retryAppend = '';
    this.append = next.length > 0;
    if (this.active) { this.busy = false; return; }
    let target = next || this.detail;
    if (!target) {
      if (this.tab === 0) { target = this.catalogHome(); }
      if (this.tab === 1) {
        if (this.isRm() && !this.submitted && !this.tags.length && this.vocabulary.length > 0) {
          this.busy = false; this.catalog = new CatalogPage(); return;
        }
        target = this.isRm() && !this.submitted && !this.tags.length ? 'https://rouman5.com/books' :
          searchUrl(this.source, this.submitted, this.tags, this.excluded, this.options);
      }
      if (this.tab === 2) { target = this.isRm() ? SHELF : favoritesUrl(this.folderId); }
      if (this.tab === 3 && this.isRm()) { target = HISTORY; }
    }
    if (!target) {
      this.busy = false; this.catalog = new CatalogPage();
      if (this.tab === 3 && !this.isRm()) { this.restoreCloudHistory(); }
      return;
    }
    this.useSiteCache();
    if (this.append) { this.fetchCatalog(target); return; }
    const preserve = (this.catalog.status === 'ok' || this.catalog.status === 'empty') &&
      sameCatalogUrl(this.catalog.location, target);
    if (!preserve) {
      this.hasExtraPages = false;
      const page = new CatalogPage();
      if (preview) {
        page.title = preview.title;
        if (!preview.cropW && !preview.cropH) { page.cover = preview.cover; }
      }
      this.catalog = page;
    }
    this.catalogRefreshing = preserve;
    this.fetchCatalog(target, preserve || !this.detail);
    // Do not let disk IO delay network navigation. Ignore stale callbacks after navigation, login or clear.
    const id = this.loadId;
    const generation = this.cacheGeneration;
    const snapshotKey = this.cacheKey(target);
    if (!preserve && !this.shelfIntent && !this.detail) {
      this.restoreSnapshot(target, snapshotKey).then((saved: CatalogPage | undefined) => {
        if (!saved || id !== this.loadId || generation !== this.cacheGeneration || !this.busy || !sameCatalogUrl(target, this.webTarget)) { return; }
        this.catalog = saved; this.catalogRefreshing = true;
        this.perf('catalog-disk', Date.now() - this.navigationStart);
      });
    }
  }

  // ArkWeb distinguishes a missing second argument from an explicit undefined header list.
  private navigateWeb(controller: webview.WebviewController, target: string, refresh: boolean): void {
    if (refresh) { controller.loadUrl(target, [{ headerKey: 'Cache-Control', headerValue: 'no-cache' }]); }
    else { controller.loadUrl(target); }
  }

  private fetchCatalog(target: string, refresh: boolean = false): void {
    const host = this.hostOf(target);
    if (host !== 'rouman5.com' && host !== 'exhentai.org' && !((this.reader || this.phase === 'embed') && host === 'e-hentai.org')) { return; }
    const id = this.loadId;
    this.navigationStart = Date.now();
    this.catalogNetworkHint = '';
    this.requestCacheGeneration = this.cacheGeneration;
    this.busy = true;
    this.webTarget = target;
    try { this.navigateWeb(this.catalogController, target, refresh); }
    catch (_) { this.perf('controller-not-ready', 0); } // Initial Web mounts with webTarget.
    this.probeTimer = setTimeout(() => {
      if (id === this.loadId && this.busy) { this.receiveCatalog(target, 0, true); }
    }, 150);
    this.timer = setTimeout(() => {
      if (id === this.loadId && this.busy) {
        if (this.phase === 'main' && this.reader && !this.readerRows.length && !this.retryingOpening &&
          this.reader === target && !this.backgroundAt && !this.compatibility) {
          this.perf('opening-timeout-retry', Date.now() - this.navigationStart);
          this.retryingOpening = true;
          this.cancelCatalog();
          this.fetchCatalog(target, true);
          return;
        }
        this.catalogNetworkHint = this.proxyOn ? '等待页面超时，请检查网络或代理' : '等待页面超时，请检查网络';
        this.catalogFailure();
      }
    }, 19000);
  }

  private openComments(): void {
    if (this.busy || !this.detail || this.isRm()) { return; }
    this.fullComments = this.catalog.comments;
    this.commentsError = false;
    this.commentsOpen = true;
    this.fetchComments();
    if (!this.busy) { this.queueEmbeds(); }
  }

  private fetchComments(): void {
    if (!this.commentsOpen || !this.catalog.moreComments || this.busy) { return; }
    this.commentsError = false;
    this.phase = 'comments';
    this.readingMoreComments = true;
    this.fetchCatalog(this.catalog.moreComments);
  }

  private closeComments(): void {
    this.cancelCatalog();
    this.phase = 'main';
    this.busy = false;
    this.embedQueue = [];
    this.readingMoreComments = false;
    this.commentsOpen = false;
  }

  private queueEmbeds(): void {
    const links: string[] = [];
    for (const comment of this.fullComments) {
      for (const part of comment.parts) {
        if (part.kind === 'gallery' && !this.embeds.has(part.preview) && !links.includes(part.preview)) { links.push(part.preview); }
      }
    }
    this.embedQueue = links.slice(0, 24);
    this.fetchEmbed();
  }

  private fetchEmbed(): void {
    if (!this.commentsOpen || this.busy || !this.embedQueue.length) { return; }
    const link = this.embedQueue.shift() ?? '';
    const host = this.hostOf(link);
    if (!/^https:\/\/(?:exhentai\.org|e-hentai\.org)\/g\/\d+\/[a-z0-9]+\/?$/i.test(link) ||
      (host !== EX.host && host !== EH.host)) { this.fetchEmbed(); return; }
    this.phase = 'embed';
    this.fetchCatalog(link);
  }

  private openCommentLink(link: string): void {
    if (!/^https?:\/\//i.test(link)) { return; }
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: link }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '没有可打开此链接的应用，可长按复制链接' });
    });
  }

  private copyCommentLink(link: string): void {
    pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, link)).then(() => {
      this.getUIContext().getPromptAction().showToast({ message: '已复制链接' });
    }).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: '无法复制链接' });
    });
  }

  private catalogFailure(): void {
    this.perf('navigation-failed', Date.now() - this.navigationStart, this.reader ? 'reader' : this.phase);
    if (this.phase === 'account') {
      this.cancelCatalog(); this.busy = false; this.phase = 'main';
      const retained = this.catalog.status === 'ok' || this.catalog.status === 'empty';
      if (this.account() !== '已登录') { this.setAccount('暂时无法验证'); this.settings = true; }
      this.catalogError = (this.catalogNetworkHint || '账号暂时无法验证，请检查网络后重试；登录记录未清除。') +
        (retained ? ' 已保留上次内容。' : '');
      this.toast(this.catalogError);
      return;
    }
    this.shelfIntent = '';
    this.cancelCatalog();
    this.busy = false;
    if (this.phase === 'prepend' || this.phase === 'repair') {
      this.phase = 'main'; this.pulling = false; this.toast('本页加载失败，请重试'); this.prefetchReader(); return;
    }
    if (this.phase === 'seek') {
      this.phase = 'main'; this.seeking = -1;
      this.toast('未找到目标页，已保留当前位置'); this.prefetchReader(); return;
    }
    if (this.reader) {
      this.readerFailureHint = this.catalogNetworkHint || '未取得有效阅读页面';
      this.readerError = true;
      return;
    }
    if (this.phase === 'embed') { this.fetchEmbed(); return; }
    if (this.phase === 'comments') { this.readingMoreComments = false; this.commentsError = true; return; }
    if (this.phase === 'likes') { this.phase = 'main'; this.toast('未能同步关注标签，已保留本机记录'); return; }
    if (this.phase === 'progress') { this.phase = 'main'; this.toast('未能刷新账号进度'); return; }
    if (this.phase === 'preview') { this.phase = 'main'; return; }
    this.retryAppend = this.append ? this.webTarget : '';
    if (!this.detail && !this.append && !this.catalog.items.length && this.requestCacheGeneration === this.cacheGeneration) {
      // Main-frame failures may arrive before the first asynchronous disk read completes.
      const id = this.loadId;
      const generation = this.cacheGeneration;
      const target = this.webTarget;
      this.restoreSnapshot(target, this.cacheKey(target)).then((saved: CatalogPage | undefined) => {
        if (!saved || this.busy || id !== this.loadId || generation !== this.cacheGeneration || this.reader || this.detail) { return; }
        this.catalog = saved;
        this.perf('catalog-disk-fallback', Date.now() - this.navigationStart);
      });
    }
    const retained = this.catalog.status === 'ok' || this.catalog.status === 'empty';
    this.catalogError = (this.catalogNetworkHint || '连接失败或超时，请检查网络后重试。') + (retained ? ' 已保留上次内容。' : '');
  }

  private retryProbe(id: number, url: string, attempt: number, early: boolean): void {
    if (this.probeTimer !== -1) { clearTimeout(this.probeTimer); }
    this.probeTimer = setTimeout(() => {
      this.probeTimer = -1;
      if (id === this.loadId && this.busy) { this.receiveCatalog(url, attempt, early); }
    }, early ? 180 : 500);
  }

  private perf(event: string, elapsed: number, extra: string = ''): void {
    if (!DEBUG) { return; }
    hilog.info(0x0000, 'MSPerf', '%{public}s %{public}s %{public}s %{public}dms %{public}s',
      this.isRm() ? 'RM' : 'EX', this.proxyOn ? 'proxy' : 'direct', event, elapsed, extra);
  }

  private receiveCatalog(url: string, attempt: number = 0, early: boolean = false): void {
    if (!this.busy || this.active || !sameCatalogUrl(url, this.webTarget)) { return; }
    const id = this.loadId;
    if (this.parsingLoad === id) { return; }
    if (this.probeTimer !== -1) { clearTimeout(this.probeTimer); this.probeTimer = -1; }
    this.parsingLoad = id;
    const script = this.reader && this.phase !== 'seek' ? this.readerScript() : CATALOG_SCRIPT;
    // Read the committed DOM, not the old document or the remaining image/font load.
    const timed = `(() => {
      const nav=performance.getEntriesByType('navigation')[0];
      if (document.readyState==='loading' || (${early} && performance.timeOrigin+2<${this.navigationStart})) return '';
      const t=performance.now(), data=JSON.parse(${script});
      data.networkMs=Math.round(nav?.responseStart||0);
      data.domMs=Math.round(nav?.domInteractive||0);
      data.parseMs=Math.round(performance.now()-t);
      return JSON.stringify(data);
    })()`;
    this.catalogController.runJavaScript(timed).then((value: string) => {
      if (this.parsingLoad === id) { this.parsingLoad = -1; }
      if (id !== this.loadId || !this.busy) { return; }
      let page: CatalogPage;
      try {
        const decoded = JSON.parse(value) as string | CatalogPage;
        page = typeof decoded === 'string' ? JSON.parse(decoded) as CatalogPage : decoded;
      } catch (_) {
        if (early) { this.retryProbe(id, url, attempt, true); } else { this.catalogFailure(); }
        return;
      }
      if (page?.status === 'ok' && sameCatalogUrl(page.location, url) && (!this.reader || !this.firstImageReported || page.readerCount === 1)) {
        const stage = this.reader ? (this.isRm() ? 'chapter-dom' : 'page-dom') :
          (this.phase !== 'main' ? `${this.phase}-dom` : (this.detail ? 'detail-dom' : 'list-dom'));
        this.perf(stage,
          Date.now() - this.navigationStart, `ttfb=${page.networkMs} dom=${page.domMs} parse=${page.parseMs}`);
      }
      if (page?.status === 'login' && sameCatalogUrl(page.location, url)) { this.requireLogin(); return; }
      if (this.reader && page && sameCatalogUrl(page.location, url)) {
        if (attempt === 4 && !page.readerCount && !page.items.length) { this.perf('reader-empty-dom', Date.now() - this.navigationStart); }
        if (this.phase === 'seek') {
          const links = page.items.map((item: CatalogItem) => item.url);
          const target = pageInGallery(this.reader, links, this.seekTarget);
          if (target) { this.startReader(target); return; }
          if (url === this.directory && links.length && galleryPageIndex(links[0]) === 0 && this.seekTarget >= links.length) {
            this.cancelCatalog(); this.fetchCatalog(`${this.directory}?p=${Math.floor(this.seekTarget / links.length)}`); return;
          }
          this.catalogFailure(); return;
        }
        if (this.reader.startsWith('https://rouman5.com/') && page.readerCount) {
          this.cancelCatalog(); this.busy = false;
          this.retryingOpening = false;
          this.readerData = page;
          this.readerTotal = page.readerCount;
          this.findChapters(page.chapters || []);
          this.acceptStrip(page);
          this.trackStrip();
          return;
        } else if (page.items.length) {
          const item = page.items[0];
          const row = new ReaderPage();
          row.index = Number(item.url);
          row.url = item.cover;
          row.referrer = url;
          if (this.phase === 'prepend' || this.phase === 'repair') {
            const offset = row.index - this.readerRows[0].index;
            const prepend = this.phase === 'prepend';
            if (!row.url || row.index !== galleryPageIndex(url) || (prepend ? !galleryNext(url, this.readerRows[0].referrer) :
              !sameCatalogUrl(this.readerRows[offset]?.referrer || '', url))) { this.catalogFailure(); return; }
            row.width = page.imageWidth || 0; row.height = page.imageHeight || 0;
            this.downloadCache.index(this.exScope, this.proxyOn, row.referrer, row.url, page.next, this.readerTotal);
            this.galleryPages.put(row, page.title, page.next, this.proxyOn, Date.now(), this.readerTotal, this.directory, page.previous);
            this.cancelCatalog(); this.busy = false; this.phase = 'main';
            if (prepend) { this.previousLink = page.previous; this.insertPrevious(row); }
            else {
              row.revision = (this.readerRows[offset].revision || 0) + 1;
              this.readerRows.splice(offset, 1, row);
            }
            this.prefetchReader(); return;
          }
          if (row.index !== galleryPageIndex(url) || row.index < 0 ||
            (this.readerRows.length > 0 && !galleryNext(this.readerRows[this.readerRows.length - 1].referrer, url))) {
            this.catalogFailure(); return;
          }
          this.readerTotal = this.readerTotal || page.total || 0;
          this.directory = galleryDirectory(url, page.directory || '') || this.directory;
          if (page.imageWidth && page.imageHeight) { row.width = page.imageWidth; row.height = page.imageHeight; }
          this.downloadCache.index(this.exScope, this.proxyOn, row.referrer, row.url, page.next, this.readerTotal);
          this.galleryPages.put(row, page.title, page.next, this.proxyOn, Date.now(), this.readerTotal, this.directory, page.previous);
          if (!this.readerRows.length) { this.previousLink = page.previous; }
          this.retryingOpening = false;
          this.readerRows.push(row);
          this.readerData = page;
          this.cancelCatalog(); this.busy = false;
          this.prefetchReader();
          return;
        }
        if (early || attempt < 23) {
          this.retryProbe(id, url, attempt + 1, early);
        } else { this.catalogFailure(); }
        return;
      }
      if (!page || !sameCatalogUrl(page.location, url) || page.status === 'unknown') {
        if (early || attempt < 5) { this.retryProbe(id, url, attempt + 1, early); }
        else { this.catalogFailure(); }
        return;
      }
      if (url.startsWith(favoritesUrl(-1)) && page.favoriteFolders?.length === 10) {
        this.folderNames = page.favoriteFolders; this.folderCounts = page.favoriteCounts;
      }
      if (this.phase !== 'account' && url === SHELF && (page.status === 'ok' || page.status === 'empty')) { this.recordShelf(page); }
      if (this.phase === 'account') {
        if (page.status !== 'ok' && page.status !== 'empty') { this.catalogFailure(); return; }
        this.cancelCatalog(); this.busy = false; this.phase = 'main';
        this.catalogError = '';
        this.setAccount('已登录');
        this.useSiteCache();
        if (this.isRm() && url === SHELF) { this.recordShelf(page); }
        if (this.requestCacheGeneration === this.cacheGeneration) { this.saveSnapshot(url, page); }
        if (this.autoEnter) { this.settings = false; }
        if (id === this.pendingGalleryLoad && !this.isRm() && this.tab === 3 && !this.detail && !this.backgroundAt &&
          galleryRows(this.recent).some((row: HistoryRow) => row.url === this.pendingGallery)) {
          const target = this.pendingGallery; this.pendingGallery = ''; this.pendingGalleryLoad = -1;
          this.startReader(target); return;
        }
        if (this.tab === 2 && !this.detail && (this.isRm() || this.folderId < 0)) {
          this.catalogError = '';
          this.catalog = page;
        } else { this.loadCatalog(); }
        return;
      }
      if (this.phase === 'likes') {
        this.cancelCatalog(); this.busy = false; this.phase = 'main';
        if (page.status !== 'ok' || !Array.isArray(page.hiddenTags)) { return; }
        this.hiddenTags = Array.from(new Set(page.hiddenTags.filter(validExTag)));
        this.watched = Array.from(new Set(page.tags.filter((tag: string) => validExTag(tag) && !this.hiddenTags.includes(tag))));
        const now = new Date();
        this.tagSyncTime = `${now.getMonth()+1}/${now.getDate()} ${now.getHours()}:${String(now.getMinutes()).padStart(2,'0')}`;
        if (this.exScope) {
          this.saveArray('siteTagsV2', [this.exScope, this.tagSyncTime].concat(this.watched, this.hiddenTags.map((tag: string) => '-' + tag)));
        }
        this.refreshHighlights();
        if (this.tagPanelOpen) { this.toast('已同步站点标签'); }
        return;
      }
      if (this.phase === 'embed') {
        this.cancelCatalog(); this.busy = false;
        if (page.status === 'ok' && page.title) {
          const next = new Map(this.embeds);
          next.set(url, page);
          if (next.size > 48) { next.delete(next.keys().next().value as string); }
          this.embeds = next;
        }
        this.fetchEmbed();
        return;
      }
      if (this.phase === 'comments') {
        if (page.status !== 'ok' || page.moreComments || (!page.comments.length && this.fullComments.length)) {
          this.catalogFailure();
          return;
        }
        this.cancelCatalog();
        this.busy = false;
        this.fullComments = page.comments;
        this.readingMoreComments = false;
        this.queueEmbeds();
        return;
      }
      this.cancelCatalog();
      this.busy = false;
      if (this.isRm() && page.tags.length && !this.detail) {
        this.vocabulary = Array.from(new Set(this.vocabulary.concat(page.tags)));
      }
      if (this.phase === 'progress') {
        this.phase = 'main';
        if (page.status !== 'ok') { this.toast('未能刷新账号进度'); return; }
        const row = page.items.find((item: CatalogItem) => normalizedPage(item.url) === normalizedPage(this.detail));
        if (!this.detail && this.tab === 2) { this.catalog = page; }
        if (this.requestCacheGeneration === this.cacheGeneration) { this.saveSnapshot(url, page); }
        if (this.listPage && this.tab === 2) { this.listPage = page; }
        if (row) {
          this.catalog.resumeUrl = row.resumeUrl;
          this.loadResume();
          this.detailCache.set(this.detail, this.catalog);
        }
        return;
      }
      if (this.phase === 'preview') {
        this.phase = 'main';
        if (this.requestCacheGeneration === this.cacheGeneration) { this.saveSnapshot(url, page); }
      } else {
        if (this.isRm() && this.tab === 2 && !this.detail) {
          for (const row of page.items) {
            const cached = this.detailCache.get(row.url);
            if (cached) { cached.resumeUrl = row.resumeUrl; cached.shelfAction = 'saved'; }
          }
        }
        if (this.isRm() && this.tab === 1 && !this.submitted && !this.tags.length && !this.detail) { page.items = []; page.next = ''; }
        if (this.append) {
          this.hasExtraPages = true;
          const prev = this.catalog.items;
          page.items = prev.concat(page.items.filter((item: CatalogItem) => !prev.some((old: CatalogItem) => old.url === item.url)));
        }
        if (this.append && this.detail && !this.isRm()) {
          page.comments = this.catalog.comments;
          page.moreComments = this.catalog.moreComments;
        }
        if (!this.detail && !this.append && this.requestCacheGeneration === this.cacheGeneration) { this.saveSnapshot(url, page); }
        if (!this.detail && !this.append && this.hasExtraPages && sameCatalogUrl(this.catalog.location, url) && page.status === 'ok') {
          const latest = new Map<string, CatalogItem>();
          for (const item of page.items) { latest.set(item.url, item); }
          const oldItems = this.catalog.items;
          page.items = oldItems.map((item: CatalogItem) => latest.get(item.url) ?? item)
            .concat(page.items.filter((item: CatalogItem) => !oldItems.some((old: CatalogItem) => old.url === item.url)));
          page.next = this.catalog.next;
        }
        if (this.append) { page.location = this.catalog.location; }
        if (url === HISTORY && this.isRm() && (page.status === 'ok' || page.status === 'empty')) {
          this.cloudHistory = page;
          if (this.shelfOrder === 2) { this.shelfHistory = page.items.map((item: CatalogItem) => item.url); }
        }
        this.catalog = page;
        this.loadResume();
        if (this.detail && page.status === 'ok') {
          if (this.isRm() && this.tab === 2 && this.listPage) {
            const entry = this.listPage.items.find((book: CatalogItem) => normalizedPage(book.url) === normalizedPage(this.detail));
            if (entry) { this.matchDirectory(entry, page.items); }
          }
          this.detailCache.delete(this.detail);
          this.detailCache.set(this.detail, page);
          if (this.detailCache.size > 12) { this.detailCache.delete(this.detailCache.keys().next().value as string); }
          if (this.shelfIntent) { this.openShelfChapter(); return; }
        }
        if (!this.isRm() && !this.detail && !this.syncAttempted && page.status === 'ok') {
          this.syncLikes();
        } else if (!this.detail && this.isRm() && this.tab === 0 && Date.now() - this.shelfLoadedAt > 30000) {
          this.phase = 'preview';
          this.fetchCatalog(SHELF, true);
        }
      }
    }).catch(() => {
      if (this.parsingLoad === id) { this.parsingLoad = -1; }
      if (id === this.loadId && this.busy) {
        if (early) { this.retryProbe(id, url, attempt, true); } else { this.catalogFailure(); }
      }
    });
  }

  private suggestions(): string[] {
    let text = this.draft.trim().toLowerCase();
    if (!text) { return []; }
    if (!this.isRm()) {
      if (text === '眼镜' || text === '眼鏡') { text = 'glasses'; }
      if (text === '全彩') { text = 'full color'; }
      if (text === '中文') { text = 'chinese'; }
      const exact: string[] = [];
      const prefix: string[] = [];
      const part: string[] = [];
      const used = this.excluding ? this.excluded : this.tags;
      for (const entry of this.dictionary) {
        const fields = entry.split('\t');
        const tag = fields[0];
        if (used.includes(tag)) { continue; }
        const name = tag.substring(tag.indexOf(':') + 1);
        if (tag === text || name === text || fields[1] === text) { exact.push(tag); }
        else if (prefix.length < 9 && (tag.startsWith(text) || name.startsWith(text) || fields[1]?.startsWith(text))) { prefix.push(tag); }
        else if (part.length < 9 && (tag.includes(text) || fields[1]?.includes(text))) { part.push(tag); }
      }
      const discovered = EX_TAGS.concat(this.catalog.tags).filter((tag: string) => tag.includes(text) && !used.includes(tag));
      const manual = validExTag(text) && !used.includes(text) ? [text] : [];
      return Array.from(new Set(exact.concat(prefix, part, discovered, manual))).slice(0, 9);
    }
    const aliases = new Map<string, string>([['恋','戀'], ['爱','愛'], ['动','動'], ['险','險'], ['悬','懸'], ['剧','劇'], ['职','職'], ['单','單']]);
    text = text.split('').map((ch: string) => aliases.get(ch) ?? ch).join('');
    return this.vocabulary.filter((tag: string) => tag.toLowerCase().includes(text) && !this.tags.includes(tag)).slice(0, 7);
  }

  private selectTag(tag: string): void {
    if (this.excluding) {
      this.tags = this.tags.filter((key: string) => key !== tag);
      if (!this.excluded.includes(tag)) { this.excluded = this.excluded.concat([tag]); }
    } else {
      this.excluded = this.excluded.filter((key: string) => key !== tag);
      if (!this.tags.includes(tag)) { this.tags = this.tags.concat([tag]); }
    }
    if (!this.isRm()) {
      this.query = this.query.trimEnd().slice(0, -this.draft.length).replace(/[,，\s]+$/, '');
      this.draft = ''; return;
    }
    this.draft = '';
    this.loadCatalog();
  }

  private openShelfChapter(): void {
    const intent = this.shelfIntent;
    this.shelfIntent = '';
    if (!intent) { return; }
    const target = intent === 'first' ? this.catalog.firstUrl : this.resume;
    if (target && isReader(target) && workKey(target) === normalizedPage(this.detail)) {
      this.startReader(target);
    } else { this.toast('未取得章节，请从目录选择'); }
  }

  private followItem(item: CatalogItem, intent: string = ''): void {
    this.shelfIntent = intent;
    if (isReader(item.url)) { this.startReader(item.url); return; }
    if ((this.isRm() && this.hostOf(item.url) === RM.host) || (!this.isRm() && this.hostOf(item.url) === EX.host)) {
      if (!this.detail) {
        this.listPage = this.catalog;
        this.listExtraPages = this.hasExtraPages;
        this.listOffset = this.shellScroll.currentOffset().yOffset;
        this.listError = this.catalogError;
      }
      this.resetDetailStyle();
      this.detail = item.url;
      this.resume = '';
      const cached = this.detailCache.get(item.url);
      if (cached) {
        this.scrollRestoreId++;
        this.cancelCatalog(); this.busy = false; this.catalogError = ''; this.shelfMessage = '';
        this.catalog = cached;
        this.loadResume();
        this.openShelfChapter();
      } else { this.loadCatalog('', item); }
      this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0 });
      this.revealContent(32);
    }
  }

  private resumeShelfItem(item: CatalogItem): void {
    if (this.isRm() && this.tab === 2 && !this.detail && isReader(item.resumeUrl) &&
      workKey(item.resumeUrl) === normalizedPage(item.url)) {
      // The shelf already supplies the account's chapter. No detail navigation is needed.
      this.startReader(item.resumeUrl);
    } else { this.followItem(item, 'resume'); }
  }

  private returnToList(): void {
    this.dockHidden = false; this.dockTravel = 0;
    this.revealContent(-24);
    this.shelfIntent = '';
    this.detail = '';
    if (!this.listPage) { this.loadCatalog(); return; }
    const pendingProgress = this.phase === 'progress' && this.busy && this.tab === 2;
    if (!pendingProgress) { this.cancelCatalog(); this.phase = 'main'; this.busy = false; }
    this.catalog = this.listPage;
    this.hasExtraPages = this.listExtraPages;
    this.catalogError = this.listError;
    const offset = this.listOffset;
    const restoreId = ++this.scrollRestoreId;
    this.listPage = undefined;
    setTimeout(() => {
      if (restoreId === this.scrollRestoreId && !this.detail && !this.reader) {
        this.shellScroll.scrollTo({ xOffset: 0, yOffset: offset });
      }
    }, 75);
  }

  private addToShelf(): void {
    if (!this.detail || !this.isRm() || this.busy || this.shelfBusy || this.catalog.shelfAction !== 'add') { return; }
    const target = this.detail;
    if (!sameCatalogUrl(this.webTarget, target)) {
      this.loadCatalog();
      this.shelfMessage = '正在刷新站点书架状态，加载后可再次点击加入。';
      return;
    }
    this.shelfBusy = true;
    this.catalogController.runJavaScript(`(() => {
      if(location.href!==${JSON.stringify(target)}) return false;
      const b=[...document.querySelectorAll('.site-book-actions button')].find(n=>/放入書架|加入書架/.test(n.textContent));
      if(!b || b.disabled) return false; b.click(); return true;
    })()`).then((result: string) => {
      if (this.detail !== target) { return; }
      if (result !== 'true') { this.shelfBusy = false; this.shelfMessage = '无法操作站点书架'; return; }
      this.verifyShelf(target);
    }).catch(() => { this.shelfBusy = false; this.shelfMessage = '无法操作站点书架'; });
  }

  private verifyShelf(target: string, attempt: number = 0): void {
    setTimeout(() => {
      if (this.detail !== target || !this.shelfBusy) { return; }
      this.catalogController.runJavaScript(`(() => JSON.stringify({location:location.href,
        saved:[...document.querySelectorAll('.site-book-actions button')].some(n=>/移出書架|移除書架|已在書架|已加入書架/.test(n.textContent))}))()`).then((value: string) => {
        if (this.detail !== target || !this.shelfBusy) { return; }
        const decoded = JSON.parse(value) as string;
        const verified = JSON.parse(decoded) as ShelfVerification;
        if (sameCatalogUrl(verified.location, target) && verified.saved) {
          this.shelfBusy = false;
          this.catalog.shelfAction = 'saved';
          this.detailCache.set(this.detail, this.catalog);
          this.shelfLoadedAt = 0;
          this.shelfMessage = '已加入站点书架';
        } else if (attempt < 9) { this.verifyShelf(target, attempt + 1); }
        else { this.shelfBusy = false; this.shelfMessage = '站点未确认，请检查登录或在站点管理作品'; }
      }).catch(() => { this.shelfBusy = false; this.shelfMessage = '未能确认书架状态'; });
    }, 550);
  }

  private loadResume(): void {
    this.resume = '';
    if (!this.isRm() || !this.detail || this.catalog.shelfAction !== 'saved') { return; }
    const key = normalizedPage(this.detail);
    const row = this.tab === 2 ? this.listPage?.items.find((item: CatalogItem) => normalizedPage(item.url) === key) : undefined;
    const url = row ? row.resumeUrl : this.catalog.resumeUrl;
    if (isReader(url) && workKey(url) === key) { this.resume = normalizedPage(url); }
  }

  private resumeTitle(): string {
    return this.catalog.items.find((item: CatalogItem) => normalizedPage(item.url) === this.resume)?.title ||
      '第 ' + this.resume.split('/').pop() + ' 话';
  }

  private stopStrip(): void {
    this.stripGeneration++;
    if (this.stripTimer !== -1) { clearTimeout(this.stripTimer); this.stripTimer = -1; }
  }

  private invalidateReader(): void {
    this.guardMs = 0; this.firstSourceMs = -1; this.firstReadyMs = -1;
    this.readerEpoch++; this.pulling = false; this.jumpId++; this.previewIndex = -1;
    clearTimeout(this.previewTimer); this.previewTimer = -1;
  }

  private readerScript(): string {
    if (!this.isRm()) { return READER_SCRIPT; }
    // Let the existing loader begin the next two pages during the first-page paint guard.
    const count = this.compatibility ? this.rmWindow : (this.firstImageReported ?
      Math.max(this.rmWindow, this.requested - this.readerPage) : Math.max(1, Math.min(3, this.rmWindow)));
    const start = this.compatibility ? -1 : this.stripTail();
    const current = this.compatibility ? -1 : this.readerPage;
    return `(() => {window.msWindow=${count};window.msStart=${start};window.msCurrent=${current};return ${READER_SCRIPT};})()`;
  }

  private useOfficial(): void {
    if (!this.hasStrip() || this.compatibility) { return; }
    this.compatibility = true;
    this.stopGrip(); this.closeManualRail();
    this.invalidateReader();
    stopPreload();
    this.seeking = -1;
    this.readerRows = [];
    this.catalogController.runJavaScript(`document.querySelectorAll('.site-reader-canvas img[id^="image_"]')[${this.readerPage}]?.scrollIntoView({block:'start'})`).catch(() => {});
    this.trackStrip();
  }

  private acceptStrip(page: CatalogPage): void {
    if (this.compatibility) { this.readerPage = page.readerIndex; this.buffered = page.readyCount; return; }
    const before = this.readerRows.length;
    const frames = JSON.parse(page.frames || '[]') as ReaderPage[];
    if (!Array.isArray(frames)) { this.useOfficial(); return; }
    this.guardMs = page.guardMs || 0;
    if (!before && page.pendingImage) {
      if (this.firstSourceMs < 0) { this.firstSourceMs = Date.now() - this.readerOpenAt; }
      if (page.pendingReady && this.firstReadyMs < 0) { this.firstReadyMs = Date.now() - this.readerOpenAt; }
    }
    if (!frames.length && page.pendingImage && this.account() === '已登录' && sameCatalogUrl(page.location, this.reader)) {
      const hit = cachedStripFrame(this.reader, this.stripTail(), page.pendingImage, this.proxyOn);
      if (hit) {
        frames.push(hit);
        if (!before) { this.perf('layout-reuse', Date.now() - this.readerOpenAt); }
      }
    }
    if (!before && !frames.length && page.pendingImage && !this.initialWarm && page.readerIndex === this.readerPage &&
      sameCatalogUrl(page.location, this.reader)) {
      this.initialWarm = page.pendingImage;
      imageBytes(page.pendingImage, this.reader, this.proxyOn, true, undefined, true).catch(() => {});
    }
    for (const frame of frames) {
      if (frame.index !== this.stripTail() || !sameCatalogUrl(frame.referrer, this.reader) ||
        !Array.isArray(frame.rects) || (frame.rects.length > 0 && !completeLayout(frame))) { break; }
      this.readerRows.push(frame);
    }
    if (before !== this.readerRows.length) { this.stalled = 0; }
    else if (this.stripTail() < this.stripEnd() && ++this.stalled >= 42 && this.stripTail() <= this.readerPage + 1) {
      this.useOfficial(); return;
    }
    if (!before && this.readerRows.length) {
      this.perf('first-layout', Date.now() - this.readerOpenAt,
        `source=${this.firstSourceMs} ready=${this.firstReadyMs} guardRemaining=${this.guardMs}`);
    }
    this.prefetchReader();
  }

  private stripTail(): number { return this.stripBase + this.readerRows.length; }

  private stripEnd(): number {
    return Math.min(this.readerData.readerCount, Math.max(this.requested, windowEnd(this.readerPage, this.rmWindow)));
  }

  private trackStrip(): void {
    if (this.pulling) { return; }
    this.stopStrip();
    if (!this.compatibility && !this.firstImageReported && this.readerRows.length > 0) { return; }
    if (!this.compatibility && this.stripTail() >= this.stripEnd()) { return; }
    const generation = this.stripGeneration;
    const id = this.loadId;
    this.stripTimer = setTimeout(() => {
      if (generation !== this.stripGeneration || id !== this.loadId || !this.reader) { return; }
      this.catalogController.runJavaScript(this.readerScript()).then((value: string) => {
        if (generation !== this.stripGeneration || id !== this.loadId) { return; }
        const decoded = JSON.parse(value) as string | CatalogPage;
        const page = typeof decoded === 'string' ? JSON.parse(decoded) as CatalogPage : decoded;
        if (page.readerCount && sameCatalogUrl(page.location, this.reader)) { this.acceptStrip(page); }
        if (generation === this.stripGeneration) { this.trackStrip(); }
      }).catch(() => {
        if (id !== this.loadId || generation !== this.stripGeneration) { return; }
        if (!this.compatibility && ++this.stalled >= 42) { this.useOfficial(); } else { this.trackStrip(); }
      });
    }, this.stripDelay());
  }

  private stripDelay(): number {
    if (this.compatibility) { return 500; }
    if (this.stalled >= 42) { return 3000; }
    if (this.guardMs > 0) { return Math.max(45, Math.min(480, this.guardMs + 8)); }
    if (!this.stalled || (!this.firstImageReported && this.stalled < 6)) { return 120; }
    return 500;
  }

  private startReader(url: string, allowCache: boolean = true): void {
    if (!isReader(url)) { return; }
    this.readerOpenAt = Date.now();
    this.firstImageReported = false;
    this.cachedGalleryStart = false; this.initialWarm = '';
    this.cancelCatalog();
    this.stopStrip();
    stopPreload();
    this.phase = 'main';
    this.invalidateReader();
    this.previousLink = '';
    this.buffered = 0;
    const sameBook = !!this.reader && workKey(this.reader) === workKey(url);
    if (!sameBook) {
      this.chapterLinks = [];
      this.directory = galleryDirectory(url, this.detail);
      this.readerTotal = this.directory ? parseInt(this.catalog.fields?.find((field: GalleryField) => field.label === '总页数')?.value.replace(/,/g, '') || '0') || 0 : 0;
    }
    this.seeking = -1; this.stripBase = 0;
    this.prevChapter = ''; this.nextChapter = '';
    this.reader = normalizedPage(url);
    if (this.isRm()) {
      this.readerTotal = 0;
      if (sameBook && this.chapterLinks.length) { this.setChapters(this.chapterLinks); }
    }
    this.readerResumeUrl = this.reader;
    this.readerRows = [];
    this.compatibility = false;
    this.closeManualRail(); this.applyGrip(); this.settleRail(this.railTarget); this.startGrip();
    this.stalled = 0;
    this.requested = 0;
    this.warming.clear();
    this.warmFailures.clear();
    this.readerData = new CatalogPage();
    this.readerError = false; this.retryingOpening = false; this.readerFailureHint = '';
    this.readerPage = Math.max(0, galleryPageIndex(this.reader));
    if (allowCache && !this.isRm() && this.account() === '已登录') {
      const cached = this.galleryPages.take(this.reader, this.proxyOn, Date.now(),
        (imageUrl: string) => hasImageBytes(imageUrl, this.proxyOn));
      if (cached) {
        this.cachedGalleryStart = true;
        this.readerTotal = cached.total || this.readerTotal;
        this.directory = cached.directory || this.directory;
        this.readerData.title = cached.title;
        this.readerData.next = cached.next;
        this.previousLink = cached.previous;
        this.readerRows = [cached.page];
        this.busy = false;
        this.perf('page-resolution-cache', Date.now() - this.readerOpenAt);
        return;
      }
    }
    this.fetchCatalog(this.reader, this.isRm());
  }

  private refreshGalleryPage(page: ReaderPage): void {
    if (!this.reader || this.phase !== 'main' || !this.readerRows.some((row: ReaderPage) => row.referrer === page.referrer) || galleryPageIndex(page.referrer) < 0) { return; }
    this.galleryPages.remove(page.referrer, this.proxyOn);
    discardImageBytes(page.url, this.proxyOn);
    this.cachedGalleryStart = false;
    this.cancelCatalog(); this.phase = 'repair'; this.fetchCatalog(page.referrer);
  }

  private insertPrevious(row: ReaderPage): void {
    this.pulling = false;
    if (row.index + 1 !== this.readerRows[0]?.index) { return; }
    if (this.isRm()) { this.stripBase = row.index; }
    this.readerRows.unshift(row);
    this.readerPage = row.index; this.readerResumeUrl = row.referrer;
    this.readerScroll.scrollToIndex(0, false, ScrollAlign.END);
  }

  private previousPage(): void {
    const head = this.readerRows[0];
    if (!head || !head.index || this.pulling || this.phase !== 'main' || !this.firstImageReported) { return; }
    if (this.isRm()) {
      this.pulling = true; this.stopStrip(); this.readPreviousStrip(this.readerEpoch, head.index - 1, 0); return;
    }
    if (!galleryNext(this.previousLink, head.referrer)) { this.seekPage(head.index - 1); return; }
    this.pulling = true;
    this.cancelCatalog(); this.phase = 'prepend'; this.fetchCatalog(this.previousLink);
  }

  private readPreviousStrip(epoch: number, index: number, attempt: number): void {
    if (epoch !== this.readerEpoch || !this.pulling) { return; }
    if (attempt >= 32) { this.pulling = false; this.toast('上一页加载失败，请再次下拉'); this.trackStrip(); return; }
    const script = `(() => {window.msWindow=1;window.msStart=${index};window.msCurrent=${index};return ${READER_SCRIPT};})()`;
    this.catalogController.runJavaScript(script).then((value: string) => {
      if (epoch !== this.readerEpoch || !this.pulling) { return; }
      const decoded = JSON.parse(value) as string | CatalogPage;
      const page = typeof decoded === 'string' ? JSON.parse(decoded) as CatalogPage : decoded;
      const frame = (JSON.parse(page.frames || '[]') as ReaderPage[])[0];
      if (frame && frame.index === index && sameCatalogUrl(page.location, this.reader) && sameCatalogUrl(frame.referrer, this.reader) &&
        Array.isArray(frame.rects) && (!frame.rects.length || completeLayout(frame))) {
        this.insertPrevious(frame); this.trackStrip(); return;
      }
      setTimeout(() => this.readPreviousStrip(epoch, index, attempt + 1), 250);
    }).catch(() => { setTimeout(() => this.readPreviousStrip(epoch, index, attempt + 1), 300); });
  }

  private storeReaderPosition(): void {
    try {
      if (this.reader.startsWith('https://rouman5.com/')) { return; }
      const prior = this.recent.find((entry: ReadingProgress) => workKey(entry.url) === workKey(this.readerResumeUrl));
      this.recent = remember(this.recent, this.readerResumeUrl, 0, false,
        galleryDirectory(this.readerResumeUrl, this.detail) ? this.catalog.title : prior?.title || this.readerData.title);
      this.persistRecent();
    } catch (_) {}
  }

  private closeReader(): void {
    this.phase = 'main';
    this.invalidateReader();
    stopPreload();
    this.stopStrip();
    const rm = this.reader.startsWith('https://rouman5.com/');
    const work = workKey(this.reader);
    const refresh = rm && (this.detail ? this.catalog.shelfAction === 'saved' && work === normalizedPage(this.detail) :
      this.tab === 2 && this.catalog.items.some((item: CatalogItem) => normalizedPage(item.url) === work));
    if (this.readerRows.length) { this.storeReaderPosition(); }
    this.cancelCatalog();
    this.busy = false;
    this.stopGrip(); this.closeManualRail();
    this.reader = '';
    this.readerRows = [];
    this.readerData = new CatalogPage();
    if (refresh) { this.phase = 'progress'; this.fetchCatalog(SHELF, true); }
    else if (rm && !this.detail && this.tab === 3) { this.loadCatalog(); }
  }

  private retryReader(): void {
    this.cancelCatalog();
    this.readerError = false; this.retryingOpening = true;
    if (!this.firstImageReported) { this.readerOpenAt = Date.now(); }
    this.fetchCatalog(this.webTarget, true);
  }

  private updateBuffered(): void {
    const end = windowEnd(this.readerPage, this.isRm() ? this.rmWindow : this.exWindow);
    let count = 0;
    const offset = this.readerRows[0]?.index ?? 0;
    for (let i = Math.max(this.readerPage, offset); i < Math.min(end, offset + this.readerRows.length); i++) {
      if (hasImageBytes(this.readerRows[i - offset].url, this.proxyOn)) { count++; }
    }
    this.buffered = count;
  }

  private warmPage(item: ReaderPage): void {
    const epoch = this.readerEpoch;
    this.warming.set(item.index, item);
    imageBytes(item.url, item.referrer, this.proxyOn, true, undefined, true).catch(() => {
      if (epoch === this.readerEpoch && this.warming.get(item.index) === item) {
        this.warmFailures.set(item.index, Date.now() + 5000);
      }
    }).finally(() => {
      if (epoch !== this.readerEpoch || this.warming.get(item.index) !== item) { return; }
      this.warming.delete(item.index);
      this.updateBuffered();
      // Continue from the completed row, not from an evicted earlier row: avoid an eviction/download loop.
      this.prefetchReader(false, item.index + 1);
    });
  }

  private prefetchReader(demand: boolean = false, from: number = 0): void {
    if (!this.firstImageReported || this.readerError || !this.reader || !this.readerRows.length) { return; }
    // Gallery readers can open in the middle of a book.
    const offset = this.readerRows[0].index;
    const end = windowEnd(this.readerPage, this.isRm() ? this.rmWindow : this.exWindow);
    for (const item of this.warming.values()) {
      if (item.index < this.readerPage - 1 || item.index >= end) {
        this.warming.delete(item.index);
        cancelImageWarmup(item.url, this.proxyOn);
      }
    }
    // Reserve a slot for a visible page. The current page is requested by PageStream, not by the warmup queue.
    for (let i = Math.max(from, offset, this.readerPage + 1); i < Math.min(end, offset + this.readerRows.length) && this.warming.size < 2; i++) {
      const row = this.readerRows[i - offset];
      if (!this.warming.has(row.index) && !hasImageBytes(row.url, this.proxyOn) &&
        (this.warmFailures.get(row.index) ?? 0) <= Date.now()) { this.warmPage(row); }
    }
    if (this.busy) { return; }
    if (this.hasStrip()) {
      if (demand && this.rmWindow < 2 && this.stripTail() < this.readerData.readerCount) {
        this.requested = this.stripTail() + 1;
        this.trackStrip();
      }
      return;
    }
    const last = this.readerRows[this.readerRows.length - 1];
    if (galleryNext(last.referrer, this.readerData.next) && (demand || last.index + 1 < end) && this.warming.size < 2) {
      const cached = this.galleryPages.take(this.readerData.next, this.proxyOn, Date.now(),
        (imageUrl: string) => hasImageBytes(imageUrl, this.proxyOn));
      if (cached) {
        this.readerRows.push(cached.page);
        this.readerData.next = cached.next;
        this.updateBuffered();
        this.prefetchReader(demand, from);
        return;
      }
      this.fetchCatalog(this.readerData.next);
    }
  }

  private setChapters(links: string[]): void {
    this.prevChapter = chapterNeighbor(this.reader, links, -1);
    this.nextChapter = chapterNeighbor(this.reader, links, 1);
  }

  private findChapters(links: string[]): void {
    const book = workKey(this.reader);
    const detail = normalizedPage(this.detail) === book ? this.catalog : this.detailCache.get(book);
    if (detail) { this.chapterLinks = detail.items.map((item: CatalogItem) => item.url); }
    this.setChapters(this.chapterLinks.concat(links));
    if ((this.chapterLinks.length && this.chapterLinks.length < 1000) || (this.prevChapter && this.nextChapter)) { return; }
    // A direct shelf resume has no open detail page. Read its directory without replacing the layout document.
    const chapter = this.reader;
    const script = `(() => {window.msChapters=null;fetch(${JSON.stringify(book)},{mode:'same-origin',redirect:'error'})
      .then(r=>r.ok?r.text():'').then(html=>{const doc=new DOMParser().parseFromString(html,'text/html');
        window.msChapters=Array.from(doc.querySelectorAll('a.site-chapter-link[href]'),a=>new URL(a.getAttribute('href'),location.href).href).slice(0,2000);})
      .catch(()=>{window.msChapters=[]});})()`;
    this.catalogController.runJavaScript(script).then(() => this.pollChapters(chapter, 0)).catch(() => {});
  }

  private pollChapters(chapter: string, attempt: number): void {
    setTimeout(() => {
      if (chapter !== this.reader) { return; }
      this.catalogController.runJavaScript('JSON.stringify(window.msChapters)').then((value: string) => {
        if (chapter !== this.reader) { return; }
        const raw = JSON.parse(value) as string | string[];
        const links = typeof raw === 'string' ? JSON.parse(raw) as string[] : raw;
        if (Array.isArray(links) && links.length) {
          this.chapterLinks = links.filter((link: string) => typeof link === 'string' && isReader(link) && workKey(link) === workKey(chapter));
          if (this.chapterLinks.length) { this.setChapters(this.chapterLinks); }
        } else if (!links && attempt < 20) { this.pollChapters(chapter, attempt + 1); }
      }).catch(() => {});
    }, 500);
  }

  private updateSeek(value: number, mode: SliderChangeMode): void {
    this.seeking = Math.round(value) - 1;
    if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) { this.seekPage(this.seeking); return; }
    if (this.previewTimer === -1 && this.previewIndex !== this.seeking) {
      this.previewTimer = setTimeout(() => {
        this.previewTimer = -1; this.previewIndex = this.seeking;
      }, 110);
    }
  }

  private seekPage(index: number): void {
    clearTimeout(this.previewTimer); this.previewTimer = -1;
    this.seeking = -1; this.jumpId++; this.previewIndex = -1;
    if (this.gripPending) { setTimeout(() => this.applyGrip(), 0); }
    if (this.railManual) { this.armRailTimer(); }
    if (this.pulling || this.phase === 'repair') { return; }
    if (index < 0 || index >= this.readerTotal) { return; }
    if (this.phase === 'seek') { this.cancelCatalog(); this.phase = 'main'; this.busy = false; }
    if (this.compatibility) {
      this.catalogController.runJavaScript(`document.querySelectorAll('.site-reader-canvas img[id^="image_"]')[${index}]?.scrollIntoView({block:'start'})`).catch(() => {});
      return;
    }
    const loaded = this.readerRows.findIndex((row: ReaderPage) => row.index === index);
    if (loaded >= 0) { this.readerScroll.scrollToIndex(loaded, false, ScrollAlign.START); this.prefetchReader(); return; }
    if (!this.isRm()) {
      const link = pageInGallery(this.reader, this.catalog.items.map((item: CatalogItem) => item.url).concat([this.readerData.next]), index);
      if (link) { this.startReader(link); return; }
      if (!this.directory) { this.toast('暂未取得画廊目录'); return; }
      this.cancelCatalog(); this.phase = 'seek'; this.seekTarget = index; this.seeking = index;
      this.fetchCatalog(this.directory); return;
    }
    this.stopStrip(); this.invalidateReader(); stopPreload(); this.warming.clear(); this.warmFailures.clear();
    this.readerOpenAt = Date.now(); this.firstImageReported = false; this.initialWarm = '';
    this.buffered = 0; this.stalled = 0; this.requested = 0;
    this.stripBase = index; this.readerPage = index; this.readerRows = [];
    this.trackStrip();
  }

  @Builder
  chapterKey(next: boolean) {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 3 }) {
        if (!next) { Image($r('app.media.ms_chapter_prev')).width(16).height(16) }
        Text(next ? '下一章' : '上一章').fontSize(13).fontWeight(FontWeight.Medium).fontColor(WHITE).maxLines(1)
        if (next) { Image($r('app.media.ms_chapter_next')).width(16).height(16) }
      }
    }.height(46).width(this.wide ? 94 : 76).padding(0).backgroundColor(Color.Transparent)
      .backgroundEffect({ radius: 26, saturation: 1.5, color: '#CA14263B' })
      .linearGradient({ angle: 155, colors: [['#47FFFFFF', 0], ['#06FFFFFF', 0.52], ['#295DB3FF', 1]] })
      .border({ width: 0.8, color: '#68E0F4FF' }).shadow({ radius: 12, color: '#49071730', offsetY: 4 })
      .enabled(next ? !!this.nextChapter : !!this.prevChapter).accessibilityText(next ? '下一章' : '上一章')
      .onClick(() => { this.startReader(next ? this.nextChapter : this.prevChapter); })
  }

  @Builder
  readerControls() {
    Row({ space: 8 }) {
      if (this.isRm()) { this.chapterKey(false) }
      Row() {
        Slider({ value: (this.seeking >= 0 ? this.seeking : this.readerPage) + 1, min: 1, max: Math.max(2, this.readerTotal), step: 1 })
          .layoutWeight(1).enabled(this.readerTotal > 1 && !this.pulling && this.phase !== 'repair' && !this.readerError).accessibilityText('阅读进度')
          .trackThickness(5).selectedColor('#92F0E2').trackColor('#65B2C7DE').blockColor('#F9FFFF')
          .blockSize({ width: this.seeking >= 0 ? 24 : 18, height: this.seeking >= 0 ? 24 : 18 })
          .blockBorderWidth(2).blockBorderColor('#9FDFFF')
          .onChange((value: number, mode: SliderChangeMode) => this.updateSeek(value, mode))
      }.layoutWeight(1).height(48).padding({ left: 4, right: 4 }).readerGlass()
        .radialGradient({ center: [`${this.reducedMotion ? 50 : 8 + 84 * (this.seeking >= 0 ? this.seeking : this.readerPage) / Math.max(1, this.readerTotal - 1)}%`, '48%'],
          radius: 78, colors: [[this.seeking >= 0 ? '#9962EBD9' : '#5650CDE3', 0], ['#003AC5FF', 1]] })
      if (this.isRm()) { this.chapterKey(true) }
    }.width('94%').constraintSize({ maxWidth: this.isRm() ? 640 : 520 }).height(54)
      .margin({ bottom: this.compatibility ? 3 : 14 })
  }

  @Builder
  seekPreview() {
    Column({ space: 5 }) {
      if (this.previewIndex >= 0) {
        ForEach(this.readerRows.filter((row: ReaderPage) => row.index === this.previewIndex && hasImageBytes(row.url, this.proxyOn)), (row: ReaderPage) => {
          Stack() {
            RemoteImage({ url: row.url, referer: row.referrer, layout: row, proxy: this.proxyOn })
          }.width(86).height(112).clip(true).borderRadius(10)
        }, (row: ReaderPage) => row.url)
        if (!this.isRm() && !this.readerRows.some((row: ReaderPage) => row.index === this.previewIndex && hasImageBytes(row.url, this.proxyOn))) {
          ForEach(this.catalog.items.filter((item: CatalogItem) => galleryPageIndex(item.url) === this.previewIndex &&
            workKey(item.url) === workKey(this.reader) && hasImageBytes(item.cover, this.proxyOn)), (item: CatalogItem) => {
            Stack() {
              RemoteImage({ url: item.cover, referer: item.referrer, proxy: this.proxyOn, cropX: item.cropX, cropY: item.cropY,
                cropW: item.cropW, cropH: item.cropH })
            }.width(86).height(112).clip(true).borderRadius(10)
          }, (item: CatalogItem) => item.url)
        }
      }
      Text(`第 ${(this.previewIndex >= 0 ? this.previewIndex : this.seeking) + 1} 页`).fontSize(14).fontColor(READER_INK)
    }.padding(10).backgroundColor('#F0EDF7FF').borderRadius(18).margin({ bottom: 12 }).hitTestBehavior(HitTestMode.None)
  }

  @Builder
  railChapter(next: boolean) {
    Button({ type: ButtonType.Circle }) {
      Image(next ? $r('app.media.ms_chapter_next') : $r('app.media.ms_chapter_prev'))
        .width(18).height(18).rotate({ angle: 90 }).fillColor(READER_INK).draggable(false)
    }.width(44).height(44).padding(0).backgroundColor('#90FFFFFF')
      .opacity((next ? !!this.nextChapter : !!this.prevChapter) ? 1 : 0.35)
      .enabled(next ? !!this.nextChapter : !!this.prevChapter)
      .accessibilityText(next ? '下一章' : '上一章')
      .onClick(() => { this.startReader(next ? this.nextChapter : this.prevChapter); })
  }

  @Builder
  stripRail() {
    Row({ space: 8 }) {
      if (!this.railLeft) { Blank().hitTestBehavior(HitTestMode.None) }
      if (!this.railLeft && this.seeking >= 0) { this.seekPreview() }
      Row() {
        Column({ space: 2 }) {
          if (this.isRm()) { this.railChapter(false) }
          Slider({ value: (this.seeking >= 0 ? this.seeking : this.readerPage) + 1, min: 1,
            max: Math.max(2, this.readerTotal), step: 1, direction: Axis.Vertical, reverse: false })
            .width(44).layoutWeight(1).accessibilityText('阅读进度')
            .enabled(this.readerTotal > 1 && !this.pulling && this.phase !== 'repair' && !this.readerError)
            .trackThickness(4).selectedColor('#187381').trackColor('#53365C70').blockColor('#F9FFFF')
            .blockSize({ width: 16, height: 16 }).blockBorderWidth(1.5).blockBorderColor('#247D8B')
            .onChange((value: number, mode: SliderChangeMode) => this.updateSeek(value, mode))
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Cancel && this.seeking >= 0) {
                clearTimeout(this.previewTimer); this.previewTimer = -1;
                this.seeking = -1; this.previewIndex = -1;
                if (this.gripPending) { setTimeout(() => this.applyGrip(), 0); }
                if (this.railManual) { this.armRailTimer(); }
              }
            })
          if (this.isRm()) { this.railChapter(true) }
        }.padding({ top: 4, bottom: 4 }).height('100%')
      }.width(52).height('48%').constraintSize({ minHeight: 146, maxHeight: 290 })
        .justifyContent(FlexAlign.Center).readerGlass()
        .radialGradient({ center: ['50%', `${this.reducedMotion ? 50 : 18 + 64 * (this.seeking >= 0 ? this.seeking : this.readerPage) / Math.max(1, this.readerTotal - 1)}%`],
          radius: 65, colors: [['#3550CDE3', 0], ['#003AC5FF', 1]] })
        .opacity(this.railAlpha).translate({ x: this.railShift })
        .hitTestBehavior(this.railMoving ? HitTestMode.None : HitTestMode.Default)
        .accessibilityLevel(this.railMoving ? 'no-hide-descendants' : 'auto')
      if (this.railLeft && this.seeking >= 0) { this.seekPreview() }
      if (this.railLeft) { Blank().hitTestBehavior(HitTestMode.None) }
    }.width('100%').height('100%').padding({ left: 12, right: 12 }).hitTestBehavior(HitTestMode.Transparent)
      .transition(this.layerMotion(this.railLeft ? -8 : 8, 0))
  }

  @Builder
  readerWidthKey() {
    Row() {
      Button(this.narrow ? '全宽' : '窄幅').width(54).height(44).padding(0)
        .fontSize(13).fontWeight(FontWeight.Medium).fontColor(READER_INK).backgroundColor(Color.Transparent)
        .accessibilityText(this.narrow ? '切换为全宽' : '切换为窄幅').onClick(() => {
          this.toggleNarrow();
          if (this.railManual) { this.armRailTimer(); }
        })
    }.readerGlass().opacity(this.railAlpha).translate({ x: this.railShift })
      .hitTestBehavior(this.railMoving ? HitTestMode.None : HitTestMode.Default)
      .accessibilityLevel(this.railMoving ? 'no-hide-descendants' : 'auto')
  }

  @Builder
  readerTopBar() {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
        Row({ space: 8 }) {
          Text(this.compatibility ? '兼容阅读' : this.readerData.title || '漫画阅读').fontColor(READER_INK)
            .fontSize(14).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.readerTotal > 0) {
            Text(`${(this.seeking >= 0 ? this.seeking : this.readerPage) + 1} / ${this.readerTotal}`)
              .fontColor(READER_SUB).fontSize(12).maxLines(1)
          }
        }.width('100%').constraintSize({ maxWidth: 520 }).height(44).padding({ left: 14, right: 14 }).readerGlass()
      }.width('100%').justifyContent(FlexAlign.Center)
        .padding({ left: this.isRm() && !this.compatibility ? 62 : 0, right: this.isRm() && !this.compatibility ? 62 : 0 })
        .hitTestBehavior(HitTestMode.None)
      if (this.isRm() && !this.compatibility) {
        Row() {
          if (!this.railLeft) { Blank().hitTestBehavior(HitTestMode.None) }
          this.readerWidthKey()
          if (this.railLeft) { Blank().hitTestBehavior(HitTestMode.None) }
        }.width('100%').hitTestBehavior(HitTestMode.Transparent)
      }
    }.width('100%').padding({ left: 12, right: 12, top: 10 }).hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  nativeReader() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.readerRows.length) {
        PageStream({ scroller: this.readerScroll, pages: $readerRows, proxy: this.proxyOn, refreshGallery: !this.isRm(),
          jump: this.jumpId, onPrevious: () => this.previousPage(),
          limit: this.isRm() ? (this.narrow ? 480 : 10000) : 760,
          streamWidth: this.isRm() && this.narrow && !this.wide ? '88%' : '100%',
          pending: this.busy || (this.hasStrip() && this.stripTail() < this.stripEnd()),
          onFailure: (index: number) => {
            if (!this.firstImageReported && !this.cachedGalleryStart && index === this.readerRows[0]?.index) {
              this.firstImageReported = true;
              if (this.hasStrip()) { this.trackStrip(); }
              this.prefetchReader();
            }
            if (this.cachedGalleryStart && !this.firstImageReported && index === this.readerRows[0]?.index) {
              this.refreshGalleryPage(this.readerRows[0]);
            }
          },
          onRefresh: (page: ReaderPage) => this.refreshGalleryPage(page),
          onReady: (index: number, timing: ImageTiming) => {
            if (!this.reader) { return; }
            this.updateBuffered();
            if (this.firstImageReported || index !== this.readerRows[0]?.index) { return; }
            this.firstImageReported = true;
            this.perf('first-picture', Date.now() - this.readerOpenAt,
              `${timing.kind} transfer=${timing.transfer} ttfb=${timing.ttfb} tls=${timing.tls} bytes=${timing.size} ` +
              `decode=${timing.decode} compose=${timing.compose} render=${timing.render}`);
            if (this.hasStrip()) { this.trackStrip(); }
            this.prefetchReader();
          },
          onDemand: () => { if ((this.isRm() ? this.rmWindow : this.exWindow) < 2) { this.prefetchReader(true); } },
          onPage: (page: ReaderPage) => {
            if (!this.readerRows.length || !sameCatalogUrl(this.readerRows[page.index - this.readerRows[0].index]?.referrer || '', page.referrer)) { return; }
            const changed = this.readerPage !== page.index;
            const leftEdge = changed && this.seeking < 0 && chapterEdge(this.readerPage, this.readerTotal) &&
              !chapterEdge(page.index, this.readerTotal);
            if (leftEdge) {
              this.getUIContext().animateTo(this.motion(180), () => { this.closeManualRail(); this.readerPage = page.index; });
            } else if (changed && chapterEdge(page.index, this.readerTotal) &&
              !chapterEdge(this.readerPage, this.readerTotal)) {
              this.getUIContext().animateTo(this.motion(180), () => { this.readerPage = page.index; });
            } else { this.readerPage = page.index; }
            this.readerResumeUrl = page.referrer;
            this.updateBuffered();
            if (changed && this.hasStrip()) { this.trackStrip(); }
            if (changed) { this.prefetchReader(); }
          }, onTap: (center: boolean) => {
            if (center && !this.compatibility) { this.toggleRail(); }
          } })
      } else if (!this.readerError && !this.compatibility) {
        Column({ space: 12 }) {
          LoadingProgress().width(35).height(35).color(MINT)
          Text(this.retryingOpening && !this.readerTotal ? '连接较慢，正在重试…' :
            (this.isRm() ? (this.readerTotal ? '正在准备本章图片' : '正在打开章节') : '正在打开画廊'))
            .fontSize(15).fontColor(WHITE).fontWeight(FontWeight.Medium)
          Text('双击缩放 · 到顶下拉查看上一页').fontColor('#C1D0E1').fontSize(12)
        }.padding(24).borderRadius(24).backgroundColor('#6617273E').border({ width: 0.6, color: '#26FFFFFF' })
      }
      if (this.pulling) { LoadingProgress().width(32).height(32).color(MINT).hitTestBehavior(HitTestMode.None) }
      if (!this.compatibility) {
        if (this.railShown()) {
          this.stripRail()
          Column() {
            this.readerTopBar()
            Blank().hitTestBehavior(HitTestMode.None)
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent).transition(TransitionEffect.OPACITY)
        }
      } else {
        Column() {
          this.readerTopBar()
          Blank().hitTestBehavior(HitTestMode.None)
          if (this.seeking >= 0) { this.seekPreview() }
          if (this.readerTotal > 1 || this.hasStrip() || this.prevChapter || this.nextChapter) {
            this.readerControls()
          }
        }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent).transition(TransitionEffect.OPACITY)
      }
      if (this.readerError) {
        Button(`${this.readerFailureHint || '暂未取得站点图片'} · 重试`).glassKey(true)
          .align(this.readerRows.length ? Alignment.Bottom : Alignment.Center).onClick(() => this.retryReader())
      }
    }.height('100%').width('100%').backgroundColor(SURFACE)
      .transition(this.layerMotion(0, 28))
  }

  private restoreCloudHistory(): void {
    if (this.cloudHistory.status || !this.markScope || this.rmAccount !== '已登录') { return; }
    const generation = this.cacheGeneration;
    const scope = this.markScope;
    const key = cacheDigest(`${scope}:${this.proxyOn}:${HISTORY}`);
    if (!key) { return; }
    this.restoreSnapshot(HISTORY, key).then((saved: CatalogPage | undefined) => {
      if (!saved || generation !== this.cacheGeneration || scope !== this.markScope || this.cloudHistory.status ||
        this.rmAccount !== '已登录' || key !== cacheDigest(`${scope}:${this.proxyOn}:${HISTORY}`)) { return; }
      this.cloudHistory = saved;
    }).catch(() => {});
  }

  private historyCloudRows(): HistoryRow[] {
    const page = this.isRm() && !this.detail && this.tab === 3 && this.catalog.location === HISTORY && this.catalog.status ? this.catalog : this.cloudHistory;
    return this.rmAccount === '已登录' ? cloudRows(page.items, this.hiddenBooks) : [];
  }

  private selectHistory(source: string): void {
    this.historyLimit = 20; this.historySource = source;
    this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  private openHistory(row: HistoryRow): void {
    if (this.manageRecent || this.tab !== 3 || this.detail || this.phase === 'account') { return; }
    if (row.source === RM.name && (this.rmAccount !== '已登录' || this.hiddenBooks.includes(row.key))) { return; }
    if (this.source !== row.source) {
      this.changeSource(row.source, false);
      this.tab = 3; this.detail = ''; this.listPage = undefined; this.hasExtraPages = false;
      if (this.isRm()) { this.catalog = this.cloudHistory; }
      if (this.account() === '已登录') { this.useSiteCache(); }
    }
    if (this.account() !== '已登录') {
      this.checkAccount(true);
      if (row.source === EX.name) { this.pendingGallery = row.url; this.pendingGalleryLoad = this.loadId; }
      return;
    }
    if (isReader(row.url)) { this.startReader(row.url); }
    else if (row.item) { this.followItem(row.item); }
  }

  private syncHistory(): void {
    if (!this.isRm()) {
      this.changeSource(RM.name, false);
      this.tab = 3; this.detail = ''; this.listPage = undefined; this.catalog = this.cloudHistory;
    }
    this.manageRecent = false;
    this.loadCatalog();
  }

  private changeHidden(keys: string[]): void {
    this.hiddenBooks = keys.slice(0, 1000);
    if (this.markScope) { this.saveArray('hiddenBooks', [this.markScope].concat(this.hiddenBooks)); }
  }

  private forgetGallery(key: string): void {
    this.getUIContext().showAlertDialog({ title: key ? '删除这条阅读记录？' : '清空 ExHentai 阅读记录？',
      message: '同时移除对应的本机续读页码，不影响收藏、下载或 Rouman5 账号。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', action: () => {
        this.recent = removeGallery(this.recent, key); this.persistRecent();
      } }
    });
  }

  private async orderShelf(order: number): Promise<void> {
    this.shelfOrder = order;
    if (order !== 2) { return; }
    const generation = this.cacheGeneration;
    const key = this.cacheKey(HISTORY);
    const history = await this.restoreSnapshot(HISTORY, key).catch(() => undefined);
    if (generation !== this.cacheGeneration || !this.isRm() || key !== this.cacheKey(HISTORY) || this.shelfOrder !== 2) { return; }
    this.shelfHistory = history?.items.map((item: CatalogItem) => item.url) || [];
    if (!this.shelfHistory.length) { this.shelfOrder = 0; this.toast('请先打开历史页同步站点记录'); }
  }

  @Builder
  updateBanner() {
    if (this.shelfAlerts && this.pendingBooks.length) {
      Row({ space: 8 }) {
        Image($r('app.media.ms_book')).width(24).height(24)
        Column({ space: 3 }) {
          Text(`${this.pendingBooks.length} 部作品有新章节`).fontSize(16).fontWeight(FontWeight.Medium).fontColor(FOCUS_INK)
          Text('来自云端书架 · ' + this.rmTime).fontSize(12).fontColor(SUB)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.tab === 2 && this.shelfFilter === '新章节') {
          Button('清除提醒').fontSize(13).height(36).glassKey(false).onClick(() => this.dismissUpdates())
        } else {
          Button('查看').fontSize(13).height(36).glassKey(true).onClick(() => {
            this.shelfFilter = '新章节'; this.navigate(2);
          })
        }
      }.width('100%').padding(14).borderRadius(20).backgroundColor(TINT).transition(TransitionEffect.OPACITY)
    }
  }

  @Builder
  shelfTools() {
    Column({ space: 10 }) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
        ForEach(SHELF_FILTERS, (name: string) => {
          Button(`${name} ${name === '全部' ? this.catalog.items.length : this.catalog.items.filter((row: CatalogItem) => shelfState(row) === name).length}`)
            .height(36).fontSize(13).padding({ left: 12, right: 12 }).glassKey(this.shelfFilter === name)
            .fontColor(this.shelfFilter === name ? FOCUS_INK : INK).animation(this.motion(160))
            .onClick(() => { this.shelfFilter = name; })
        })
      }.width('100%')
      Row({ space: 6 }) {
        ForEach(['站点顺序', '最近更新', '最近阅读'], (label: string, i: number) => {
          Button(label).layoutWeight(1).fontSize(13).height(34).borderRadius(17)
            .backgroundColor(this.shelfOrder === i ? CARD : Color.Transparent)
            .fontColor(this.shelfOrder === i ? ACCENT : SUB).animation(this.motion(160))
            .onClick(() => { this.orderShelf(i); })
        })
      }.width('100%').padding(4).backgroundColor(TINT).borderRadius(21)
      if (this.shelfOrder === 2) { Text('按已同步的站点历史排序，未匹配的作品排在后面').fontSize(12).fontColor(SUB) }
      if (this.shelfFilter === '待确认') { Text('章节信息不足，打开作品详情可尝试用目录核对').fontSize(12).fontColor(SUB) }
      if (!this.visibleItems().length) { Text('已加载的书架中没有符合条件的作品').fontColor(SUB).fontSize(14).padding(12) }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private filterLocalTags(): boolean {
    return !this.isRm() && !this.detail && this.blocked.length > 0 && (this.tab === 0 || this.tab === 1);
  }

  private visibleItems(): CatalogItem[] {
    if (this.tab === 3 && !this.detail) { return []; }
    if (this.filterLocalTags()) {
      const rules = new Set(this.blocked);
      return this.catalog.items.filter((item: CatalogItem) => !blockedRow(item.tags || [], rules));
    }
    if (!this.detail && this.isRm() && this.tab === 2) {
      if (this.shelfFilter === '新章节') {
        return shelfRows(this.catalog.items.filter((item: CatalogItem) => this.pendingBooks.includes(normalizedPage(item.url))), '全部', this.shelfOrder, this.shelfHistory);
      }
      return shelfRows(this.catalog.items, this.shelfFilter, this.shelfOrder, this.shelfHistory);
    }
    if (this.detail && this.isRm() && this.oldestFirst) { return this.catalog.items.slice().reverse(); }
    if (this.isRm() && this.tab === 0 && !this.detail) {
      return this.catalog.items.filter((item: CatalogItem) => item.group === this.group);
    }
    if (this.isRm() && this.tab === 1 && this.tags.length && this.submitted.trim() && !this.detail) {
      return this.catalog.items.filter((item: CatalogItem) => item.title.toLowerCase().includes(this.submitted.trim().toLowerCase()));
    }
    return this.catalog.items;
  }

  @Builder
  chip(label: string, selected: boolean, run: () => void) {
    Button(label).fontSize(14).glassKey(selected).fontColor(selected ? FOCUS_INK : INK)
      .height(42).borderRadius(21).animation(this.motion(160)).onClick(run)
  }

  private stripVisible(): boolean { return this.compatibility && this.hasStrip(); }

  private hasStrip(): boolean {
    return this.reader.startsWith('https://rouman5.com/') && this.readerData.readerCount > 0 && !this.readerError;
  }

  @Builder
  catalogWorker() {
    Web({ src: this.webTarget, controller: this.catalogController })
      .runJavaScriptOnDocumentStart([{script: PAGE_LAYOUT, scriptRules: ['https://rouman5.com']}])
      .width(this.reader ? '100%' : 1).constraintSize({ maxWidth: this.isRm() && this.narrow ? 480 : '100%' })
      .height(this.reader ? (this.stripVisible() ? 'calc(100% - 120vp)' : 'calc(100% - 60vp)') : 1).position({ x: '50%', y: 60 }).markAnchor({ x: '50%' })
      .zIndex(this.stripVisible() ? 5 : 0).opacity(this.stripVisible() ? 1 : 0)
      .hitTestBehavior(this.stripVisible() ? HitTestMode.Default : HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .onlineImageAccess(this.isRm() && !!this.reader)
      .javaScriptAccess(true).domStorageAccess(true).fileAccess(false).mixedMode(MixedMode.None)
      .onLoadIntercept((event) => {
        if (!event.data.isMainFrame()) { return false; }
        if (this.hasStrip() && !sameCatalogUrl(event.data.getRequestUrl(), this.reader)) { return true; }
        const host = this.hostOf(event.data.getRequestUrl());
        if (this.busy && (host === RM_AUTH_HOST || host === EH_FORUM_HOST ||
          event.data.getRequestUrl().startsWith('https://rouman5.com/auth/'))) {
          this.requireLogin(); return true;
        }
        if (host === 'rouman5.com' || host === 'exhentai.org' || ((this.reader || this.phase === 'embed') && host === 'e-hentai.org')) { return false; }
        if (this.busy) { this.catalogFailure(); }
        return true;
      })
      .onPageEnd((event) => {
        if (this.busy && (event.url.startsWith('https://rouman5.com/auth/') || this.hostOf(event.url) === EH_FORUM_HOST ||
          this.hostOf(event.url) === RM_AUTH_HOST)) { this.requireLogin(); return; }
        this.receiveCatalog(event.url);
      })
      .onErrorReceive((event) => {
        if (this.busy && event.request.isMainFrame() && sameCatalogUrl(event.request.getRequestUrl(), this.webTarget)) {
          this.perf('web-error', Date.now() - this.navigationStart, String(event.error.getErrorCode()));
          this.catalogNetworkHint = this.proxyOn ? '页面连接失败，请检查网络或代理' : '页面连接失败，请检查网络';
          this.catalogFailure();
        }
      })
      .onHttpErrorReceive((event) => {
        if (!this.busy || !event.request.isMainFrame() || !sameCatalogUrl(event.request.getRequestUrl(), this.webTarget)) { return; }
        const status = event.response.getResponseCode();
        this.perf('http-error', Date.now() - this.navigationStart, String(status));
        if (status === 401) { this.requireLogin(); return; }
        if (status === 407) { this.catalogNetworkHint = '代理需要验证，请检查代理配置。'; }
        else if (status === 429) { this.catalogNetworkHint = '站点请求过于频繁，请稍后再试。'; }
        else if (status === 403) { this.catalogNetworkHint = '站点拒绝了本次请求，请检查网络或访问权限。'; }
        else if (status >= 500) { this.catalogNetworkHint = '站点服务暂时不可用，请稍后再试。'; }
        this.catalogFailure();
      })
  }

  @Builder
  sourceDrawer() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').backgroundColor('#55132137')
        .transition(TransitionEffect.OPACITY.animation(this.motion(180)))
        .accessibilityText('关闭来源菜单').onClick(() => { this.drawer = false; })
      Column({ space: 14 }) {
        Row() {
          Text('漫画来源').fontSize(21).fontColor(INK).layoutWeight(1)
          this.iconAction($r('app.media.ms_close'), '关闭', () => { this.drawer = false; })
        }.width('100%')
        ForEach([RM.name, EX.name], (name: string) => {
          Row({ space: 12 }) {
            Image(name === RM.name ? $r('app.media.ms_book') : $r('app.media.ms_compass')).width(24).height(24)
            Column({ space: 4 }) {
              Text(name).fontColor(INK).fontSize(17).fontWeight(FontWeight.Medium)
              Text(name === RM.name ? '连载与书架' : '画廊与收藏').fontColor(SUB).fontSize(12)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            if (name === this.source) { Text('✓').fontColor(ACCENT).fontSize(18) }
          }.padding(16).width('100%').borderRadius(20).backgroundColor(name === this.source ? TINT : CARD)
            .onClick(() => this.changeSource(name))
        })
      }.width('84%').constraintSize({ maxWidth: 316 }).padding(14).margin({ left: 12, top: 10 })
        .backgroundEffect({ radius: 30, saturation: 1.4, color: $r('app.color.ms_dock') })
        .borderRadius(28).border({ width: 1, color: RIM }).shadow({ radius: 24, color: '#36253E65', offsetY: 8 })
        .transition(this.layerMotion(-16, -8))
    }.width('100%').height('100%')
  }

  @Builder
  heading(label: string) {
    Text(label).fontSize(26).fontColor(INK).fontWeight(FontWeight.Bold).width('100%').margin({ top: 4, bottom: 3 })
  }

  private toast(message: string): void {
    try { this.getUIContext().getPromptAction().showToast({ message }); } catch (_) {}
  }

  private saveArray(key: string, values: string[]): void {
    try { this.store?.putSync(key, values); this.store?.flush().catch(() => this.toast('保存失败')); }
    catch (_) { this.toast('保存失败'); }
  }

  private ruleDictionary: string[] = [];
  @State ruleMatches: string[] = [];
  @State tagPanelOpen: boolean = false;
  @State ruleTab: number = 0;
  @State ruleText: string = '';
  @State ruleLimit: number = 30;
  @State blocked: string[] = [];
  @State hiddenTags: string[] = [];
  @State tagHighlights: string[] = [];
  @State tagSyncTime: string = '';
  private ruleScroll: Scroller = new Scroller();

  private refreshHighlights(): void {
    if (this.tagPanelOpen) { this.ruleMatches = this.ruleRows(); }
    this.tagHighlights = highlights(this.liked, this.watched, this.muted, this.blocked, this.hiddenTags);
  }

  private restoreTagSet(scope: string): void {
    this.watched = []; this.hiddenTags = []; this.muted = []; this.tagSyncTime = '';
    try {
      const data = this.store?.getSync('siteTagsV2', []) as string[];
      if (scope && Array.isArray(data) && data[0] === scope) {
        this.tagSyncTime = data[1] || '';
        this.watched = data.slice(2).filter(validExTag);
        this.hiddenTags = data.slice(2).filter((v: string) => v.startsWith('-')).map((v: string) => v.slice(1)).filter(validExTag);
      }
      const quiet = this.store?.getSync('quietTagsV2', []) as string[];
      if (scope && Array.isArray(quiet) && quiet[0] === scope) { this.muted = quiet.slice(1).filter(validExTag); }
    } catch (_) {}
    this.refreshHighlights();
  }

  private syncLikes(): void {
    if (this.busy || this.isRm() || this.exAccount !== '已登录') { return; }
    this.syncAttempted = true;
    this.phase = 'likes'; this.fetchCatalog(EX.home + 'mytags', true);
  }

  private toggleBlock(tag: string): void {
    this.blocked = toggleRule(this.blocked, tag);
    this.saveArray('blockedTags', this.blocked); this.refreshHighlights();
    this.toast(this.blocked.includes(tag) ? '已在本机屏蔽' : '已解除本机屏蔽');
  }

  private toggleLike(tag: string): void {
    this.liked = toggleRule(this.liked, tag);
    if (this.liked.includes(tag)) {
      this.muted = this.muted.filter((v: string) => v !== tag);
      this.saveArray('quietTagsV2', [this.exScope].concat(this.muted));
    }
    this.saveArray('liked', this.liked); this.refreshHighlights();
    this.toast(this.liked.includes(tag) ? '已加入本机喜欢' : '已取消本机喜欢');
  }

  private toggleQuiet(tag: string): void {
    this.muted = toggleRule(this.muted, tag);
    this.saveArray('quietTagsV2', [this.exScope].concat(this.muted)); this.refreshHighlights();
  }

  private showRules(tag: string = ''): void {
    this.historyOpen = false; this.ruleText = tag; this.ruleTab = tag ? 4 : 0;
    this.ruleLimit = 30; this.ruleMatches = this.ruleRows(); this.tagPanelOpen = true;
  }

  private ruleRows(): string[] {
    const query = this.ruleText.trim().toLowerCase();
    if (this.ruleTab === 4 && !query) { return []; }
    const pool = [this.liked, this.watched, this.blocked, this.hiddenTags];
    if (this.ruleTab < 4) { return preferenceRows(pool[this.ruleTab], query, this.translated, this.ruleLimit + 1); }
    const results = preferenceRows(this.ruleDictionary, query, this.translated, this.ruleLimit + 1);
    if (validExTag(query)) { return [query].concat(results.filter((v: string) => v !== query)); }
    return results;
  }

  @Builder
  ruleRow(tag: string) {
    Column({ space: 6 }) {
      Text(this.tagLabel(tag)).fontColor(INK).fontSize(15).fontWeight(FontWeight.Medium)
      Text(tag).fontColor(SUB).fontSize(12)
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(5) } }) {
        this.filterChip(() => '喜欢', () => this.liked.includes(tag), () => this.toggleLike(tag))
        this.filterChip(() => '屏蔽', () => this.blocked.includes(tag), () => this.toggleBlock(tag))
        if (this.watched.includes(tag) && !this.liked.includes(tag)) {
          this.filterChip(() => '关注高亮', () => !this.muted.includes(tag), () => this.toggleQuiet(tag))
        }
        if (this.hiddenTags.includes(tag)) { Text('站点隐藏').fontSize(12).fontColor(SUB).height(33) }
        if (!this.isRm()) {
          this.filterChip(() => '搜索', () => false, () => {
            this.tagPanelOpen = false; this.settings = false; this.searchTag(tag);
          })
        }
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).padding(14).backgroundColor(CARD).borderRadius(18)
  }

  @Builder
  tagPanel() {
    Column({ space: 12 }) {
      Row() {
        Text('标签偏好').fontColor(INK).fontWeight(FontWeight.Bold).fontSize(22).layoutWeight(1)
        Button('完成').height(38).fontSize(14).glassKey(true).onClick(() => { this.tagPanelOpen = false; })
      }.width('100%')
      TextInput({ text: this.ruleText, placeholder: '筛选中文或英文标签' }).height(46).backgroundColor(CARD)
        .fontColor(INK).onChange((value: string) => {
          this.ruleText = value; this.ruleLimit = 30; this.ruleMatches = this.ruleRows(); this.ruleScroll.scrollTo({ xOffset: 0, yOffset: 0 });
        })
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
        ForEach(['本机喜欢','站点关注','本机屏蔽','站点隐藏','添加标签'], (name: string, index: number) => {
          this.filterChip(() => name, () => this.ruleTab === index, () => {
            this.ruleTab = index; this.ruleLimit = 30; this.ruleMatches = this.ruleRows(); this.ruleScroll.scrollTo({ xOffset: 0, yOffset: 0 });
          })
        })
      }.width('100%')
      Text(this.ruleTab === 2 ? '仅过滤发现和搜索列表中已返回的标签，不影响收藏、历史或下载。' :
        this.ruleTab === 1 || this.ruleTab === 3 ? '读取站点当前标签组。关注高亮仅在本机生效，修改关注或隐藏请前往站点。' :
        '喜欢的标签在列表中优先高亮。屏蔽或站点隐藏优先于高亮。').fontColor(SUB).fontSize(13).width('100%')
      Row({ space: 8 }) {
        Text(this.tagSyncTime ? '同步于 ' + this.tagSyncTime : '未同步').fontSize(12).fontColor(SUB).layoutWeight(1)
        if (!this.isRm()) {
          Button(this.busy && this.phase === 'likes' ? '同步中…' : '同步标签').fontSize(12).height(36).glassKey(false)
            .enabled(!this.busy).onClick(() => this.syncLikes())
        }
        Button('站点管理').fontSize(12).height(36).glassKey(false).onClick(() => {
          this.tagPanelOpen = false; this.changeSource(EX.name, false); this.open(EX.home + 'mytags');
        })
      }.width('100%')
      Scroll(this.ruleScroll) {
        Column({ space: 9 }) {
          ForEach(this.ruleMatches.slice(0, this.ruleLimit), (tag: string) => {
            this.ruleRow(tag)
          }, (tag: string) => tag + ':' + this.watched.includes(tag) + ':' + this.hiddenTags.includes(tag))
          if (!this.ruleMatches.length) {
            Text(this.ruleTab === 4 && !this.ruleText.trim() ? '输入关键词查找新标签' : '没有匹配的标签').fontSize(14).fontColor(SUB).padding(24)
          }
          if (this.ruleMatches.length > this.ruleLimit) { this.chip('显示更多', false, () => { this.ruleLimit += 30; this.ruleMatches = this.ruleRows(); }) }
        }.width('100%')
      }.layoutWeight(1).width('100%').align(Alignment.Top)
    }.width('100%').height('100%').padding({ left: this.wide ? 42 : 16, right: this.wide ? 42 : 16, top: 18, bottom: 18 })
      .backgroundColor(BG).transition(this.layerMotion(0, 18))
  }

  private typeLabel(type: string): string { return TYPES.get(type) ?? type; }

  private tagLabel(tag: string, prefix: boolean = true): string {
    const parts = tag.split(':');
    return (prefix ? this.typeLabel(parts[0]) + ' · ' : '') + (this.translated.get(tag) || parts[1] || tag);
  }

  private searchTag(tag: string): void {
    this.query = ''; this.tags = [tag]; this.excluded = []; this.excluding = false;
    this.runSearch();
  }

  @Builder
  tagPill(tag: string, prefix: boolean) {
    Text(this.tagLabel(tag, prefix)).fontSize(11).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      .fontColor(this.tagHighlights.includes(tag) ? WHITE : ACCENT)
      .backgroundColor(this.tagHighlights.includes(tag) ? '#A73565' : TINT).borderRadius(6)
      .height(24).lineHeight(16).textAlign(TextAlign.Center).padding({ left: 7, right: 7 })
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture({ repeat: false }).onAction(() => this.showRules(tag)),
        TapGesture().onAction(() => this.searchTag(tag))))
  }

  private detailTags(): string[] {
    const tags = this.catalog.tags.filter(validExTag);
    return this.tagsExpanded ? tags : tags.slice(0, 12);
  }

  @Builder
  tagGroups() {
    Row() {
      Text('标签').fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
      Text('  长按管理偏好').fontSize(12).fontColor(SUB).layoutWeight(1)
      if (this.catalog.tags.length > 12) {
        Button(this.tagsExpanded ? '收起' : `全部 ${this.catalog.tags.length} 个`).height(36).fontSize(13)
          .backgroundColor(TINT).fontColor(FOCUS_INK).onClick(() => { this.tagsExpanded = !this.tagsExpanded; })
      }
    }.width('100%')
    ForEach(Array.from(new Set(this.detailTags().map((tag: string) => tag.split(':')[0]))), (type: string) => {
      Row({ space: 6 }) {
        Text(this.typeLabel(type)).fontSize(12).fontColor(SUB).width(46).padding({ top: 4 })
        Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(5) } }) {
          ForEach(this.detailTags().filter((tag: string) => tag.startsWith(type + ':')), (tag: string) => {
            this.tagPill(tag, false)
          }, (tag: string) => tag)
        }.layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top)
    }, (type: string) => type + this.catalog.location + this.tagsExpanded.toString())
  }

  private saveFilters(): void {
    try {
      this.store?.putSync('exFilters', JSON.stringify(this.options));
      this.store?.flush().catch(() => this.toast('筛选保存失败'));
    } catch (_) { this.toast('筛选保存失败'); }
  }

  private resetSearch(): void {
    this.options = new ExSearch(); this.saveFilters();
  }

  private runSearch(): void {
    const clean = decodeFilters(JSON.stringify(this.options));
    if (!this.options.favorites && this.options.mask === 1023) { this.toast('至少选择一个类别'); return; }
    if (!this.options.favorites && (clean.minimum !== this.options.minimum || clean.maximum !== this.options.maximum)) {
      this.toast('请检查页数范围'); return;
    }
    this.options = clean; this.saveFilters();
    this.submitted = this.query.trim(); this.draft = '';
    const record = encodeTerms(this.submitted, this.tags, this.excluded);
    if (record) {
      this.history = [record].concat(this.history.filter((r: string) => r !== record)).slice(0, 30);
      this.saveArray('searchHistory', this.history);
    }
    this.historyOpen = false; this.advanced = false;
    this.getUIContext().getFocusController().clearFocus();
    this.navigate(1); this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  private replay(record: string): void {
    const value = JSON.parse(record) as SearchTerms;
    this.query = value.query; this.tags = value.tags; this.excluded = value.excluded;
    this.excluding = false; this.runSearch();
  }

  private summaryOf(record: string): string {
    const value = JSON.parse(record) as SearchTerms;
    const parts = [value.query].concat(value.tags.map((t: string) => this.tagLabel(t)), value.excluded.map((t: string) => '−' + this.tagLabel(t)));
    return parts.filter((t: string) => !!t).join(' · ');
  }

  private filterSummary(): string {
    const value = this.options;
    const parts: string[] = [];
    if (value.favorites) { return this.folderName(value.folder); }
    if (value.watched) { parts.push('关注'); }
    if (value.mask) { parts.push(CATEGORIES.filter((_v: string, i: number) => !(value.mask & (1 << i))).join(' / ')); }
    if (value.language) { parts.push(LANG_LABELS[EX_LANGS.indexOf(value.language)]); }
    if (value.rating > 1) { parts.push('★' + value.rating + '+'); }
    if (value.minimum || value.maximum) { parts.push(`${value.minimum || '1'}–${value.maximum || '不限'} 页`); }
    return parts.concat(value.flags.map((flag: string) => FLAG_LABELS[EX_FLAGS.indexOf(flag)])).filter((t: string) => !!t).join(' · ');
  }

  @Builder
  filterChip(label: () => string, selected: () => boolean, action: () => void) {
    Button(selected() ? '✓ ' + label() : label()).fontSize(12).height(33).padding({ left: 11, right: 11 }).borderRadius(17)
      .border({ width: 0.8, color: selected() ? ACCENT : RIM })
      .backgroundColor(selected() ? LENS : CARD).fontColor(selected() ? FOCUS_INK : INK).animation(this.motion(160)).onClick(action)
  }

  @Builder
  advancedSearch() {
    Text('高级筛选 · 应用后持续生效').fontSize(14).fontWeight(FontWeight.Medium).fontColor(FOCUS_INK)
    Row({ space: 6 }) {
      this.filterChip(() => '画廊', () => !this.options.watched && !this.options.favorites, () => {
        this.options.watched = false; this.options.favorites = false;
      })
      this.filterChip(() => '关注', () => this.options.watched, () => { this.options.watched = true; this.options.favorites = false; })
      this.filterChip(() => '收藏', () => this.options.favorites, () => { this.options.watched = false; this.options.favorites = true; })
    }
    if (this.options.favorites) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(6) } }) {
        ForEach([-1,0,1,2,3,4,5,6,7,8,9], (folder: number) => {
          this.filterChip(() => this.folderName(folder), () => this.options.folder === folder, () => { this.options.folder = folder; })
        }, (folder: number, index: number) => `${folder}:${this.options.folder === folder}`)
      }.width('100%')
    } else {
    Row({ space: 6 }) {
      Text('类别').layoutWeight(1).fontColor(INK)
      this.filterChip(() => '全选', () => this.options.mask === 0, () => { this.options.mask = 0; })
      this.filterChip(() => '清空', () => false, () => { this.options.mask = 1023; })
      this.filterChip(() => '反选', () => false, () => { this.options.mask ^= 1023; })
    }.width('100%')
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(6) } }) {
      ForEach(CATEGORIES, (label: string, index: number) => {
        this.filterChip(() => label, () => !(this.options.mask & (1 << index)), () => { this.options.mask ^= 1 << index; })
      }, (label: string, index: number) => `${label}:${!(this.options.mask & (1 << index))}`)
    }.width('100%')
    Divider()
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(6) } }) {
      ForEach(EX_LANGS, (lang: string, index: number) => {
        this.filterChip(() => LANG_LABELS[index], () => this.options.language === lang, () => { this.options.language = lang; })
      }, (lang: string, index: number) => `${lang}:${this.options.language === lang}`)
    }.width('100%')
    Row({ space: 8 }) {
      Text('页数').fontColor(SUB)
      TextInput({ text: this.options.minimum, placeholder: '最少' }).type(InputType.Number).maxLength(5).layoutWeight(1)
        .onChange((v: string) => { this.options.minimum = v; })
      Text('至').fontColor(SUB)
      TextInput({ text: this.options.maximum, placeholder: '最多' }).type(InputType.Number).maxLength(5).layoutWeight(1)
        .onChange((v: string) => { this.options.maximum = v; })
    }.width('100%')
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(6) } }) {
      ForEach([1,2,3,4,5], (rating: number) => {
        this.filterChip(() => rating === 1 ? '不限评分' : `★${rating}+`, () => this.options.rating === rating, () => { this.options.rating = rating; })
      }, (rating: number, index: number) => `${rating}:${this.options.rating === rating}`)
    }.width('100%')
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(6) } }) {
      ForEach(EX_FLAGS, (flag: string, index: number) => {
        this.filterChip(() => FLAG_LABELS[index], () => this.options.flags.includes(flag), () => {
          this.options.flags = this.options.flags.includes(flag) ? this.options.flags.filter((s: string) => s !== flag) : this.options.flags.concat([flag]);
        })
      }, (flag: string, index: number) => `${flag}:${this.options.flags.includes(flag)}`)
    }.width('100%')
    }
    Row({ space: 8 }) {
      this.chip('重置筛选', false, () => this.resetSearch())
      this.chip('应用并搜索', true, () => this.runSearch())
    }
  }

  private submitTitle(): void {
    if (!this.isRm()) { this.runSearch(); return; }
    this.getUIContext().getFocusController().clearFocus();
    this.submitted = this.query.trim(); this.loadCatalog();
    this.shellScroll.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  @Builder
  searchBar() {
    Row({ space: 6 }) {
      Image($r('app.media.ms_search')).width(21).height(21).opacity(0.7).accessibilityLevel('no')
      TextInput({ text: this.query, placeholder: this.isRm() ? '输入作品标题' : '标题、中文标签或命名空间' })
        .layoutWeight(1).fontSize(15).padding({ left: 3, right: 3 }).enterKeyType(EnterKeyType.Search)
        .height(this.historyOpen ? 52 : 44).maxLength(300).animation(this.motion(160))
        .onFocus(() => { if (!this.isRm()) { this.historyOpen = true; this.advanced = false; } })
        .onClick(() => { if (!this.isRm()) { this.historyOpen = true; this.advanced = false; } })
        .backgroundColor(Color.Transparent).fontColor(INK).placeholderColor(SUB).onChange((value: string) => {
          this.query = value;
          if (!this.isRm()) {
            this.draft = tagInput(value); this.historyOpen = !value; this.advanced = false;
            this.candidates = this.suggestions();
          }
        }).onSubmit(() => this.submitTitle())
      Button('搜索').height(42).fontSize(14).padding({ left: 18, right: 18 }).backgroundColor('#155BC5')
        .fontColor(Color.White).onClick(() => this.submitTitle())
    }.width('100%').padding({ left: 15, right: 6, top: 5, bottom: 5 }).borderRadius(30).backgroundColor(CARD)
      .border({ width: 1, color: this.historyOpen ? FOCUS_INK : RIM })
      .shadow({ radius: 14, color: '#16204780', offsetY: 4 })
  }

  @Builder
  exSearchPanel() {
    this.searchBar()
    if (this.historyOpen) {
      Column({ space: 10 }) {
      Row() {
        Text('搜索历史').fontSize(16).fontColor(INK).fontWeight(FontWeight.Medium).layoutWeight(1)
        this.filterChip(() => '收起', () => false, () => { this.historyOpen = false; this.getUIContext().getFocusController().clearFocus(); })
      }.width('100%')
      if (this.pinned.length) {
        Text('快捷搜索').fontColor(INK).fontSize(15)
        ForEach(this.pinned, (record: string) => {
          Row({ space: 8 }) {
            Text(this.summaryOf(record)).fontSize(14).fontColor(ACCENT).layoutWeight(1).onClick(() => this.replay(record))
            this.filterChip(() => '取消固定', () => false, () => {
              this.pinned = this.pinned.filter((r: string) => r !== record); this.saveArray('pinnedSearch', this.pinned);
            })
          }.width('100%')
        }, (record: string) => record)
      }
      if (!this.history.length) { Text('暂无搜索历史').fontColor(SUB) }
      else { this.filterChip(() => '清空历史', () => false, () => this.confirmClean(true)) }
      ForEach(this.history, (record: string) => {
        Row({ space: 8 }) {
          Text(this.summaryOf(record)).fontSize(14).fontColor(INK).layoutWeight(1).onClick(() => this.replay(record))
          if (!this.pinned.includes(record)) {
            this.filterChip(() => '固定', () => false, () => {
              this.pinned = [record].concat(this.pinned); this.saveArray('pinnedSearch', this.pinned);
            })
          }
          this.filterChip(() => '删除', () => false, () => {
            this.history = this.history.filter((r: string) => r !== record); this.saveArray('searchHistory', this.history);
          })
        }.width('100%')
      }, (record: string) => record)
      }.width('100%').alignItems(HorizontalAlign.Start).padding(12).borderRadius(22)
        .backgroundColor($r('app.color.ms_filter')).transition(this.layerMotion(0, -10))
    }
    if (this.draft && this.candidates.length && !this.historyOpen && !this.advanced) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(5) } }) {
        ForEach(this.candidates, (tag: string) => {
          this.filterChip(() => this.tagLabel(tag) + '  ' + tag, () => false, () => this.selectTag(tag))
        })
      }.width('100%').padding(10).borderRadius(18).backgroundColor(CARD).transition(this.layerMotion(0, -8))
    }
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(5) } }) {
      this.filterChip(() => this.excluding ? '排除标签' : '包含标签', () => this.excluding, () => { this.excluding = !this.excluding; this.candidates = this.suggestions(); })
      this.filterChip(() => '高级搜索', () => this.advanced, () => { this.advanced = !this.advanced; this.historyOpen = false; })
      this.filterChip(() => '标签偏好', () => false, () => this.showRules())
    }.width('100%')
    if (this.tags.length || this.excluded.length) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(5), cross: LengthMetrics.vp(5) } }) {
        ForEach(this.tags, (tag: string) => {
          this.filterChip(() => this.tagLabel(tag) + ' ×', () => true, () => { this.tags = this.tags.filter((v: string) => v !== tag); })
        })
        ForEach(this.excluded, (tag: string) => {
          this.filterChip(() => '−' + this.tagLabel(tag) + ' ×', () => true, () => { this.excluded = this.excluded.filter((v: string) => v !== tag); })
        })
      }.width('100%')
    }
    if (this.advanced) {
      Column({ space: 12 }) { this.advancedSearch() }.width('100%').alignItems(HorizontalAlign.Start)
        .padding(12).backgroundColor( $r('app.color.ms_filter')).borderRadius(22).transition(this.layerMotion(0, -12))
    }
    if (!this.advanced && !this.historyOpen && (this.options.mask || this.options.watched || this.options.favorites ||
      this.options.language || this.options.flags.length || this.options.minimum || this.options.maximum || this.options.rating > 1)) {
      Text(this.filterSummary()).fontSize(12).fontColor(ACCENT).onClick(() => { this.advanced = true; })
    }

  }

  @Builder
  thumbnail(item: CatalogItem) {
    Column() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        if (item.cover) {
          RemoteImage({ url: item.cover, referer: item.referrer, proxy: this.proxyOn,
            cropX: item.cropX, cropY: item.cropY, cropW: item.cropW, cropH: item.cropH })
        }
        Text(`${galleryPageIndex(item.url) + 1}`).fontSize(11).fontColor(WHITE).height(21)
          .padding({ left: 7, right: 7 }).backgroundColor('#B31A2234').borderRadius(11).margin(5)
      }.width('100%').aspectRatio(0.74).backgroundColor(CARD).borderRadius(12).clip(true)
    }.width('100%').accessibilityText(item.title).onClick(() => this.followItem(item))
  }

  @Builder
  itemCard(item: CatalogItem, preview: boolean = false, lead: boolean = false) {
    Row({ space: 11 }) {
      if (item.cover.startsWith('https://')) {
        Stack() {
          RemoteImage({ url: item.cover, referer: item.referrer, proxy: this.proxyOn, cropX: item.cropX,
            cropY: item.cropY, cropW: item.cropW, cropH: item.cropH, fit: this.isRm() ? ImageFit.Cover : ImageFit.Contain,
            onTone: lead ? (tone: string) => { if (this.tab === 0 && !this.detail) { this.leadTone = tone; } } : undefined })
        }.width(!this.detail && !this.isRm() ? (this.wide ? 166 : 118) : this.tab === 2 ? 96 : (this.wide ? 94 : 90))
          .geometryTransition(this.reducedMotion || preview || !!this.detail ? '' : 'cover:' + item.url)
          .height(!this.detail && !this.isRm() ? (this.wide ? 224 : 164) : this.tab === 2 ? 132 : (this.wide ? 130 : 126)).borderRadius(12).clip(true).backgroundColor(TINT)
      }
      Column({ space: 4 }) {
        Text(item.title).fontSize(this.wide ? 17 : 16).fontColor(INK).fontWeight(FontWeight.Bold)
          .maxLines(this.isRm() ? 2 : 3).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!this.detail && !this.isRm() && item.favoriteIndex >= 0) {
          Row({ space: 6 }) {
            Column().width(9).height(9).borderRadius(5).backgroundColor(FAVORITE_COLORS[item.favoriteIndex])
            Text(this.folderName(item.favoriteIndex)).fontSize(12).fontColor(FOCUS_INK).maxLines(1)
          }
        }
        if (!this.detail && this.isRm() && (this.tab === 2 || preview)) {
          Row({ space: 8 }) {
            Text(shelfState(item)).fontSize(12).fontWeight(FontWeight.Medium)
              .fontColor(shelfState(item) === '有更新' ? Color.White : SUB)
              .backgroundColor(shelfState(item) === '有更新' ? ACCENT : TINT)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(12)
            if (item.time) { Text(item.time).fontSize(12).fontColor(ACCENT).layoutWeight(1) }
          }.width('100%')
        }
        if (!this.detail && this.isRm() && (item.readLabel || item.resumeUrl) && shelfState(item) !== '未开始') {
          Text(item.readLabel ? '读到 · ' + item.readLabel : '已有云端进度').fontSize(13).fontColor(ACCENT).maxLines(2)
        }
        if (item.subtitle) {
          Text((this.tab === 2 && this.isRm() && !this.detail ? '最新 · ' : '') + item.subtitle).fontSize(13).fontColor(SUB).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if ((item.time || item.pageCount) && !(!this.detail && this.isRm() && (this.tab === 2 || preview))) {
          Text(`${item.pageCount ? item.pageCount + ' 页' : ''}${item.pageCount && item.time ? ' · ' : ''}${item.time ? (this.isRm() ? item.time : '发布 ' + item.time) : ''}`)
            .fontSize(12).fontColor(ACCENT)
        }
        if (!this.detail && this.isRm() && this.tab === 2) {
          Row({ space: 6 }) {
            if (item.resumeUrl && shelfState(item) !== '未开始') {
              Button('继续阅读').height(32).fontSize(12).backgroundColor(ACCENT).onClick(() => this.resumeShelfItem(item))
            }
            Button('从头阅读').height(32).fontSize(12).backgroundColor(TINT).fontColor(ACCENT).onClick(() => this.followItem(item, 'first'))
          }
        }
        if (!this.isRm() && item.tags?.length) {
          Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(4), cross: LengthMetrics.vp(4) } }) {
            ForEach(sortedTags(item.tags, this.tagHighlights).slice(0, this.wide ? 16 : 7), (tag: string) => {
              this.tagPill(tag, true)
            }, (tag: string) => tag)
          }.width('100%')
        } else if (item.tags?.length) {
          Text(item.tags.slice(0, 7).join('  ·  ')).fontSize(12).fontColor(SUB)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').constraintSize({ minHeight: 52 }).padding(12).borderRadius(20).backgroundColor(CARD)
      .scale({ x: this.pressedCard === item.url ? 0.982 : 1, y: this.pressedCard === item.url ? 0.982 : 1 })
      .animation(this.motion(120))
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) { this.pressedCard = item.url; }
        else if (this.pressedCard === item.url) { this.pressedCard = ''; }
      })
      .onClick(() => {
        if (this.detail || preview || this.reducedMotion) { this.followItem(item); return; }
        this.getUIContext().animateTo(this.motion(235), () => { this.followItem(item); });
      })
  }

  @Builder
  historyCard(record: HistoryRow) {
    Row({ space: 12 }) {
      if (record.cover.startsWith('https://') && this.isRm()) {
        Stack() {
          RemoteImage({ url: record.cover, referer: HISTORY, proxy: this.proxyOn, fit: ImageFit.Cover })
        }.width(54).height(72).backgroundColor(TINT).borderRadius(11).clip(true)
      } else {
        Image(record.source === RM.name ? $r('app.media.ms_book') : $r('app.media.ms_compass'))
          .width(46).height(46).padding(11).backgroundColor(TINT).borderRadius(16)
      }
      Column({ space: 5 }) {
        Text(record.title).fontColor(INK).fontSize(16).fontWeight(FontWeight.Medium).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(record.caption).fontColor(ACCENT).fontSize(13).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.manageRecent) {
        Button(record.source === RM.name ? '隐藏' : '删除').height(38).fontSize(13).glassKey(false)
          .onClick(() => {
            if (record.source === RM.name) { this.changeHidden([record.key].concat(this.hiddenBooks)); }
            else { this.forgetGallery(record.key); }
          })
      } else {
        Button(isReader(record.url) ? '继续' : '目录').height(38).fontSize(13).glassKey(true).onClick(() => this.openHistory(record))
      }
    }.width('100%').padding(13).borderRadius(20).backgroundColor(CARD).border({ width: 0.8, color: RIM })
  }

  @Builder
  historySection(name: string) {
    Row({ space: 8 }) {
      Text(name).fontSize(18).fontColor(INK).fontWeight(FontWeight.Medium)
      Text(name === RM.name ? '云端' : '本机').fontSize(12).fontColor(FOCUS_INK).padding({ left: 8, right: 8, top: 4, bottom: 4 }).backgroundColor(TINT).borderRadius(12)
      Blank()
      if (name === RM.name) {
        Button(this.isRm() && this.busy ? '同步中…' : '同步').height(36).fontSize(13).glassKey(false)
          .enabled(!this.busy).onClick(() => this.syncHistory())
      } else if (this.manageRecent && galleryRows(this.recent).length) {
        Button('清空记录').height(36).fontSize(13).glassKey(false).onClick(() => this.forgetGallery(''))
      }
    }.width('100%').margin({ top: 6 })
    if (name === RM.name && this.manageRecent) {
      Text('隐藏只影响这台设备，不删除站点历史或云端进度。').fontColor(SUB).fontSize(12)
      if (this.hiddenBooks.length) {
        this.chip(`恢复已隐藏的 ${this.hiddenBooks.length} 部`, false, () => this.changeHidden([]))
      }
    }
    if (name === RM.name && !this.isRm() && this.cloudHistory.status) {
      Text('显示上次同步的记录').fontColor(SUB).fontSize(12)
    }
    if (name === RM.name && !this.isRm() && !this.cloudHistory.status) {
      Text('点击同步，从 Rouman5 获取历史').fontColor(SUB).fontSize(13)
    } else if ((name === RM.name ? this.historyCloudRows().length : galleryRows(this.recent).length) === 0) {
      Text(name === RM.name && this.busy ? '正在获取站点记录…' : '暂无可显示的记录').fontColor(SUB).fontSize(13).padding(10)
    }
    ForEach((name === RM.name ? this.historyCloudRows() : galleryRows(this.recent)).slice(0, this.historySource === '全部' ? 3 : this.historyLimit), (row: HistoryRow) => {
      this.historyCard(row)
    }, (row: HistoryRow) => `${row.url}:${row.title}:${row.caption}:${row.cover}:${this.source}:${this.proxyOn}`)
    if (this.historySource === '全部' && (name === RM.name ? this.historyCloudRows().length : galleryRows(this.recent).length) > 3) {
      Button('查看全部 ' + name).height(36).fontSize(13).glassKey(false).onClick(() => {
        this.selectHistory(name);
      })
    } else if (this.historySource !== '全部' && (name === RM.name ? this.historyCloudRows().length : galleryRows(this.recent).length) > this.historyLimit) {
      Button('加载更多记录').height(38).fontSize(14).glassKey(false).onClick(() => { this.historyLimit += 20; })
    }
  }

  @Builder
  historyPanel() {
    Row() {
      Text('阅读历史').fontSize(26).fontColor(INK).fontWeight(FontWeight.Bold).layoutWeight(1)
      Button(this.manageRecent ? '完成' : '管理').height(38).fontSize(14).glassKey(this.manageRecent)
        .onClick(() => { this.manageRecent = !this.manageRecent; })
    }.width('100%')
    Row({ space: 5 }) {
      ForEach(['全部', RM.name, EX.name], (name: string) => {
        Button(name).layoutWeight(1).fontSize(14).height(38).borderRadius(19)
          .backgroundColor(this.historySource === name ? CARD : Color.Transparent)
          .fontColor(this.historySource === name ? ACCENT : SUB).animation(this.motion(160))
          .onClick(() => this.selectHistory(name))
      })
    }.width('100%').padding(4).backgroundColor(TINT).borderRadius(23)
    GridRow({ columns: this.wide && this.historySource === '全部' ? 2 : 1, gutter: 12 }) {
      if (this.historySource !== EX.name) {
        GridCol() {
          Column({ space: 10 }) { this.historySection('Rouman5') }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }
      if (this.historySource !== RM.name) {
        GridCol() {
          Column({ space: 10 }) { this.historySection('ExHentai') }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }
    }.width('100%')
  }

  @Builder
  searchPanel() {
    this.searchBar()
    TextInput({ text: this.draft, placeholder: '按标签或题材筛选' })
      .width('100%').height(46).backgroundColor(CARD).fontColor(INK).placeholderColor(SUB).fontSize(14)
      .onChange((value: string) => { this.draft = value; })
    if (this.draft.trim().length > 0) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(7), cross: LengthMetrics.vp(6) } }) {
        ForEach(this.suggestions(), (tag: string) => { this.chip(tag, false, () => this.selectTag(tag)) }, (tag: string) => tag)
      }.width('100%')
      if (!this.suggestions().length) { Text('没有匹配的补全建议').fontSize(12).fontColor(SUB) }
    }
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(7), cross: LengthMetrics.vp(6) } }) {
      ForEach(this.tags, (tag: string) => {
        this.chip(`${tag} ×`, true, () => { this.tags = this.tags.filter((key: string) => key !== tag); this.loadCatalog(); })
      }, (tag: string) => tag)
      ForEach(this.excluded, (tag: string) => {
        this.chip(`排除 ${tag} ×`, true, () => { this.excluded = this.excluded.filter((key: string) => key !== tag); this.loadCatalog(); })
      }, (tag: string) => tag)
    }.width('100%')
    if (this.isRm() && this.tags.length && this.submitted) {
      Text('标题仅筛选已加载的站点标签结果').fontColor(SUB).fontSize(12)
    }
  }

  @Builder
  siteTools() {
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(7), cross: LengthMetrics.vp(6) } }) {
      if (this.isRm()) {
        this.chip('站点书架', false, () => this.open(SHELF))
      } else {
        this.chip('站点收藏', false, () => this.open(`${EX.home}favorites.php`))
      }
      this.chip('刷新数据', false, () => { this.settings = false; this.loadCatalog(); })
    }.width('100%')
    Row({ space: 8 }) {
      TextInput({ text: this.input, placeholder: '粘贴支持的漫画链接' }).layoutWeight(1).height(44)
        .backgroundColor(CARD).fontColor(INK).onChange((value: string) => { this.input = value; })
        .onSubmit(() => this.open(this.input.trim()))
      this.chip('导入链接', true, () => this.open(this.input.trim()))
    }.width('100%')
    if (this.message) { Text(this.message).fontColor('#8A2830').fontSize(13) }
  }

  @Builder
  commentPart(part: CommentPart) {
    if (part.kind === 'image') {
      RemoteImage({ url: part.url, referer: '', proxy: this.proxyOn, natural: true })
    } else if (part.kind === 'gallery' && this.embeds.get(part.preview)?.cover) {
      Row({ space: 10 }) {
        Stack() {
          RemoteImage({ url: this.embeds.get(part.preview)?.cover ?? '', referer: part.url, proxy: this.proxyOn })
        }.width(64).height(86)
        Text(this.embeds.get(part.preview)?.title ?? part.text).fontSize(14).fontColor(ACCENT).layoutWeight(1)
      }.width('100%').padding(6).borderRadius(10).backgroundColor(BG).onClick(() => this.openCommentLink(part.url))
      Text(part.url).fontSize(12).fontColor(SUB)
        .gesture(LongPressGesture().onAction(() => this.copyCommentLink(part.url)))
    } else if (part.kind === 'gallery' || part.kind === 'link') {
      Text(part.text === part.url ? part.url : `${part.text}\n${part.url}`)
        .fontSize(14).fontColor(ACCENT).decoration({ type: TextDecorationType.Underline })
        .onClick(() => this.openCommentLink(part.url))
        .gesture(LongPressGesture().onAction(() => this.copyCommentLink(part.url)))
    } else {
      Text(part.text).fontSize(15).fontColor(INK).copyOption(CopyOptions.LocalDevice)
    }
  }

  @Builder
  commentCard(comment: GalleryComment, preview: boolean) {
    Column({ space: 6 }) {
      if (comment.author || comment.score) {
        Row({ space: 8 }) {
          Text(comment.author).fontSize(14).fontWeight(FontWeight.Medium).fontColor(INK).layoutWeight(1)
          if (comment.score) { Text(`评分 ${comment.score}`).fontSize(12).fontColor(ACCENT) }
        }.width('100%')
      }
      if (comment.posted) { Text(comment.posted).fontSize(12).fontColor(SUB) }
      if (preview) {
        Text(comment.body || '图片评论 · 查看全部评论后可打开').fontSize(14).fontColor(INK).maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      } else if (comment.parts.length) {
        ForEach(comment.parts, (part: CommentPart) => { this.commentPart(part) },
          (part: CommentPart, index: number) => `${index}:${part.kind}:${part.url}`)
      } else {
        Text(comment.body).fontSize(15).fontColor(INK).copyOption(CopyOptions.LocalDevice)
      }
    }.alignItems(HorizontalAlign.Start).surfaceCard()
  }

  @Builder
  commentsScreen() {
    Column() {
      Row({ space: 12 }) {
        this.iconAction($r('app.media.ms_back'), '返回详情', () => this.closeComments())
        Text('全部评论').fontSize(20).fontWeight(FontWeight.Medium).fontColor(INK).layoutWeight(1)
      }.width('100%').padding(12)
      List({ space: 10 }) {
        if (this.readingMoreComments) {
          ListItem() { Text('正在读取更多评论…').fontSize(14).fontColor(SUB) }
        } else if (this.commentsError) {
          ListItem() {
            Column({ space: 8 }) {
              Text('暂时无法加载更多评论，下方保留已读取的内容。').fontSize(14).fontColor(SUB)
              this.chip('重试', false, () => this.fetchComments())
            }.alignItems(HorizontalAlign.Start)
          }
        } else if (!this.fullComments.length) {
          ListItem() { this.notice('暂无可见评论', $r('app.media.ms_book')) }
        } else {
          ListItem() { Text(`共 ${this.fullComments.length} 条评论`).fontSize(13).fontColor(SUB) }
        }
        ForEach(this.fullComments, (comment: GalleryComment, index: number) => {
          ListItem() { this.commentCard(comment, false) }
        }, (comment: GalleryComment, index: number) => `${index}:${comment.author}:${comment.body}`)
      }.layoutWeight(1).width('100%').constraintSize({ maxWidth: 800 }).padding({ left: 14, right: 14, bottom: 16 })
    }.width('100%').height('100%').backgroundColor(BG)
      .radialGradient({ center: ['12%', '0%'], radius: this.wide ? 530 : 340,
        colors: [['#38' + this.leadTone, 0], ['#0082B8FA', 1]] })
      .transition(this.layerMotion(36, 0))
  }

  @Builder
  notice(label: string, icon: Resource) {
    Column({ space: 10 }) {
      Image(icon).width(28).height(28)
      Text(label).fontColor(SUB).fontSize(14).textAlign(TextAlign.Center)
    }.surfaceCard()
  }

  private confirmClean(history: boolean): void {
    this.getUIContext().showAlertDialog({
      title: history ? '清空搜索历史？' : '清理离线缓存？',
      message: history ? '保留固定搜索和高级筛选。' : '删除图片与列表缓存，不影响登录、书架或阅读进度。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '确认', action: () => {
        if (history) { this.history = []; this.saveArray('searchHistory', []); this.toast('已清空搜索历史'); }
        else {
          this.cacheGeneration++;
          this.clearReaderCaches();
          this.shelfHistory = []; this.shelfOrder = 0;
          this.cloudHistory = new CatalogPage();
          this.directoryHints = [];
          try { this.store?.deleteSync('rmDirectories'); this.store?.flush().catch(() => {}); } catch (_) {}
          this.downloadCache.clear();
          Promise.all([artworkDisk.clear(), catalogDisk.clear(), pageIndexDisk.clear()]).then(() => this.toast('已清理离线缓存'))
            .catch(() => this.toast('未能完全清理缓存，请重试'));
        }
      } }
    });
  }

  @State accountPanel: string = '';
  @State quota: AccountInfo = new AccountInfo();
  @State profileName: string = '';
  @State profileFunds: AccountInfo = new AccountInfo();
  @State profileHath: string = '';
  @State profileBusy: boolean = false;
  @State quotaTime: string = '';
  @State rmSummary: string = '';
  @State rmTime: string = '';
  @State planning: boolean = false;
  @State folderId: number = -1;
  @State folderNames: string[] = [];
  @State folderCounts: number[] = [];
  @State favoriteOpen: boolean = false;
  @State favoriteSaving: boolean = false;
  @State favoriteCurrent: number = -3;
  private favoriteRevision: number = 0;
  private favoritePopup: string = '';

  private folderName(id: number): string {
    return id < 0 ? '全部收藏' : this.folderNames[id] || `收藏夹 ${id + 1}`;
  }

  private closeFavorite(): void {
    if (this.favoriteSaving) { return; }
    this.favoriteOpen = false; this.favoritePopup = ''; this.profileEpoch++;
    try { this.profileController.loadUrl('about:blank'); } catch (_) {}
  }

  private async openFavorite(): Promise<void> {
    const url = popupUrl(this.detail);
    if (this.favoriteSaving || !url || this.isRm()) { return; }
    const epoch = ++this.profileEpoch;
    this.profileBusy = false; this.favoritePopup = url; this.favoriteOpen = true; this.favoriteCurrent = -3;
    const started = Date.now();
    try {
      this.navigateWeb(this.profileController, url, true);
      while (Date.now() - started < 12000) {
        await this.waitDownload(250);
        if (epoch !== this.profileEpoch) { return; }
        try {
          const raw = await this.profileController.runJavaScript(`location.href===${JSON.stringify(url)} && performance.timeOrigin+5>=${started} ? ${FAVORITE_FORM} : -3`);
          if (epoch !== this.profileEpoch) { return; }
          if (/^(-[12]|[0-9])$/.test(raw)) {
            this.favoriteCurrent = Number(raw);
            if (this.favoriteCurrent >= -1) { this.catalog.favoriteIndex = this.favoriteCurrent; }
            return;
          }
        } catch (_) { /* document still changing */ }
      }
    } catch (_) {}
    if (epoch === this.profileEpoch) { this.favoriteCurrent = -2; }
  }

  private confirmFavorite(id: number): void {
    const epoch = this.profileEpoch;
    const action = id < 0 ? '移除收藏' : this.favoriteCurrent < 0 ? '加入收藏' : '移动收藏';
    this.getUIContext().showAlertDialog({ title: action + '？',
      message: id < 0 ? '将从站点移除这部画廊及其收藏备注，不影响本机下载。' : `同步到站点「${this.folderName(id)}」`,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: action, action: () => { if (epoch === this.profileEpoch) { this.saveFavorite(id); } } }
    });
  }

  private async saveFavorite(id: number): Promise<void> {
    const old = this.favoriteCurrent;
    const gallery = this.detail;
    if (this.favoriteSaving || !this.favoriteOpen || old < -1 || old === id || this.exAccount !== '已登录' ||
      this.isRm() || !gallery || popupUrl(gallery) !== this.favoritePopup) { return; }
    this.favoriteSaving = true;
    let confirmed = false;
    try {
      const started = await this.profileController.runJavaScript(favoriteScript(gallery, old, id));
      for (let n = 0; started === 'true' && n < 60; n++) {
        await this.waitDownload(250);
        const status = await this.profileController.runJavaScript(`window.msFavorite==='ok'?1:window.msFavorite==='pending'?0:-1`);
        if (status !== '0') { confirmed = status === '1'; break; }
      }
    } catch (_) {}
    this.favoriteSaving = false;
    this.closeFavorite();
    if (gallery !== this.detail || this.isRm()) { return; }
    if (!confirmed) { this.toast('未能确认站点结果，请刷新后核对'); return; }
    this.favoriteRevision = Date.now();
    try { this.store?.putSync('favoriteRevision', this.favoriteRevision); this.store?.flush().catch(() => {}); } catch (_) {}
    const counts = this.folderCounts.slice();
    if (counts[old] > 0) { counts[old]--; }
    if (counts[id] >= 0) { counts[id]++; }
    this.folderCounts = counts;
    this.catalog.favoriteIndex = id;
    this.detailCache.set(gallery, this.catalog);
    if (this.listPage) {
      const list = this.listPage;
      const favorites = list.location.startsWith(favoritesUrl(-1));
      const category = this.tab === 2 ? this.folderId : this.options.folder;
      list.items = list.items.filter((item: CatalogItem) => {
        if (popupUrl(item.url) !== popupUrl(gallery)) { return true; }
        item.favoriteIndex = id;
        return !favorites || (id >= 0 && (category < 0 || category === id));
      });
      if (!list.items.length) { list.status = 'empty'; }
      list.favoriteCounts = counts;
      if (!this.listExtraPages) { this.saveSnapshot(list.location, list); }
    }
    this.toast(id < 0 ? '已移除收藏' : '已收藏至「' + this.folderName(id) + '」');
  }

  @Builder
  folderChoices(edit: boolean) {
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(7), cross: LengthMetrics.vp(8) } }) {
      ForEach(edit ? [0,1,2,3,4,5,6,7,8,9] : [-1,0,1,2,3,4,5,6,7,8,9], (id: number) => {
        Row({ space: 6 }) {
          if (id >= 0) { Column().width(9).height(9).borderRadius(5).backgroundColor(FAVORITE_COLORS[id]) }
          Text(((edit ? this.favoriteCurrent : this.folderId) === id ? '✓ ' : '') + this.folderName(id))
            .constraintSize({ maxWidth: 155 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(13).fontColor(INK)
          if (this.folderCounts[id] >= 0) { Text(String(this.folderCounts[id])).fontSize(11).fontColor(SUB) }
        }.height(36).padding({ left: 12, right: 12 }).borderRadius(18)
          .backgroundColor((edit ? this.favoriteCurrent : this.folderId) === id ? LENS : CARD)
          .border({ width: 1, color: (edit ? this.favoriteCurrent : this.folderId) === id ? ACCENT : RIM })
          .animation(this.motion(160)).onClick(() => {
            if (edit) { if (this.favoriteCurrent !== id) { this.confirmFavorite(id); } }
            else if (this.folderId !== id) { this.folderId = id; this.loadCatalog(); this.revealContent(14); }
          })
      }, (id: number) => `${id}:${this.folderName(id)}:${this.folderCounts[id]}`)
    }.width('100%')
  }

  @Builder
  favoritePanel() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#5520304A').onClick(() => this.closeFavorite())
      Column({ space: 16 }) {
        Row() {
          Text('管理收藏').fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
          Button('关闭').height(36).glassKey(false).enabled(!this.favoriteSaving).onClick(() => this.closeFavorite())
        }.width('100%')
        if (this.favoriteSaving || this.favoriteCurrent === -3) {
          LoadingProgress().width(26).height(26).color(ACCENT)
          Text(this.favoriteSaving ? '正在提交并核对…' : '正在读取站点收藏…').fontSize(14).fontColor(SUB)
        } else if (this.favoriteCurrent === -2) {
          Text('未读取到收藏表单，请检查网络和登录状态').fontSize(14).fontColor(SUB)
          this.chip('重新读取', false, () => { this.openFavorite(); })
        } else {
          Text(this.favoriteCurrent < 0 ? '选择收藏夹' : '选择其他分类可移动，保留原备注').fontSize(13).fontColor(SUB)
          Scroll() { this.folderChoices(true) }.constraintSize({ maxHeight: '48%' }).width('100%')
          if (this.favoriteCurrent >= 0) {
            Button('移除收藏').fontColor('#AC3547').height(40).backgroundColor('#19C83750').onClick(() => this.confirmFavorite(-1))
          }
        }
      }.padding(20).width('92%').constraintSize({ maxWidth: 500 }).backgroundColor(SURFACE).borderRadius(28)
    }.width('100%').height('100%').transition(TransitionEffect.OPACITY)
  }

  private profileController: webview.WebviewController = new webview.WebviewController();
  private profileEpoch: number = 0;
  private quotaAt: number = 0;
  private exScope: string = '';

  private clock(): string {
    const now = new Date();
    return `${String(now.getHours()).padStart(2,'0')}:${String(now.getMinutes()).padStart(2,'0')}`;
  }

  private saveMarks(): void {
    if (this.markScope) { this.saveArray('shelfMarksV1', [this.markScope].concat(this.shelfMarks)); }
  }

  private dismissUpdates(): void {
    this.pendingBooks = [];
    this.shelfMarks = this.shelfMarks.map((line: string) => line.replace(/\|1$/, '|0'));
    this.saveMarks();
    if (this.shelfFilter === '新章节') { this.shelfFilter = '全部'; }
  }

  private matchDirectory(item: CatalogItem, chapters: CatalogItem[]): void {
    const link = directoryLatest(item, chapters);
    if (!link || item.latestUrl) { return; }
    item.latestUrl = link;
    const digest = cacheDigest(item.subtitle);
    if (!this.markScope || !digest) { return; }
    const prefix = normalizedPage(item.url) + '/';
    this.directoryHints = [`${link}|${digest}|${Date.now()}`].concat(
      this.directoryHints.filter((line: string) => !line.startsWith(prefix))).slice(0, 128);
    this.saveArray('rmDirectories', [this.markScope].concat(this.directoryHints));
  }

  private recordShelf(page: CatalogPage): void {
    const hints = new Map<string, string[]>();
    for (const line of this.directoryHints) {
      const parts = line.split('|');
      if (parts.length === 3 && isReader(parts[0]) && validSnapshot(Number(parts[2]), Date.now())) {
        hints.set(workKey(parts[0]), parts);
      }
    }
    for (const item of page.items) {
      const directory = this.detailCache.get(item.url);
      const hint = hints.get(normalizedPage(item.url));
      if (!item.latestUrl && hint && hint[1] && hint[1] === cacheDigest(item.subtitle)) { item.latestUrl = hint[0]; }
      if (directory && !item.latestUrl) { this.matchDirectory(item, directory.items); }
    }
    this.shelfPreview = shelfRows(page.items, '全部', 1, []).slice(0, 3); this.shelfLoadedAt = Date.now();
    const changes = shelfChanges(page.items, this.shelfMarks, this.shelfAlerts);
    if (JSON.stringify(this.shelfMarks) !== JSON.stringify(changes.records)) {
      this.shelfMarks = changes.records; this.saveMarks();
    }
    this.pendingBooks = changes.pending;
    if (!changes.pending.length && this.shelfFilter === '新章节') { this.shelfFilter = '全部'; }
    this.rmSummary = `书架本页 ${page.items.length} 部 · 有更新 ${page.items.filter((item: CatalogItem) => shelfState(item) === '有更新').length} 部 · 可续读 ${page.items.filter((item: CatalogItem) => !!item.resumeUrl).length} 部`;
    this.rmTime = this.clock();
  }

  private async profilePage(url: string, epoch: number): Promise<AccountInfo> {
    const started = Date.now();
    try {
      this.navigateWeb(this.profileController, url, true);
      while (epoch === this.profileEpoch && Date.now() - started < 7000) {
        await this.waitDownload(250);
        if (epoch !== this.profileEpoch) { break; }
        try {
          const raw = await this.profileController.runJavaScript(`location.href===${JSON.stringify(url)} && performance.timeOrigin+5>=${started} && document.readyState!=='loading' ? ${ACCOUNT_SCRIPT} : ''`);
          if (!raw || raw === '""') { continue; }
          const value = JSON.parse(raw) as string | AccountInfo;
          return typeof value === 'string' ? JSON.parse(value) as AccountInfo : value;
        } catch (_) { /* Navigation may replace the document mid-probe. */ }
      }
    } catch (_) { /* A missing account subpage never invalidates gallery access. */ }
    return new AccountInfo();
  }

  private async refreshProfile(full: boolean): Promise<void> {
    if (this.favoriteOpen || this.exAccount !== '已登录') { return; }
    const epoch = ++this.profileEpoch;
    this.profileBusy = true;
    const quota = await this.profilePage(ACCOUNT_HOME, epoch);
    if (epoch !== this.profileEpoch) { return; }
    this.quota = quota; this.quotaAt = Date.now(); this.quotaTime = this.clock();
    if (full) {
      for (const url of [ACCOUNT_FORUM, ACCOUNT_FUNDS, ACCOUNT_HATH]) {
        if (!this.settings || this.accountPanel !== EX.name) { break; }
        const info = await this.profilePage(url, epoch);
        if (epoch !== this.profileEpoch) { return; }
        if (url === ACCOUNT_FORUM) { this.profileName = info.name; }
        if (url === ACCOUNT_FUNDS) { this.profileFunds = info; }
        if (url === ACCOUNT_HATH) { this.profileHath = info.hath; }
      }
    }
    this.profileBusy = false;
  }

  private expandAccount(rm: boolean): void {
    const name = rm ? RM.name : EX.name;
    this.getUIContext().animateTo(this.motion(220), () => { this.accountPanel = this.accountPanel === name ? '' : name; });
    if (this.accountPanel === EX.name && !this.profileBusy && (!this.quotaAt || Date.now() - this.quotaAt > 60000 || !this.profileName)) {
      this.refreshProfile(true);
    }
  }

  @Builder
  profileWorker() {
    Web({ src: 'about:blank', controller: this.profileController })
      .width(1).height(1).opacity(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .onlineImageAccess(false).javaScriptAccess(true).fileAccess(false).mixedMode(MixedMode.None)
      .onLoadIntercept((event) => {
        const url = event.data.getRequestUrl();
        return event.data.isMainFrame() && url !== 'about:blank' && url !== this.favoritePopup && !ACCOUNT_URLS.includes(url);
      })
  }

  @Builder
  asset(label: string, value: () => string) {
    Column({space: 4}) {
      Text(value() || '—').fontWeight(FontWeight.Bold).fontColor(INK).fontSize(16).maxLines(1).minFontSize(10)
      Text(label).fontColor(SUB).fontSize(11)
    }.layoutWeight(1).padding({top:10,bottom:10}).borderRadius(14).backgroundColor(TINT)
  }

  @Builder
  exProfile() {
    Row() {
      Text(this.profileName || '画廊访问已验证').fontColor(INK).fontSize(16).fontWeight(FontWeight.Medium).layoutWeight(1).maxLines(1)
      if (this.profileBusy) { LoadingProgress().height(22).width(22).color(ACCENT) }
      else { this.chip('刷新状态', false, () => { this.refreshProfile(true); }) }
    }.width('100%')
    Column({space: 7}) {
      Row() {
        Text('图片额度').fontSize(13).fontColor(SUB).layoutWeight(1)
        Text(this.quotaTime ? `${this.quotaTime} 查询` : '待查询').fontSize(12).fontColor(SUB)
      }.width('100%')
      if (quotaLeft(this.quota) >= 0) {
        Text(`剩余 ${quotaLeft(this.quota)} 点`).fontSize(23).fontColor(FOCUS_INK).fontWeight(FontWeight.Bold)
        Progress({value: quotaLeft(this.quota), total: this.quota.limit, type: ProgressType.Linear}).color(ACCENT).width('100%')
        Text(`已用 ${this.quota.used} / ${this.quota.limit}` + (this.quota.cost >= 0 ? ` · 重置需 ${this.quota.cost} GP` : '')).fontSize(12).fontColor(SUB)
      } else {
        Text(!this.quotaTime ? '正在查询站点额度…' : quotaLabel(this.quota)).fontSize(14).fontColor(INK)
      }
      Text('在线阅读、预加载和下载共享图片额度。').fontSize(12).fontColor(SUB)
    }.padding(14).width('100%').backgroundColor(TINT).borderRadius(18).alignItems(HorizontalAlign.Start)
    Row({space: 6}) {
      this.asset('GP', () => this.profileFunds.gp)
      this.asset('Credits', () => this.profileFunds.credits)
      this.asset('Hath', () => this.profileHath)
    }.width('100%')
    Text(`关注标签 ${this.watched.length} · 本地喜欢 ${this.liked.length} · 本机屏蔽 ${this.blocked.length} · 站点隐藏 ${this.hiddenTags.length}`).fontColor(SUB).fontSize(12)
    Flex({wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) }}) {
      this.chip('站点账户', false, () => { this.changeSource(EX.name, false); this.open(ACCOUNT_HOME); })
      this.chip('画廊偏好', false, () => { this.changeSource(EX.name, false); this.open(EX.home + 'uconfig.php'); })
      this.chip('标签偏好', false, () => this.showRules())
    }
  }

  @Builder
  rmProfile() {
    Column({ space: 7 }) {
      Text('云端书架').fontSize(13).fontColor(SUB)
      Text(this.rmSummary || '等待同步书架').fontSize(17).fontColor(FOCUS_INK).fontWeight(FontWeight.Medium)
      Text(`${this.rmTime ? this.rmTime + ' 同步 · ' : ''}仅书架作品同步到章节，不含章内页码。`).fontColor(SUB).fontSize(12)
    }.padding(14).width('100%').backgroundColor(TINT).borderRadius(18).alignItems(HorizontalAlign.Start)
    Row({ space: 10 }) {
      Column({ space: 3 }) {
        Text('新章节提醒').fontSize(15).fontColor(INK)
        Text('同步书架时在首页和书架内提醒，不发送系统通知').fontSize(12).fontColor(SUB)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: this.shelfAlerts }).selectedColor(ACCENT)
        .onChange((value: boolean) => {
          if (this.shelfAlerts === value) { return; }
          this.shelfAlerts = value;
          if (!value) { this.dismissUpdates(); }
          try { this.store?.putSync('shelfAlerts', value); this.store?.flush().catch(() => this.toast('保存失败')); }
          catch (_) { this.toast('保存失败'); }
        })
    }.width('100%')
    Row({ space: 6 }) {
      this.chip('我的书架', false, () => { this.changeSource(RM.name, false); this.settings = false; this.tab = -1; this.navigate(2); })
      this.chip('阅读历史', false, () => { this.changeSource(RM.name, false); this.settings = false; this.tab = -1; this.navigate(3); })
    }
  }

  @Builder
  accountCard(rm: boolean) {
    Column({ space: 8 }) {
      Row() {
        Image(rm ? $r('app.media.ms_book') : $r('app.media.ms_compass')).width(34).height(34).padding(7)
          .backgroundColor(TINT).borderRadius(17).margin({ right: 9 })
        Text(rm ? RM.name : EX.name).fontSize(18).fontWeight(FontWeight.Medium).fontColor(INK).layoutWeight(1)
        Text(rm ? this.rmAccount : this.exAccount).fontColor(FOCUS_INK).fontSize(12).padding({ left: 9, right: 9, top: 5, bottom: 5 }).backgroundColor(TINT).borderRadius(16)
        Image($r('app.media.ms_back')).height(17).width(17).margin({left: 6})
          .rotate({angle: this.accountPanel === (rm ? RM.name : EX.name) ? 90 : -90}).animation(this.motion(180))
      }.width('100%').height(48).onClick(() => this.expandAccount(rm))
      if (this.accountPanel === (rm ? RM.name : EX.name)) {
        Column({ space: 10 }) {
        if ((rm ? this.rmAccount : this.exAccount) === '已登录') {
          if (rm) { this.rmProfile() } else { this.exProfile() }
        } else {
      Text(rm ? '使用官网邮箱登录，同步书架与章节。' : '使用论坛账号登录，完成后验证画廊访问权限。').fontSize(13).fontColor(SUB)
        }
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
        Button(rm ? '官网登录' : '论坛登录').height(38).glassKey(true).fontSize(13).onClick(() => {
          this.changeSource(rm ? RM.name : EX.name, false);
          this.openSource(rm ? RM : EX, rm ? LOGIN : EH_LOGIN);
        })
        if (!rm) {
          Button('重连').height(38).glassKey(false).fontSize(13).onClick(() => {
            this.changeSource(EX.name, false); this.openSource(EX, EX.home, 0, true);
          })
        }
        Button(this.isRm() === rm ? '重新验证' : '切换并验证').height(38).glassKey(false).fontSize(13)
          .onClick(() => { this.changeSource(rm ? RM.name : EX.name, false); this.checkAccount(true); })
      }
        }.width('100%').alignItems(HorizontalAlign.Start).transition(this.layerMotion(0,-8))
      }
    }.alignItems(HorizontalAlign.Start).surfaceCard()
  }

  @Builder
  windowPicker(rm: boolean) {
    Column({ space: 8 }) {
      Row() {
        Text(rm ? RM.name : EX.name).fontSize(16).fontColor(INK).layoutWeight(1)
        Text((rm ? this.rmWindow : this.exWindow) < 2 ? '按需加载' : `${rm ? this.rmWindow : this.exWindow} 页`)
          .fontColor(ACCENT).fontWeight(FontWeight.Bold).fontSize(16)
      }.width('100%')
      Row({ space: 8 }) {
        ForEach([0, 5, 10, 20, 30, 40], (size: number) => {
          Button(size ? `${size}` : '关').height(37).layoutWeight(1).fontSize(14).padding(0)
            .fontColor((rm ? this.rmWindow : this.exWindow) === size ? WHITE : INK)
            .backgroundColor((rm ? this.rmWindow : this.exWindow) === size ? ACCENT : TINT)
            .animation(this.motion(150))
            .onClick(() => this.setWindow(rm, size))
        })
      }.width('100%')
    }.surfaceCard()
  }

  @Builder
  preloadCards() {
    GridRow({ columns: this.wide ? 2 : 1, gutter: 12 }) {
      GridCol() {
        this.windowPicker(false)
      }
      GridCol() {
        this.windowPicker(true)
      }
    }.width('100%')
  }

  @Builder
  settingsPage() {
    Column() {
      Row() {
        Image($r('app.media.ms_settings')).width(40).height(40).padding(9).backgroundColor(CARD).borderRadius(20).margin({ right: 12 })
        Text('设置').fontColor(INK).fontWeight(FontWeight.Bold).fontSize(24).layoutWeight(1)
        if (this.account() === '已登录') {
          Button('完成').glassKey(true).height(42).onClick(() => { this.settings = false; })
        }
      }.width('100%').padding(16)
      Scroll() {
        Column({ space: 12 }) {
          Text(`账号 · 当前来源 ${this.source}`).fontSize(17).fontColor(ACCENT).fontWeight(FontWeight.Bold)
          this.accountCard(false)
          this.accountCard(true)
          if (DEBUG) {
            Button(this.switching ? '切换中…' : networkLabel(this.proxyOn))
              .fontSize(13).fontColor(ACCENT).backgroundColor(TINT).height(40).enabled(!this.switching).onClick(() => this.toggleProxy())
          }
          Text('阅读 · 预加载').fontSize(17).fontWeight(FontWeight.Bold).fontColor(ACCENT).margin({ top: 6 })
          Text('包含当前页，随阅读向后补齐。双击或双指缩放，到顶下拉可加载上一页。').fontColor(SUB).fontSize(13)
          this.preloadCards()
          Column({ space: 8 }) {
            Text('阅读 · 控件侧边').fontSize(15).fontColor(INK).width('100%')
            Text('进度条和 Rouman5 的宽度按钮跟随系统握持方向；设备不支持时默认靠右。').fontSize(13).fontColor(SUB).width('100%')
            Row({ space: 6 }) {
              this.chip('自动握持', this.railPreference === 'auto', () => this.setRailPreference('auto'))
              this.chip('固定左侧', this.railPreference === 'left', () => this.setRailPreference('left'))
              this.chip('固定右侧', this.railPreference === 'right', () => this.setRailPreference('right'))
            }.width('100%')
          }.surfaceCard()
          Column({ space: 8 }) {
          Row() {
            Text('Rouman5 条漫使用窄幅').fontSize(15).fontColor(INK).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.narrow }).selectedColor(ACCENT)
              .onChange((value: boolean) => { if (value !== this.narrow) { this.toggleNarrow(); } })
          }.width('100%')
          Row() {
            Text('减少动态效果').fontSize(15).fontColor(INK).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.reducedMotion }).selectedColor(ACCENT)
              .onChange((value: boolean) => {
                this.reducedMotion = value;
                if (value) { this.settleRail(this.railTarget); }
                try {
                  this.store?.putSync('reducedMotion', value);
                  this.store?.flush().catch(() => this.toast('保存失败'));
                } catch (_) { this.toast('保存失败'); }
              })
          }.width('100%')
          }.surfaceCard()
          this.chip('下载中心 · 离线阅读', false, () => { this.downloadsOpen = true; })
          Text('数据与工具').fontSize(17).fontWeight(FontWeight.Bold).fontColor(ACCENT)
          Text('图片最多 256 MB，列表最多 12 MB。优先清理较久未使用的内容。').fontSize(13).fontColor(SUB)
          Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
            this.chip('清理离线缓存', false, () => this.confirmClean(false))
            this.chip('清空搜索历史', false, () => this.confirmClean(true))
          }.width('100%')
          if (this.account() === '已登录') {
            Column({ space: 12 }) { this.siteTools() }.surfaceCard()
          }
        }.padding({ left: 16, right: 16, bottom: 28 }).width('100%').constraintSize({ maxWidth: 860 }).alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.Top)
    }.width('100%').height('100%').backgroundColor(BG)
      .radialGradient({ center: ['12%', '0%'], radius: this.wide ? 530 : 340,
        colors: [['#38' + this.leadTone, 0], ['#0082B8FA', 1]] })
      .transition(this.layerMotion(0, 42))
  }

  @Builder
  iconAction(icon: Resource, label: string, action: () => void) {
    Button({ type: ButtonType.Circle }) {
      Image(icon).width(22).height(22)
    }.width(44).height(44).glassKey(false).accessibilityText(label).onClick(action)
  }

  private tabIcon(index: number): Resource {
    if (index === 0) { return this.isRm() ? $r('app.media.ms_home') : $r('app.media.ms_compass'); }
    if (index === 1) { return $r('app.media.ms_search'); }
    if (index === 2) { return this.isRm() ? $r('app.media.ms_book') : $r('app.media.ms_heart'); }
    if (index === 4) { return $r('app.media.ms_download'); }
    return $r('app.media.ms_history');
  }

  @Builder
  tabDock() {
    Stack({ alignContent: Alignment.Start }) {
      Row().height(50).width('20%').borderRadius(26).backgroundColor(LENS)
        .linearGradient({ angle: 155, colors: [[SHEEN, 0], ['#08FFFFFF', 0.5], ['#263788F8', 1]] })
        .border({ width: 0.8, color: RIM }).shadow({ radius: 10, color: '#302578CF', offsetY: 3 })
        .translate({ x: `${this.tab * 100}%` }).animation(this.motion(270)).hitTestBehavior(HitTestMode.None)
      Row() {
      ForEach([this.isRm() ? '首页' : '发现', '搜索', this.isRm() ? '书架' : '收藏', '历史', '下载'],
        (label: string, index: number) => {
          Column({ space: 2 }) {
            Image(this.tabIcon(index)).width(22).height(22)
              .scale({ x: this.tab === index ? 1.08 : 1, y: this.tab === index ? 1.08 : 1 })
              .animation(this.motion(200))
            Text(label).fontSize(12).fontColor(this.tab === index ? FOCUS_INK : INK)
              .fontWeight(this.tab === index ? FontWeight.Bold : FontWeight.Regular)
          }.height(50).layoutWeight(1).justifyContent(FlexAlign.Center).borderRadius(26)
            .opacity(this.tab === index ? 1 : 0.8).animation(this.motion(200))
            .accessibilityGroup(true).accessibilityText(label + (this.tab === index ? '，已选中' : ''))
            .onClick(() => { if (index === 4) { this.downloadsOpen = true; } else { this.navigate(index); } })
        }, (label: string) => label)
      }.width('100%')
    }.width('94%').constraintSize({ maxWidth: 480 }).padding(5).borderRadius(32)
      .backgroundEffect({ radius: 34, saturation: 1.6, color: $r('app.color.ms_dock') })
      .radialGradient({ center: [`${this.reducedMotion ? 50 : 10 + 20 * this.tab}%`, '0%'], radius: 130,
        colors: [[$r('app.color.ms_halo'), 0], [$r('app.color.ms_fade'), 1]] })
      .border({ width: 0.9, color: RIM }).shadow({ radius: 21, color: '#34253E65', offsetY: 6 }).margin({ bottom: 14 })
      .transition(this.layerMotion(0, 24))
  }

  private detailTarget(): string {
    if (!this.detail || this.catalog.status !== 'ok') { return ''; }
    if (this.isRm()) { return this.resume || this.catalog.firstUrl || ''; }
    return galleryResume(this.detail, this.recent.map((entry: ReadingProgress) => entry.url)) || this.catalog.items[0]?.url || '';
  }

  private readCaption(): string {
    if (this.isRm()) { return this.resume ? '继续阅读' : '从头阅读'; }
    const index = galleryPageIndex(this.detailTarget());
    return index > 0 ? `继续阅读 · 第 ${index + 1} 页` : '开始阅读';
  }

  private locateResume(): void {
    try {
      const ui = this.getUIContext();
      const utils = ui.getComponentUtils();
      const row = utils.getRectangleById('resumeChapter');
      const viewport = utils.getRectangleById('catalogScroll');
      if (!row.size.height) { this.toast('目录中未找到该章节'); return; }
      const delta = ui.px2vp(row.windowOffset.y - viewport.windowOffset.y - viewport.size.height * 0.32);
      this.shellScroll.scrollTo({ xOffset: 0, yOffset: Math.max(0, this.shellScroll.currentOffset().yOffset + delta),
        animation: !this.reducedMotion });
    } catch (_) { this.toast('目录中未找到该章节'); }
  }

  @Builder
  readButton() {
    Button(this.readCaption()).height(46).fontSize(15).fontWeight(FontWeight.Medium).fontColor(Color.White)
      .backgroundColor('#155BC5').linearGradient({ angle: 110, colors: [['#005198ED', 0], ['#66482AB6', 1]] })
      .padding({ left: 22, right: 22 }).shadow({ radius: 12, color: '#382355B5', offsetY: 4 })
      .onClick(() => this.startReader(this.detailTarget()))
  }

  @Builder
  detailActions() {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
      if (this.detailTarget()) { this.readButton() }
      if (this.isRm() && this.resume && this.catalog.firstUrl) {
        Button('从头阅读').height(42).fontSize(14).glassKey(false).onClick(() => this.startReader(this.catalog.firstUrl))
      } else if (!this.isRm() && this.catalog.items.length && galleryPageIndex(this.detailTarget()) > 0) {
        Button('从头阅读').height(42).fontSize(14).glassKey(false).onClick(() => this.followItem(this.catalog.items[0]))
      }
      if (!this.isRm()) {
        Button(this.catalog.favoriteIndex >= 0 ? '★ ' + this.folderName(this.catalog.favoriteIndex) : '☆ 收藏')
          .height(42).fontSize(14).glassKey(this.catalog.favoriteIndex >= 0).onClick(() => { this.openFavorite(); })
      }
      if (this.isRm() && this.catalog.shelfAction) {
        Button(this.catalog.shelfAction === 'saved' ? '已在书架' : (this.shelfBusy ? '正在加入…' : '加入书架'))
          .fontSize(14).height(42).glassKey(false).enabled(!this.shelfBusy && this.catalog.shelfAction === 'add')
          .onClick(() => this.addToShelf())
      }
    }.width('100%')
    if (this.shelfMessage) { Text(this.shelfMessage).fontSize(13).fontColor(SUB) }
  }

  @Builder
  detailHero() {
    Column({ space: 14 }) {
      if (!this.wide) { Text(this.catalog.title).fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK).width('100%') }
      Row({ space: this.wide ? 20 : 12 }) {
        if (this.catalog.cover) {
          ForEach([this.catalog.cover], (url: string) => {
            Stack() {
              RemoteImage({ url: url, referer: this.detail, proxy: this.proxyOn, fit: ImageFit.Cover,
                onTone: (tone: string) => { if (this.catalog.cover === url) { this.heroTone = tone; } } })
            }.geometryTransition(this.reducedMotion ? '' : 'cover:' + this.detail)
              .width(this.wide ? 188 : '38%').aspectRatio(0.72).borderRadius(14).clip(true).backgroundColor(TINT)
              .shadow({ color: '#38102142', radius: 15, offsetY: 6 })
          }, (url: string) => url + this.proxyOn)
        }
        Column({ space: 9 }) {
          if (this.wide) { Text(this.catalog.title).fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK) }
          if (this.isRm()) {
            if (this.catalog.items.length) {
              Text('最新章节').fontSize(12).fontColor(FOCUS_INK).fontWeight(FontWeight.Medium)
              Text(this.catalog.items[0].title).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK).maxLines(3)
              if (this.catalog.items[0].time) { Text(this.catalog.items[0].time).fontSize(13).fontColor(SUB) }
            }
            if (this.resume) {
              Text('账号上次读到').fontSize(12).fontColor(FOCUS_INK)
              Text(this.resumeTitle()).fontColor(INK).fontSize(15).maxLines(3)
            }
          } else {
            if (this.catalog.rating) {
              Text(`★ ${this.catalog.rating} / 5${this.catalog.ratingCount ? ' · ' + this.catalog.ratingCount + ' 人评分' : ''}`)
                .fontSize(14).fontColor(FOCUS_INK).fontWeight(FontWeight.Bold)
            }
            ForEach(this.catalog.fields, (field: GalleryField) => {
              Row({ space: 5 }) {
                Text(field.label).fontSize(12).fontColor(SUB).width(50)
                Text(field.value).fontSize(13).fontColor(INK).layoutWeight(1)
              }.width('100%')
            }, (field: GalleryField) => field.label + field.value)
          }
          if (this.wide && this.catalog.status === 'ok') { this.detailActions() }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').alignItems(VerticalAlign.Top)
      if (!this.wide && this.catalog.status === 'ok') { this.detailActions() }
      if (this.catalog.summary) {
        Text(this.catalog.summary).fontSize(14).lineHeight(22).fontColor(SUB).width('100%')
          .maxLines(this.summaryExpanded ? 1000 : 3).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.catalog.summary.length > 48) {
          Text(this.summaryExpanded ? '收起简介' : '展开简介').fontColor(FOCUS_INK).fontSize(13).height(32)
            .onClick(() => { this.summaryExpanded = !this.summaryExpanded; })
        }
      }
    }.padding(this.wide ? 20 : 14).width('100%').alignItems(HorizontalAlign.Start).borderRadius(24).backgroundColor(CARD)
      .radialGradient({ center: ['12%', '14%'], radius: this.wide ? 460 : 270,
        colors: [['#48' + this.heroTone, 0], ['#00' + this.heroTone, 1]] }).border({ width: 1, color: RIM })
  }

  @Builder
  directoryHeading() {
    Row({ space: 6 }) {
      Text(this.isRm() ? `章节 · ${this.catalog.items.length}` : '画廊页面').fontColor(INK).fontSize(19)
        .fontWeight(FontWeight.Bold).layoutWeight(1)
      if (this.isRm()) {
        if (this.resume) {
          Button('定位进度').height(38).fontSize(13).glassKey(false).onClick(() => this.locateResume())
        }
        Button(this.oldestFirst ? '最早在前' : '最新在前').height(38).fontSize(13).glassKey(false)
          .onClick(() => { this.oldestFirst = !this.oldestFirst; })
      }
    }.width('100%').margin({ top: 6 })
  }

  @Builder
  chapterRow(item: CatalogItem) {
    Row({ space: 9 }) {
      if (this.resume === normalizedPage(item.url)) {
        Text('上次读到').fontSize(11).fontColor(FOCUS_INK).fontWeight(FontWeight.Bold)
      }
      Column({ space: 4 }) {
        Text(item.title).fontSize(15).fontColor(INK).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (item.time) { Text(item.time).fontSize(12).fontColor(SUB) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text('›').fontSize(20).fontColor(SUB)
    }.id(this.resume === normalizedPage(item.url) ? 'resumeChapter' : '')
      .width('100%').constraintSize({ minHeight: 56 }).padding(12).borderRadius(16)
      .backgroundColor(this.resume === normalizedPage(item.url) ? TINT : CARD)
      .onClick(() => this.startReader(item.url))
  }

  @Builder
  nativeShell() {
    Column() {
      Row({ space: 8 }) {
        if (this.detail) {
          this.iconAction($r('app.media.ms_back'), '返回列表', () => this.returnToList())
        }
        Button({ type: ButtonType.Capsule }) {
          Row({ space: 9 }) {
            Image($r('app.media.ms_menu')).width(20).height(20)
            Text(this.source).fontSize(15).fontWeight(FontWeight.Medium).fontColor(INK)
          }
        }.height(44).padding({ left: 14, right: 14 }).glassKey(false)
          .accessibilityText('切换来源 ' + this.source).onClick(() => { this.drawer = true; })
        Blank()
        this.iconAction($r('app.media.ms_settings'), '设置', () => { this.settings = true; })
      }.width('100%').constraintSize({ maxWidth: 1040 }).padding({ left: 14, right: 14, top: 8, bottom: 8 })
      Stack({ alignContent: Alignment.Bottom }) {
      Scroll(this.shellScroll) {
        Column({ space: 11 }) {
          if (this.detail) {
            if (this.catalog.title) { this.detailHero() }
            if (this.catalog.status === 'ok' && this.catalog.title) {
              Row({ space: 8 }) {
                if (!this.isRm()) { this.iconAction($r('app.media.ms_download'), '下载整本画廊', () => this.queueGallery()) }
                Button('刷新详情').height(38).fontSize(13).glassKey(false)
                  .onClick(() => { this.detailCache.delete(this.detail); this.loadCatalog(); })
                Button('在站点管理作品').height(38).fontSize(13).glassKey(false).onClick(() => this.open(this.detail))
              }
              if (!this.isRm() && this.catalog.tags.length) {
                Column({ space: 9 }) { this.tagGroups() }.width('100%').padding(14).backgroundColor(CARD).borderRadius(20)
              }
              if (!this.isRm()) {
                Row() {
                  Text('评论').fontSize(19).fontWeight(FontWeight.Medium).fontColor(INK).layoutWeight(1)
                  if (this.catalog.comments.length || this.catalog.moreComments) {
                    Button('查看全部评论').height(44).fontSize(13).fontColor(ACCENT).backgroundColor(TINT)
                      .enabled(!this.busy).onClick(() => this.openComments())
                  }
                }.width('100%')
                if (!this.catalog.comments.length) { Text('站点未返回可见评论').fontSize(13).fontColor(SUB) }
                ForEach(this.catalog.comments.slice(0, 4), (comment: GalleryComment, index: number) => {
                  this.commentCard(comment, true)
                }, (comment: GalleryComment, index: number) => `${index}:${comment.author}:${comment.body}`)
              }
              this.directoryHeading()
            }
          } else if (this.tab === 0 && this.isRm()) {
            this.heading('漫画推荐')
            this.updateBanner()
            Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(6) } }) {
              ForEach(GROUP_LABELS, (label: string, index: number) => {
                Button(label).fontSize(13).height(42).borderRadius(21).glassKey(this.group === GROUPS[index])
                  .fontWeight(this.group === GROUPS[index] ? FontWeight.Bold : FontWeight.Regular)
                  .animation(this.motion(160)).onClick(() => { this.group = GROUPS[index]; this.leadTone = '75B6FA'; this.revealContent(14); })
              }, (label: string) => label)
            }.width('100%')
          } else if (this.tab === 0) {
            this.heading('发现画廊')
            Row({ space: 7 }) {
              ForEach(['最新', '关注', '热门'], (name: string, index: number) => {
                Button(name).fontSize(14).height(42).glassKey(this.feed === index)
                  .fontWeight(this.feed === index ? FontWeight.Bold : FontWeight.Regular).animation(this.motion(170))
                  .onClick(() => { this.leadTone = '75B6FA'; this.feed = index; this.loadCatalog(); this.revealContent(14); })
              })
            }
          } else if (this.tab === 1) {
            this.heading(this.isRm() ? '搜索漫画' : '搜索画廊')
            if (this.isRm()) { this.searchPanel() } else { this.exSearchPanel() }
          } else if (this.tab === 2) {
            this.heading(this.isRm() ? '我的书架' : '收藏画廊')
            if (!this.isRm()) { this.folderChoices(false) }
            if (this.isRm() && this.catalog.items.length) {
              this.updateBanner()
              this.shelfTools()
            }
          } else {
            this.historyPanel()
          }
          if ((this.tab !== 3 || this.detail) && this.busy && !this.catalogRefreshing && this.catalog.items.length === 0 && this.phase === 'main') {
            ForEach([0, 1, 2], (index: number) => {
              Row({ space: 14 }) {
                Column().width(78).height(104).borderRadius(12).backgroundColor(BG)
                Column({ space: 12 }) {
                  Column().height(15).width('86%').backgroundColor(BG).borderRadius(8)
                  Column().height(12).width('64%').backgroundColor(BG).borderRadius(6)
                  Column().height(12).width('40%').backgroundColor(BG).borderRadius(6)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.width('100%').padding(12).backgroundColor(CARD).borderRadius(20).accessibilityLevel('no')
            })
            Row({ space: 10 }) {
              LoadingProgress().width(22).height(22).color(ACCENT)
              Text(this.detail ? '正在加载详情' : '正在加载内容').fontColor(SUB).fontSize(14)
            }.width('100%').justifyContent(FlexAlign.Center).padding(20)
          }
          if (this.catalogError && !this.catalog.items.length) {
            this.notice(this.catalogError, $r('app.media.ms_compass'))
            this.chip('重试', false, () => this.loadCatalog(this.retryAppend))
          }
          if (this.catalog.status === 'login') {
            Text('此页面需要站点登录。').fontColor(SUB).fontSize(14)
            this.chip('账号设置', false, () => { this.settings = true; })
          }
          if ((this.tab !== 3 || this.detail) && this.catalog.status === 'empty' && this.visibleItems().length === 0) {
            this.notice(!this.isRm() && this.tab === 2 && !this.detail ? '这个收藏夹还是空的' : '没有符合条件的作品', $r('app.media.ms_search'))
          }
          if (!this.busy && !this.catalogError && this.tab === 0 && this.isRm() && !this.detail &&
            this.catalog.status === 'ok' && !this.visibleItems().length) { Text('站点暂未返回此分栏').fontSize(14).fontColor(SUB) }
          if (!this.busy && this.tab === 1 && this.isRm() && this.tags.length && this.submitted &&
            this.catalog.status === 'ok' && !this.visibleItems().length) { Text('已加载结果中未匹配该标题').fontSize(14).fontColor(SUB) }
          if (this.filterLocalTags() && this.catalog.items.length > this.visibleItems().length) {
            Row() {
              Text(`本机已过滤 ${this.catalog.items.length - this.visibleItems().length} 部画廊`).fontColor(SUB).fontSize(13).layoutWeight(1)
              this.chip('标签偏好', false, () => { this.showRules(); this.ruleTab = 2; this.ruleMatches = this.ruleRows(); })
            }.width('100%')
          }
          GridRow({ columns: this.detail && !this.isRm() ? (this.wide ? 6 : 3) : this.wide && this.isRm() && (!!this.detail || this.tab !== 2) ? 2 : 1, gutter: 9 }) {
            ForEach(this.visibleItems(), (item: CatalogItem, index: number) => {
              GridCol() {
                if (this.detail && this.isRm()) { this.chapterRow(item) }
                else if (this.detail) { this.thumbnail(item) }
                else { this.itemCard(item, false, index === 0 && this.tab === 0) }
              }
            }, (item: CatalogItem, index: number) => `${index === 0 && this.tab === 0}:${item.url}:${item.favoriteIndex}:${item.cover}:${item.subtitle}:${item.readLabel}:${item.resumeUrl}:${item.latestUrl}:${item.time}:${this.proxyOn}`)
          }.width('100%')
          if ((this.tab !== 3 || this.detail) && this.catalog.next && !this.busy) {
            this.chip('加载更多', false, () => this.loadCatalog(this.catalog.next))
          }
          if (!this.detail && this.isRm() && this.tab === 0) {
            Row() {
              Text('书架最近更新').fontColor(INK).fontSize(19).fontWeight(FontWeight.Medium).layoutWeight(1)
              Button('查看书架').height(42).fontSize(14).glassKey(false).onClick(() => this.navigate(2))
            }.width('100%')
            GridRow({ columns: 1, gutter: 9 }) {
              ForEach(this.shelfPreview, (item: CatalogItem) => {
                GridCol() { this.itemCard(item, true) }
              }, (item: CatalogItem) => `${item.url}:${item.cover}:${item.subtitle}:${item.readLabel}:${item.resumeUrl}:${item.latestUrl}:${item.time}:${this.proxyOn}`)
            }.width('100%')
          }
        }.width('100%').constraintSize({ maxWidth: 1040 }).padding({ left: 14, right: 14, bottom: 88 })
          .alignItems(HorizontalAlign.Start)
      }.id('catalogScroll').height('100%').width('100%').align(Alignment.Top)
        .translate({ x: this.contentShift }).opacity(this.contentShift === 0 ? 1 : 0.65)
        .onDidScroll((_x: number, y: number, state: ScrollState) => {
          if (this.detail && !this.reader) {
            const offset = this.shellScroll.currentOffset().yOffset;
            this.floatingRead = offset > (this.wide ? 310 : 430);
            return;
          }
          if (this.detail || this.reader || this.tab === 1 || state === ScrollState.Idle || !y) { return; }
          this.dockTravel = this.dockTravel * y < 0 ? y : this.dockTravel + y;
          if (this.dockTravel > 45) { this.dockHidden = true; }
          if (this.dockTravel < -12 || this.shellScroll.currentOffset().yOffset < 8 || this.shellScroll.isAtEnd()) { this.dockHidden = false; }
        })
      if (this.catalogRefreshing && !this.detail) {
        LoadingProgress().width(22).height(22).color(ACCENT).margin({ top: 12, right: 18 })
          .position({ top: 4, right: 0 }).hitTestBehavior(HitTestMode.None)
          .accessibilityText('正在后台刷新')
      }
      if (this.catalogError && this.catalog.items.length && !this.busy) {
        Button('刷新失败 · 已保留内容 · 重试').glassKey(false).fontSize(13).height(40).margin({ bottom: 84 })
          .accessibilityText(this.catalogError + '重试').onClick(() => this.loadCatalog(this.retryAppend))
      }
      if (this.detail && this.floatingRead && this.detailTarget()) {
        Row() { this.readButton() }.padding(5).borderRadius(30).margin({ bottom: 14 })
          .backgroundEffect({ radius: 26, color: $r('app.color.ms_dock') }).border({ width: 1, color: RIM })
          .transition(this.layerMotion(0, 18))
      }
      if (!this.detail && !this.dockHidden) { this.tabDock() }
      }.layoutWeight(1).width('100%').clip(true)
    }.height('100%').width('100%').backgroundColor(BG)
      .radialGradient({ center: ['12%', '0%'], radius: this.wide ? 530 : 340,
        colors: [['#38' + (this.tab === 0 && !this.detail ? this.leadTone : '82B8FA'), 0], ['#0082B8FA', 1]] })
      .hitTestBehavior(this.commentsOpen || this.reader || this.settings || this.drawer ? HitTestMode.None : HitTestMode.Default)
      .accessibilityLevel(this.commentsOpen || this.reader || this.settings || this.drawer ? 'no-hide-descendants' : 'auto')
  }

  @Builder
  reading() {
    Row({ space: 8 }) {
      this.action('完成并验证', () => this.leave())
      this.action('返回', () => this.back())
      Text(this.title || this.active).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontSize(14).fontColor(WHITE).layoutWeight(1)
      this.action(this.controls ? '收起' : '工具', () => { this.controls = !this.controls; })
    }.width('100%').padding({ left: 10, right: 10, top: 6, bottom: 6 })
    if (this.controls) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(6) } }) {
        if (this.active === RM.name) {
          this.action('书架', () => this.open(SHELF))
          this.action('历史', () => this.open(HISTORY))
        }
        if (this.active === EH.name || this.active === EX.name) {
          this.action('打开 ExHentai', () => this.open(EX.home))
        }
        if (this.active === EX.name) {
          this.action('重连会话', () => this.reconnectExHentai())
        }
        if (isReader(this.current)) {
          this.action('保存续读', () => this.save())
        }
        this.action('刷新', () => {
          this.commitPendingScroll();
          this.failed = false;
          this.loading = true;
          try { this.controller.refresh(); } catch (_) { this.loading = false; this.failed = true; }
        })
      }.width('100%').padding({ left: 10, right: 10, bottom: 8 })
    }
    if (this.loading) {
      Progress({ value: 30, total: 100 }).color(MINT).width('100%')
    }
    if (this.failed) {
      Text(this.active === EX.name ?
        '网页加载失败。请检查网络，再试「重连会话」；仍无法访问时，可到「论坛登录」确认账号状态。' :
        '网页加载失败。请检查设备网络和该来源的访问权限，再刷新。')
        .fontSize(13).fontColor('#FFBBAC').padding(10)
    }
    Web({ src: this.start, controller: this.controller })
      .width('100%').layoutWeight(1)
      .javaScriptAccess(true).domStorageAccess(true).fileAccess(false).mixedMode(MixedMode.None)
      .onLoadIntercept((event) => {
        const blocked = event.data.isMainFrame() && !this.allowed(event.data.getRequestUrl());
        if (DEBUG && blocked) {
          hilog.info(0x0000, 'MangaShelf', 'Blocked main-frame destination: %{public}s',
            this.hostOf(event.data.getRequestUrl()));
        }
        return blocked;
      })
      .onPageBegin((event) => {
        if (!this.allowed(event.url)) { return; }
        this.trackUrl(event.url);
        this.loading = true;
        this.failed = false;
      })
      .onPageEnd((event) => {
        if (normalizedPage(event.url) !== normalizedPage(this.current)) {
          return;
        }
        this.loading = false;
        if (this.allowed(event.url)) {
          this.trackUrl(event.url);
          if (!this.failed && !isReader(event.url)) { this.flushSiteSession(); }
          if (this.restoreUrl) {
            this.restoreAfterLoad();
          } else if (isReader(event.url)) {
            this.save();
          }
        }
      })
      .onRefreshAccessedHistory((event) => {
        if (!this.allowed(event.url)) { return; }
        this.trackUrl(event.url);
        if (!this.loading && isReader(this.current)) {
          this.save();
        }
      })
      .onScroll((event) => {
        if (this.loading || this.failed || this.restoreUrl || !isReader(this.current)) {
          return;
        }
        this.readingOffset = Math.max(0, event.yOffset);
        this.observedScroll = true;
        if (this.saveTimer !== -1) {
          clearTimeout(this.saveTimer);
        }
        this.saveTimer = setTimeout(() => {
          this.saveTimer = -1;
          this.save();
        }, 700);
      })
      .onTitleReceive((event) => { this.title = event.title; })
      .onErrorReceive((event) => {
        if (event.request.isMainFrame()) { this.failed = true; this.loading = false; this.cancelRestore(); }
      })
      .onHttpErrorReceive((event) => {
        if (event.request.isMainFrame()) { this.failed = true; this.loading = false; this.cancelRestore(); }
      })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.catalogWorker()
      this.profileWorker()
      if (this.downloadWorkerActive) { this.downloadWorker() }
      if (this.active.length === 0) {
        if (this.account() === '已登录') { this.nativeShell() }
        else if (!this.settings) {
          Column({ space: 16 }) {
            LoadingProgress().width(36).height(36).color(ACCENT)
            Text(`正在验证 ${this.source} 登录状态`).fontColor(SUB)
            this.chip('离线阅读', false, () => { this.downloadsOpen = true; })
            Button('设置').glassKey(true).onClick(() => { this.settings = true; this.autoEnter = false; })
          }.width('100%').height('100%').justifyContent(FlexAlign.Center)
        }
        if (this.commentsOpen) { this.commentsScreen() }
        if (this.drawer) { this.sourceDrawer() }
        if (this.settings) { this.settingsPage() }
      } else {
        Column() { this.reading() }.width('100%').height('100%').backgroundColor(SURFACE)
      }
      if (this.reader) { this.nativeReader() }
      if (this.downloadsOpen) { this.downloadCenter() }
      if (this.planning) {
        Row({ space: 10 }) {
          LoadingProgress().width(24).height(24).color(ACCENT)
          Text('正在核对额度和缓存…').fontColor(INK).fontSize(14)
        }.padding(18).borderRadius(24).backgroundColor(CARD).position({x:'50%',y:'50%'}).markAnchor({x:'50%',y:'50%'})
      }
      if (this.offlineTitle) { this.offlineReader() }
      if (this.favoriteOpen) { this.favoritePanel() }
      if (this.tagPanelOpen) { this.tagPanel() }
    }.width('100%').height('100%').backgroundColor(BG)
      .onAreaChange((_old: Area, next: Area) => { this.wide = Number(next.width) >= 600; })
  }
}
