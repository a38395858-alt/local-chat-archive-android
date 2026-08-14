import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/chat_models.dart';
import '../../theme/app_theme.dart';
import '../widgets/avatar.dart';

class ChatDetailPage extends StatefulWidget {
  const ChatDetailPage({
    required this.conversation,
    this.accountName = '我',
    this.accountAvatarAsset = 'assets/chat_media/my_avatar.png',
    super.key,
  });

  final Conversation conversation;
  final String accountName;
  final String? accountAvatarAsset;

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  bool _searching = false;
  String _query = '';

  List<ChatMessage> get _visibleMessages {
    if (_query.trim().isEmpty) return widget.conversation.messages;
    final needle = _query.toLowerCase();
    return widget.conversation.messages
        .where((message) => message.content.toLowerCase().contains(needle))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.conversation.memberCount;
    final title = count == null
        ? widget.conversation.name
        : '${widget.conversation.name}（$count）';

    return Scaffold(
      backgroundColor: const Color(0xFFEDEDED),
      appBar: AppBar(
        toolbarHeight: 56,
        leadingWidth: 55,
        leading: IconButton(
          tooltip: '返回',
          padding: const EdgeInsets.only(right: 8),
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 25),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF111111),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          PopupMenuButton<_ChatMenuAction>(
            tooltip: '更多',
            icon: const Icon(Icons.more_horiz_rounded, size: 30),
            offset: const Offset(-8, 42),
            onSelected: (action) {
              if (action == _ChatMenuAction.search) {
                setState(() {
                  _searching = !_searching;
                  if (!_searching) _query = '';
                });
              } else {
                _showArchiveInfo();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _ChatMenuAction.search,
                child: Text('搜索聊天记录'),
              ),
              PopupMenuItem(
                value: _ChatMenuAction.archive,
                child: Text('归档详情'),
              ),
            ],
          ),
          const SizedBox(width: 5),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(.5),
          child: Divider(height: .5, thickness: .5, color: Color(0xFFE2E2E2)),
        ),
      ),
      body: Column(
        children: [
          if (_searching)
            _InChatSearch(
              onChanged: (value) => setState(() => _query = value),
              resultCount: _visibleMessages.length,
              onCancel: () => setState(() {
                _searching = false;
                _query = '';
              }),
            ),
          Expanded(
            child: _visibleMessages.isEmpty
                ? const _NoSearchResult()
                : ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      overscroll: false,
                    ),
                    child: ListView.builder(
                      key: const Key('clamped_chat_message_list'),
                      padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                      physics: const ClampingScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: _visibleMessages.length,
                      itemBuilder: (context, index) => MessageRow(
                        message: _visibleMessages[index],
                        otherName: widget.conversation.name,
                        otherColor: widget.conversation.avatarColor,
                        otherAvatarMembers: widget.conversation.avatarMembers,
                        otherAvatarAsset: widget.conversation.avatarAsset,
                        accountName: widget.accountName,
                        accountAvatarAsset: widget.accountAvatarAsset,
                        isGroup: widget.conversation.memberCount != null,
                      ),
                    ),
                  ),
          ),
          const _WeChatInputToolbar(),
        ],
      ),
    );
  }

  void _showArchiveInfo() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.conversation.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              _InfoRow(
                  label: '记录数量',
                  value: '${widget.conversation.messages.length} 条演示记录'),
              const _InfoRow(label: '数据来源', value: '应用内置演示归档'),
              const _InfoRow(label: '访问模式', value: '离线 · 只读'),
              const SizedBox(height: 12),
              const Text(
                '输入区用于还原微信聊天界面的视觉布局，不会发送消息。',
                style: TextStyle(color: AppColors.textSecondary, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ChatMenuAction { search, archive }

class _InChatSearch extends StatelessWidget {
  const _InChatSearch({
    required this.onChanged,
    required this.resultCount,
    required this.onCancel,
  });

  final ValueChanged<String> onChanged;
  final int resultCount;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF7F7F7),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 36,
                child: TextField(
                  autofocus: true,
                  onChanged: onChanged,
                  decoration: InputDecoration(
                    hintText: '搜索',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('$resultCount 条',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary)),
            TextButton(onPressed: onCancel, child: const Text('取消')),
          ],
        ),
      ),
    );
  }
}

class MessageRow extends StatelessWidget {
  const MessageRow({
    required this.message,
    required this.otherName,
    required this.otherColor,
    this.otherAvatarMembers = const [],
    this.otherAvatarAsset,
    this.accountName = '我',
    this.accountAvatarAsset = 'assets/chat_media/my_avatar.png',
    this.isGroup = false,
    super.key,
  });

  final ChatMessage message;
  final String otherName;
  final Color otherColor;
  final List<String> otherAvatarMembers;
  final String? otherAvatarAsset;
  final String accountName;
  final String? accountAvatarAsset;
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    if (message.kind == MessageKind.system) {
      return _TimeAndSystemMessage(message: message);
    }

    final mine = message.isMine;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!mine) ...[
            ConversationAvatar(
              label: otherName,
              color: otherColor,
              members: isGroup ? const [] : otherAvatarMembers,
              assetPath: isGroup
                  ? _senderAvatarAsset(message.senderName)
                  : otherAvatarAsset,
              size: 42,
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!mine && isGroup && message.senderName != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 3, bottom: 4),
                    child: Text(
                      message.senderName!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF888888)),
                    ),
                  ),
                ],
                GestureDetector(
                  onLongPress: () => _copyMessage(context),
                  child: _MessageBubble(message: message),
                ),
              ],
            ),
          ),
          if (mine) ...[
            const SizedBox(width: 10),
            ChatAvatar(
              label: accountName,
              color: const Color(0xFFECECEC),
              assetPath: accountAvatarAsset,
              size: 42,
            ),
          ],
        ],
      ),
    );
  }

  String? _senderAvatarAsset(String? senderName) {
    return switch (senderName) {
      '妈妈' => 'assets/avatars/avatar_07.png',
      '爸爸' => 'assets/avatars/avatar_04.png',
      '陈经理' => 'assets/avatars/avatar_10.png',
      '小周' => 'assets/avatars/avatar_11.png',
      _ => otherAvatarMembers.isEmpty
          ? otherAvatarAsset
          : otherAvatarMembers.first,
    };
  }

  Future<void> _copyMessage(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: message.content));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制消息文本')),
    );
  }
}

class _TimeAndSystemMessage extends StatelessWidget {
  const _TimeAndSystemMessage({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 7, 24, 20),
      child: Column(
        children: [
          Text(message.time,
              style: const TextStyle(fontSize: 13, color: Color(0xFFB2B2B2))),
          if (message.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFD3D3D3),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                message.content,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    if (message.kind == MessageKind.image) {
      return _ImageMessage(message: message);
    }

    final color =
        message.isMine ? const Color(0xFF95EC69) : const Color(0xFFFFFFFF);
    final maxWidth = MediaQuery.sizeOf(context).width * .69;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 12,
          left: message.isMine ? null : -6,
          right: message.isMine ? -6 : null,
          child: CustomPaint(
            size: const Size(8, 12),
            painter:
                _BubbleTailPainter(color: color, pointsRight: message.isMine),
          ),
        ),
        Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: _paddingFor(message.kind),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
          child: switch (message.kind) {
            MessageKind.text => SelectableText(
                message.content,
                style: const TextStyle(
                    fontSize: 16.5, height: 1.42, color: AppColors.textPrimary),
              ),
            MessageKind.voice => _VoiceMessage(message: message),
            MessageKind.file => _FileMessage(message: message),
            MessageKind.image || MessageKind.system => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }

  EdgeInsets _paddingFor(MessageKind kind) {
    return switch (kind) {
      MessageKind.file => const EdgeInsets.fromLTRB(12, 11, 10, 11),
      _ => const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    };
  }
}

class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter({required this.color, required this.pointsRight});

  final Color color;
  final bool pointsRight;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointsRight) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, size.height * .42)
        ..lineTo(0, size.height)
        ..close();
    } else {
      path
        ..moveTo(size.width, 0)
        ..lineTo(0, size.height * .42)
        ..lineTo(size.width, size.height)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointsRight != pointsRight;
}

class _ImageMessage extends StatelessWidget {
  const _ImageMessage({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final asset = message.mediaAsset;
    final nearlySquare = asset == 'assets/chat_media/dog.png';
    return Semantics(
      label: '图片消息：${message.content}，${message.detail ?? ''}',
      button: true,
      child: GestureDetector(
        onTap: () => _showMediaInfo(context, '图片', message),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: asset == null
              ? Container(
                  width: 180,
                  height: 136,
                  color: const Color(0xFFB5C9BB),
                  alignment: Alignment.center,
                  child: const Icon(Icons.photo_outlined,
                      size: 50, color: Colors.white),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: nearlySquare ? 140 : 210,
                    maxHeight: nearlySquare ? 150 : 220,
                  ),
                  child: asset.startsWith('assets/')
                      ? Image.asset(
                          asset,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        )
                      : Image.file(
                          File(asset),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, __, ___) => Container(
                            width: 180,
                            height: 136,
                            color: const Color(0xFFB5C9BB),
                            alignment: Alignment.center,
                            child: const Icon(Icons.broken_image_outlined,
                                size: 48, color: Colors.white),
                          ),
                        ),
                ),
        ),
      ),
    );
  }
}

class _VoiceMessage extends StatelessWidget {
  const _VoiceMessage({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showReadOnlyNotice(context),
      child: SizedBox(
        width: 96,
        child: Row(
          mainAxisAlignment:
              message.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            if (!message.isMine) const Icon(Icons.volume_up_rounded, size: 22),
            if (!message.isMine) const Spacer(),
            Text(message.content, style: const TextStyle(fontSize: 15)),
            if (message.isMine) const Spacer(),
            if (message.isMine) const Icon(Icons.volume_up_rounded, size: 22),
          ],
        ),
      ),
    );
  }
}

class _FileMessage extends StatelessWidget {
  const _FileMessage({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showMediaInfo(context, '文件', message),
      child: SizedBox(
        width: 215,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message.content,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 7),
                  Text(message.detail ?? '本地文件',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.insert_drive_file_rounded,
                size: 42, color: Color(0xFF5C82AC)),
          ],
        ),
      ),
    );
  }
}

class _WeChatInputToolbar extends StatefulWidget {
  const _WeChatInputToolbar();

  @override
  State<_WeChatInputToolbar> createState() => _WeChatInputToolbarState();
}

class _WeChatInputToolbarState extends State<_WeChatInputToolbar> {
  bool _voiceMode = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('wechat_chat_toolbar'),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F7F7),
        border: Border(top: BorderSide(color: Color(0xFFE2E2E2), width: .5)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(10, 7, 9, 6),
        child: SizedBox(
          height: 42,
          child: Row(
            children: [
              _ToolbarIcon(
                label: _voiceMode ? '切换到键盘' : '切换到语音',
                kind: _voiceMode
                    ? _ToolbarIconKind.keyboard
                    : _ToolbarIconKind.voice,
                onTap: () => setState(() => _voiceMode = !_voiceMode),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showReadOnlyNotice(context),
                  onLongPress:
                      _voiceMode ? () => _showReadOnlyNotice(context) : null,
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    alignment:
                        _voiceMode ? Alignment.center : Alignment.centerRight,
                    padding: EdgeInsets.only(right: _voiceMode ? 0 : 10),
                    child: _voiceMode
                        ? const Text(
                            '按住说话',
                            style: TextStyle(
                              fontSize: 15,
                              color: Color(0xFF111111),
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        : const SizedBox(
                            width: 24,
                            height: 28,
                            child: CustomPaint(painter: _InputMicPainter()),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _ToolbarIcon(
                label: '表情',
                kind: _ToolbarIconKind.emoji,
                onTap: () => _showReadOnlyNotice(context),
              ),
              const SizedBox(width: 7),
              _ToolbarIcon(
                label: '更多功能',
                kind: _ToolbarIconKind.add,
                onTap: () => _showReadOnlyNotice(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ToolbarIconKind { voice, keyboard, emoji, add }

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({
    required this.label,
    required this.kind,
    required this.onTap,
  });

  final String label;
  final _ToolbarIconKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 38,
          height: 42,
          child: CustomPaint(painter: _ToolbarIconPainter(kind)),
        ),
      ),
    );
  }
}

class _ToolbarIconPainter extends CustomPainter {
  const _ToolbarIconPainter(this.kind);

  final _ToolbarIconKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = Offset(size.width / 2, size.height / 2);

    switch (kind) {
      case _ToolbarIconKind.voice:
        canvas.drawCircle(center, 13.5, paint);
        final fill = Paint()
          ..color = const Color(0xFF111111)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center + const Offset(-6.5, 0), 1.7, fill);
        _drawSoundWave(canvas, paint, center, -3.5, 4.5, 2.8);
        _drawSoundWave(canvas, paint, center, -.5, 7.5, 4.2);
        _drawSoundWave(canvas, paint, center, 2.5, 10.5, 5.4);
      case _ToolbarIconKind.keyboard:
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: 27, height: 21),
          const Radius.circular(2.5),
        );
        canvas.drawRRect(rect, paint);
        final keyPaint = Paint()
          ..color = const Color(0xFF111111)
          ..style = PaintingStyle.fill;
        for (var row = 0; row < 2; row++) {
          for (var column = 0; column < 5; column++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(center.dx - 10 + column * 5,
                    center.dy - 6 + row * 5, 2.5, 2.2),
                const Radius.circular(.4),
              ),
              keyPaint,
            );
          }
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: center + const Offset(0, 6), width: 14, height: 2.2),
            const Radius.circular(.5),
          ),
          keyPaint,
        );
      case _ToolbarIconKind.emoji:
        canvas.drawCircle(center, 13.5, paint);
        final fill = Paint()
          ..color = const Color(0xFF111111)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center + const Offset(-4.7, -4), 1.45, fill);
        canvas.drawCircle(center + const Offset(4.7, -4), 1.45, fill);
        final smile = Path()
          ..moveTo(center.dx - 7.5, center.dy + 1.5)
          ..lineTo(center.dx + 7.5, center.dy + 1.5)
          ..cubicTo(center.dx + 6.6, center.dy + 8.2, center.dx + 2.8,
              center.dy + 10, center.dx, center.dy + 10)
          ..cubicTo(center.dx - 2.8, center.dy + 10, center.dx - 6.6,
              center.dy + 8.2, center.dx - 7.5, center.dy + 1.5);
        canvas.drawPath(smile, paint);
      case _ToolbarIconKind.add:
        canvas.drawCircle(center, 13.5, paint);
        canvas.drawLine(center + const Offset(-7.5, 0),
            center + const Offset(7.5, 0), paint);
        canvas.drawLine(center + const Offset(0, -7.5),
            center + const Offset(0, 7.5), paint);
    }
  }

  void _drawSoundWave(Canvas canvas, Paint paint, Offset center, double x,
      double halfHeight, double bulge) {
    final path = Path()
      ..moveTo(center.dx + x, center.dy - halfHeight)
      ..quadraticBezierTo(center.dx + x + bulge, center.dy, center.dx + x,
          center.dy + halfHeight);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ToolbarIconPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

class _InputMicPainter extends CustomPainter {
  const _InputMicPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF777777)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cx = size.width / 2;
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset(cx, size.height * .39), width: 7.5, height: 15),
      const Radius.circular(4),
    );
    canvas.drawRRect(body, paint);
    final cradle = Path()
      ..moveTo(cx - 6.8, size.height * .43)
      ..quadraticBezierTo(cx - 6.5, size.height * .70, cx, size.height * .70)
      ..quadraticBezierTo(
          cx + 6.5, size.height * .70, cx + 6.8, size.height * .43);
    canvas.drawPath(cradle, paint);
    canvas.drawLine(
        Offset(cx, size.height * .70), Offset(cx, size.height * .84), paint);
    canvas.drawLine(Offset(cx - 4.2, size.height * .84),
        Offset(cx + 4.2, size.height * .84), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void _showReadOnlyNotice(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
      duration: Duration(milliseconds: 1200),
      content: Text('本地记录为只读，无法发送消息'),
    ));
}

void _showMediaInfo(BuildContext context, String type, ChatMessage message) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('$type详情'),
      content: Text('${message.content}\n${message.detail ?? '暂无更多信息'}'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('关闭')),
      ],
    ),
  );
}

class _NoSearchResult extends StatelessWidget {
  const _NoSearchResult();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 42, color: Color(0xFF999999)),
          SizedBox(height: 10),
          Text('没有找到相关消息', style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(label,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
