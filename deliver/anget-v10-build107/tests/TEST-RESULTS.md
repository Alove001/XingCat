# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2 竖屏。没有使用私人密钥，没有上传麦克风或摄像头数据，没有执行真实外部操作。

## 自动测试与编译

源分支提交 `0b593f21558b5cf94bbd8f4c0c5e9af0a994203b`。没有重复应用 106 补丁。

- `bash build-anget.sh test` 全部通过，含 106 两轮通话回归和 `107 · room isolation, duplicate finish, duration, input-only transcript and bot ASR PASS`。见 `logs/test.log`。
- `bash build-anget.sh build`：`BUILD SUCCEEDED`。修复前 IPA 为 246656507 字节，SHA-256 `f3912ad5b9879caee3088aae9daff03ac21f550f8d7b1c51a7c867614d48377b`。见 `logs/build.log`。
- 修复浅色「清空通话记录」后，`bash build-xingxian.sh`：`BUILD SUCCEEDED`。交付 IPA 为 246656517 字节，SHA-256 `99e48febd6baf7977897c7ea55a2f4ddd5d1fda38d8bd8f621ca31b2a99f1293`。见 `logs/build-xingxian.log`。
- 模拟器构建成功。见 `logs/simulator-build.log` 和 `logs/simulator-build-fixed.log`。
- `verification/check_ipa.py` 10.0 107 通过。见 `logs/check-ipa.log`。
- 离线转写：模型发言忽略，空白转写忽略，同一 `item_id` 不重复接受。见 `logs/spoken107.log`。

## 模拟器

- 弥音首页点「语音」或「视频」后直接进入通话，没有再点接通。无密钥时提示先保存百炼密钥，按钮为红色「未接通 · 关闭」。`01`–`03`
- 弥音聊天记录只保留弥音自己的未接通语音和视频，最新在前。清空 Bot 记录后，弥音记录仍在。`04`、`13`、`15`
- Bot「大肥猫」电话菜单可直接发起千问语音。无密钥同样被拒绝。本会话记录只有该 Bot 的未接通语音，不含弥音记录。清空后该行消失。`05`–`07`、`09`、`14`
- 失败通话前后，输入框里的 `Draft-keep-107` 仍在。`08`
- 未接通时锁屏，回到前台后显示「已转入后台，通话结束」。锁屏画面没有通话条，也没有名字或对话。`10`–`12`
- 修复后，浅色聊天里的「清空通话记录」可以看清。`16`

真实接通、后置镜头画面、确认发送和锁屏通话控制见 `UNRESOLVED.md`。
