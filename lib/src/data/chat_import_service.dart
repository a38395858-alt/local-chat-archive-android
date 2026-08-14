import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chat_models.dart';

class ImportedChatArchive {
  const ImportedChatArchive({
    required this.conversations,
    required this.fileName,
    required this.byteLength,
    this.accountName,
    this.accountAvatar,
  });

  final List<Conversation> conversations;
  final String fileName;
  final int byteLength;
  final String? accountName;
  final String? accountAvatar;

  int get messageCount => conversations.fold(
        0,
        (total, conversation) => total + conversation.messages.length,
      );
}

class ChatImportService {
  const ChatImportService();

  static const templateFileName = '聊天记录导入模板.json';
  static const templateContent = '''{
  "schemaVersion": 1,
  "conversations": [
    {
      "id": "contact-xiaoming",
      "name": "小明",
      "preview": "晚上见",
      "time": "10:28",
      "avatarColor": "#5B8DAF",
      "unread": 0,
      "messages": [
        {
          "id": "msg-001",
          "time": "今天 10:26",
          "kind": "system",
          "content": "",
          "isMine": false
        },
        {
          "id": "msg-002",
          "time": "10:27",
          "kind": "text",
          "content": "你好，最近怎么样？",
          "isMine": false,
          "senderName": "小明"
        },
        {
          "id": "msg-003",
          "time": "10:28",
          "kind": "text",
          "content": "挺好的，晚上见。",
          "isMine": true
        }
      ]
    },
    {
      "id": "group-example",
      "name": "周末旅行群",
      "memberCount": 3,
      "time": "昨天",
      "messages": [
        {
          "id": "group-msg-001",
          "time": "昨天 20:16",
          "kind": "text",
          "content": "周六早上集合。",
          "isMine": false,
          "senderName": "清风徐来"
        },
        {
          "id": "group-msg-002",
          "time": "20:18",
          "kind": "file",
          "content": "旅行清单.pdf",
          "detail": "PDF · 1.8 MB",
          "isMine": true
        }
      ]
    }
  ]
}''';

  static const _channel = MethodChannel(
    'com.localarchive.local_chat_archive/chat_import',
  );

  Future<ImportedChatArchive?> pickArchive() async {
    final value = await _channel.invokeMethod<Object?>('pickChatArchive');
    if (value == null) return null;
    final archive = _decodeChannelResult(value);
    final map = Map<Object?, Object?>.from(value as Map);
    await _channel.invokeMethod<void>('saveImportedArchive', {
      'content': map['content'],
      'fileName': archive.fileName,
    });
    return archive;
  }

  Future<bool> exportTemplate() async {
    final saved = await _channel.invokeMethod<bool>('exportChatTemplate', {
      'fileName': templateFileName,
      'content': templateContent,
    });
    return saved ?? false;
  }

  Future<ImportedChatArchive?> loadSavedArchive() async {
    final value = await _channel.invokeMethod<Object?>('loadImportedArchive');
    if (value == null) return null;
    return _decodeChannelResult(value);
  }

  ImportedChatArchive _decodeChannelResult(Object value) {
    if (value is! Map) {
      throw const FormatException('系统返回了无法识别的导入结果');
    }
    final content = value['content'];
    if (content is! String) {
      throw const FormatException('导入文件没有可读取的文本内容');
    }
    final fileName = value['fileName']?.toString() ?? '聊天记录.json';
    final byteLength =
        (value['byteLength'] as num?)?.toInt() ?? utf8.encode(content).length;
    return parse(content, fileName: fileName, byteLength: byteLength);
  }

  @visibleForTesting
  ImportedChatArchive parse(
    String content, {
    String fileName = '聊天记录.json',
    int? byteLength,
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('文件内容为空');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return _parseNdjson(
        trimmed,
        fileName: fileName,
        byteLength: byteLength,
      );
    }

    if (decoded is Map && decoded.containsKey('schemaVersion')) {
      final version = _integer(decoded['schemaVersion']);
      if (version != 1) {
        throw FormatException('不支持的 schemaVersion：${decoded['schemaVersion']}');
      }
      if (decoded['conversations'] is! List) {
        throw const FormatException('标准模板必须包含 conversations 数组');
      }
    }

    final conversationMaps = _conversationMaps(decoded);
    final conversations = <Conversation>[];
    for (var index = 0; index < conversationMaps.length; index++) {
      conversations.add(_parseConversation(conversationMaps[index], index));
    }
    if (conversations.isEmpty) {
      throw const FormatException('没有找到可导入的会话');
    }
    return ImportedChatArchive(
      conversations: conversations,
      fileName: fileName,
      byteLength: byteLength ?? utf8.encode(content).length,
      accountName: decoded is Map ? _string(decoded['accountName']) : null,
      accountAvatar: decoded is Map ? _string(decoded['accountAvatar']) : null,
    );
  }

  ImportedChatArchive _parseNdjson(
    String content, {
    required String fileName,
    int? byteLength,
  }) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final line in const LineSplitter().convert(content)) {
      if (line.trim().isEmpty) continue;
      final dynamic item;
      try {
        item = jsonDecode(line);
      } on FormatException {
        throw const FormatException('NDJSON 中存在无法解析的行');
      }
      if (item is! Map) {
        throw const FormatException('NDJSON 每一行必须是消息对象');
      }
      final map = Map<String, dynamic>.from(item);
      final name =
          _string(map['conversation'] ?? map['chatName'] ?? map['name']);
      grouped.putIfAbsent(name ?? '导入的聊天', () => []).add(map);
    }
    if (grouped.isEmpty) {
      throw const FormatException('没有找到可导入的消息');
    }
    final conversations = <Conversation>[];
    var index = 0;
    for (final entry in grouped.entries) {
      conversations.add(_parseConversation({
        'name': entry.key,
        'messages': entry.value,
      }, index++));
    }
    return ImportedChatArchive(
      conversations: conversations,
      fileName: fileName,
      byteLength: byteLength ?? utf8.encode(content).length,
    );
  }

  List<Map<String, dynamic>> _conversationMaps(dynamic decoded) {
    dynamic source = decoded;
    if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      source = map['conversations'] ?? map['chats'] ?? map;
    }
    if (source is Map) {
      return [Map<String, dynamic>.from(source)];
    }
    if (source is! List) {
      throw const FormatException('JSON 顶层必须是会话对象或会话数组');
    }
    return source.map((item) {
      if (item is! Map) {
        throw const FormatException('会话数组中包含无效项目');
      }
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  Conversation _parseConversation(Map<String, dynamic> map, int index) {
    final name = _string(map['name'] ?? map['title'] ?? map['chatName']);
    if (name == null) {
      throw FormatException('第 ${index + 1} 个会话缺少 name');
    }
    final rawMessages = map['messages'] ?? map['records'];
    if (rawMessages is! List || rawMessages.isEmpty) {
      throw FormatException('会话“$name”没有 messages');
    }
    final messages = <ChatMessage>[];
    for (var messageIndex = 0;
        messageIndex < rawMessages.length;
        messageIndex++) {
      final rawMessage = rawMessages[messageIndex];
      if (rawMessage is! Map) {
        throw FormatException('会话“$name”的第 ${messageIndex + 1} 条消息无效');
      }
      messages.add(_parseMessage(
        Map<String, dynamic>.from(rawMessage),
        index,
        messageIndex,
      ));
    }
    final last = messages.last;
    final preview = _string(map['preview']) ?? _previewFor(last);
    final colorValue = _parseColor(map['avatarColor']) ??
        _fallbackColors[index % _fallbackColors.length];
    return Conversation(
      id: _string(map['id']) ?? 'imported-$index-$name',
      name: name,
      preview: preview,
      time: _string(map['time']) ?? last.time,
      avatarColor: colorValue,
      messages: messages,
      unread: _integer(map['unread']) ?? 0,
      muted: map['muted'] == true,
      pinned: map['pinned'] == true,
      avatarMembers: _stringList(map['avatarMembers']),
      avatarAsset: name == '雷光光' &&
              _string(map['avatarAsset']) == 'assets/avatars/avatar_12.png'
          ? 'assets/avatars/avatar_leiguangguang.jpg'
          : _string(map['avatarAsset']),
      memberCount: _integer(map['memberCount']),
    );
  }

  ChatMessage _parseMessage(
    Map<String, dynamic> map,
    int conversationIndex,
    int messageIndex,
  ) {
    final kind = _messageKind(_string(map['kind'] ?? map['type']));
    final content = _string(map['content'] ?? map['text']) ?? '';
    if (content.isEmpty && kind != MessageKind.system) {
      throw FormatException('第 ${messageIndex + 1} 条消息缺少 content');
    }
    return ChatMessage(
      id: _string(map['id']) ??
          'imported-$conversationIndex-message-$messageIndex',
      time: _string(map['time'] ?? map['timestamp']) ?? '',
      kind: kind,
      content: content,
      isMine: map['isMine'] == true || map['direction'] == 'outgoing',
      senderName: _string(map['senderName'] ?? map['sender']),
      detail: _string(map['detail']),
      mediaAsset: _string(map['mediaAsset'] ?? map['mediaPath']),
    );
  }

  MessageKind _messageKind(String? value) {
    return switch (value?.toLowerCase()) {
      'image' || '图片' => MessageKind.image,
      'voice' || 'audio' || '语音' => MessageKind.voice,
      'file' || '文件' => MessageKind.file,
      'system' || 'time' || '系统' => MessageKind.system,
      _ => MessageKind.text,
    };
  }

  String _previewFor(ChatMessage message) {
    return switch (message.kind) {
      MessageKind.image => '[图片]',
      MessageKind.voice => '[语音]',
      MessageKind.file => '[文件] ${message.content}',
      MessageKind.system => '聊天记录',
      MessageKind.text => message.content,
    };
  }

  Color? _parseColor(dynamic value) {
    if (value is int) return Color(value);
    final text = _string(value)?.replaceFirst('#', '');
    if (text == null) return null;
    final parsed = int.tryParse(text, radix: 16);
    if (parsed == null) return null;
    return Color(text.length <= 6 ? 0xFF000000 | parsed : parsed);
  }

  String? _string(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  int? _integer(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value.map(_string).whereType<String>().toList(growable: false);
  }

  static const _fallbackColors = [
    Color(0xFF5B8DAF),
    Color(0xFF6D8F78),
    Color(0xFF9A6B73),
    Color(0xFF856EA8),
  ];
}
