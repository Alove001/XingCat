# 星弦 Pro Anget V10 Build 104 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build104` 提交 `ea5dc8c4a3b7388d9a72e531eec18e2dba5c2cbe`。本分支只增加交付物，不改 `main`、`xingxian-pro-v9-final`、`anget-v10-build101`、`anget-v10-build101-ipa`、`anget-v10-build102`、`anget-v10-build102-ipa`、`anget-v10-build103`、`anget-v10-build103-ipa` 或 `anget-v10-build104`。

## 拉取

```bash
git clone --branch anget-v10-build104-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build104/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246431793
- SHA-256：`e887ceb2bd34b0f6ed12a34019e2ba069bc3f9be23fcb17b014cd402764e48e9`

每卷 18,000,000 字节，最后一卷 `XingXian-Pro-v10-unsigned.ipa.an` 为 12,431,793 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 104
- 主程序未签名，没有 `embedded.mobileprovision`
- 扩展：`DshLiveActivityGlobal`、`DshMiniAppWidgetsGlobal`、`DshShareGlobal`
- Watch：`DshWatchGlobal`

## 源码修正

从干净目录按 README 运行了 `bash build-anget.sh test` 和 `bash build-anget.sh build`。`Omni104.patch` 已包含 103 编译修正，没有在 103 修改树上重复打补丁。官方还原和首次设备编译通过后，在还原工程里改了两处，再运行 `bash build-xingxian.sh`。

修正：

- 千问通话：摄像头采集用世代号。挂断会递增世代并停止采集，迟到的 `startRunning` 不会在挂断后重新打开摄像头。
- 音频会话改用 `allowBluetoothHFP`。模拟器上语音处理启用失败时不再中断接通。输入格式采样率或声道为 0 时改读 `inputFormat`。
- 音频中断只在开始时结束通话，结束中断不会误挂断。
- 接通按钮改为白底深色字，避免深色通话页上看不清。
- 歌单读取按 16 KB 块累积，仍拒绝超过 256 KB。
- 「皮肤与陪伴」底部增加安全区，避免最后一行被底栏挡住。

天气图仍使用 `object-fit: contain`。README 要求用原照片重选来替换以前被裁过的缓存，没有改成 `cover`。

若从源分支重新还原 Build 104，先得到含 `build-xingxian.sh` 的目录，再应用：

```bash
patch -p1 < /path/to/source/anget-v10-build104-fixes.patch
bash build-xingxian.sh
```

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`logs/`。未验证项见 `UNRESOLVED.md`。

编译成功和模拟器检查不等于真机功能全部通过。没有登录私人账号，没有填写千问密钥，没有接通真实通话，没有发送草稿，没有购物，没有执行快捷指令。
