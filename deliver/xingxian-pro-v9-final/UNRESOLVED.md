# 未解决问题与未真机验证项

编译成功不等于功能已在 iPhone 上验证。本轮没有真机、没有签名、没有安装。

## 未真机验证

- 弥音语音识别、麦克风授权弹窗、摄像头、后台录音：只在桌面浏览器里用模拟接口测了退出和延迟授权，没有在 iOS 上跑 Speech Recognition / getUserMedia。
- 锁屏、控制中心、耳机线控、蓝牙断开、来电打断、音频路由：代码已接入 MPNowPlayingInfoCenter、MPRemoteCommandCenter 和 AVAudioSession 通知，未在真机验证。
- 本地音视频导入、播放队列、循环、上下首、定时关闭、断点续播：已编译进包，未实际播放。
- 刘海屏、灵动岛、键盘、深浅色：陪伴页沿用安全区样式，未在真机上看布局。
- Watch、分享扩展、小组件、快捷指令：安装包内文件齐全，未安装到设备。
- Keychain 多 WebView 同步：逻辑已改，未在真机保存密钥后切换页面确认。
- 群聊回复轮数上限：到达上限时调用 session/cancel，未在真实群聊里验证引擎是否立刻停住。

## 仍保留的限制

- 陪伴页仍是 WKWebView，不是原生界面。
- 千问请求走原生桥时，停止生成会忽略迟到的结果，但不一定能立刻取消已经发出的原生网络请求。
- Fish Pocket 账号、积分和上游服务名称仍保留，因为那是上游账号能力，不是应用显示名。探索页保留「星弦基于 Fish Pocket 开发」。
- 品牌替换覆盖了分享扩展、Watch 离线提示、快捷指令说明、设置和引导页的应用名称。应用内仍有大量 Fish Pocket 账号相关文案，没有逐条改成星弦 Pro，以免把上游账号功能改名。
- 媒体库损坏时会尝试备份恢复；主文件和备份都坏时仍阻止覆盖。
- 没有接入需要第三方账号登录的付费媒体服务。网易云仍是官方网页登录播放。
- 未签名 IPA 需要自行签名后才能安装。包内没有 API Key、证书或描述文件。
- V8 源码、Bundle ID `ai.muse.xingxian` 和第一轮 V8 / Pro IPA 未改动。

## 构建

- 使用修改后的独立目录 `/Users/lume/agent/XingXian-Pro-v9-final` 执行 `bash build-xingxian.sh`，没有再跑会重新解包的 `build-cloud.sh`。
- Release，iPhoneOS SDK，CODE_SIGNING_ALLOWED=NO。
- 版本 9.0，Build 92。Bundle ID `ai.muse.xingxian.pro`。
