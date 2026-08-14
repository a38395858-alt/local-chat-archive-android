# 本地聊记

一个使用 Flutter 编写的安卓离线聊天记录查看器。目前交付的是可交互界面版，使用应用内置演示记录，不包含登录、发送消息或联网 IM。

## 已实现

- 微信式四栏主框架
- 会话列表、未读数、置顶和免打扰视觉状态
- 只读聊天详情
- 文本、图片、语音、文件和系统消息展示
- 全局搜索和会话内搜索
- 联系人、发现、我的页面
- 媒体详情和归档信息占位交互
- Widget 测试

## 本地运行

```powershell
flutter pub get
flutter test
flutter run
```

生成 release APK：

```powershell
flutter build apk --release
```

输出位置：`build/app/outputs/flutter-apk/app-release.apk`

## 一键运行测试环境

项目已配置隔离的 Android 35 模拟器。启动并自动安装 APK：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-test-env.ps1
```

关闭模拟器：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\stop-test-env.ps1
```

## 当前限制

- 数据来自内置演示记录，尚未接入 ZIP/JSON/NDJSON 文件导入。
- 图片、语音和文件为界面状态，尚未关联真实媒体文件。
- 本项目是独立的离线查看工具，非腾讯官方产品。
