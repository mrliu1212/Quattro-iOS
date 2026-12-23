# Quattro 四语词典

[项目首页](../README.md) · [English setup](Install.md) · [开发与迭代](Maintenance.zh-Hans.md) · [版本记录](../CHANGELOG.md)

用中文、英语、意大利语或西班牙语查一个词，另外三种语言各有一个页签。日常查词、已收录的例句和动词变位都能离线用。你可以从一段新闻进入词卡，再把这个词连同用法存进词迹。

| 查动词 | 双语阅读 | 词迹 |
|:---:|:---:|:---:|
| <img src="Images/VerbCard.png" width="240" alt="quiero 对应的原形和人称"> | <img src="Images/Bilingual.png" width="240" alt="双语体育短文示例"> | <img src="Images/Journal.png" width="240" alt="收藏日历"> |

## 第一次下载

准备一台能运行 Xcode 26 或更新版本的 Mac。iPhone 需要 iOS 18 或更高版本。下载的是完整 Xcode 工程，需要在 Mac 上构建后安装。

- **只想试用**　[下载 ZIP](https://github.com/mrliu1212/Quattro-iOS/archive/refs/heads/main.zip)，解压后打开 `Quattro.xcodeproj`。保留相邻目录，项目要用里面的词库、配置和图片。
- **准备持续修改**　打开终端，依次执行下面三行。以后可直接通过 Git 拉取更新。

```sh
git clone https://github.com/mrliu1212/Quattro-iOS.git
cd Quattro-iOS
open Quattro.xcodeproj
```

在 Xcode 顶部选择 **Quattro** 和任意已安装的 iPhone 模拟器，按 **⌘R**。第一次运行会自动解压并校验三套词库，不需要注册应用账号、填写 API Key 或运行 Python。用 `quiero` 试一下，能看到 `querer` 和对应人称就可以开始体验。

## 安装到自己的 iPhone

1. 在 **Xcode → Settings → Accounts** 登录 Apple 账号。个人测试可选择免费的 Personal Team。[Apple 账号说明](https://developer.apple.com/help/account/basics/about-your-developer-account/)
2. 连接并解锁手机，按提示信任电脑，等待 Xcode 和手机配对。如系统要求，在 iPhone 的 **设置 → 隐私与安全性 → 开发者模式** 开启后按提示重启并确认。[开发者模式说明](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
3. 在 Xcode 左侧点蓝色工程图标，选择 **TARGETS → Quattro → Signing & Capabilities**。勾选 **Automatically manage signing**，选择自己的 Team。第一次安装时给 Bundle Identifier 填写唯一的值，例如 `com.yourhandle.quattro`，将中间部分替换成自己的英文标识。Debug 和 Release 保持一致。
4. 将顶部运行设备从模拟器切成自己的 iPhone，按 **⌘R**。第一次构建可能需要一些时间。如果系统提示尚未信任开发者，在 **设置 → 通用 → VPN 与设备管理** 核对并信任你自己的签名。[Xcode 运行说明](https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device)
5. 打开 Quattro 的 **设置 → 离线资源**。联网时检查系统翻译、听写与朗读资源，按需要准备语言包。断网后可再试 `quiero`、`capisco` 和 `went`。模型能力以真机为准。

**续签和更新**　免费 Personal Team 的描述文件有效期为七天。到期时用同一账号、团队和 Bundle ID 在 Xcode 重新运行。请保留手机上的 App，卸载可能清掉收藏和聊天记录。朋友在各自的 Mac 上用自己的账号签名。[Apple 免费签名限制](https://developer.apple.com/help/account/basics/about-your-developer-account/)

**经常更新项目时**　可以用下面的文件代替第 3 步中对工程的修改。在项目根目录执行命令，按文件中的注释填写自己的唯一标识和 Team ID，去掉示例里 Team 设置前的 `//`。此文件不会上传。原先已有安装的用户要复用原来的两个值。

```sh
cp -n Config/Local.xcconfig.example Config/Local.xcconfig
open -e Config/Local.xcconfig
```

以后从 Git 拉取时先用 `git status` 确认没有未保存的修改，再运行 `git pull --ff-only` 并按 **⌘R**。如果一直用 ZIP 更新，把新版本解压到新目录，复用同一份本地配置即可。

## 从一个词开始

**先设置三个语言选项。** 界面语言决定按钮和说明的语言，拖动语言顺序决定查词页签的优先级，**每日一句 → 原句语言** 决定日常学习和 AI 对练默认用哪种语言。它们可以分别设置。

1. 搜索 `cita`，切到英语页签，查看约会、预约等不同含义。展开某个义项的例句，原句用西语，下面是英文翻译。点击译词可反向查询。自动识别不准时点标题下方的语言切换。
2. 搜索 `quiero`。大字是原形 `querer`，下方保留 `quiero` 和“现在时 · 第一人称单数”。点变位卡会定位到对应时态和人称。横滑切换时态，颜色标出变形的字母。`fui` 可能来自 `ir` 或 `ser`，`sono` 可能对应 `io` 或 `loro`。分词不标人称。
3. 词卡、变位表和具体例句都能进入练习。可编辑预填问题，再发送。学习语言若是西语，用中文提问时会尝试先给西语示范，再用中文解释。聊天记录存在手机上，折叠后仍能参与后续对话。模型只参考有限的近期上下文。

## 聊天、模型和历史记录

| 选择学习语言 | 回答中查词或收藏 | 最近查询 |
|:---:|:---:|:---:|
| <img src="Images/StartChat.png" width="235" alt="聊天页的学习语言与示例提问"> | <img src="Images/ChatAnswer.png" width="235" alt="用模拟回复演示西语回答和中文解释"> | <img src="Images/RecentSearch.png" width="235" alt="按最近三天、七天、三十天筛选查询记录"> |

图中对话、用量和历史记录均为模拟数据。

- 打开查词旁的 **聊天**。学习语言默认跟随每日一句，可点左上角临时切换。选择 Español，输入「今天天气怎么样怎么说？」。回答会优先给出西语表达，再用提问语言解释。继续问「那明天呢？」可以承接上文。
- 点回答中的单词打开词卡，长按拖动选择短语，点放大镜查词或点书签收藏。每句下方也能朗读、查整句或加入词迹。直接收藏整句会保留标点，单句回答还会附上当次解释。点「完成」回到聊天。

### 选择模型和查看用量

<img src="Images/DailyUsage.png" width="268" alt="模型选择面板显示每款模型的今日用量和预计剩余额度">

- **默认模型** 在 **设置 → 聊天与问 AI** 中更改。初始选择为 **Auto**，已启用 Groq 时优先 GPT-OSS 120B，只启用 OpenRouter 时走免费路由，没有密钥时用 Apple 本机模型。还可以手动选 Qwen 3.8 27B 预览版或 GPT-OSS 20B。
- **只切换一次** 时，点输入框上方的模型按钮。收到回答后恢复默认。聊天、词卡、变位和每日一句都用同一套规则。模型受限、断网或回答不可用时，会直接尝试本机 AI。两边均无法生成时可重试。离线词典示例会标注来源。
- **连接云端** 时，在设置中选择 [Groq](https://console.groq.com/keys) 或 [OpenRouter](https://openrouter.ai/settings/keys)，填写个人密钥并确认共享范围。请使用 Groq 免费计划，付费账号可能计费，应用无法核实账号套餐。密钥分别保存在本机钥匙串。2.4 版的 OpenRouter 密钥需要确认后才能继续使用。
- **上下文** 随对话保留。比如在同一窗口先问「今天天气怎么样怎么说？」，换模型再问「那明天呢？」，模型能看到刚才的问答。云端请求包含当前问题、学习材料和近期问答，包括本机、其他模型及折叠记录。OpenRouter 还会将请求交给实际运行模型的服务商。每次最多带入最近 12 轮，长消息会截短。词卡、阅读和普通聊天的记录分开保存。选择本机 AI 时，这一轮不会发往云端。
- **查看用量** 时，点模型按钮即可看到本机今天累计使用的 tokens。Groq 按[免费方案](https://console.groq.com/docs/rate-limits)每款模型每日 20 万 tokens 减去本机用量估算。剩余请求数取最近一次服务商响应。OpenRouter 按[免费计划](https://openrouter.ai/pricing)每天 50 次估算剩余请求。手机午夜重置估算值，其他设备用量和服务商的重置时间可能导致偏差。Apple 本机模型没有云端日额度。
- 点查词页右上角的时钟。历史保留含今天在内的 30 个自然日和最近 100 个不同词条。相同语言的同一个词合并为一行。切换 3、7、30 天会重算次数，输入关键词可以筛选。左滑删除会移除这个词在所有时段的查询时间和次数，收藏和聊天仍保留。首次升级会清理超出范围的查询记录。


## 从短文进入词卡

在 **设置 → 每日一句 → 我的兴趣** 选择足球、音乐等主题。启用新闻后，首页从当天抽到的兴趣获取公开 RSS 摘要。当天没有合适的文章或无法联网时使用有标记的离线练习。题目和示例对话是学习材料，报道内容请看来源链接。

点 **查看拆解**，在短文右上角选译文语言，点 **逐句翻译**。句子无法可靠对应时显示整段对照。点一个词直接查询，或长按拖动选区查短语。查词旁的 **×** 取消选区。重点词汇和实用句型可以单独查询。对话示例里 A 是开场，B 示范如何接话。

## 收藏、整理与删除

| 选择分类 | 确认删除 | 按时间回顾 |
|:---:|:---:|:---:|
| <img src="Images/NewFolder.png" width="230" alt="叉子同时归到餐具和 Kitchen"> | <img src="Images/DeleteFolder.png" width="230" alt="删除文件夹确认框"> | <img src="Images/StreamDay.png" width="230" alt="滚动列表时高亮日期"> |

- 搜 `fork`，点书签。系统推荐「物品与材料」和「餐具」。你可以取消其中一项、新建 Kitchen 文件夹，再点「收藏」。点实心书签可调整分类或单独移除收藏。
- 在 **词迹 → 日历** 上滑回看旧收藏。日历会跟随最上方的词切换日期。点有彩点的日期可跳回当天。点查询次数看时间明细。没有保存时间的旧词保留在列表底部。
- 在 **词迹 → 主题** 长按分类选「删除」，或者点「管理」再点分类。确认框显示名称和收藏数量。取消不会更改任何记录。确认删除自建文件夹会解除关联，保留原词、查询记录和其他分类。没有剩余分类的词通常会进「其他」，也一直能从日历找到。
- 删除内置主题后，它也会从推荐列表中消失。点主题页右上角的回转箭头可以恢复。自建文件夹删除后需要重新创建并选词。
- 首页的推荐词优先参考当前学习语言、查询次数和最近查询时间，再随机抽取三项。

## 离线边界

内置词库的覆盖因语言和义项不同而异。首次下载系统资源和获取实时新闻需要网络。离线自由对话需要支持 Apple 智能、已启用并下载模型的 iOS 26 或更新设备。没有模型时，词典、已有例句、变位、内置短文和收藏仍然可用。截图使用模拟器样本。当前版本不提供跨设备同步。
