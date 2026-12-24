# PC 近期功能：手机端同步建议

核对范围：本地 PC main 在 2026-12-14 至 12-23 的提交，截至 `4a0ba6ee`；手机 main `e00783c`；Core master `fa6103e1`。以下按手机真实联网入口判断，未做部署或多设备实测。优先级是排期建议。

| 顺序 | PC 变化 | 手机现状与建议 | 验收场景 |
|---|---|---|---|
| 1 · 修复 | 登录、短信验证和找回密码（`889a142a`） | 手机能密码登录、注册发码，但未找到风控挑战处理。找回密码页只能填码，未调用 Core 的 `/client/auth/reset-password-code/send`，提交也未带该次发码的 sendToken。先接发码、凭证和服务端冷却，再补受挑战的密码登录和发码流程。短信登录可单独排。 | 用手机独立完成找回、重新登录；触发挑战后可完成或取消；冷却中不重复发送。 |
| 2 · 修复 | 订单评价、匿名署名（`76a5a9f2`、`274b002a`） | “结束服务并评价”已提交单人分数或逐成员评分；另一个“验收并评价／补评”入口只发 answers 和文字，不发 Core 校验的 score 或 memberReviews，且固定 anonymous=false。两条路径应共享评分、匿名选择与标签；公开状态由服务端处理。 | 分别用旧单人单、多人单走结束评价和允许补评的状态；匿名时公开页不出现昵称，署名时显示服务端作者名。 |
| 3 · 同步 | 指定下单不可用原因（`0307f319`） | 手机已有即时／预约和候选筛选，但模型把状态压成在线、忙碌、离线。补实名单中具体哪位暂停接单、离线或无该档期；游戏中但开放接单不能仅因游戏状态被拦。普通入口可换人或改时间，固定陪玩入口改时间。 | 多人中仅一人状态改变：点出该人，保留其余选择及需求，重新报价。 |
| 4 · 同步 | 已读按实际看到的消息推进（`0307f319`） | 手机已有服务端已读回执和串行队列，但文字会话加载和合并新消息时取整个已加载列表的最大序号，未以实际可见消息为上限。沿用现有回执，补前台、当前页面和可见位置判断。 | 同账号两端登录；手机停在旧消息、被其他页覆盖或退后台，PC 发来的新消息不提前消掉未读；滚动看到后两端一致。 |
| 5 · 同步 | 关注陪玩、收藏服务、公开评价（`159d2d77`、`0307f319`） | 手机收藏表情和偏好游戏是其他功能，未见玩家关系接口接入。先做陪玩主页关注、服务页收藏、“我的关注／收藏”列表及公开评价；粉丝明细、回关和好友档案粉丝数可后补。服务失效允许移除，再次购买须重新选规格和取价。 | 在 PC 收藏或关注，手机可找到和取消；换号不沿用上一账号的个人列表。公开评价按服务端作者和可见范围展示。 |
| 6 · 分期 | 好友、群聊及履约房同行邀请（`4201cedd` 等） | 手机有私聊／群聊筛选，但群聊筛选目前只拉履约和试音两类；没找到好友申请或房间邀请处理接口。若 PC 已开放同行，先让手机受邀人看到、接受或拒绝，支持撤回、过期刷新。再做好友申请、选人、发起和撤回邀请，最后评估独立建群。 | PC 邀手机账号：仅打开邀请不消角标；接受才占名额，不自动连麦；同行无订单金额和履约操作。撤回后手机不能加入。 |
| 按角色排期 | 分时推单、组队抢单、接单及履约角标、收入分项（`0e649bd2`、`375fd124` 等） | 手机陪玩工作区联网时只显示个人页，抢单、履约和收入页面在演示分支。若要支持手机值班，先接真实值班状态、机会列表、接拒单和权限，再让角标与同一账号的可操作订单一致。 | PC 已抢或拒绝的单，手机刷新后不可重复处理；角标与实际列表一致。 |

**已有基础，按场景回归：** 房间赠礼已有待确认命令、原请求查询与重试；试音和履约会话已有历史只读及消息可见区间模型。用断网赠礼、离开试音房后出现新消息、敏感词被拒后修改再发等场景验证，不按全新模块排期。PC 的窗口关闭询问、系统托盘、跨窗通信和启动参数无需移植。

**源码核对入口**

- 账号：[手机认证仓库](../lib/features/auth/auth_repository.dart)、[找回密码页](../lib/screens/reset_password_screen.dart)、[PC 账号契约](../../playmate-core-pc-client/docs/account-session-contract.md)。
- 评价：[手机两个提交方法](../lib/features/orders/order_repository.dart)、[Core 评分校验](../../playmate-core/src/main/java/com/playmate/core/service/order/support/OrderMemberReviewSupport.java)、[Core 署名处理](../../playmate-core/src/main/java/com/playmate/core/service/client/PlaymateReviewService.java)。
- 下单：[手机目录映射](../lib/features/discovery/catalog_mappers.dart)、[手机结算页](../lib/screens/published_service_checkout.dart)、[PC 指定规则](../../playmate-core-pc-client/docs/service-checkout-contract.md)。
- 关注与收藏：[Core 关系接口](../../playmate-core/src/main/java/com/playmate/core/controller/client/PlayerRelationController.java)、[PC 关系与评价契约](../../playmate-core-pc-client/docs/backend-api-protocol.md#玩家关系与服务评价)。
- 沟通：[手机文字会话](../lib/screens/room_text_chat_screen.dart)、[手机会话列表](../lib/widgets/messages/conversation_list_pane.dart)、[PC 好友及邀请契约](../../playmate-core-pc-client/docs/backend-api-protocol-social-friends.md)。
- 角色与已有能力：[手机陪玩工作区](../lib/screens/companion_workspace_shell.dart)、[房间赠礼](../lib/widgets/chat/room_gift_sheet.dart)、[消息可见区间](../lib/features/orders/room_models.dart)。
