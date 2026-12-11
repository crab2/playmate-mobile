# 起源电竞 Flutter 应用

面向玩家与陪玩的 Flutter 移动工具。发现、预约、订单及个人账户沿用现有 APP 的深色界面，业务接口对照 playmate-core 和桌面客户端。

## 已实现

- 玩家端四个主导航为首页、找陪玩、订单、我的。首页的客服、全部服务和全部陪玩分别直达对应子页。
- 找陪玩支持三条路径。客服页可发起或继续文字接待、刷新消息、打开推荐服务。服务页按项目选择规格与人选。陪玩页支持按擅长游戏、在线状态和关键词筛选，可从列表或主页与当前陪玩私聊。主页展示本周和下周档期、个人介绍与上架服务，选定服务后按这位陪玩的规格报价预约。
- 我的页头展示本人资料和编辑入口，支持修改昵称、性别、城市与简介。下方依次展示会员等级与成长进度、账户余额和已购会员卡。账户记录单独进入查看。身份入口展示实名认证与陪玩审核状态，通过审核后可切换到陪玩工作区。
- 服务目录支持游戏和服务类型筛选、搜索与排序。已发布服务支持多维规格、数量与加价、预约、系统匹配、试音及多人指定。租户可开启自定义整单价。详见[服务下单流程](docs/service-checkout.md)。
- 陪玩搜索与状态筛选、订单状态筛选
- 服务详情、规格/陪玩/档期选择与需求表单
- 订单详情、报价确认、余额支付与拉卡拉充值
- 消息中心、实名认证、账户记录、购买撤销、售后支持
- 钻石余额、支付状态和未读消息的跨页面本地状态联动
- Android、iOS、Web 与 Windows 工程

## 运行

```powershell
flutter pub get
flutter run
```

选择 Web 设备运行：

```powershell
flutter run -d chrome
```

App 从首页、「我的 → 账户余额」及订单余额支付页进入充值，复用 PC 端的 `/client/payment/recharge` 接口。玩家选择金额和支付方式后，App 打开拉卡拉 HTTPS 收银台。回到 App 会按原支付尝试查询，服务端确认入账后刷新余额。重试创建时沿用原请求号，重开 App 时也可以继续查询原单。历史扫码订单可在 PC 端继续付款，App 提供查单和取消入口。

## GitHub Actions 打包

推送到 `main` 时自动运行 **Build mobile apps**，也可以在仓库的 **Actions → Build mobile apps → Run workflow** 手动启动。构建完成后在该次运行的 **Artifacts** 下载：

| 产物 | 用途 |
| --- | --- |
| `android-test` | 解压后安装 `playmate-test.apk`。每台 CI 运行器的测试密钥可能不同，覆盖安装失败时需要先卸载旧测试包。 |
| `playmate-ios-unsigned.ipa` | 无 Apple 签名配置时直接下载的 IPA，签名后可安装到 iPhone。 |
| `ios-unsigned-xcarchive` | 解压得到 Xcode 设备归档。 |
| `android-release` | 配置 Android 签名后生成正式签名的 APK 与 AAB。 |
| `playmate-ios-signed.ipa` | 配置 Apple 签名后直接下载的 IPA，使用与描述文件匹配的方式分发。 |

### 从 GitLab 工作目录发布

在 VS Code 提交到 `main` 后，打开命令面板，选择 **Tasks: Run Task → 推送 GitLab 和 GitHub**。任务把本地提交推到 GitLab 的 `main`，再把本次提交的公开 App 文件发布到 GitHub 的 `main`。公开文件没有变化时，可以在 Actions 页面手动重新构建。

### 配置签名

在仓库 **Settings → Secrets and variables → Actions** 中添加对应平台的 Secrets。Base64 值使用单行编码。

- **Android** 使用 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`。当前应用 ID 为 `com.example.origin_club`。上传 Google Play 前，请确认应用 ID 与商店应用匹配。
- **iOS** 使用 `IOS_CERTIFICATE_BASE64`（包含私钥的 `.p12`）、`IOS_CERTIFICATE_PASSWORD` 和 `IOS_PROVISIONING_PROFILE_BASE64`（`.mobileprovision`）。描述文件须匹配 Bundle ID `com.crab2.playmatemobile`。仓库变量 `IOS_EXPORT_METHOD` 默认为 `release-testing`，使用 Apple Distribution 证书和已登记设备的 Ad Hoc 描述文件。TestFlight 使用 `app-store-connect` 和配套描述文件，调试签名使用 `debugging` 和 Apple Development 证书。

### 上传 TestFlight

用 `IOS_EXPORT_METHOD=app-store-connect` 和对应的描述文件运行 **Build mobile apps**。构建成功后，在 **Actions → Upload to TestFlight → Run workflow** 填入刚才的运行 ID（运行页网址末尾的数字）和 **App 信息**页上的数字 Apple ID。上传使用仓库 Secrets `ASC_KEY_ID`、`ASC_ISSUER_ID` 和 `ASC_PRIVATE_KEY`。

### 更新标志

几何标志由 `tools/generate_brand_icons.py` 定义。安装 Pillow 后运行 `python tools/generate_brand_icons.py`，同一图形会同步导出到 Flutter、Android、iOS、Web 和 Windows。

## 校验

```powershell
flutter analyze
flutter test
flutter build web
```

在 VS Code 中打开 `lib/main.dart`，Flutter Widget Preview 的「玩家端首页（手机测试环境）」与手机 App 共用启动入口、接口和租户配置。预览里可登录同一个账号查看订单和余额。

运行时默认连接测试环境 `https://pdev.storeteam.cn/api/`，租户编码 `CJZQ`。`flutter test` 仍使用无参 `ClubState()` 的本地 Mock，不会访问网络。

```powershell
flutter run --dart-define=API_BASE_URL=https://pdev.storeteam.cn/api/ --dart-define=TENANT_CODE=CJZQ
```

客服目录使用 `/client/cs-profile/page`。联系前读取 `/client/customer/reception/current`，同一客服继续原房间，无当前接待时按场景 2 发起咨询。待接期间可查看排队位置、取消等待，或在服务端允许时确认改选。接待命令和 HTTP 发消息携带 `X-Reception-Request-Version: 1`，改选和取消使用当前待接请求的 ID 与版本。文字会话可接收实时回复和手动刷新，点击推荐服务会重新读取规格与价格。客服语音和自定义下单卡由桌面客户端承接。

本人资料通过 `/client/account/user/me` 读取，编辑只向 `/client/account/user/update` 提交改动字段。等级与会员卡概览分别使用 `/client/membership/summary` 和 `/client/membership/home-overview`，全部会员卡使用 `/client/membership/fund-page` 分页读取。进入账户记录后才读取 `/client/account/wallet/flow-page`。各区域可独立重试。真实身份和审核进度来自本人账户接口，陪玩认证资料通过桌面端提交。陪玩工作区在联网模式下展示本人身份，接单、履约和收入请在桌面客户端查看。
