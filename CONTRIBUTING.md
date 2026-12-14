# 参与贡献

欢迎提交可复现的问题、文档修正，以及对其他行业同样适用的改进，中文或英文均可。

## 交流渠道

- [Issues](https://github.com/KKKKhazix/AIHOT/issues/new/choose)：可复现的 Bug 与场景明确的功能建议。
- [部署与使用问答](https://github.com/KKKKhazix/AIHOT/discussions/categories/q-a)：安装、配置、部署与使用问题；问题解决后可标记答案。
- [想法交流](https://github.com/KKKKhazix/AIHOT/discussions/categories/ideas)：先讨论方向与使用场景。
- [作品展示](https://github.com/KKKKhazix/AIHOT/discussions/categories/show-and-tell)：分享你搭建的行业热点站与实践经验。
- 安全漏洞请按[安全报告说明](SECURITY.md)私密提交。

## 贡献范围

优先接受部署体验、通用采集能力、处理流程、公开接口、可访问性、文档与可复现故障方面的改进。大幅调整架构或产品行为前，应先在 Issue 或讨论区说明场景与方案，避免投入后才发现方向不合适。

仅适用于你所在行业的信源与精选标准，请在自己的仓库中修改 `industry/`；站名、品牌与页面修改 `site/`；仅你的站点需要的功能，作为模块放入 `modules/`（见[架构](docs/architecture.md#模块)）。具体步骤参考[定制文档](docs/customize.md)。出于合规与风险考虑，完整运营信源名单暂不公开；本仓库也不持续维护微博、小红书等平台的专用采集适配，可按[信源文档](docs/sources.md)接入自行维护的外部采集结果。

## 提交改动

1. Fork 本仓库，并从最新的 `main` 创建分支。若仅用于搭建独立站点，可使用 [Use this template](https://github.com/KKKKhazix/AIHOT/generate)；由模板生成的项目不共享提交历史，后续贡献代码或合并上游更新更适合使用 Fork。
2. 阅读 [AGENTS.md](AGENTS.md) 及与改动对应的文档。每个 PR 应只解决一个明确的问题，不夹带无关重构，也不夹带因重装依赖产生的 `package-lock.json` 改动。依赖升级、Agent 规则文件（`AGENTS.md`、`CLAUDE.md`、`.agents/`、`.claude/`）与二进制文件不接受外部 PR 修改，如需变更，先开 Issue，由维护者处理。
3. 按[部署文档](docs/deploy.md)配置本地环境。使用独立的测试库，开发时关闭采集、模型调用与外部推送；不得使用生产数据库或真实付费服务进行测试。
4. 验证改动涉及的行为，并在 PR 中写明运行结果；来自 Fork 的 CI 需维护者批准后才会运行，不能替代本地检查。代码改动需执行 `npm run typecheck`、`npm test`、网页构建与网页测试；后端测试库名必须以 `_test` 或 `_ci` 结尾（不存在时会自动创建并迁移），每个测试文件在各自的副本上并行运行，因此测试数据库账号需具备 `CREATEDB` 权限。运行中的站点可使用 `node scripts/smoke.ts --base http://localhost:3000` 检查。纯文档或模板改动只需核对链接、语法与实际展示，无需为凑数量新增测试。
   修改数据库时，已发布的迁移不得修改，修正应放入新文件；新文件只放一条允许在线执行的语句，PR 会自动检查，本地可先运行 `node scripts/check-migrations.ts --base main`。规则见[迁移约定](docs/architecture.md#数据库迁移)。
   备份恢复测试还需要 `tar` 以及与服务器版本兼容的 `pg_dump`/`pg_restore`；测试会创建并清理独立的临时恢复库与文件目录，不访问真实对象存储。
5. 向本仓库 `main` 提交 PR，关联相关 Issue，并勾选“Allow edits by maintainers”：小问题可由维护者直接在你的分支上修改后合并，无需重复操作。仍在修改中时请创建草稿，完成后标为就绪。页面改动须附截图；涉及配置或升级步骤时同步更新文档，已部署站点升级时需执行的操作写入[部署文档](docs/deploy.md)的“更新”一节。

`main` 通过 PR 合并。准备合并时，请将 PR 分支整理为一个提交，并保留正确的作者署名；更新已推送的分支使用 `git push --force-with-lease`。分支须包含最新的 `main`，GitHub 的 `check` 与 `docker` 在该提交上通过后，维护者以 rebase 方式合并，并保留你的作者信息。

请勿提交 `.env`、密钥、管理员密码、Cookie、生产数据或未获授权的素材；日志与截图也须先移除敏感信息。代码沿用 [MIT 许可证](LICENSE)，品牌与第三方素材说明见 [NOTICE](NOTICE)。
