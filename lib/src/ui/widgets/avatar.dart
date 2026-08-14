import 'dart:io';

import 'package:flutter/material.dart';

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    required this.label,
    required this.color,
    this.assetPath,
    this.size = 48,
    super.key,
  });

  final String label;
  final Color color;
  final String? assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (assetPath != null) {
      final image = assetPath!.startsWith('assets/')
          ? Image.asset(
              assetPath!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            )
          : Image.file(
              File(assetPath!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => _FallbackAvatar(
                label: label,
                color: color,
                size: size,
              ),
            );
      return Semantics(
        image: true,
        label: '$label的头像',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: image,
        ),
      );
    }
    return _FallbackAvatar(
      label: label,
      color: color,
      size: size,
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({
    required this.label,
    required this.color,
    required this.size,
  });

  final String label;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glyph = label.isEmpty ? '记' : label.characters.first;
    return Semantics(
      image: true,
      label: '$label的头像',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          glyph,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * .38,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class ConversationAvatar extends StatelessWidget {
  const ConversationAvatar({
    required this.label,
    required this.color,
    this.members = const [],
    this.assetPath,
    this.size = 50,
    super.key,
  });

  final String label;
  final Color color;
  final List<String> members;
  final String? assetPath;
  final double size;

  static const _memberColors = [
    Color(0xFF6D8BC3),
    Color(0xFFD78A5A),
    Color(0xFF55A274),
    Color(0xFFA56E9D),
    Color(0xFF5AA5B5),
    Color(0xFFC29A4B),
    Color(0xFF7D8F62),
    Color(0xFFC26C6C),
    Color(0xFF6D77A8),
  ];

  @override
  Widget build(BuildContext context) {
    if (members.length >= 3) {
      return Semantics(
        image: true,
        label: '$label的群聊头像',
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: const Color(0xFFE6E6E6),
            borderRadius: BorderRadius.circular(5),
          ),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 1.5,
              mainAxisSpacing: 1.5,
            ),
            itemCount: members.take(9).length,
            itemBuilder: (context, index) {
              final member = members[index];
              if (member.startsWith('assets/')) {
                return Image.asset(
                  member,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.low,
                );
              }
              return ColoredBox(
                color: _memberColors[index % _memberColors.length],
                child: Center(
                  child: Text(
                    member.characters.first,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * .12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return ChatAvatar(
      label: label,
      color: color,
      assetPath: assetPath,
      size: size,
    );
  }
}
