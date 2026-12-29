# 星弦 Pro · Anget 10.0 (101) 开发版

以 Alove001/XingCat 分支 xingxian-pro-v9-final 提交 a18877cac1c7ad7282a6fa784e5cec5d11f4d945 的 deliver/xingxian-pro-v9-final/source 分卷为基线。保留许可、NOTICE、ai.muse.xingxian.pro 和原 App Group。安装属于 V9 升级，先备份。勿删除 V9 数据。V8 不变。

## 给 Grok 的编译任务

在干净目录还原 V9 final 源码，确认原 tar.gz 的 SHA-256 为 c7ef79b9e558f65678eb13db110ed31cd1cb8ca4f4977e29c25388999a48bd8d。进入含 build-xingxian.sh 的目录，将 Anget-V10-B101-delta.zip 用 unzip -o 解压覆盖到此处。也可直接还原 V10 完整源码分卷，二选一。不要再用仓库根 build-cloud.sh 解包。确认 app/project.yml 为 10.0 和 101，使用具备 iPhoneOS SDK、Xcode、XcodeGen、Node 24 的 Mac 执行 bash build-xingxian.sh。检查新加 Swift 的类型、API 可用性、扩展和主应用签名能力，修正编译问题后在模拟器逐页验收。生成 XingXian-Pro-v10-unsigned.ipa，不写入私钥、证书、描述文件或 API Key。输出 SHA-256、字节数，按 18000000 字节分卷，另交付修正后的源码和日志。不要覆盖旧分支与旧 IPA。

## 真机验收

- iOS 17 起。12 mini、13 mini、SE 以外刘海屏、灵动岛、Plus/Max 和横屏，检查系统字体放大、切换键盘、迷你播放器、返回、分屏遮挡。未来尺寸需按实机复测。
- 我的 → 皮肤、图标与灵动岛。确认日夜与三套配色、透明度、图标导出。主屏幕照片需通过快捷指令设置。实际图标只能换到包内资源。
- 陪伴 → 切换城市和换景。温度由 Open-Meteo 提供，在线地标取自 Wikipedia，换景会覆盖该城市卡片，照片存储在本机网页存储。用投喂验证实时活动。锁屏、灵动岛显示由系统决定。小组件依赖 App Group。重签名保留扩展和授权。
- 星阵 → 设备监测。切到后台停止采样。内存显示进程驻留值，热状态不是温度计。网络路径不保证外网可达。
- 影音 → 在线发现。Radio Browser 电台与 Framatube 视频的公开 HTTPS 源。需实测地区、编码、播放权和服务可用性。不会代为登录订阅服务。
- 我的 → 模型与 API Key → 官方网页与账号。临时网页会话关闭后不保留，不同步为 Bot 凭证。服务商若拦截 WebView，需用 API 接口。上游账号及授权说明保留。
- Mac 运行 bash DesktopBridge/start.command，手选私有 iCloud Drive 文件夹。iPhone 星阵 → 桌面任务，保存 Anget- 开头的 JSON 到此处。Mac 端一小时内接收，逐条确认后打开 /Applications 下的目标应用并复制草稿，手动粘贴发送。文件明文，请自行清理。无远程键鼠或无人值守操作。

## 测试范围

verification/layout.cjs 用 Chrome 和模拟天气，覆盖 11 个横竖屏视口、两种外观和三套配色，检查 Web 内容边界。companion.cjs 和 companion-regress.cjs 采用模拟桥。另有 Swift LibraryTests、Node 24 Bot 配置测试和 Swift 语法检查。未在本机编译 iOS，未做真机登录、直播、Widget 或桌面联调。旧版 README、MUSE-START 和上游文档仅供参考。

## Build 101 增量验收

星阵 → 生活与 Mini Apps → 用模板创建。清单、支出、随记可离线使用，另带小组件摘要。新建的每个副本均独立存储，重名也独立。原网页的「逐项」「拾笺」等仍可从「旧版工具与数据」访问，没有自动迁移或删除。自由描述创建及长按 AI 修改沿用原有 Agent，需要可用模型、工作区及额度。用模拟器检查中文、重名、重启、删除、编辑、App Group 小组件刷新。支出摘要含金额，不希望显示时不要添加到桌面。

管理台运行 Admin/start.command。Mac 保持终端开启，按 Control+C 退出。录入公开地址，导出 M3U，传到 iPhone 文件。影音 → 添加媒体源 → 从管理台导入 M3U。导入是一次性追加，已经存在的地址会跳过，Mac 修改与删除不会覆盖手机数据。用假数据测试，不含密钥。界面测试使用 Chrome 和模拟存储。尚未在真机验证原生桥、生成工作流或 WidgetKit。

检查天气 15 分钟缓存、离线 6 小时上限、媒体重复损坏恢复、导入回滚。用 Instruments 验证滚动卡顿、冷启动和 500 MB 文件导入，记录机型、系统、采样次数、P50 和 P95。不要将浏览器视口测试当作真机性能数据。

## 手机操控

星阵 → 手机操控，输入指令或点语音输入。采用本机语音识别，最长 45 秒，识别结果先回填，可手动修正分流。信息使用系统草稿并自行选收件人，微信会覆盖剪贴板并打开微信，请核对正文、手选联系人、粘贴发送。淘宝使用官方搜索网址，可能由浏览器打开。涉及下单与付款请手动操作。

跨应用读取及点按依赖另装的 iCTRL、适配系统和已配置的 Agent，参考 https://fish.deepseek1024.com/phone-control/ 。本次没有安装或配置 iCTRL。Agent 路径会生成待审核的会话草稿。运行时屏幕内容可能传给模型服务商，请避免显示敏感信息。任务里的停步要求是文字指令，不是系统级拦截。新用户默认关闭操作录像，已有用户的开关保留。真机测试授权延迟、打断、后台停止、拒绝、微信未安装、中文搜索、取消发送和 iCTRL 未启动，不向真实联系人发送测试消息。
