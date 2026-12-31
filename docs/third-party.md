# 第三方服务与分发说明

核对日期：2026-12-31。范围为公开页面、项目代码和随包资源，未核对登录后或特定地区才显示的协议。本文记录核查结果，不代表站点授权，也不修改代码许可证。

## 使用前

潮漫是独立客户端，不是站点官方产品。仅在满足所在地法律、站点年龄与账号要求，并有权使用相应功能时连接来源。登录、阅读、复制和再分发是不同权限。不要绕过付费、验证、访问限制或配额；遇到拒绝访问或限流时停止相关请求。请勿在仓库、问题报告或发布附件中分享账号数据、真实书架、未获授权的封面及正文。

## 站点核查

| 来源 | 公开证据 | 和本项目的关系 |
| --- | --- | --- |
| E-Hentai | [服务条款](https://e-hentai.org/tos.php) 的 Content Licensing 将用户对内容的使用限定在服务功能及条款允许的范围内。[爬虫规则](https://e-hentai.org/robots.txt) 排除了 `/s/`、`/favorites.php`、`/archiver.php` 等路径。 | 没有据此确认第三方自动解析、预加载或批量离线保存获准。该条款也不能直接视作 ExHentai 的独立授权。 |
| ExHentai | [爬虫规则](https://exhentai.org/robots.txt) 对通用爬虫排除全部路径。 | 客户端会解析画廊、预取图片和执行下载。尚未确认这些行为是否被允许，尤其是非用户逐页触发的请求。 |
| Rouman5 | [爬虫规则](https://rouman5.com/robots.txt) 对通用爬虫排除 `/api/`、`/auth/`、`/my-book-shelf`、`/profile`、`/read-history` 和 `/search`。未从公开首页及检索结果定位到完整用户协议。 | 书架、历史、搜索等功能与排除路径重叠。不能将未找到协议解释为许可，登录后还应核对账号协议和付费内容规则。 |

[RFC 9309](https://www.rfc-editor.org/rfc/rfc9309.html#section-1) 的爬虫规则不是访问授权机制。用户主动打开页面与程序自动抓取的适用范围可能不同。**公开分发前**，应向运营方确认第三方客户端、账号同步、自动预取、缓存及下载的许可范围；无法确认时，建议从公开构建中移除或禁用相应集成。本次仅调整授权文件和说明，未禁用这些功能。

## 代码和资源

- MangaTide 原创程序代码使用 [Apache-2.0](../LICENSE)。分发代码或二进制时随附许可证，保留适用的归属声明，并在修改过的文件中注明变更。该许可不提供对第三方服务、商标、漫画或评论的使用授权。
- [JHenTai](https://github.com/jiangtian616/JHenTai) 是交互参考，其仓库标注 Apache-2.0。若引入具体源码或素材，须核对对应版本的声明和单独许可；仅写致谢不能替代归属义务。
- 中文标签词典来自 [EhTagTranslation/Database 固定版本](https://github.com/EhTagTranslation/Database/tree/d6671ca6f8770d0d81e71dc0755afe69721c813f)，[加工与署名说明](../entry/src/main/resources/rawfile/eh-tags-notice.txt)和[许可全文](../entry/src/main/resources/rawfile/eh-tags-license.md)随包提供。词典及其改编按 CC BY-NC-SA 3.0 中国大陆共享。商业使用前请另获许可或移除、替换该词典。
- 应用标识、演示图和其他未单独授权的美术资源不包含在上述代码授权中。分发前须核实素材来源和使用权。
