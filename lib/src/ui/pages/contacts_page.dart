import 'package:flutter/material.dart';

import '../../data/mock_data.dart';
import '../../theme/app_theme.dart';
import '../widgets/avatar.dart';

class ContactsPage extends StatelessWidget {
  const ContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: ListView(
        children: [
          _ContactAction(
            color: const Color(0xFFF3A53A),
            icon: Icons.group_rounded,
            label: '群聊',
            onTap: () => _toast(context, '已导入 2 个群聊'),
          ),
          _ContactAction(
            color: const Color(0xFF4E9A69),
            icon: Icons.label_rounded,
            label: '标签',
            onTap: () => _toast(context, '界面版暂未接入本地标签'),
          ),
          _ContactAction(
            color: const Color(0xFF4E9A69),
            icon: Icons.history_rounded,
            label: '导入记录',
            onTap: () => _toast(context, '当前为内置演示归档'),
          ),
          for (var i = 0; i < demoContacts.length; i++) ...[
            if (i == 0 ||
                demoContacts[i - 1].initial != demoContacts[i].initial)
              _LetterHeader(letter: demoContacts[i].initial),
            _ContactTile(index: i),
          ],
        ],
      ),
    );
  }

  void _toast(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _ContactAction extends StatelessWidget {
  const _ContactAction(
      {required this.color,
      required this.icon,
      required this.label,
      required this.onTap});

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 58,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
      title: Text(label, style: const TextStyle(fontSize: 16)),
      onTap: onTap,
      shape:
          const Border(bottom: BorderSide(color: AppColors.divider, width: .5)),
    );
  }
}

class _LetterHeader extends StatelessWidget {
  const _LetterHeader({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceSubtle,
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 4),
      child: Text(letter,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final contact = demoContacts[index];
    return ListTile(
      minTileHeight: 64,
      leading: ChatAvatar(
        label: contact.name,
        color: contact.color,
        assetPath: contact.avatarAsset,
        size: 42,
      ),
      title: Text(contact.name, style: const TextStyle(fontSize: 16)),
      subtitle: contact.note == null
          ? null
          : Text(contact.note!,
              style: const TextStyle(color: AppColors.textSecondary)),
      shape:
          const Border(bottom: BorderSide(color: AppColors.divider, width: .5)),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Row(
              children: [
                ChatAvatar(
                  label: contact.name,
                  color: contact.color,
                  assetPath: contact.avatarAsset,
                  size: 58,
                ),
                const SizedBox(width: 16),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(contact.name,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    const Text('来自本地聊天归档',
                        style: TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
