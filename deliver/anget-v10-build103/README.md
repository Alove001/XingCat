# 星弦 Pro Anget V10 Build 103 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build103` 提交 `e6440b3c87bcf1bb0ead66a6181cf76f4eb2efd2`。本分支只增加交付物，不改 `main`、`xingxian-pro-v9-final`、`anget-v10-build101`、`anget-v10-build101-ipa`、`anget-v10-build102`、`anget-v10-build102-ipa` 或 `anget-v10-build103`。

## 拉取

```bash
git clone --branch anget-v10-build103-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build103/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246305250
- SHA-256：`d455f2516e4ce030c3cf6e956fb9fe274cc13003d1051a97c82500fab7f2b9b8`

每卷 18,000,000 字节，最后一卷 `XingXian-Pro-v10-unsigned.ipa.an` 为 12,305,250 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 103
- 主程序未签名，没有 `embedded.mobileprovision`

## 源码修正

已有 Build 102 修复工程。复制该工程后合入 `anget/BotStudio-103.patch`，补丁干净应用，没有冲突。没有重新运行会重新解包的 `bash build-anget.sh`，避免丢掉先前编译修复。

合入后没有再改业务源码。Build 103 本身编译通过。先前修复仍保留：

- Build 101 小组件编译修正：Sucrase 拆开 `export const` 列表，模板 `model.js` 改为逐项导出。
- Build 102 Elyra 预览：第一次点「在手机操控中预览」时带上该条指令。预览只填草稿，不执行手机操作。

若从源分支重新还原 Build 103，先得到含 `build-xingxian.sh` 的目录，再应用：

```bash
patch -p1 < /path/to/source/anget-v10-build103-kept-fixes.patch
bash build-xingxian.sh
```

这份补丁只包含上述 101 和 102 修正，不含 `BotStudio-103.patch`。官方还原脚本已经会打上 103 补丁。改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`logs/`。未验证项见 `UNRESOLVED.md`。

编译成功和模拟器检查不等于真机功能全部通过。没有登录私人账号，没有发起真实通话，没有发送测试草稿。
