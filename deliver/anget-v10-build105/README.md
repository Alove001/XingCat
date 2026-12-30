# 星弦 Pro Anget V10 Build 105 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build105` 提交 `27eb05330890e6bea559ae8d411dd645a417240f`。本分支只增加交付物，没有改动任何已有分支。

## 拉取

```bash
git clone --branch anget-v10-build105-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build105/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246583243
- SHA-256：`dba01cff1a1a0ebbd7c69bc40d90326acb6ca2b205aa6e50f58390e02ea71ad8`

共 14 卷，每卷 18,000,000 字节，最后一卷 `XingXian-Pro-v10-unsigned.ipa.an` 为 12,583,243 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 105
- 扩展：`DshLiveActivityGlobal`、`DshMiniAppWidgetsGlobal`、`DshShareGlobal`
- Watch：`DshWatchGlobal`
- 主程序、扩展和 Watch 均未签名，没有 `embedded.mobileprovision`

## 源码修正

在干净目录运行 `bash build-anget.sh test` 和 `bash build-anget.sh build`，两者都通过。`Routes105.patch` 已包含 104 修正。随后在还原工程中修复了模拟器上发现的问题，并运行 `bash build-xingxian.sh`。

- 播放状态：VLCKit 在已经播放时仍常报告缓冲，原逻辑约 20 秒后按超时停止，也不记录播放历史。现在以实际播放状态为准。
- 网页窗口：弹窗原来挂在列表的 Section 上，手动打开 YouTube 链接时有时不出现。现在挂在整个列表上，并补了标题。
- 跳转：从 Bot 或 Mini App 跳到影音时，会退出影音页里之前打开的子页面，并滚动到推荐区。
- 天气卡片：时钟的选择器由不存在的 `#time` 改为 `#clock`，有背景图时给城市选择和按钮加深色底。
- 分享链接：可从带文字的分享内容中取出 YouTube 和网易云链接，去掉紧跟的括号和标点；`watch?v=` 链接显示视频编号。
- YouTube 网页：放行页面内嵌框架和 Google 验证页；已加载页面上被拦截的跳转不再清空整页；关闭时暂停播放。
- 网易云：歌手名为空时不再让整页解析失败；搜索词里的 `+` 会被编码。
- ASR：开启千问识别但没有密钥时给出提示；该分组使用与页面一致的行样式。
- 音乐平台里打开音视频直链后给出提示。

从源分支重新还原后，在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build105-fixes.patch
bash build-xingxian.sh
```

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`tests/screenshots/` 和 `logs/`。未验证项见 `UNRESOLVED.md`。
