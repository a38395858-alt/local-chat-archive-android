import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_chat_archive/src/app.dart';

void main() {
  testWidgets('首页会话列表固定且禁止上下拖动', (tester) async {
    await tester.pumpWidget(const LocalChatArchiveApp());

    final list = tester.widget<ListView>(
      find.byKey(const Key('fixed_conversation_list')),
    );
    expect(list.physics, isA<NeverScrollableScrollPhysics>());

    final before = tester.getTopLeft(find.text('文件传输助手')).dy;
    await tester.drag(
      find.byKey(const Key('fixed_conversation_list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('文件传输助手')).dy, before);
  });

  testWidgets('主界面只允许第一条会话进入详情', (tester) async {
    await tester.pumpWidget(const LocalChatArchiveApp());

    expect(find.text('微信'), findsOneWidget);
    expect(find.text('失业者联合国理事会'), findsOneWidget);
    expect(find.text('文件传输助手'), findsOneWidget);

    await tester.tap(find.text('失业者联合国理事会'));
    await tester.pumpAndSettle();
    expect(find.text('微信'), findsOneWidget);
    expect(find.byKey(const Key('wechat_chat_toolbar')), findsNothing);

    await tester.tap(find.text('琉璃兔(@_@)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('琉璃兔(@_@)'), findsOneWidget);
    expect(find.byKey(const Key('wechat_chat_toolbar')), findsOneWidget);
    final messageList = tester.widget<ListView>(
      find.byKey(const Key('clamped_chat_message_list')),
    );
    expect(messageList.physics, isA<ClampingScrollPhysics>());
    expect(find.text('帮我整理一下这段历史聊天里的待办事项。'), findsOneWidget);
    expect(find.textContaining('AI 内容'), findsNothing);
  });

  testWidgets('底部导航为固定展示且不切换页面', (tester) async {
    await tester.pumpWidget(const LocalChatArchiveApp());
    await tester.tap(find.text('通讯录'));
    await tester.pumpAndSettle();

    expect(find.text('微信'), findsOneWidget);
    expect(find.text('失业者联合国理事会'), findsOneWidget);
    expect(find.text('群聊'), findsNothing);
  });

  testWidgets('我页面提供本地聊天记录导入入口', (tester) async {
    await tester.pumpWidget(const LocalChatArchiveApp());
    await tester.tap(find.text('我'));
    await tester.pumpAndSettle();

    expect(find.text('导入聊天记录'), findsOneWidget);
    expect(find.text('导出格式模板'), findsOneWidget);
    expect(find.text('本地记录'), findsOneWidget);
    expect(find.text('导入格式说明'), findsOneWidget);
    expect(find.text('远程管理配置'), findsOneWidget);
    expect(find.text('立即同步远程记录'), findsOneWidget);
  });
}
