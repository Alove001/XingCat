# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2 竖屏。没有使用私人密钥，没有上传麦克风或摄像头数据。

## 自动测试与编译

源分支提交 `21bfad1861d7d2c70ef401dc5a25db54162567dd`。

- `bash build-anget.sh test` 全部通过。见 `logs/test.log`。
- `bash build-anget.sh build`：`BUILD SUCCEEDED`。修复前 IPA 为 246596691 字节，SHA-256 `1f86589c8f537d2849a604ce4a0f150a449686ea7fb1ebb211918d3d345119a0`。见 `logs/build.log`。
- 修复前，用同一套合成 PCM 规则复现：正常停顿可以提交，但 `speech_started` 会丢掉本地回复并回到聆听，`response.done` 早于音频时会重新打开上传。见 `logs/current-call.log`。
- 修复后，弥音和 Bot 各连续两轮：静音不提交，音频先于相机帧，停顿后提交，收到 `committed` 才发 `response.create`，回复播放期间不上传，播完回到聆听。同时覆盖晚到音频、无音频回复、错误、挂断和云端打断。见 `logs/omni-fixed.log`。
- 修复后 `bash build-xingxian.sh`：`BUILD SUCCEEDED`。见 `logs/build-xingxian.log`。
- 模拟器构建成功。见 `logs/simulator-build.log`。
- `verification/check_ipa.py` 10.0 106 通过。见 `logs/check-ipa.log`。

## 模拟器

- 弥音语音页显示「准备通话」。无密钥点「接通语音」后提示先保存百炼密钥。`03`、`04`
- 千问设置默认关闭「由千问自动断句」，说明为手机检测语音。无密钥点「测试千问连接」给出同样提示，没有打开麦克风。`05`–`07`
- Bot「大肥猫」通话菜单可进入千问语音。无密钥接通同样被拒绝，挂断后回到聊天。`10`–`13`
- 弥音视频页显示接通视频，未点接通，因此没有打开相机。`14`

真实通话、外放和摄像头见 `UNRESOLVED.md`。
