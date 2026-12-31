# 潮漫 · MangaTide

**为 HarmonyOS 手机和折叠屏设计的漫画阅读器。** 合上手机，在书架上对照读到的章节与最新一话；展开内屏，在双栏历史中接着读上次停下的章节或页码。

![潮漫界面示意：左侧折叠态连载书架，右侧展开态双栏阅读历史](docs/images/showcase.drawio.png)

> 上图是根据应用布局重绘的演示稿，不是设备截图。「云岬连载」「星砂画廊」、封面、作品名及进度均为虚构示例，不是可连接的服务。实际功能以应用及来源返回的数据为准。

[快速开始](#快速开始) · [阅读操作](#阅读操作) · [来源与同步](#来源与同步) · [构建与测试](#构建与测试) · [常见问题](#常见问题)

## 快速开始

1. **安装**：使用 DevEco Studio 运行项目，或按照下方说明自行构建、签名并安装 HAP。本仓库不附带账号、签名材料或漫画内容。
2. **登录**：首次使用时进入「设置」，展开要使用的来源，通过站点提供的登录页完成验证。只需登录你要使用的来源。
3. **选书**：点左上角切换来源。连载作品可以从推荐或书架进入；画廊可以按名称、标签和高级条件查找。
4. **续读**：从「历史」进入上次的章节或页面。宽屏下选择「全部」可同时查看两个来源；窄屏下按来源分组纵向排列。

应用使用 ArkTS 和 ArkUI 构建列表、详情以及纵向阅读器。登录、部分账号管理和站点页面解析仍依赖 ArkWeb。潮漫不是两个来源的官方客户端，也不提供独立内容服务。

## 阅读操作

| 操作 | 效果 |
| --- | --- |
| 上下滑动 | 连续阅读；双击或双指缩放图片 |
| 轻点画面中部 | 显示或收起侧边进度控件；连载阅读时可切换章节 |
| 拖动进度条 | 在当前章节或画廊内定位 |
| 系统返回手势 | 从阅读页回到详情，再回到原列表 |
| 设置 → 自动握持 | 在支持的设备上让控件随握持方向换边，也可固定在左侧或右侧 |

**预加载按来源独立设置。** 默认窗口为 20 页，含当前页：读第 1 页时目标是第 1–20 页，进入第 2 页后补第 21 页。可选关闭、5、10、20、30 或 40 页。窗口是预取目标，不代表同时发出同等数量的请求。流量或图片额度紧张时建议调小。

## 来源与同步

部分第三方来源包含成人内容，仅限符合年龄和访问条件的用户使用。具体来源见[第三方服务与分发说明](docs/third-party.md)。

| 功能 | 连载来源 | 画廊来源 |
| --- | --- | --- |
| 发现 | 热门、近期更新、完结等推荐分栏 | 最新、关注、热门及高级搜索 |
| 作品管理 | 书架按更新状态筛选，按站点顺序、最近更新或最近阅读排序 | 读取站点收藏分类与数量；加入、移动、移除前需确认 |
| 续读 | 使用站点提供的章节记录，不推算章内页码 | 本机记录到页，保留最近 60 部作品 |
| 历史管理 | 本机隐藏或恢复，不删除云端记录 | 删除本机记录会同时清除对应续读页码，不删除收藏或下载 |
| 离线 | 暂不提供整部批量下载 | 支持整本下载、暂停、恢复、重试和离线阅读 |

### 书架与追更

- 最新章节、更新时间与阅读进度分开显示。不能可靠判断是否追平时标为「待确认」，不把缺少数据当成未读。
- 新章节提醒依赖书架同步。首次读取建立基线，不对已有积压批量提醒；不是后台推送。
- 两个来源没有统一、可信的时间轴，阅读历史按来源展示，不混排成虚假的跨站时间线。

### 标签与搜索

- 在搜索框输入中文或英文标签，选择补全项；可按命名空间区分同名标签。高级筛选独立保存，搜索历史只记录词条和标签。
- 在画廊列表或详情中点按标签搜索，长按进入「标签偏好」。本机喜欢的标签在列表中优先高亮，详情保留原分组。
- 「本机屏蔽」针对发现和搜索列表中**实际返回**的完整标签，不删除收藏、历史或下载。站点未返回标签时无法据此过滤。
- 「站点关注」和「站点隐藏」读取当前标签组。修改云端规则请使用「站点管理」；关闭关注高亮只影响本机。

### 缓存、下载与额度

阅读图片缓存上限为 256 MiB，列表快照上限为 12 MiB，有效期 7 天。下载前会检查可复用页面，优先使用有效缓存；手动保存的下载与可淘汰缓存分开管理。

在线阅读、预加载和下载可能共用站点额度。下载确认页的待联网页数是估算值；站点未提供余额时不会显示虚构数值。前台队列每批最多尝试 50 次联网取页（含重试），**不是账号剩余额度**。应用进入后台、遇到限流或额度提示时会暂停，稍后可在下载中心继续。

## 构建与测试

### 环境

- 工程类型：HarmonyOS Stage 模型，模块 `entry`，面向手机和平板。
- 工程配置：目标 SDK `26.0.1`，兼容版本 `6.0.0(20)`，以 [build-profile.json5](build-profile.json5) 为准。
- 已验证的 Windows 环境：DevEco Studio `26.0.1.450`、配套 SDK、PowerShell、Node.js `24.18.0`。Node.js 用于宿主测试；构建脚本使用 IDE 自带的工具链。

### 使用 DevEco Studio

打开包含 `AppScope` 和 `entry` 的仓库根目录，等待工程同步。选择 `entry` 和目标设备，按本机环境配置签名后运行。真机覆盖安装需要保留相同的应用标识和签名身份。应用显示名为潮漫，兼容旧安装的包名为 `io.mangashelf.reader`。

### 使用 PowerShell

```powershell
git clone https://github.com/tinyminimotor/MangaTide.git
Set-Location MangaTide

# 改成自己的 DevEco Studio 安装路径
$studio = 'C:\Program Files\Huawei\DevEco Studio'
.\scripts\build.ps1 -Studio $studio

# 可选：清理后构建 release
.\scripts\build.ps1 -Studio $studio -Mode release -Clean
```

未配置签名时，调试产物为 `dist/MangaTide-debug-unsigned.hap`，构建日志为 `dist/build-debug.log`。**未签名 HAP 不是可直接分发的安装包。** 脚本还保留旧文件名供本地工具兼容。

**网络设置**：Debug 版提供默认关闭的本机调试代理。Release 版使用系统网络设置，不读取调试代理偏好，也不打包代理实现。Hvigor 在构建时选择网络实现，脚本导出前还会核对 HAP 的构建模式和网络接口。请串行构建两种模式。

### 运行宿主测试

```powershell
node --test (Get-ChildItem .\scripts\test-*.cjs | ForEach-Object FullName)
```

测试覆盖页面解析、续读、标签筛选、书架追更、缓存淘汰、下载限额、收藏表单与握持换边。模拟响应不能代替云端写入验证；编译通过也不代表全部折叠屏硬件已经实测。

## 工程导览

| 位置 | 职责 |
| --- | --- |
| [Index.ets](entry/src/main/ets/pages/Index.ets) | 原生页面、路由、交互与站点加载协调 |
| [Catalog.ts](entry/src/main/ets/pages/Catalog.ts) · [TagRules.ts](entry/src/main/ets/pages/TagRules.ts) | 页面结构解析、搜索、标签规则 |
| [Reader.ts](entry/src/main/ets/pages/Reader.ts) · [PageStream.ets](entry/src/main/ets/pages/PageStream.ets) | 阅读布局、分页和连续滚动 |
| [Shelf.ts](entry/src/main/ets/pages/Shelf.ts) · [History.ts](entry/src/main/ets/pages/History.ts) · [Favorites.ts](entry/src/main/ets/pages/Favorites.ts) | 书架、历史与收藏 |
| [DiskCache.ets](entry/src/main/ets/pages/DiskCache.ets) · [DownloadCache.ets](entry/src/main/ets/pages/DownloadCache.ets) · [Downloads.ts](entry/src/main/ets/pages/Downloads.ts) | 缓存、离线复用与下载队列 |
| [design](design) · [docs/images](docs/images) | 应用图标 [方形 PNG](design/MangaTide-icon.png) · [圆角 PNG](design/MangaTide-icon-rounded.png)、矢量源文件、可用 draw.io 打开编辑的演示 PNG |

## 常见问题

**列表能打开，图片却加载失败？** 先检查网络、站点可用性和图片额度，再在设置中重新验证对应来源。调试版的本机代理仅供开发环境使用，没有配置对应服务时请关闭。

**为什么书架进度和手机上次停下的位置不完全一致？** 连载来源提供的是章节级记录。没有可靠续读地址时，应用会打开作品目录，而不是跳到猜测的位置。

**为什么握持方向没有变化？** 自动换边依赖设备支持及系统返回的握持事件。模拟器或不支持的机型可在设置中固定控件位置。

**如何反馈问题？** 请在 [Issues](https://github.com/tinyminimotor/MangaTide/issues) 提供系统版本、应用版本或提交号、折叠状态、复现步骤、预期和实际表现。请先遮盖账号信息、私人书架、作品链接与登录信息，不要提交 Cookie、密码、签名材料或完整页面转储。

## 数据与使用边界

- 登录状态由应用内 ArkWeb 管理。偏好、部分历史、缓存与离线文件存放在设备上。清理缓存与删除已下载作品是不同操作。请勿将应用数据目录提交到仓库。
- 使用第三方服务需遵守其访问条件、年龄限制及内容授权；仅阅读和保存有权访问的内容。站点改版可能导致部分功能暂时不可用。
- 中文标签词典源自 [EhTagTranslation/Database](https://github.com/EhTagTranslation/Database)，提取并整理命名空间、键名和译名。衍生词典按 **CC BY-NC-SA 3.0 中国大陆** 共享，见[来源与版本](entry/src/main/resources/rawfile/eh-tags-notice.txt)及[许可全文](entry/src/main/resources/rawfile/eh-tags-license.md)。该许可仅指词典，不代表整个项目的授权。

## 许可证

Copyright 2026 MangaTide contributors

本项目原创程序代码采用 [Apache License 2.0](LICENSE)，允许按许可条件修改、分发和商用。该授权不涵盖第三方服务、站点内容、品牌及美术资源。**内置中文标签词典另受非商业许可约束**，不能据代码许可推定整个安装包可商用。

使用来源或分发安装包前，请阅读[第三方服务与分发说明](docs/third-party.md)。目前尚未确认两个来源对自动化访问和离线下载的完整授权范围。
