# 星弦｜云端 Mac 构建

请在有此私有仓库读取权限的 Mac 上克隆仓库，进入根目录，在 Bash 运行以下命令。仅编译，无需登录 Apple 账户，也不要写入 API Key、签名证书或描述文件。

```bash
bash build-cloud.sh all
```

可改用 `v8` 或 `v9` 分别编译。仅检查并解包使用 `bash build-cloud.sh check`，输出的工作目录下有 src/XingXian-v8 和 src/XingXian-Pro-v9。二者为独立工程，使用完整源码 Git Bundle 去重保存。每次运行会生成新的工作目录。若要在修改源码后继续构建，请在修改后的工程根目录直接运行 `bash build-xingxian.sh`。

| 版本 | Bundle ID | 产物 |
|---|---|---|
| 星弦 8.0 (80) | ai.muse.xingxian | XingXian-v8-unsigned.ipa |
| 星弦 Pro 9.0 (91) | ai.muse.xingxian.pro | XingXian-Pro-v9-unsigned.ipa |

需要 Xcode 27 或更高版本、iPhoneOS 及 watchOS SDK、XcodeGen、Node 24、npm、Python 3.10+、CMake 或 uv。网络需可访问 GitHub Releases、npm 和 Python。每个目标使用 DshIOSGlobal，首次运行下载原生依赖。v9 包含 VLCKitSPM。请保留两套不同的主程序、扩展、Watch 关联、App Group 和 URL Scheme。请勿删除功能。若编译失败，请保留首次错误与日志，分别排查两个版本。

成功后在 artifacts 对应子目录取得完整未签名 IPA、每卷不超过 18,000,000 字节的分卷、总大小和 SHA-256。脚本会按序拼接分卷与原 IPA 逐字节比较。请将结果私下交还用户自行签名，不要公开发布。

源码基于 [Fish Pocket](https://github.com/imsai-sh/fish-pocket)，上游许可证与第三方声明在两份工程中保留。源码只供个人构建。
