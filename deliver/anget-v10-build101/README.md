# 星弦 Pro Anget V10 Build 101 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build101` 提交 `5624d572467b0020230be3fe88193e56a4f4f23b`。本分支只增加交付物，不改 `main`、`xingxian-pro-v9-final` 或 `anget-v10-build101`。

## 拉取

```bash
git clone --branch anget-v10-build101-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build101/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246180731
- SHA-256：`49caa779ce8d7dadf83123f0853bb0836110c8fdbdafa8a44b480ef339b30f1e`

每卷 18,000,000 字节，最后一卷 `XingXian-Pro-v10-unsigned.ipa.an` 为 12,180,731 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- URL Scheme：`xingxianpro`
- App Group：`group.ai.muse.xingxian.pro`
- 版本 10.0，Build 101
- 主程序未签名，没有 `embedded.mobileprovision`

## 源码修正

还原源码后，在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build101-fixes.patch
bash build-xingxian.sh
```

修正内容：生活 Mini App 小组件编译时，Sucrase 只导出 `export const mode, key, title` 的第一个名字，小组件读数据失败。编译器现在拆开这些导出；模板 `model.js` 也改成逐项导出。已装上的旧副本会在编译版本变化后重新发布小组件。

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`logs/retest.log`、`logs/build-xingxian.log`。未验证项见 `UNRESOLVED.md`。

编译成功和模拟器检查不等于真机功能全部通过。
