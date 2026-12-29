# 星弦 Pro · Anget 10.0 (102) · Elyra 互联

在此分支根目录执行。脚本自动叠加 Build 101 与 102。不要运行旧 build-cloud.sh。deliver 下只有 V9 旧产物。

```bash
bash build-anget.sh check
bash build-anget.sh test
bash build-anget.sh build
```

每次运行新建工作目录。若修改了还原后的源码，直接在该目录运行 bash build-xingxian.sh。按需合入 Grok 对 101 的编译修正。使用 Node 24、XcodeGen、完整 Xcode 及 iOS SDK。保留 ai.muse.xingxian.pro，生成 10.0 (102) 未签名 IPA。每卷 18,000,000 字节，校验后输出到新产物分支，附 SHA-256、总字节数、合并说明、必要源码修正和未测项目。不写入证书、密钥或个人数据。

[互联说明](anget/ELYRA.md) · [101 基础功能验收](anget/ANGET-V10.md)
