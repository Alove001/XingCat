# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2 竖屏，402×874 点，截图 1206×2622。没有使用私人密钥，没有上传麦克风或摄像头数据，没有执行真实外部操作。

## 自动测试与编译

源分支提交 `ddf091bc5601fe473b68d257ae72bd8f8c9a7be5`。

- `bash build-anget.sh test` 全部通过，含 `108 · floating pet safe bounds and corner snapping PASS` 和 `108 · video moods, pause, clear, GIF decoding PASS 5`。见 `logs/test.log`。
- `bash build-anget.sh build`：`BUILD SUCCEEDED`。修复前 IPA 为 246687582 字节，SHA-256 `f38670457b1b33cdf0bcb2887ccb6da4d8f372adb70c3e60ce2802503073d240`。见 `logs/build.log`。
- 合入 107 浅色按钮修正，并修复 GIF 播放和拖动后的轻点后，还原工程 `bash build-xingxian.sh`：`BUILD SUCCEEDED`。交付 IPA 为 246704446 字节，SHA-256 `5e2514c304774a69d09090c4d7011e37dd8987b17309cbed6d74390e61192b3b`。见 `logs/build-xingxian.log`。
- 修复后的源码再次通过同一组 108 离线检查。见 `logs/omni-fixed.log`。
- 模拟器构建成功。见 `logs/simulator-build-gif.log`。
- `verification/check_ipa.py` 10.0 108 通过。主程序、三个扩展和 Watch 未签名。设备二进制不含 `-xxVideoRehearsal108`。见 `logs/check-ipa.log` 和 `logs/unsigned-check.log`。

## 模拟器

启动参数 `-xxVideoRehearsal108` 只在模拟器视频通话生效。画面为合成预览，字幕由「模拟聆听 / 思考 / 开心 / 安慰 / 害羞 / 惊喜」提供。

- 弥音视频：默认后置镜头，绿色「已接通 · 挂断」，大肥猫在右上角。GIF 在睁眼、闭眼和口型之间切换。轻点缩小。拖到左下、右下、左上、右上后吸附。拖动后的宠物轻点是缩放，不会误收起界面。`32`–`39`、`78`、`79`
- 弥音表情：模拟思考、开心、安慰、害羞、惊喜分别出现对应状态和表情。静音后为「已暂停」和暂停表情。`40`–`44`、`50`
- 弥音沉浸：轻点空白预览后收起标题、字幕和切换镜头，保留恢复、静音和挂断。沉浸中静音可用。恢复后显示「已暂停上传」。切换到前置镜头后预览变为紫色并显示「前置镜头」。挂断回到弥音首页。`45`–`49`
- Bot「大肥猫」视频：同样进入模拟后置画面。GIF 出现闭眼帧。轻点缩小，拖到左下和右上后吸附。模拟开心显示「哈哈，太好了」。沉浸模式收起任务卡，静音和挂断仍可用，恢复后任务卡回来。切换前置镜头后显示「前置镜头」。挂断回到该 Bot 聊天。`55`–`65`、`75`–`77`
- 减少动态效果打开后，弥音视频里的大肥猫连续截图宠物区域像素不变，只显示静态帧。随后已关闭该设置。`67`、`68`
- 竖屏小屏布局可见：标题、宠物、模拟画面、静音、切换镜头和挂断都在 402×874 点屏幕内。

横屏见 `UNRESOLVED.md`。
