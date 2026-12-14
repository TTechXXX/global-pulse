# 信源实测记录

`industry/sources.json` 里的每一条 RSS 都用 `scripts/verify-sources.ts` 实测过：同一套采集 UA、同一个出口（`EGRESS_PROXY_URL`，本地 mihomo 混合端口 7891）、40 秒超时、并发 3、失败自动重试一次。

实测时间：2026-11-14；结果：47 / 47 通过，失败 0。

复现命令：

```bash
EGRESS_PROXY_URL=http://127.0.0.1:7891 node scripts/verify-sources.ts --timeout 40000
# 机器直连海外时去掉 EGRESS_PROXY_URL 即可；--json 输出机器可读结果
```

| 分级 | 信源 id | 名称 | 类别 | 状态 | 条目 | 最新一条（UTC） | 耗时 |
|---|---|---|---|---|---:|---|---:|
| T1 | `rss-bank-of-england` | 英格兰银行（Bank of England） | - | OK | 50 | 2026-11-13 09:00 | 1863 ms |
| T1 | `rss-bank-of-japan` | 日本银行（Bank of Japan） | - | OK | 48 | 2026-11-12 08:00 | 4050 ms |
| T1 | `rss-ec-presscorner` | 欧盟委员会新闻（Press Corner） | - | OK | 10 | 2026-11-13 15:26 | 3289 ms |
| T1 | `rss-ecb` | 欧洲央行（ECB） | - | OK | 15 | 2026-11-13 07:20 | 2500 ms |
| T1 | `rss-federal-reserve` | 美联储（Federal Reserve） | - | OK | 20 | 未解析出日期 | 2165 ms |
| T1 | `rss-govuk-news` | 英国政府新闻（GOV.UK） | - | OK | 20 | 2026-11-14 00:01 | 3625 ms |
| T1 | `rss-un-news` | 联合国新闻 | - | OK | 30 | 2026-11-13 12:00 | 6392 ms |
| T1 | `rss-un-press` | 联合国新闻稿（UN Press） | - | OK | 10 | 2026-11-13 23:40 | 5182 ms |
| T1 | `rss-whitehouse` | 白宫新闻（White House） | - | OK | 30 | 2026-11-13 13:10 | 4233 ms |
| T1 | `rss-who-news` | 世界卫生组织新闻（WHO） | - | OK | 83 | 2026-10-10 07:49 | 2190 ms |
| T1_5 | `rss-abc-au-world` | ABC News（澳大利亚） | - | OK | 25 | 2026-11-14 06:08 | 1881 ms |
| T1_5 | `rss-anadolu-world` | 安纳多卢通讯社（Anadolu World） | wire | OK | 30 | 2026-11-14 06:26 | 5010 ms |
| T1_5 | `rss-bbc-world` | BBC World | - | OK | 25 | 2026-11-14 06:42 | 2313 ms |
| T1_5 | `rss-bbc-zhongwen` | BBC 中文 | - | OK | 42 | 2026-11-14 06:14 | 2179 ms |
| T1_5 | `rss-cna-asia` | CNA（新加坡） | - | OK | 20 | 2026-11-14 06:29 | 1588 ms |
| T1_5 | `rss-dw-world` | DW World（英文） | - | OK | 13 | 2026-11-14 06:09 | 2853 ms |
| T1_5 | `rss-dw-zh` | 德国之声（DW 中文） | - | OK | 56 | 2026-11-13 15:20 | 1930 ms |
| T1_5 | `rss-france24-en` | France 24（英文） | - | OK | 24 | 2026-11-14 06:07 | 3622 ms |
| T1_5 | `rss-nhk-world` | NHK World（日本） | - | OK | 98 | 2026-08-08 11:55 | 3500 ms |
| T1_5 | `rss-npr-world` | NPR World | - | OK | 10 | 2026-11-13 19:02 | 2847 ms |
| T1_5 | `rss-rfi-cn` | 法国国际广播电台（RFI 中文） | - | OK | 30 | 2026-11-14 00:48 | 1863 ms |
| T1_5 | `rss-yonhap-en` | 韩联社（Yonhap English） | - | OK | 96 | 2026-11-14 05:04 | 3456 ms |
| T2 | `rss-africanews` | Africanews | - | OK | 50 | 2026-11-13 21:37 | 2212 ms |
| T2 | `rss-al-monitor` | Al-Monitor | - | OK | 20 | 2026-11-14 06:30 | 1388 ms |
| T2 | `rss-aljazeera` | Al Jazeera（英文） | - | OK | 25 | 2026-11-14 06:24 | 1666 ms |
| T2 | `rss-aljazeera-ar` | Al Jazeera（阿拉伯语） | - | OK | 25 | 2026-11-14 03:18 | 3545 ms |
| T2 | `rss-bangkok-post-world` | Bangkok Post · World | - | OK | 10 | 2026-11-14 05:45 | 3293 ms |
| T2 | `rss-buenos-aires-times` | Buenos Aires Times | - | OK | 100 | 2026-11-14 03:57 | 3001 ms |
| T2 | `rss-chinanews-scroll` | 中国新闻网 · 滚动 | wire | OK | 30 | 2026-11-14 06:53 | 173 ms |
| T2 | `rss-crisis-group` | International Crisis Group | opinion | OK | 10 | 未解析出日期 | 1472 ms |
| T2 | `rss-economist-international` | The Economist · International | - | OK | 300 | 2026-11-13 11:37 | 2417 ms |
| T2 | `rss-el-pais-en` | El País in English | - | OK | 56 | 2026-11-14 04:48 | 2413 ms |
| T2 | `rss-euronews` | Euronews | - | OK | 50 | 2026-11-14 06:56 | 1652 ms |
| T2 | `rss-foreign-policy` | Foreign Policy | opinion | OK | 25 | 2026-11-13 20:27 | 1710 ms |
| T2 | `rss-google-news-world` | Google News · World（聚合） | wire | OK | 70 | 2026-11-14 03:47 | 6622 ms |
| T2 | `rss-guardian-world` | The Guardian · World | - | OK | 45 | 2026-11-14 06:19 | 1817 ms |
| T2 | `rss-japan-times` | The Japan Times | - | OK | 30 | 2026-11-14 05:36 | 2822 ms |
| T2 | `rss-jpost` | The Jerusalem Post | - | OK | 26 | 2026-11-14 08:08 | 1474 ms |
| T2 | `rss-middle-east-eye` | Middle East Eye | - | OK | 20 | 2026-11-14 06:54 | 1782 ms |
| T2 | `rss-nyt-cn` | 纽约时报中文网 | - | OK | 20 | 2026-11-13 04:51 | 2262 ms |
| T2 | `rss-nyt-world` | The New York Times · World | - | OK | 55 | 2026-11-14 06:23 | 1746 ms |
| T2 | `rss-premium-times` | Premium Times（尼日利亚） | - | OK | 15 | 2026-11-14 04:49 | 2064 ms |
| T2 | `rss-rest-of-world` | Rest of World | - | OK | 12 | 2026-11-13 16:24 | 7508 ms |
| T2 | `rss-scmp` | South China Morning Post | - | OK | 50 | 2026-11-14 06:30 | 5031 ms |
| T2 | `rss-sky-news-world` | Sky News · World | - | OK | 4 | 2026-11-13 18:04 | 1801 ms |
| T2 | `rss-straits-times` | The Straits Times · World | - | OK | 50 | 2026-11-14 06:35 | 2628 ms |
| T2 | `rss-the-hindu-world` | The Hindu · International | - | OK | 60 | 未解析出日期 | 2466 ms |

## 说明

- **「最新一条」为“未知”**：少数订阅源（美联储、The Hindu、Crisis Group）的日期字段不是 `pubDate`/`updated` 的常规写法，条目能正常解析，日期由采集器按各自的 `publishedAtRegex` 处理；第一次抓取后在后台“信源”页能看到实际入库时间。
- **NHK（`rss-nhk-world`）**：`cat6` 是国际新闻分类，条目多但更新时间停在 2026-08；如果上线后发现长期没有新条目，换成 NHK World 的英文分类源或降级为 `web_list`。
- **WHO（`rss-who-news`）**：83 条、最新 2026-10-10，属于发布频率低的机构源，不是抓取失败。
- **并发下的瞬时失败**：并发 4 时曾出现同一条源这一轮 `fetch failed`、下一轮成功（DNS-over-HTTPS 与 CONNECT 都走代理）。脚本因此改为并发 3 + 一次重试，HTTP 状态码错误不重试。
- **没有 RSS 的重要来源**：路透社、美联社、法新社、塔斯社、中国外交部、IMF、世界银行、NATO 新闻室目前都没有可用的公开 RSS（实测 403/404/超时）。要覆盖它们，用 `web_list` 或 `json_list` 加选择器，在后台“试抓”里调。
- **本机网络**：这台机器直连时 BBC、卫报、NYT、半岛、SCMP、DW 等全部超时，必须走代理；部署到能直连的机房时可以在 `.env` 里去掉 `EGRESS_PROXY_URL`。
