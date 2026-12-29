# 星弦 Pro V9 最终优化版

给拉取测试用。这是未签名 IPA，不能直接安装，需要自行签名。

## 拉取

```bash
git clone --branch xingxian-pro-v9-final --single-branch https://github.com/Alove001/XingCat.git
cd XingCat/deliver/xingxian-pro-v9-final
```

完整 IPA 超过 GitHub 单文件 100MB 限制，所以仓库里只有分卷。合并：

```bash
cd ipa
bash merge-ipa.sh
```

合并后应为：

- 文件：`XingXian-Pro-v9-final-unsigned.ipa`
- 字节数：301846224
- SHA-256：`13f80c089d33bc5349fc09687da3685deebc36ee19a2d6acbeeb6fbb7766e7f4`

每卷 18,000,000 字节，最后一卷 13,846,224 字节。

源码分卷每卷不超过 20MB：

```bash
cd source
bash merge-source.sh
tar -tzf XingXian-Pro-v9-final-source.tar.gz | head
```

源码包字节数 79273621，SHA-256 `c7ef79b9e558f65678eb13db110ed31cd1cb8ca4f4977e29c25388999a48bd8d`。

增量补丁：`source/XingXian-Pro-v9-final.patch`。

## 身份

- 显示名：星弦 Pro
- Bundle ID：`ai.muse.xingxian.pro`
- URL Scheme：`xingxianpro`
- App Group：`group.ai.muse.xingxian.pro`
- 版本 9.0，Build 92

V8 仍是 `ai.muse.xingxian`，本分支没有改 V8 源码和第一轮安装包。

## 测试

见 `tests/TEST-RESULTS.txt`、`logs/build-final.log`、`UNRESOLVED.md`。

已跑：`verification/companion.cjs`、`verification/companion-regress.cjs`、`verification/LibraryTests.swift`、`verification/check_ipa.py`。

编译成功不等于真机功能全部通过。未验证项写在 `UNRESOLVED.md`。

包内没有私人 API Key、签名证书或描述文件。
