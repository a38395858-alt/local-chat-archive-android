import 'package:flutter/material.dart';

enum MessageKind { text, image, voice, file, system }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.time,
    required this.kind,
    required this.content,
    required this.isMine,
    this.senderName,
    this.detail,
    this.mediaAsset,
  });

  final String id;
  final String time;
  final MessageKind kind;
  final String content;
  final bool isMine;
  final String? senderName;
  final String? detail;
  final String? mediaAsset;
}

class Conversation {
  const Conversation({
    required this.id,
    required this.name,
    required this.preview,
    required this.time,
    required this.avatarColor,
    required this.messages,
    this.unread = 0,
    this.muted = false,
    this.pinned = false,
    this.isAi = false,
    this.avatarMembers = const [],
    this.avatarAsset,
    this.memberCount,
  });

  final String id;
  final String name;
  final String preview;
  final String time;
  final Color avatarColor;
  final List<ChatMessage> messages;
  final int unread;
  final bool muted;
  final bool pinned;
  final bool isAi;
  final List<String> avatarMembers;
  final String? avatarAsset;
  final int? memberCount;
}

class Contact {
  const Contact({
    required this.name,
    required this.initial,
    required this.color,
    this.avatarAsset,
    this.note,
  });

  final String name;
  final String initial;
  final Color color;
  final String? avatarAsset;
  final String? note;
}
