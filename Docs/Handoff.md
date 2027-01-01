# Lingora 开发交接

Lingora 原名 Quattro，是用 SwiftUI 写的 iPhone 词典和语言练习工具。GitHub 仓库现为 Lingora-iOS，Xcode 项目名和共享 scheme 仍叫 Quattro。现有安装继续使用原来的 bundle ID，收藏、查词记录、聊天和钥匙串可以继续读取。

- 安装和签名见 [Install.md](Install.md)。日常用法见 [中文指南](Guide.zh-Hans.md)。
- 文件结构、测试和发布见 [Development.md](Development.md)。每版变更见 [CHANGELOG](../CHANGELOG.md)。
- 接手时从 [AGENTS.md](../AGENTS.md) 开始。先看当前分支和未提交改动，再从 Xcode 的 Quattro scheme 编译，提交前运行 `bash Scripts/check.sh`。设备签名用个人本地配置。发布前检查暂存区和上游提交。

## 当前版本 2.10.0 · Build 27

- 查词先显示离线结果。核对 `CardBatch.swift` 的缓存键、云端补全和本机回退。改词序时同时检查 `Frequency.db`、地区偏好和例句的双语匹配。
- 三个聊天窗口各自保存历史，共用默认设置。历史按预算选取，不设固定轮数。学习语言上次选择会跨窗口保留，包括 Auto。模型路由和 Wiki 待讨论项见 [ChatAgent.md](ChatAgent.md)。
- 每日一句应能打开有链接的原文。词迹按原语言筛选。发布前执行 `bash Scripts/check.sh`，并按 [开发说明](Development.md) 复测相关界面。
- 以下按版本保留设计演进，旧节中的设置范围和行为仅代表当时版本。最新变更见 [CHANGELOG](../CHANGELOG.md)。

## 2.8.1 历史记录

LessonRequest.aligned 在显示离线、缓存和新生成例句之前核对原词和译词。中文按子串匹配，拉丁文字按完整词匹配。严格匹配可能减少变位或改写例句。词库分值、直接命中及人工审核记录用于排序，缺少通用语料词频。优先西班牙用法的变体表在 Lexicon.spanishOrder。新增例句可参考 UsageNotes.txt 和 Tableware.txt。测试见 LookupChecks、ChatChecks 和 testChatSearchAndSelect。

## 2.8 历史记录

[聊天与记忆设计](ChatAgent.md) 覆盖三种窗口、预算、选取历史和 Free Chat。ReadingText.swift 集中处理点选及长按，下方按钮执行查词、朗读、取消或引用。ExtraMeanings.swift 在离线义项之后展示补义，使用独立的本机优先偏好。云端补义只发送词条与离线清单，按清单、目标语言和模型缓存。不要改动旧义项 ID。升级时检查选区取消、查词标签二次点击、引用及删除、词卡和每日一句独立上下文。

## 2.7 的实现范围

先读 [主聊天请求与记忆设计](ChatAgent.md)。主聊天是默认首页，右上角可按日期和主题回看。二次点查词可聚焦，语言排序与显隐共用一张列表。词卡默认显示前五项，离线发音和词形来自 Labels.sqlite。

| 功能 | 入口与范围 |
| --- | --- |
| 查词建议 | `SearchHome` 在输入期间调用 `Lexicon.suggestions`。它查最近搜索和 SQLite 前缀索引，明确指定来源时会限制语言。选择建议直接打开相应词卡。 |
| 德语 | `GermanBasics.txt` 是随包分发的小词表。已有四语数据库仍是主词库。未覆盖的德语词走现有系统翻译和端侧补全，取决于设备和已下载语言包。德语可用于语音和聊天。每日一句的离线课程与变位表暂沿用原有语言范围。 |
| 词卡显示 | `Library.resultLanguages` 保留排序、排除来源和隐藏语言。在 `ResultView` 中，长按多词表达后可用与每日一句相同的选区查询。 |
| Google | `WebLookup` 保留手动网页入口。独立开关 google-images-inline 默认关闭，开启后 GoogleImages 在 WebKit 中请求当前词的 Google 图片页，重排最多五张可见缩略图，Swift 只读取数量。页面结构可能变化，同意、验证或无图时保留完整搜索入口。testImageStrip 用本地六图页面检查显示上限和二次滑动，不覆盖线上页面。 |
| 模型 | 主聊天的 cloudContext、cloudOutput、deviceContext、deviceOutput 为 0 时跟随模式默认值。测试见 ChatChecks。模板按 activePromptID 标记，testTemplateSave 验证自动命名和重启持久化。`ChatSettings.preferred` 保存设置中的默认值，聊天菜单只覆盖当窗。切换模型继续读取原对话及其有限上下文。 |
| 模板 | `PracticePlan` 统一处理提示词和输出校验，云端入口是 `ChatAPI`，端侧入口是 `Tutor`。设置只控制主聊天页；词卡和每日一句的引导对话保留各自的上下文。 |

## 双语回复讨论

原模板在学习语言与提问语言不同时，要求模型在同一次回复里填两个字段。第一段是学习语言，第二段给意思和简短用法。因此用中文要求模拟西语点餐时，模型也可能附上中文翻译。2.7 将对应的 bilingual 模式显示为「语言老师」，新增独立的解释语言和回答详略设置。

「沉浸练习」让普通对话用学习语言，明确要求翻译时才附讲解。「自由聊天」由当轮问题决定语言和格式，未指定翻译目标时参考所选学习语言。「自定义」在自由聊天基础上加入用户保存的提示词。后续可以根据实际体验讨论默认模板，以及是否需要在沉浸模式中加一个按需翻译入口。先收集具体问题和模型输出，再改默认行为。

## TODO · Personal Learning Wiki

- [ ] 待讨论个人学习知识库的设计。当前仅记录想法，实施前由用户决定记忆范围和共享规则。2.7 仅在本会话中选择问答及摘要。

希望老师能跨会话了解学习者。候选设计把通用偏好和兴趣、各语言的词汇与语法学习进度、当前会话的近期问答分开管理。主聊天、词卡和每日一句可以按需引用相关内容。

后续先讨论哪些信息由用户填写，哪些可从搜索、收藏、练习和纠错中推断。查询次数只作为复习线索。推断应保留来源和日期，允许用户查看、更正、删除并停止自动学习。可评估本地 SQLite、端侧增量总结和 Markdown 导出。

云端共享需要独立选择。设计时明确每次发送的范围和预算，验证关闭共享后请求里没有 Wiki 内容，删除的记忆不会从旧记录自动恢复。此前讨论的 token 数字仅为估算。

## 继续迭代

扩大德语词库时先选择可分发的数据源，更新 [数据说明](../Data/README.md) 和许可。测试双向词义、歧义、离线覆盖及与既有收藏的兼容。如果需要把 Google 结果变成应用自己的卡片，先确认有适用的授权接口及额度，再调整浏览器入口。每次发布更新本页的实现范围和未决事项，保留已经用过的验证入口。

### 2.9 · Build 24

- Rebuild Quattro/Frequency.db with python3 Tools/build_frequency.py. Verify pinned source checksums and keep the data credits. This independent CC BY-SA index ships in the synchronized Xcode resource folder. Test with bash Scripts/check.sh.
- Lexicon.rankedTerms compares observed tokens within a sense. Require a fourfold difference before moving an alternative. Preserve editorial heads and apply Spanish region preferences after scoring. MeaningReview.promote checks the AI suggestion against original IDs. Per-language order stays separate from saved sense IDs.
- The Source header action links to the publisher or offers recovery without inventing a URL. DailyNews can try other enabled interests and publishes the link before optional generation. Test with testDailySource and the Interest checks.

### 2.10 · Build 25

CardBatch.request in Practice/ChatAPI.swift sends structured JSON without chat history. ChatSettings.completeCard gates credentials, cooldown and usage. Library.completeCard deduplicates concurrent requests and caches by model, region, sorted target set and entry ID. CardBatch.merged checks offline precedence and exact examples. SenseList waits once before local fallback. ExtraMeanings only performs device review. Run testCardCache and testJournalLanguage in the simulator. The cache fixture is simulator-only. Keep CardBatch.swift in Scripts/check.sh.
