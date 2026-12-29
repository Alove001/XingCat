# 星弦的后台方案

## 当前选择

单人自签阶段不购置服务器。手机独立保存生活记录、照片、聊天和模型配置。Mac 运行 Admin/start.command，仅监听 127.0.0.1 随机端口，SQLite 位于 ~/Library/Application Support/AngetAdmin/catalog.sqlite。停止服务后可复制该文件备份。用私有的单用户 Mac，不要把此开发服务器暴露到公网。当前管理范围仅限媒体源。不会代播音视频、登录第三方或自动同步。模型调用和外部服务可能另计费。

## 需要联网时再开通

- 只为自己跨设备传任务，先用现有手动确认的 iCloud 文件收件箱。需要跨网络自动同步、多人登录、远程停用设备时，再考虑有账号的后端。
- 先上线只读目录。把已审核的公开媒体名称、URL、版本和下架状态发布到 Cloudflare Workers 与 D1。手机缓存最后一个成功版本，使用 ETag 增量检查，失败仍使用本地目录。音视频流直接走源站。不要把带鉴权参数的 URL 放进公开目录。
- 要做多人私有清单和用户账号时，优先按需求评估 Supabase Auth + Postgres。用户数据按所有者隔离，管理员角色与个人数据权限分离，启用行级访问策略、设备撤销、导出删除、日志脱敏和备份恢复演练。管理员凭据只放服务端。迁移前测试异地网络延迟、可用性和数据所在区域。不要从本地管理台直接转发到公网。
- 上线前先测实际用量。例如 100 人每天打开 10 次、每次检查 1 个目录版本，为 1000 请求/日，不含重试、管理操作和模型调用。免费层还受 CPU、读写行数等限制。在接近限额、需要备份或服务保障时再付费。大模型 Key 不进公共配置，语音、照片和聊天默认不上云。
- 设备控制独立设计。Mac 主动出站拉取任务，绑定用户和设备、限制目标应用、设有效期与确认步骤。此方案尚未部署。不要为它开放公网桌面端口。

## 调研依据

[Apple 主线程响应建议](https://developer.apple.com/documentation/xcode/improving-app-responsiveness) 用于安排文件复制和刷新范围。[Nuke](https://github.com/kean/Nuke) 的请求合并思路用于天气，未引入其代码。[Swift Clocks](https://github.com/pointfreeco/swift-clocks) 提供时间相关测试的参考。当前 JS 测试通过调整缓存时间模拟过期。

[Workers 限额](https://developers.cloudflare.com/workers/platform/limits/) 和 [D1 计费](https://developers.cloudflare.com/d1/platform/pricing/) 列明请求及读写额度。[Supabase 定价](https://supabase.com/pricing) 供账号阶段复核。[Open-Meteo 使用条款](https://open-meteo.com/en/terms) 对免费接口有非商业和频率要求，公开运营前需要复核授权。
