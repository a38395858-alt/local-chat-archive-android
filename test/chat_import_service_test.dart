import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_chat_archive/src/data/chat_import_service.dart';
import 'package:local_chat_archive/src/models/chat_models.dart';

void main() {
  const service = ChatImportService();

  test('解析单个 JSON 会话', () {
    final archive = service.parse(
      '{"name":"小满","messages":['
      '{"time":"10:26","content":"你好","isMine":false},'
      '{"time":"10:27","content":"收到","isMine":true}'
      ']}',
      fileName: 'chat.json',
    );

    expect(archive.fileName, 'chat.json');
    expect(archive.conversations.single.name, '小满');
    expect(archive.messageCount, 2);
    expect(archive.conversations.single.messages.last.isMine, isTrue);
  });

  test('解析 conversations 数组和消息类型', () {
    final archive = service.parse(
      '{"conversations":[{"name":"旅行群","memberCount":3,'
      '"messages":[{"type":"image","content":"风景图"}]}]}',
    );

    final conversation = archive.conversations.single;
    expect(conversation.memberCount, 3);
    expect(conversation.preview, '[图片]');
    expect(conversation.messages.single.kind, MessageKind.image);
  });

  test('解析 NDJSON 并按会话名称分组', () {
    final archive = service.parse(
      '{"conversation":"工作群","content":"开会","time":"09:00"}\n'
      '{"conversation":"工作群","content":"收到","isMine":true}\n'
      '{"conversation":"小满","content":"晚上见"}',
      fileName: 'records.ndjson',
    );

    expect(archive.conversations, hasLength(2));
    expect(archive.messageCount, 3);
  });

  test('拒绝没有消息的会话', () {
    expect(
      () => service.parse('{"name":"空会话","messages":[]}'),
      throwsFormatException,
    );
  });

  test('导出的标准模板可以直接回导', () {
    final archive = service.parse(
      ChatImportService.templateContent,
      fileName: ChatImportService.templateFileName,
    );

    expect(archive.conversations, hasLength(2));
    expect(archive.messageCount, 5);
  });

  test('拒绝不支持的模板版本', () {
    expect(
      () => service.parse(
          '{"schemaVersion":2,"conversations":[{"name":"A","messages":[{"content":"x"}]}]}'),
      throwsFormatException,
    );
  });

  test('解析导入会话头像和图片媒体资源', () {
    final archive = service.parse(
      '{"conversations":[{"name":"雷光光",'
      '"avatarAsset":"assets/avatars/avatar_leiguangguang.jpg",'
      '"messages":[{"kind":"image","content":"图片",'
      '"mediaAsset":"assets/chat_media/example.png"}]}]}',
    );

    final conversation = archive.conversations.single;
    expect(
      conversation.avatarAsset,
      'assets/avatars/avatar_leiguangguang.jpg',
    );
    expect(
      conversation.messages.single.mediaAsset,
      'assets/chat_media/example.png',
    );
  });

  test('雷光光 Word 转换记录可以完整导入', () {
    final content = File(
      'assets/imports/leiguangguang-chat-record.json',
    ).readAsStringSync();
    final archive = service.parse(content, fileName: '雷光光-聊天记录.json');
    final conversation = archive.conversations.single;

    expect(conversation.name, '雷光光');
    expect(
      conversation.avatarAsset,
      'assets/avatars/avatar_leiguangguang.jpg',
    );
    expect(conversation.messages, hasLength(78));
    expect(
      conversation.messages
          .where((message) => message.kind == MessageKind.image),
      hasLength(5),
    );
    expect(conversation.messages.last.content, '好的');
    expect(conversation.messages.last.isMine, isTrue);
  });

  test('雷光光的旧导入记录自动使用新头像', () {
    final archive = service.parse(
      '{"conversations":[{"name":"雷光光",'
      '"avatarAsset":"assets/avatars/avatar_12.png",'
      '"messages":[{"content":"你好"}]}]}',
    );

    expect(
      archive.conversations.single.avatarAsset,
      'assets/avatars/avatar_leiguangguang.jpg',
    );
  });

  test('远程档案解析账号资料并保留自定义联系人头像', () {
    final archive = service.parse(
      '{"accountName":"远程账号","accountAvatar":"C:/cache/me.jpg",'
      '"conversations":[{"name":"雷光光",'
      '"avatarAsset":"C:/cache/contact.jpg",'
      '"messages":[{"content":"远程消息"}]}]}',
    );

    expect(archive.accountName, '远程账号');
    expect(archive.accountAvatar, 'C:/cache/me.jpg');
    expect(
      archive.conversations.single.avatarAsset,
      'C:/cache/contact.jpg',
    );
  });
}
