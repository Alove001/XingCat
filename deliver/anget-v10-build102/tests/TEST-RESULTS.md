# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2。

## 还原方式

已有 Build 101 修复目录。复制该目录后合入 `anget/Anget-Elyra-B102.zip`。重叠文件 `AngetActions.swift`、`PhoneControlView.swift`、`ExploreTabView.swift`、`project.yml`、`build-xingxian.sh` 按 Elyra 包覆盖；101 编译修复保留。没有重新运行会重新解包的 `bash build-anget.sh test` / `build`，避免丢掉 101 修复。随后在该目录直接测试，并运行 `bash build-xingxian.sh`。

源分支提交：`9124dc00f700414ea0106c77d37ad4e326e6584b`。

## 自动测试

在合入后的还原目录：

- 模板复制：Three isolated templates PASS
- 媒体：Media source, double recovery and rollback checks passed
- 指令：Command routing and query encoding PASS
- Elyra 数据包：Swift packet PASS
- `verification/life.cjs`：list/money/note CRUD/reopen/undo PASS
- companion PASS
- companion-regress REGRESS PASS
- 天气缓存：12 concurrent + 1 cached → 1 request
- layout 视口输出完成
- 管理台 create/edit/search/download/delete/unauthenticated PASS
- Admin export → Swift playlist import PASS

修正预览后再次运行 Elyra 数据包自检：Swift packet PASS。

## 编译

`bash build-xingxian.sh`：`BUILD SUCCEEDED`，`Package checks passed`。

交付 IPA：

- 246253605 字节
- SHA-256 `e86f9ae9d13ebd8cb3296c191add3a98751bdac7258995cc66fec39766025f63`
- Bundle ID `ai.muse.xingxian.pro`
- 版本 10.0 (102)
- 显示名 星弦 Pro
- 主程序 `code object is not signed at all`
- 没有 `embedded.mobileprovision`
- 包内 `anget-note/model.js` 仍为逐项 `export const`

## 模拟器验收

只在模拟器使用本机临时目录。没有登录私人 iCloud，没有上传 Mac 私有文件，没有发消息、下单、付款或填写凭据。模拟器启动用的临时 ad-hoc 签名没有写进交付 IPA。

- 星阵出现「Elyra 互联」。
- 未选目录时显示连接说明和「选择共享目录」。
- 文件选择器进入「我的 iPhone」中的临时 `Anget-Elyra`。误触 iCloud Drive 时出现登录提示，没有点登录。
- 选中目录后显示「目录已选择。发送连接测试并在 Mac 回复，才能确认互通。」
- 「连接测试」写入 `mac-*.json`，内容为「连接测试」，页面显示「已写入共享目录，等待 Mac 确认」和「等待 Mac 回执」。
- 临时 `phone-*.json` 显示为「来自 Mac / 在淘宝搜索蓝牙耳机」。
- 修正前：第一次预览打开了手机操控，但指令框为空；第二次预览才填入指令。回执已写成「手机已打开草稿，未确认执行」。
- 修正并重装后：第一次点「在手机操控中预览」，指令框填入「在淘宝搜索蓝牙耳机」。没有点「预览指令」，没有打开淘宝、微信或信息。回执仍是「手机已打开草稿，未确认执行」。
- 修正后的连接测试再次写入共享目录，页面仍显示等待 Mac 回执。

截图在 `tests/screenshots/`。
