# 星弦 Pro Anget V10 Build 102 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build102` 提交 `9124dc00f700414ea0106c77d37ad4e326e6584b`。本分支只增加交付物，不改 `main`、`xingxian-pro-v9-final`、`anget-v10-build101`、`anget-v10-build101-ipa`、`anget-v10-build102` 或 `anget-v10-build103`。

## 拉取

```bash
git clone --branch anget-v10-build102-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build102/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246253605
- SHA-256：`e86f9ae9d13ebd8cb3296c191add3a98751bdac7258995cc66fec39766025f63`

每卷 18,000,000 字节，最后一卷 `XingXian-Pro-v10-unsigned.ipa.an` 为 12,253,605 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 102
- 主程序未签名，没有 `embedded.mobileprovision`

## 源码修正

先按源分支还原 Build 102，再在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build102-fixes.patch
bash build-xingxian.sh
```

修正内容：

- 保留 Build 101 的小组件编译修正：Sucrase 拆开 `export const` 列表，模板 `model.js` 改为逐项导出。
- Elyra 预览：第一次点「在手机操控中预览」时，手机操控草稿原先可能是空的。现在打开预览会带上该条指令。预览只填草稿并写回执「手机已打开草稿，未确认执行」，不会执行手机操作。

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`logs/retest.log`、`logs/build-xingxian.log`、`logs/elyra-packet.log`。未验证项见 `UNRESOLVED.md`。

编译成功和模拟器检查不等于真机功能全部通过。Mac 端 Elyra 私有文件没有上传。
