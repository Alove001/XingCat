# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2，UDID `9F256545-D5C8-4211-A20D-E169D3D3E5D2`。

## 还原方式

干净克隆 `anget-v10-build104`，HEAD `ea5dc8c4a3b7388d9a72e531eec18e2dba5c2cbe`。在分支根目录运行 `bash build-anget.sh test` 和 `bash build-anget.sh build`。没有在 103 修改树上重复打补丁。

校验通过：

- base.tar.gz
- Anget-V10-B101-delta.zip `888675ba0c798c4de161ae74258e4e90b1c71768d0da00c4c947b76ec06d250e`
- Anget-Elyra-B102.zip `86f197c9fe47c87fbd02c2c11e803949602fe10615ff56189d7021d388d44c12`
- BotStudio-103.patch `36bb046d06eb406f3460f53ab07f46dc37ced45f8e8755af8a8382627cfae655`
- Omni104.patch `b77a07296ae087f8eb737ad6b520eec9a3b08a7bb3febe63f3a73e438e12808b`

`CURRENT_PROJECT_VERSION` 为 104。

## 自动测试

`bash build-anget.sh test`：

- Omni session JSON and PCM16 decoding PASS。检查包含 `turn_detection.type == server_vad`。源码里静音时长是 650 ms。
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
- Admin export → Swift playlist import PASS

日志：`logs/test.log`。

## 编译

首次 `bash build-anget.sh build`：`BUILD SUCCEEDED`。`Omni104.swift` 有 `allowBluetooth` 弃用警告。日志：`logs/build.log`。

修改还原工程后 `bash build-xingxian.sh`：`BUILD SUCCEEDED`，`Package checks passed`。这次日志里没有 `allowBluetooth`。日志：`logs/build-xingxian.log`。

修复后的模拟器 Release 构建：`BUILD SUCCEEDED`。日志：`logs/simulator-build-fixed.log`。首次模拟器构建日志：`logs/simulator-build.log`。模拟器安装用了临时 ad-hoc 签名，只为启动。交付 IPA 没有带上这份签名。

交付 IPA：

- 246431793 字节
- SHA-256 `e887ceb2bd34b0f6ed12a34019e2ba069bc3f9be23fcb17b014cd402764e48e9`
- Bundle ID `ai.muse.xingxian.pro`
- 版本 10.0 (104)
- 显示名 星弦 Pro
- 主程序 `code object is not signed at all`
- 没有 `embedded.mobileprovision`
- `verification/check_ipa.py` 10.0 104 通过

## 模拟器

只用测试数据。没有登录私人账号，没有填写千问密钥，没有接通真实通话，没有发送消息。

修复前：

- Bot 单聊电话菜单有「千问语音」「千问视频」「原有语音线路」。见 `05-bot-call-menu.png`。
- 千问语音页能打开。未配置密钥时点接通，提示「请检查千问密钥、业务空间和实时模型」。当时接通按钮是深色底上的浅字，对比不足。见 `07-no-key.png`。
- 千问设置显示尚未配置，模型 `qwen3-omni-flash-realtime`，音色 Cherry。没有填写密钥。见 `08-omni-settings.png`。
- 陪伴首页有「语音」「视频」。两者都打开千问通话页，并显示传输说明。见 `11-companion-weather.png`、`13-mio-voice.png`、`14-mio-video.png`。
- 天气卡片里的图完整可见，没有被裁成铺满。见 `11-companion-weather.png`。
- 陪伴聊天输入栏可见。草稿 `Draft-keep` 收起键盘后仍在，没有发送。见 `22-composer-kept.png`。
- 订阅 HTTPS M3U 后显示「共 1 首」和「山海电台」。搜索 `Zzz` 后该曲不显示。没有播放，没有导入。见 `34-playlist-lan.png`、`36-playlist-search-miss.png`。
- 快捷指令预览停在「其他」和「运行快捷指令 · PreviewOnly」，没有确认运行。见 `42-shortcut-preview.png`。
- 「开始陪伴实时活动」后提示「已启动，显示位置由系统和机型决定」。灵动岛显示猫和 ♥ 84。主屏幕小组件显示 “This widget is gone”。见 `46-island-started.png`、`48-island-home.png`、`50-island-notice.png`。

修复后：

- 接通按钮改为白底深色字，可以看清「接通语音」。未配置密钥时仍提示检查密钥，没有开始采集。见 `59-fixed-no-key.png`。
- 点挂断回到陪伴首页，天气图仍完整可见。见 `60-fixed-hangup.png`。
- 「皮肤与陪伴」底部留出安全区，最后一行不再被底栏挡住。见 `63-fixed-skin.png`、`64-fixed-skin-bottom.png`。

未验证项见 `UNRESOLVED.md`。
