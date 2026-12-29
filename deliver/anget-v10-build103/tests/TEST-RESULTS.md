# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2，UDID `9F256545-D5C8-4211-A20D-E169D3D3E5D2`。

## 还原方式

已有 Build 102 修复目录 `/Users/lume/agent/XingXian-Pro-v10-build102`。复制到 `/Users/lume/agent/XingXian-Pro-v10-build103` 后，在工程根目录应用 `anget/BotStudio-103.patch`。`patch -f -F 0 -p1` 干净应用，没有 `.rej`。`CURRENT_PROJECT_VERSION` 为 103。101 小组件修正和 102 Elyra 预览修正仍在。没有重新运行会重新解包的 `bash build-anget.sh test` / `build`。

源分支提交：`e6440b3c87bcf1bb0ead66a6181cf76f4eb2efd2`。`BotStudio-103.patch` SHA-256：`36bb046d06eb406f3460f53ab07f46dc37ced45f8e8755af8a8382627cfae655`。

与 102 修复工程相比，源码差异只有 103 补丁涉及的文件，以及随后生成的 `project.pbxproj`。

## 自动测试

在合入后的目录：

- Swift parse PASS
- Three isolated templates PASS
- Media source, double recovery and rollback checks passed
- Command routing and query encoding PASS
- Swift packet PASS
- list/money/note CRUD/reopen/undo PASS
- companion PASS
- companion-regress REGRESS PASS
- 天气缓存：12 concurrent + 1 cached → 1 request
- layout 视口输出完成
- 管理台 create/edit/search/download/delete/unauthenticated PASS
- 第一次 Admin export → Swift playlist import 失败，因为播放列表写到了 `/Users/lume/agent/anget-test.m3u`，而检查脚本读取 `/tmp/v10-b103-test/anget-test.m3u`。用实际文件重跑后 PASS。

日志：`logs/test.log`。

## 编译

`bash build-xingxian.sh`：`BUILD SUCCEEDED`，`Package checks passed`。日志：`logs/build-xingxian.log`。

模拟器 Release 构建：`BUILD SUCCEEDED`。日志：`logs/simulator-build.log`。模拟器安装用了临时 ad-hoc 签名，只为启动。交付 IPA 没有带上这份签名。

交付 IPA：

- 246305250 字节
- SHA-256 `d455f2516e4ce030c3cf6e956fb9fe274cc13003d1051a97c82500fab7f2b9b8`
- Bundle ID `ai.muse.xingxian.pro`
- 版本 10.0 (103)
- 显示名 星弦 Pro
- 主程序 `code object is not signed at all`
- 没有 `embedded.mobileprovision`
- `verification/check_ipa.py` 10.0 103 通过

## 模拟器

只用测试数据。没有登录私人账号，没有发起真实通话，没有发送消息。

- 单聊顶部：返回、左侧菜单、头像、名字面板、右上空通话按钮。见 `05-bot-chat.png`。
- 点头像打开资料。见 `06-avatar.png`。
- 点名字打开智能体空间。记忆、定时任务、资料可打开。见 `07-studio.png`、`09-memory.png`、`13-schedules.png`、`15-profile.png`。
- 左侧菜单打开。见 `16-menu.png`。
- 返回回到 Bot 列表。见 `39-back-to-list.png`。
- 长名字 `TestBot103-LongName-ForHeaderCheck` 在名字面板中截断，空间页显示全名。见 `43-bot-saved.png`、`50-longname-studio.png`。
- 模型列表：No models available。没有登录。见 `52-models.png`。
- 快捷起草四个按钮可见但禁用。见 `50-longname-studio.png`。
- 测试草稿 `Keep-this-draft` 未发送，离开后再进入仍在。见 `23-typed.png`、`54-draft-kept.png`。
- 相册选入真实 1 秒 `test-clip.mp4`，附件卡片显示 MP4 · 12 KB，原草稿仍在。见 `35-video-ready.png`。点卡片没有打开预览。随后移除附件，没有发送。
- 通话按钮打开 Voice Call 设置页，没有填密钥。见 `60-call-setup.png`。
- 按住说话提示需要 DeepSeek API Key，已点 Not Now。见 `62-holding.png`。
- 夜间和加大字号后，单聊标题仍可点。见 `55-dark.png`、`56-dark-large.png`。
- 新建测试 Bot 和群聊 TestGroup103。群聊菜单仍在右侧，没有单聊名字面板，也没有右上通话按钮。见 `47-group-chat.png`、`48-group-menu.png`。群聊因缺少模型密钥停止，没有填写密钥。

未验证项见 `UNRESOLVED.md`。
