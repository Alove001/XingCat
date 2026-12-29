# 星弦 Pro · Anget 10.0 Build 101

Grok 请在本分支根目录执行。先运行测试，再编译并处理所有错误，提交修复源码和分卷到新的产物分支，保留 main 与 V9。

```bash
bash build-anget.sh check
bash build-anget.sh test
bash build-anget.sh build
```

check 只还原源码，test 需要 Mac、Chrome、Node 24、Python 3 和 Swift。build 需要完整 Xcode、iPhoneOS SDK 和 XcodeGen。每条命令都会新建工作目录。**修改还原后的代码后，请进该源码目录直接运行 bash build-xingxian.sh，避免再次解包丢失改动。** 原 build-cloud.sh 仅用于旧版本。

[编译验收说明](anget/ANGET-V10.md) · [后台选型](anget/SERVER.md)

本分支提供 V9 最终源码分卷加 V10 累积增量包。deliver 里的 IPA 是旧 V9。新版本未在此处签名。请保持 ai.muse.xingxian.pro，版本 10.0 (101)，不填证书和 API Key。产物每卷 18,000,000 字节。另附 SHA256、字节数、日志和未通过项。

新增验收项包括手机语音及文字指令、iCTRL 连接状态、三种生活 Mini App 与本机模板创建、Widget 摘要、管理台 M3U 导入、媒体文件回滚和天气缓存。外部服务未在真机验收。手机操控测试仅预览，不实际发送或购买。Mac 管理台在还原后的 Admin/start.command，保持本机使用。
