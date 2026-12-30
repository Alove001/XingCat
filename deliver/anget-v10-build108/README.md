# 星弦 Pro Anget V10 Build 108 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build108` 提交 `ddf091bc5601fe473b68d257ae72bd8f8c9a7be5`。本分支只增加交付物，没有改动任何已有分支。107 交付已完成，分支 `anget-v10-build107-ipa` 提交 `f9f22cb55266f872eb1a6e4835ecbf020d1de038`。

## 拉取

```bash
git clone --branch anget-v10-build108-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build108/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246704446
- SHA-256：`5e2514c304774a69d09090c4d7011e37dd8987b17309cbed6d74390e61192b3b`

共 14 卷，每卷不超过 18,000,000 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 108
- 扩展：`DshLiveActivityGlobal`、`DshMiniAppWidgetsGlobal`、`DshShareGlobal`
- Watch：`DshWatchGlobal`
- 主程序、扩展和 Watch 均未签名，没有 `embedded.mobileprovision`
- 包内含 `AngetCat.gif`

## 源码修正

在干净目录运行 `bash build-anget.sh test` 和 `bash build-anget.sh build`，两者都通过。随后合入 107 交付的浅色按钮颜色修正，并修复视频通话里大肥猫 GIF 停在首帧、拖动后轻点失效的问题。模拟器验收使用仅模拟器可用的启动参数 `-xxVideoRehearsal108`，显示「模拟画面 / 未使用摄像头」，不打开麦克风、摄像头或网络。设备包不含该启动参数。

修复后在还原工程运行 `bash build-xingxian.sh`。

从源分支重新还原后，在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build108-fixes.patch
bash build-xingxian.sh
```

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`tests/screenshots/` 和 `logs/`。未验证项见 `UNRESOLVED.md`。
