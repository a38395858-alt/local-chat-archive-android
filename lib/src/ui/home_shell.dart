import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/chat_import_service.dart';
import '../data/mock_data.dart';
import '../data/remote_sync_service.dart';
import '../models/chat_models.dart';
import '../theme/app_theme.dart';
import 'pages/conversations_page.dart';
import 'pages/me_page.dart';
import 'pages/search_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _installInfoChannel = MethodChannel(
    'com.localarchive.local_chat_archive/install_info',
  );
  static const _importService = ChatImportService();
  static const _remoteSyncService = RemoteSyncService();

  int _index = 0;
  String _installTime = _formatChinaTime(DateTime.now());
  ImportedChatArchive? _archive;
  bool _importing = false;
  bool _syncing = false;
  RemoteSyncConfig? _remoteConfig;

  @override
  void initState() {
    super.initState();
    _loadInstallTime();
    _loadSavedArchive().then((_) => _loadRemoteConfigAndSync());
  }

  Future<void> _loadRemoteConfigAndSync() async {
    try {
      final config = await _remoteSyncService.loadConfig();
      if (!mounted) return;
      setState(() => _remoteConfig = config);
      if (config.isConfigured) await _syncRemote(silent: true);
    } on PlatformException {
      // Remote sync is optional and unavailable in widget tests.
    } on MissingPluginException {
      // Remote sync is Android-only.
    }
  }

  Future<void> _configureRemote(String serverUrl, String deviceToken) async {
    final config = await _remoteSyncService.saveConfig(
      serverUrl: serverUrl,
      deviceToken: deviceToken,
    );
    if (!mounted) return;
    setState(() => _remoteConfig = config);
    await _syncRemote();
  }

  Future<void> _syncRemote({bool silent = false}) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final result = await _remoteSyncService.sync();
      if (!mounted) return;
      setState(() {
        _archive = result.archive;
        _remoteConfig = RemoteSyncConfig(
          serverUrl: _remoteConfig?.serverUrl ?? '',
          deviceToken: _remoteConfig?.deviceToken ?? '',
          lastVersion: result.version,
          lastSyncedAt: result.updatedAt,
        );
      });
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已同步远程版本 ${result.version}')),
        );
      }
    } on FormatException catch (error) {
      if (!silent && mounted) _showImportError(error.message);
    } on PlatformException catch (error) {
      if (!silent && mounted) {
        _showImportError(error.message ?? '远程同步失败');
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _loadSavedArchive() async {
    try {
      final savedArchive = await _importService.loadSavedArchive();
      final archive = savedArchive ??
          _importService.parse(
            await rootBundle.loadString(
              'assets/imports/leiguangguang-chat-record.json',
            ),
            fileName: '雷光光-聊天记录.json',
          );
      if (!mounted) return;
      setState(() => _archive = archive);
    } on PlatformException {
      // A saved archive is optional; the bundled conversations remain visible.
    } on FormatException {
      // Ignore a previously saved archive that no longer passes validation.
    } on MissingPluginException {
      // Widget tests and non-Android platforms have no native picker channel.
    }
  }

  Future<void> _importArchive() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final archive = await _importService.pickArchive();
      if (!mounted || archive == null) return;
      setState(() => _archive = archive);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已导入 ${archive.conversations.length} 个会话、${archive.messageCount} 条消息',
          ),
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      _showImportError(error.message);
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showImportError(error.message ?? '无法读取所选文件');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _exportTemplate() async {
    try {
      final saved = await _importService.exportTemplate();
      if (!mounted || !saved) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('聊天记录模板已保存')),
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      _showImportError(error.message ?? '无法导出模板');
    }
  }

  void _showImportError(String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入失败'),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('关闭')),
        ],
      ),
    );
  }

  Future<void> _loadInstallTime() async {
    try {
      final milliseconds =
          await _installInfoChannel.invokeMethod<int>('getLastInstallTime');
      if (milliseconds == null || !mounted) return;
      setState(() {
        _installTime = _formatChinaTime(
          DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true),
        );
      });
    } on PlatformException {
      // Keep the startup-time fallback when package info is unavailable.
    } on MissingPluginException {
      // Tests and non-Android platforms use the startup-time fallback.
    }
  }

  static String _formatChinaTime(DateTime value) {
    final chinaTime = value.toUtc().add(const Duration(hours: 8));
    final hour = chinaTime.hour.toString().padLeft(2, '0');
    final minute = chinaTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SearchPage()),
    );
  }

  void _showImportSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '导入本地聊天记录',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text(
                '界面版当前使用演示记录。下一阶段将支持选择 ZIP、JSON 或 NDJSON 归档，数据只保存在本机。',
                style: TextStyle(
                    fontSize: 14, height: 1.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('我知道了'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final conversations = <Conversation>[
      ...?_archive?.conversations,
      ...demoConversations,
    ];
    final showingMe = _index == 3;
    return Scaffold(
      appBar: AppBar(
        title: Text(showingMe ? '我' : '微信(3664)'),
        actions: [
          if (!showingMe) ...[
            IconButton(
              tooltip: '搜索聊天记录',
              onPressed: _openSearch,
              icon: const _TopBarIcon(type: _TopBarIconType.search),
            ),
            IconButton(
              tooltip: '导入本地记录',
              onPressed: _showImportSheet,
              icon: const _TopBarIcon(type: _TopBarIconType.add),
            ),
          ],
        ],
      ),
      body: showingMe
          ? MePage(
              onImport: _importArchive,
              onExportTemplate: _exportTemplate,
              importing: _importing,
              archive: _archive,
              remoteConfig: _remoteConfig,
              syncing: _syncing,
              onConfigureRemote: _configureRemote,
              onSyncRemote: _syncRemote,
            )
          : ConversationsPage(
              conversations: conversations,
              recentTime: _installTime,
              accountName: _archive?.accountName ?? '村长',
              accountAvatarAsset:
                  _archive?.accountAvatar ?? 'assets/chat_media/my_avatar.png',
            ),
      bottomNavigationBar: WeChatBottomNavigationBar(
        currentIndex: _index,
        onTap: (index) {
          if (index != 0 && index != 3) return;
          setState(() => _index = index);
        },
      ),
    );
  }
}

class WeChatBottomNavigationBar extends StatelessWidget {
  const WeChatBottomNavigationBar({
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = ['微信', '通讯录', '发现', '我'];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceSubtle,
      child: SafeArea(
        top: false,
        child: Container(
          height: 56,
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(0xFFD9D9D9), width: .5),
            ),
          ),
          child: Row(
            children: List.generate(_items.length, (index) {
              final selected = index == currentIndex;
              final color =
                  selected ? AppColors.accent : const Color(0xFF111111);
              return Expanded(
                child: Semantics(
                  selected: selected,
                  button: index == 0 || index == 3,
                  label: _items[index],
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: index == 0 || index == 3 ? () => onTap(index) : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _NavigationIcon(
                          index: index,
                          color: color,
                          selected: selected,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _items[index],
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            height: 1.15,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavigationIcon extends StatelessWidget {
  const _NavigationIcon({
    required this.index,
    required this.color,
    required this.selected,
  });

  final int index;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: .88,
            child: CustomPaint(
              size: const Size(34, 29),
              painter: _BottomNavigationIconPainter(
                index: index,
                color: color,
                selected: selected,
              ),
            ),
          ),
          if (index == 0)
            Positioned(
              right: -1,
              top: -1,
              child: Container(
                width: 24,
                height: 14,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFA5151),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1.3),
                ),
                child: const Text(
                  '•••',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    height: .75,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.5,
                  ),
                ),
              ),
            ),
          if (index == 2)
            Positioned(
              right: 5,
              top: 0,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: const Color(0xFFFA5151),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const double _navigationIconStroke = 1.65;

class _BottomNavigationIconPainter extends CustomPainter {
  const _BottomNavigationIconPainter({
    required this.index,
    required this.color,
    required this.selected,
  });

  final int index;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _navigationIconStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (index) {
      case 0:
        _paintChats(canvas, size, paint);
      case 1:
        _paintContacts(canvas, size, paint);
      case 2:
        _paintDiscover(canvas, size, paint);
      case 3:
        _paintMe(canvas, size, paint);
    }
  }

  void _paintChats(Canvas canvas, Size size, Paint paint) {
    final bubble = Path()
      ..addOval(const Rect.fromLTWH(2, 3, 29, 19))
      ..moveTo(9, 19)
      ..lineTo(5, 27)
      ..lineTo(15, 21)
      ..close();
    if (selected) {
      paint.style = PaintingStyle.fill;
      canvas.drawPath(bubble, paint);
      final dot = Paint()..color = Colors.white;
      for (final x in [12.0, 21.0]) {
        canvas.drawCircle(Offset(x, 12.5), 1.2, dot);
      }
    } else {
      canvas.drawPath(bubble, paint);
    }
  }

  void _paintContacts(Canvas canvas, Size size, Paint paint) {
    final centerX = size.width * .38;

    canvas.drawCircle(Offset(centerX, 7), 4.5, paint);
    final body = Path()
      ..moveTo(centerX - 8, 24)
      ..quadraticBezierTo(centerX - 7, 15, centerX, 15)
      ..quadraticBezierTo(centerX + 7, 15, centerX + 8, 24)
      ..close();
    canvas.drawPath(body, paint);

    final lineStart = size.width * .72;
    for (final y in [9.0, 14.0, 19.0]) {
      canvas.drawLine(Offset(lineStart, y), Offset(size.width, y), paint);
    }
  }

  void _paintDiscover(Canvas canvas, Size size, Paint paint) {
    final center = Offset(size.width / 2, 14.5);
    canvas.drawCircle(center, 11, paint);
    final needle = Path()
      ..moveTo(center.dx - 5.2, center.dy + 5.7)
      ..lineTo(center.dx - 1.5, center.dy - 2)
      ..lineTo(center.dx + 5.5, center.dy - 5.7)
      ..lineTo(center.dx + 1.6, center.dy + 2)
      ..close();
    canvas.drawPath(needle, paint);
    canvas.drawCircle(center, 1.2, paint);
  }

  void _paintMe(Canvas canvas, Size size, Paint paint) {
    final centerX = size.width / 2;
    canvas.drawCircle(Offset(centerX, 7), 4.5, paint);
    final body = Path()
      ..moveTo(centerX - 9, 25)
      ..quadraticBezierTo(centerX - 8, 15.5, centerX, 15.5)
      ..quadraticBezierTo(centerX + 8, 15.5, centerX + 9, 25)
      ..close();
    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _BottomNavigationIconPainter oldDelegate) =>
      oldDelegate.index != index ||
      oldDelegate.color != color ||
      oldDelegate.selected != selected;
}

enum _TopBarIconType { search, add }

class _TopBarIcon extends StatelessWidget {
  const _TopBarIcon({required this.type});

  final _TopBarIconType type;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(27, 27),
      painter: _TopBarIconPainter(type),
    );
  }
}

class _TopBarIconPainter extends CustomPainter {
  const _TopBarIconPainter(this.type);

  final _TopBarIconType type;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _navigationIconStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = Offset(size.width / 2, size.height / 2);
    if (type == _TopBarIconType.search) {
      canvas.drawCircle(center.translate(-2, -2), 7.4, paint);
      canvas.drawLine(
        center.translate(3.2, 3.2),
        center.translate(9.2, 9.2),
        paint,
      );
    } else {
      canvas.drawCircle(center, 9.2, paint);
      canvas.drawLine(
          center.translate(-4.5, 0), center.translate(4.5, 0), paint);
      canvas.drawLine(
          center.translate(0, -4.5), center.translate(0, 4.5), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TopBarIconPainter oldDelegate) =>
      oldDelegate.type != type;
}
