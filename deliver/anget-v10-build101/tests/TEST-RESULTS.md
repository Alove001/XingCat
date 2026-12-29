# 测试结果

环境：Node v24.22.1，Xcode 27.2 Build 27B52，iPhoneOS 27.2 SDK。模拟器：iPhone 27.2。

## 构建前

在源分支提交 `5624d572467b0020230be3fe88193e56a4f4f23b` 上：

- `bash build-anget.sh check`：基线 tar 与增量包哈希通过。
- `bash build-anget.sh test`：模板隔离、媒体恢复与回滚、指令分流、生活清单/支出/随记、陪伴、天气缓存、布局视口、管理台与 M3U 导入均通过。
- `bash build-anget.sh build`：当时未改源码，生成未签名 IPA。

## 源码修正后

在修改过的还原目录直接复测，没有重新解包覆盖：

- 模板复制：Three isolated templates PASS
- 媒体：Media source, double recovery and rollback checks passed
- 指令：Command routing and query encoding PASS
- `verification/life.cjs`：list/money/note CRUD/reopen/undo PASS；小组件摘要分别为 `1 项待办`、`累计 ¥12.50`、`1 条随记`
- companion PASS
- companion-regress REGRESS PASS
- 天气缓存：12 concurrent + 1 cached → 1 request
- layout 视口输出完成
- 管理台 create/edit/search/download/delete/unauthenticated PASS
- Admin export → Swift playlist import PASS

然后在同一目录运行 `bash build-xingxian.sh`。`BUILD SUCCEEDED`，`Package checks passed`。

交付 IPA：

- 246180731 字节
- SHA-256 `49caa779ce8d7dadf83123f0853bb0836110c8fdbdafa8a44b480ef339b30f1e`
- Bundle ID `ai.muse.xingxian.pro`
- 版本 10.0 (101)
- 主程序 `code object is not signed at all`

## 模拟器验收

只在模拟器操作。没有发消息、下单、付款或填写凭据。模拟器启动用的临时 ad-hoc 签名没有写进交付 IPA。

- 陪伴页可打开，香港天气 16°，饱食 78、水分 73、活力 84。
- 星阵可进入。设备监测显示热状态正常、驻留内存、存储、iOS 27.2、物理内存和核心数。电池为系统未提供。
- 手机操控文字指令只做预览：淘宝搜索抽出「蓝牙耳机」，信息抽出「今晚回家」，微信预览保留原句。对应打开按钮没有点。iCTRL 显示未安装。
- 生活模板创建了「验收清单」「验收支出」「验收随记」。清单可添加、完成、编辑、删除、撤销和搜索。支出记入燕麦 ¥12.50。随记写入「晚上记得买燕麦」。重名「验收清单」是空副本，原清单仍保留「买燕麦」。退出重开后四个自制应用都在。
- 修正前，小组件预览显示 “Couldn’t get its data”，状态为 `Can't find variable: key`。修正并重装后，预览显示「1 条随记」。主屏幕小组件可选择「验收支出摘要」，显示「累计 ¥12.50」；改选「验收清单摘要」后显示「0 项待办」，与已完成的「买燕麦」一致。选择列表里两个重名清单摘要分开列出。
- 影音页可打开。内置样片「弥音」可播放。Radio Browser 搜索有结果。
- 我的、皮肤页可打开。皮肤为星雾紫、潮汐青、桃花绯。

截图：`screenshots/widget-note-preview.png`、`screenshots/widget-expense-home.png`、`screenshots/widget-list-home.png`。
