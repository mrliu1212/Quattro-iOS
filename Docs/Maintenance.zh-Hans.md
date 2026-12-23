# 继续开发与发布

[返回中文指南](Guide.zh-Hans.md) · [完整架构说明](Development.md) · [交接给其他开发者或 Agent](../AGENTS.md)

## 换一台 Mac

先按[安装教程](Guide.zh-Hans.md)克隆完整仓库。保留相同的签名团队和应用标识即可更新原来的手机应用。不要把自己的 Team ID、设备编号或证书交给下一个开发者。新开发者需要用自己的配置。

工程按功能分目录。通常只改一处 SwiftUI 页面就能预览样式。要改变数据含义时，先确认数据写到哪里。

| 你要改什么 | 优先阅读 |
| --- | --- |
| 首页、设置、语言顺序 | `Quattro/App/QuattroApp.swift` 和 `Library.swift` |
| 词卡大字、语言页签和例句 | `Quattro/Dictionary/ResultView.swift` |
| 义项、分类规则 | `Quattro/Dictionary/Lexicon.swift` 和 `Tools/topics.py` |
| 变位、人称和时态 | `Quattro/Verbs/VerbData.swift`、`VerbView.swift` |
| 收藏弹窗、文件夹和时间轴 | `Quattro/Journal/` 和 `Quattro/App/Library.swift` |
| 新闻源、摘要与点词 | `Quattro/Daily/NewsFeed.swift`、`ReadingMaterial.swift`、`ShortRead.swift` 和 `ReadingText.swift` |
| AI 提示词、对话记忆 | `Quattro/Practice/` 和 `Quattro/Journal/Journal.swift` |
| 模型切换、每日用量、密钥 | `Quattro/Practice/ChatAPI.swift`、`ChatModel.swift`、`ModelPicker.swift` 和 `ChatSettings.swift`。只用模拟凭据跑自动测试。 |
| 四语界面文案 | `Quattro/Interface.json`，中文为键，值依次是英、意、西三种语言 |
| 离线数据更新 | [数据重建指南](../Data/README.md)，普通功能迭代无需重建 |

## 做一次小改动

以修改变位词卡为例。先在仓库根目录确认当前状态，再从主分支创建工作分支。若有尚未提交的工作，先整理并保留。

```sh
git status -sb
git switch main
git pull --ff-only
git switch -c codex/verb-card
```

编辑词卡后在 Xcode 选择模拟器，按 **⌘R**。查 `quiero`、`fui`、`sono`、`went`，再查同形名词 `cita`。核对显示的原形、人称以及收藏的原始词形。检查深层逻辑和界面可使用以下命令，模拟器名称按实际安装情况替换。

```sh
bash Scripts/check.sh
xcrun simctl list devices available
SIMULATOR="iPhone 17" bash Scripts/test-ui.sh Verb VerbAmbiguity VerbLanguages EnglishVerb
```

去掉最后四个测试名可以运行整组重点界面检查。要在真机上验证，直接选择已经配对的 iPhone 并按 **⌘R**。确认旧收藏、保留期内的查询记录和对话仍在。模型对话、语音和离线翻译包需要真机单独检查。

## 把修改传回 GitHub

建议按一次功能改动提交。下面仅以词卡为例，把文件名换成实际改过的文件。先确认提交范围中没有本地配置、个人数据、打包产物和截图里的私人信息。

```sh
git status --short
git add Quattro/Dictionary/ResultView.swift
git diff --cached --check
git diff --cached
git commit -m "Clarify the verb form on the word card"
git push -u origin HEAD
```

使用有写权限的 GitHub 账号登录。仓库主页点 **Compare & pull request**，确认目标是 `main`。核对修改和测试结果，合并后在本地切回主分支并执行 `git pull --ff-only`。朋友可先 Fork 到自己的账号，再从自己的仓库发起合并请求。

发布新版本时同步修改工程中的两个版本配置，更新 `CHANGELOG.md` 和对应截图。给通过验证的提交打新的版本标签。通过 GitHub Releases 提供版本说明和源码压缩包。公开下载者需要在自己的 Mac 上签名。

## 给下一位开发者的起点

可以把下段话连同仓库链接交给下一位开发者。

> 请先读根目录里的 AGENTS.md、CHANGELOG.md 和 Docs/Development.md，再看与你要修改的功能相对应的目录。先保留现有更改和本机签名配置。应用以离线词典和端侧 AI 为主。需要改存储时兼容旧收藏与对话，修改后运行相关测试并总结实际验证范围。
