# Pictools 1.2.1 (5) — 2026-11-16

本次先按日常流程打包上传；用户补充要求后，补齐 Duo 商店截图，并于 2026-11-16 02:16（北京时间）提交 iOS 审核。Google Play 已由用户手动提交。初次构建 4 上传后，复核触控边界发现需要保留图片边缘内完整的 48 点命中范围；补充修复和回归测试后，最终发布使用构建 5。构建 4 的后台记录保留在 `release-validation/1.2.1/build-4/`。功能包括裁剪手势修复、精确裁剪展开后切换尺寸模式的灰屏修复、启用 Xcode 27.2 下的 Duo reserved-regions 桥接，应用品牌统一为 Pictools。

英文名称最初尝试 `Pictools: Image Toolbox`，Apple 因名称已被其他账号占用而拒绝。用户确认改为 `Pictools: Photo Toolbox` 后，两端均成功保存。其余五种语言保持对应的图片工具箱名称。法国区移除冒号前空格，满足 30 字符上限。此次通过 API 精确更新名称与版本说明，保留后台其他描述和素材。

## 产物与备份

- iOS IPA：`build/releases/ios/1.2.1+5/pictools.ipa`，SHA-256 `7aef14db6c70b348047d2126e8239ab59f224389b3712e84021c2dbb518ce032`。
- Android AAB：`build/releases/android/1.2.1+5/app-release.aab`，SHA-256 `703e9ae2b339c56ba7aaac23381380ba0ecd89137fac1a2cb103aabe39edca64`。
- 独立备份：`/Users/elon/Documents/releases/Pictools/1.2.1+5/`，含 IPA、AAB、两端 Dart 混淆符号、R8 mapping 和完整 Runner.xcarchive/dSYM。
- iOS 使用 iPhoneOS 27.2 SDK；部署下限保持 iOS 15.0。

## 商店状态

- Google Play：1.2.1 / versionCode 5 已保存至 production draft；替换本次中间构建 4，保留现有 completed 版本 2。六语言名称、更新说明已回读核对；英文使用 Photo Toolbox。最初构建 4 已替换此前未提审的 1.2.0 / 3 草稿。
- App Store Connect：1.2.1 / build 5 已上传并处理完成，关联准确构建；API 最终状态为 WAITING_FOR_REVIEW，release type 为 MANUAL（审核通过后手动发布）。六语言名称和更新说明已回读核对。
- iOS 已执行 `ios submit` 并回读确认等待审核；Google Play 提审由用户手动完成。均不等同于已通过审核或已上线。

上传阶段的 API 回读记录见 `release-validation/1.2.1/store-verification.json`；iOS 最终提审状态以 `release-validation/1.2.1/apple-submission.json` 为准。Google 草稿记录为用户手动提交前的历史快照。

## 验证

见 [1.2.1 QA](../design-system/qa/1.2.1/REVIEW.md)。112 项 Flutter 测试、静态分析、43 项 Fastlane 测试、Android 15 与 iOS 26.5 原生集成测试均通过。iPhone Duo / iOS 27.2 专用运行时 24B91016s 的原生回归也已通过，确认 reserved-regions 桥接启用，当前视图为 466×678。九个原生页面/状态截图测试通过，裁剪、尺寸和导出截图检查通过。原生验证限默认姿态；折叠/旋转的多种几何由 widget 布局测试覆盖。

## 构建环境修复

- Xcode 27.2 不再接受 Pods 的 iOS 13 部署设置；Podfile 将较低的 pod target 提升到应用已有的 iOS 15 下限。
- Fastlane 调用 Flutter 构建时使用 `Bundler.with_unbundled_env`，避免单独安装的 CocoaPods 被强制加载到不包含它的 Fastlane bundle 中。
- Duo 编译开关不再使用 `sdk=iphoneos27.1*` 等精确小版本条件；发布需 Xcode 27.1+，运行时代码仍用 `#available(iOS 27.1, *)` 保护。


## Duo 商店截图与提审补充

此前只完成 Duo 原生 QA 截图，未上传商店，这是本次补齐的遗漏。已从 iPhone Duo 外屏原生模拟器重新采集六语言界面，制作每种语言 8 张、共 48 张 1398×2034 RGB PNG，上传到 1.2.1 的 `APP_IPHONE_DUO`。全部 COMPLETE；回读核对了顺序与 MD5，并验证普通 iPhone、iPad 图片 ID 和内容保持原样。完整记录见 `apple-screenshots-before.json`、`apple-screenshots-after.json` 和 `duo-checksums-verification.txt`。

素材位于 `docs/store-assets/2026-11-16/`，独立备份在 `/Users/elon/Documents/releases/Pictools/1.2.1+5/store-assets/iphone-duo/`。48 张成品检查 0 fail / 0 warn；截图配置回归后 Fastlane 44 测试、212 断言通过；Apple 提审 precheck 全部通过。

Google 的 API production draft 不会自动出现在发布概览的待送审列表，需在控制台完成“预览并确认 → 保存”。用户发现后自行完成提审，本次随后仅操作 iOS。已把这一区别补入发布文档。
