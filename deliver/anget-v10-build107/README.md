# 星弦 Pro Anget V10 Build 107 未签名包

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。包内没有证书、描述文件、私钥或 API Key。

源分支 `anget-v10-build107` 提交 `0b593f21558b5cf94bbd8f4c0c5e9af0a994203b`。本分支只增加交付物，没有改动任何已有分支。构建脚本已合入 106 交付修复和 `Calls107.patch`，没有重复打这些补丁。

## 拉取

```bash
git clone --branch anget-v10-build107-ipa --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/anget-v10-build107/ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v10-unsigned.ipa`
- 字节数：246656517
- SHA-256：`99e48febd6baf7977897c7ea55a2f4ddd5d1fda38d8bd8f621ca31b2a99f1293`

共 14 卷，每卷不超过 18,000,000 字节。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- 版本 10.0，Build 107
- 扩展：`DshLiveActivityGlobal`、`DshMiniAppWidgetsGlobal`、`DshShareGlobal`
- Watch：`DshWatchGlobal`
- 主程序、扩展和 Watch 均未签名，没有 `embedded.mobileprovision`

## 源码修正

在干净目录运行 `bash build-anget.sh test` 和 `bash build-anget.sh build`，两者都通过。官方包可以编译和启动。模拟器验收时，浅色弥音聊天里的「清空通话记录」沿用了深色按钮的浅粉字，几乎看不见。

修复后，浅色模式下这条按钮改为深紫红色。随后在还原工程运行 `bash build-xingxian.sh`。

从源分支重新还原后，在含 `build-xingxian.sh` 的目录应用：

```bash
patch -p1 < /path/to/source/anget-v10-build107-fixes.patch
bash build-xingxian.sh
```

改过的文件副本在 `source/files/`。

## 测试

见 `tests/TEST-RESULTS.md`、`tests/screenshots/` 和 `logs/`。未验证项见 `UNRESOLVED.md`。
