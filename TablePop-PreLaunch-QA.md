# TablePop 上线前全局测试报告

- 日期：2026-12-15
- 范围：全部 Swift 源码（约 2 万行，含 21 款单机 + 11 款通用联机 + 一夜恶魔局 + 黄金矿工）、构建配置、资源、StoreKit 配置、合规文件、本地化、联机 HTTP/Bonjour 实测
- 方式：只读审查 + 构建 + 现有测试 + 模拟器实机截图 + Playwright 网页玩家连模拟器真实房间 + 多语言切换实测
- 本轮**未修改任何工程源码**，只新增本报告文件

## 一、构建与自动化测试结果

| 项目 | 结果 |
|---|---|
| Debug 模拟器构建（iPhone 17 Pro Max） | BUILD SUCCEEDED，安装启动正常 |
| Release device 无签名构建（generic/platform=iOS） | BUILD SUCCEEDED，产物 `game.app` 68MB |
| Release 产物完整性 | AppIcon（CFBundleIconName=AppIcon，iPhone/iPad）、LaunchScreen.storyboardc、TablePopLaunch×3、40 个 wav、GoldMinerClassic.html、ui_translations.json、PrivacyInfo.xcprivacy 全部在包；`PartyClub.storekit` 未被误打进包 |
| `python3 -B Tests/LAN/run.py` | exit 0，70 PASS |
| `python3 -B Tests/Rules/audit.py` | exit 0（观察输出，非断言） |
| 模拟器运行期日志（40s） | 仅 1 条模拟器自身噪声 `nw_listener_socket_inbox SO_NECP_LISTENUUID failed`，无 App 级 error/fault |
| 法律网页 5 个 URL（privacy/terms/zh-privacy/zh-terms/根路径） | 全部 HTTP 200 |
| Bonjour 实测 | `_partyclub._tcp` 发现 `PartyClub-4944`，TXT：host/max/phase/code/ip/players/game/port 齐全 |
| 网页玩家实测 | host 本机 192.168.8.229:8088 与 127.0.0.1:8088 两浏览器加入成功，默认昵称不冲突，重连 token 生效 |

## 二、问题清单

### P0 发布阻断（必须先处理）

1. **工作区大量关键改动未提交，直接 Archive 会出事**
   - 分支 `universal-lan-v2`（HEAD `5b58d3c`），`git status` 共 83 项：35 个 modified（含 `project.pbxproj`、`Info.plist`、全部游戏引擎/视图），大量未跟踪资源目录：`game/Assets.xcassets/` 下的 `PlayerPortraits/`、`CrocBite/`、`HomeCovers/`、`GameTitles/title-en-*/title-zh-*`、`LaunchLogo`、`Onboarding/`、`Paywall/`，以及 `game/GameSounds/`、`game/Data/ui_translations.json`。
   - 风险：从 git HEAD 或 CI 构建会缺图、缺音效、缺翻译，pbxproj 引用的未跟踪目录会导致编译失败或上架图全空。
   - 根目录还有发布无关文件：3 个 `ScreenRecording_*.MP4`、`TablePop-Rule-Checks.zip`、`Tests/`、`Website/`、`上架图/` 等，不要 `git add .` 一把梭。
   - 动作：先整理 `.gitignore`（MP4 / zip / DerivedData / 上架图产物），再把 `game/` 下代码与资源分批提交。

2. **真实签名 Archive / TestFlight 尚未验证**
   - 本轮只做到 `CODE_SIGNING_ALLOWED=NO` 的 Release 构建，没有签名 Archive、没有上传。
   - 本机 SwiftUI 宏需要 `OTHER_SWIFT_FLAGS="-Xfrontend -disable-sandbox"` 才能编译，该参数只在命令行临时传入，不在工程里（属环境问题而非工程问题，但换机器/CI 需知道）。
   - 提审前必须：Xcode 正常 Archive（Team VAD222R4ZN，bundle `com.craosn.partyclub.game2026`）→ 验证包内无 StoreKit 本地测试配置 → 上传 App Store Connect。

### P1 高优先（提审前应修）

3. **六语本地化大面积缺失，非中英文界面约 64% 文案回落英文**
   - `game/Data/ui_translations.json` 只有 344 个 key（这 344 个本身 fr/de/ru/es/ja/ko 齐全）；但代码里无插值静态 `L10n.t(en, zh)` 共 **635 个 key，其中 406 个不在表里**，fr/de/ru/es/ja/ko 全部回退英文。
   - 缺译重灾区：`UniversalLANEngine.swift` 64、`UniversalLANRoomView.swift` 53、`OneNightLANGameView.swift` 46、`OneNightWerewolfEngine.swift` 44、`SharedGameComponents.swift` 43、`UniversalPartyRounds.swift` 30、`ImposterGameView.swift` 22、`GoldRushEngine.swift` 14、`CharadesGameView.swift` 13、`GoldRushGameView.swift` 9、`DrawingBoard.swift` 9。
   - 带插值的整句永远回退英文，且不会走 `translateDynamic`。实测日文付费墙底部：`3日間無料トライアル, then US$19.99 / 年. Cancel anytime in Settings.`（`SharedGameComponents.swift:1636-1647 purchaseTerms`）。法文联机房：大厅、投票页、你画我猜全英文（如 `Find the Imposter. A tie gets one revote.` / `Keep going until time runs out.`）。
   - 硬编码英文：`UniversalLANRoomView.swift:1365-1366` `Picker("Discussion")` + `Text("\(m) min")`，中文界面显示 `1 min / 2 min / 3 min`。
   - 备注：中文（zh / 繁中）与英文界面不受影响；问题只在另外 6 种语言。建议先把联机/卧底/一夜/付费墙这批高频界面补进 `ui_translations.json`，或暂时削减语言列表以免"支持 10 语"名不副实。

4. **付费墙默认显示「免费试用已开启」，用户尚未购买即呈"已激活"状态（误导 + 审核风险）**
   - `SharedGameComponents.swift:1295-1370 trialNotice`：`included = selectedPlan == plan`；`selectedPlan` 默认 `.yearly`（`:1038` 附近），年度商品带 3 天 introductory offer 且新用户符合资格（`StoreKitManager.introOfferBadge` 只在 `isEligibleForIntroOffer` 时返回文案）→ 首次打开付费墙即出现绿色对勾「免费试用已开启 / 随时可取消，试用期内不扣费 / 今日支付 $0.00 · 3 天免费试用」。
   - 与底部主按钮「免费开启试用 / TRY IT FOR FREE」自相矛盾；用户没有做任何确认就被告诉试用已开启。
   - 证据：`/tmp/tp_shots/03_paywall_s.png`、`21_ja_paywall_s.png`。
   - 建议：把 `included` 态文案改成「已包含 3 天免费试用 · 开启后前 3 天 $0.00」这类"套餐包含"语义，不要用"已开启"。

### P2 中

5. **26 个 spicy 题包在正式包里永远不可见**
   - `QuestionBank.swift` 有 26 个 `rating: .spicy` 的题包；`allowSpicyContent` 默认 `false`，只在 `AppStore.isPackVisible`（`AppStore.swift:169`）读取，全工程没有任何 UI 能打开它（`Tests/LAN/AppConsistencyChecks.py` 还专门断言设置页不能出现该开关）。
   - 影响：这些题包无入口、白占包体；付费墙 Pro 计数 126 也不含它们。请确认是"刻意下架保留"还是"忘了做入口"；如果确定不上，建议从 `allPacks` 移除。

6. **联机房对"掉线"的判定窗口只有 6 秒，影响开始游戏按钮**
   - `UniversalLANPlayer.isOnline`（`UniversalLANEngine.swift:38`）：非房主 `now - lastSeen <= 6.0`；`canStartMatch` 要求 `!hasOfflinePlayers`。
   - 现象：只要有一名网页/手机玩家锁屏或切到后台超过 6 秒，房主大厅按钮就变成「等待掉线玩家重连」且无法开局；对方切回来轮询恢复后按钮才恢复（网页 450ms、原生 700ms 轮询）。原生/网页在后台被系统挂起时必然触发。
   - 不算崩溃级 bug，但派对场景里很常见（有人回消息、锁屏），建议放宽到 15–20 秒，或在 UI 上明确说明"对方回来即可开始"。

### P3 低 / 清理建议

7. **`CFBundleName = game`**（Release Info.plist）。主屏显示名靠 `CFBundleDisplayName = TablePop`，桌面/权限弹窗正常；但 `CFBundleName` 仍为 target 名 `game`，部分系统上下文与崩溃报告会显示 "game"。建议 `PRODUCT_NAME` 或 `INFOPLIST_KEY_CFBundleName = TablePop`。

8. **Bundle ID 仍是 `com.craosn.partyclub.game2026`**，与品牌 TablePop 不一致；只要 App Store Connect 用同一 ID 就没问题，别在提审前改。

9. **两处死代码**：`LANPartyStage` 的 `spectrumClue / spectrumGuess / spectrumReveal`（`UniversalPartyRounds.swift:151`）及 `UniversalLANRoomView.swift:2943-2986`、网页端 `renderPartyRound` 对应分支永远不会被执行（`usesPartyRounds` 只有涂鸦接力为 true）。不影响运行，建议删除以免后续误判。

10. **网页客户端多余的 404 请求**：浏览器打开联机页会请求 `/favicon.ico`（`GoldRushEngine` 与 `UniversalLANEngine` 路由均未处理），控制台有 404；无功能影响，可加一条空响应。

11. **测试/规则文档与代码已不同步**（提审交接前建议更新）：
    - `TablePop-Solo-Rules.md` 仍把五指归零、你画我猜双人计分、平票并列展示、五秒挑战 Pass 文案、联机接力"写死三步"写成待改问题；实际代码里：五指是**整轮全员作答后**才结算（`NeverHaveIEverGameView.recordAnswer`，audit 里 17/18/19/20 只是循环没跑完当轮，非提前结束）、双人你画我猜已是团队分、平票已并列展示、文案已改「通过/失败」、联机接力已是 `max(3, 人数)` 步。
    - `Tests/TablePop-QA.md` 里"尚未修复"的条目同样需要按现状重写。

## 三、已核实无问题的规则（抽样+代码核对）

- 五指「有人归零即结束」：只在当轮最后一位作答后判定，整轮作答完整，结果不随座位变化（`NeverHaveIEverGameView.swift:344-363`）。
- 单机谁是卧底：平票 → 勾选并列者重投 → 重投再平卧底胜；双卧底先抓一人再投第二人；最后卧底猜词翻盘可用可关（`ImposterGameView.swift:804-860`）。
- 多数派/你宁愿/默契匹配/最可能/几秒挑战/真心话大冒险/烫手山芋/气球/鳄鱼拔牙/抽木条：回合轮转、平票处理、题包耗尽、freePlay 边界与源码一致；`PartyRules.matches` 平票 0 分已落地。
- 联机通用引擎：提交去重与锁定、非法选项校验、卧底私密词不泄露、你画我猜双人团队加分、接力按人数 N 步轮转并逐人换链（`relayChainIndex`）、涂鸦接力总结页不显示"全员 0 分并列第一"（`partyRound` 优先走完成态视图）。
- 一夜恶魔局：角色/底牌仅本人可见（result 前公开态不带角色，恶魔互认只给恶魔，DJ 黎明看终局、侦探偷牌后可见），推荐牌组 3–6 人 2 恶魔、7–10 人 3 恶魔，夜晚结算顺序 Demon→Cleric→Detective→Magician→King→DJ。
- 黄金矿工商店/重试/生命：买道具扣 `shop.balance`，过关带余额+原道具进入下一关，失败扣命重试回到本关起始余额与道具，命归零 `resetRun`。
- 合规：PrivacyInfo（UserDefaults CA92.1 + SystemBootTime 35F9.1，无追踪无采集）、`ITSAppUsesNonExemptEncryption=false`、本地网络 Bonjour 声明、麦克风/体感权限文案、App 图标无 alpha。

## 四、自动化覆盖不到、提审前必须人工验收

1. 签名 Archive → TestFlight 安装启动（含首次启动引导完整点击流程）。
2. StoreKit 沙盒：周/年/终身真实购买、3 天试用到期续订、取消订阅、恢复购买、家庭共享、退款/撤销后权限回收、非试用资格账号看不到试用文案。
3. 三台真机（2 原生 + 1 网页或 3 原生）：首次局域网权限弹窗 → 发现房间 → 扫码入房 → 鉴权失败/拒绝后重试 → 切 Wi-Fi/热点 → 灭屏回前台 → 房主退出/关房 → 12 人满员提示。
4. 体感（你演我猜上下倾斜）、鳄鱼拔牙物理、抽木条物理、音效与触感在真机上的实际体验；小屏机型、大字 Dynamic Type、横竖屏旋转（Info.plist 声明了 iPhone 横屏与 iPad 四方向，未实测）。
5. 网页端在真实手机 Safari / 微信内置浏览器 / Android Chrome 上的布局与后台恢复。
6. 真机日/法/德/俄/西/韩界面补测（本机模拟器已实测中文、日文、法文，结论见 P1-3）。

## 五、证据索引（本机 /tmp，重启会清）

- 截图：`/tmp/tp_shots/`（`03_paywall_s.png`、`04_settings_s.png`、`05_universalHost_s.png`、`06_oneNightHost_s.png`、`07_goldHost_s.png`、`08_goldSolo_s.png`、`13_gold_play_s.png`、`14_night_night_s.png`、`15_imp_vote_s.png`、`20_ja_home_s.png`、`21_ja_paywall_s.png`、`22_fr_paywall_s.png`、`retest_imp_s.png`、`retest_imp_draw_s.png`）
- 日志：`/tmp/tablepop_release_build.log`、`/tmp/tablepop_build.log`、`/tmp/tablepop_lan_test.log`
- 网页测试脚本与截图：`/tmp/tp_web/`
