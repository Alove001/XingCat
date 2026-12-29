# 星弦 v8 与星弦 Pro v9

这是基于 [Fish Pocket](https://github.com/imsai-sh/fish-pocket) 的个人修改项目。两个独立 iOS 工程共用一份去重源码包，包含陪伴、智能体、群聊、模型管理等功能，Pro 另有影音中心。保留上游 [许可证](LICENSE) 和 [第三方声明](THIRD_PARTY_NOTICES.md)。

## 云端 Mac 编译

请在完整克隆后运行，分卷无需手动拼接。

```bash
git clone https://github.com/Alove001/XingCat.git
cd XingCat
bash build-cloud.sh all
```

仅解包校验用 `bash build-cloud.sh check`，仅构建一个版本用 `bash build-cloud.sh v8` 或 `bash build-cloud.sh v9`。输出为未签名 IPA 及其分卷，详细要求见 [Grok 编译说明](GROK-BUILD.md)。不要提交密钥、证书或个人配置。
