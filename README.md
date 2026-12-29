# 星弦 Pro · Anget 10.0 (103) · Bot 智能体空间

在此分支根目录执行。脚本自动叠加 Build 101、102 与 103。不要运行旧 build-cloud.sh。deliver 下只有 V9 旧产物。

```bash
bash build-anget.sh check
bash build-anget.sh test
bash build-anget.sh build
```

每次运行新建工作目录。若修改了还原后的源码，直接在该目录运行 bash build-xingxian.sh。按需合入 Grok 对 101 和 102 的编译修正。使用 Node 24、XcodeGen、完整 Xcode 及 iOS SDK。保留 ai.muse.xingxian.pro，生成 10.0 (103) 未签名 IPA。每卷 18,000,000 字节，校验后输出到新产物分支，附 SHA-256、总字节数、合并说明、必要源码修正和未测项目。不写入证书、密钥或个人数据。

[互联说明](anget/ELYRA.md) · [101 基础功能验收](anget/ANGET-V10.md)

## Build 103 验收

如已有修复过的 102 工程，复制工程后在工程根目录合入 anget/BotStudio-103.patch，冲突手工核对。请保留先前编译修复。不要将补丁应用在分卷目录。打包前对照 project.yml、build-xingxian.sh 核实 Build 103。

- 单聊验证返回、左上菜单、点头像、点名称、右上语音通话及拒绝授权。通话复用原有服务，需要配置。iPad 分栏和横屏确认标题可点击。
- 智能体空间切换模型，打开记忆、定时任务、资料。四种快捷起草均保留已有输入且不自动发送。视频模板仅准备脚本。
- 验证夜间和日间、长名字、大字号、键盘、附件、按住说话、停止、重试。仅在单聊且未自定义颜色时默认玫红。
- 真实 MP4、MOV、M4V 交付文件点击后走原有 App 内系统预览。核查不可播放文件、图片、普通会话和群聊不回退。禁止用演示视频冒充生成结果。
