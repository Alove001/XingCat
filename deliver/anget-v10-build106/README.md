# 星弦 Pro Anget V10 Build 106 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build106` 提交 `21bfad1861d7d2c70ef401dc5a25db54162567dd`。本分支只增加交付物，没有改动任何已有分支。构建脚本已合入 105 修复和 `Audio106.patch`，没有重复打这些补丁。

## 拉取

```bash
git clone --branch anget-v10-build106-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build106/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246599397
- SHA-256：`b09001f0994f5dc89a40cba0a1d6d60cdaef21d5339d42351f764f28ae4602bd`

共 14 卷，每卷不超过 18,000,000 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 106
- 扩展：`DshLiveActivityGlobal`、`DshMiniAppWidgetsGlobal`、`DshShareGlobal`
- Watch：`DshWatchGlobal`
- 主程序、扩展和 Watch 均未签名，没有 `embedded.mobileprovision`

## 源码修正

在干净目录运行 `bash build-anget.sh test` 和 `bash build-anget.sh build`，两者都通过。随后在还原工程中修复通话问题，并运行 `bash build-xingxian.sh`。

真机 105 能接通，但讲话后一直停在聆听。106 默认改为手机断句。还原后的 106 规则用合成 PCM 复现时，正常停顿可以提交；另外两处会让回复丢失或重新打开上传：

- 本地断句时，服务端若仍发来 `input_audio_buffer.speech_started`，界面会回到「正在聆听」，随后的回复音频被丢掉。
- `response.done` 若早于回复音频到达，上传会立刻恢复，下一句可能和本轮回复叠在一起。

修复后：

- 本地模式忽略服务端的说话开始和结束事件，回复音频继续播放。
- 提交后仍等 `input_audio_buffer.committed`，再发 `response.create`。
- 回复结束但音频尚未播完时，继续暂停上传；播完后短暂忽略扬声器尾音，再回到聆听。
- `response.done` 之后若音频晚到，仍会播放；若一直没有音频，回到可再次说话，而不是一直停在等待。
- Qwen 3.8 / 3.5 的输入格式补上官方示例中的 `s16le`、单声道和交错排列。
- 一句最长 16 秒时，发送队列上限从 48 提到 480，避免正常说话被当成网络过慢而挂断。
- 启动采集时，若输出格式采样率为 0，改用输入格式。

从源分支重新还原后，在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build106-fixes.patch
bash build-xingxian.sh
```

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`tests/screenshots/` 和 `logs/`。未验证项见 `UNRESOLVED.md`。
