import { ReaderPage } from './Reader';
import { RemoteImage, ImageTiming } from './RemoteImage';

@Component
export struct PageStream {
  scroller: Scroller = new Scroller();
  @Link pages: ReaderPage[];
  @Prop proxy: boolean;
  @Prop limit: number;
  @Prop streamWidth: string = '100%';
  @Prop pending: boolean;
  @Prop refreshGallery: boolean = false;
  @State pageWidth: number = 320;
  onPage: (page: ReaderPage) => void = () => {};
  onDemand: () => void = () => {};
  onFailure: (index: number) => void = () => {};
  onReady: (index: number, timing: ImageTiming) => void = () => {};
  onRefresh: (page: ReaderPage) => void = () => {};

  onTap: (center: boolean) => void = () => {};
  onPrevious: () => void = () => {};
  @Prop @Watch('resetZoom') jump: number = 0;
  @State zoom: number = 1;
  @State dx: number = 0;
  @State dy: number = 0;
  private viewport: number = 0;
  private initial: number = 1;
  private anchorX: number = 0;
  private anchorY: number = 0;
  private lastX: number = 0;
  private lastY: number = 0;
  private pull: number = -1;
  private moving: boolean = false;

  private resetZoom(): void {
    this.zoom = 1; this.dx = 0; this.dy = 0; this.moving = false; this.pull = -1;
  }

  private shift(x: number, y: number): void {
    const mx = this.pageWidth * (this.zoom - 1) / 2;
    const my = this.viewport * (this.zoom - 1) / 2;
    this.dx = Math.min(mx, Math.max(-mx, x));
    this.dy = Math.min(my, Math.max(-my, y));
  }

  private touch(e: TouchEvent): void {
    if (e.type === TouchType.Up || e.type === TouchType.Cancel || e.touches.length !== 1) {
      this.moving = false; this.pull = -1; return;
    }
    const t = e.touches[0];
    if (e.type === TouchType.Down) {
      this.pull = this.zoom === 1 && this.scroller.currentOffset().yOffset <= 1 ? t.windowY : -1;
      this.moving = true;
    } else if (this.moving && this.zoom > 1) {
      const targetY = this.dy + t.windowY - this.lastY;
      this.shift(this.dx + t.windowX - this.lastX, targetY);
      if (this.dy !== targetY) { this.scroller.scrollBy(0, (this.dy - targetY) / this.zoom); }
    } else if (this.pull >= 0 && t.windowY - this.pull > 42) {
      this.pull = -1; this.onPrevious();
    }
    this.lastX = t.windowX; this.lastY = t.windowY;
  }

  build() {
    List({ space: 0, scroller: this.scroller }) {
      ForEach(this.pages, (page: ReaderPage) => {
        ListItem() {
          RemoteImage({ url: page.url, referer: page.referrer, proxy: this.proxy, full: true,
            natural: true, naturalWidth: this.pageWidth, layout: page,
            onRetry: this.refreshGallery ? () => this.onRefresh(page) : undefined,
            onFailure: () => this.onFailure(page.index), onReady: (timing: ImageTiming) => this.onReady(page.index, timing) })
        }
      }, (page: ReaderPage) => `${page.referrer}:${page.index}:${page.url}:${page.revision || 0}`)
      if (this.pending) {
        ListItem() { LoadingProgress().width(25).height(25).color(Color.White) }
      }
    }.width(this.streamWidth).constraintSize({ maxWidth: this.limit }).height('100%').cachedCount(1).scrollBar(BarState.Off)
      .alignListItem(ListItemAlign.Center).edgeEffect(EdgeEffect.None)
      .enableScrollInteraction(this.zoom === 1)
      .scale({ x: this.zoom, y: this.zoom }).translate({ x: this.dx, y: this.dy })
      .onAreaChange((_old: Area, next: Area) => {
        this.pageWidth = Number(next.width); this.viewport = Number(next.height); this.shift(this.dx, this.dy);
      })
      .onTouch((e: TouchEvent) => this.touch(e))
      .parallelGesture(PinchGesture({ fingers: 2 })
        .onActionStart((e: GestureEvent) => {
          this.initial = this.zoom; this.anchorX = e.pinchCenterX - this.pageWidth / 2;
          this.anchorY = e.pinchCenterY - this.viewport / 2;
        })
        .onActionUpdate((e: GestureEvent) => {
          const old = this.zoom;
          this.zoom = Math.max(1, Math.min(4, this.initial * e.scale));
          this.shift(this.dx + this.anchorX * (old - this.zoom), this.dy + this.anchorY * (old - this.zoom));
        }))
      .gesture(GestureGroup(GestureMode.Exclusive,
        TapGesture({ count: 2 }).onAction((e: GestureEvent) => {
          if (this.zoom > 1) { this.resetZoom(); return; }
          this.zoom = 2;
          this.shift(this.pageWidth / 2 - e.fingerList[0].localX, this.viewport / 2 - e.fingerList[0].localY);
        }), TapGesture().onAction((e: GestureEvent) => {
          const finger = e.fingerList[0];
          this.onTap(!!finger && Math.abs(finger.localX / this.pageWidth - 0.5) <= 0.28 &&
            Math.abs(finger.localY / this.viewport - 0.5) <= 0.33);
        })))
      .onReachEnd(() => this.onDemand())
      .onScrollIndex((start: number, end: number, center: number) => {
        const page = this.pages[Math.max(0, Math.min(this.pages.length - 1, center >= 0 ? center : start))];
        if (page) { this.onPage(page); }
      })
  }
}
