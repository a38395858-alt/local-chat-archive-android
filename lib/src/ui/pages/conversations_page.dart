import 'package:flutter/material.dart';

import '../../models/chat_models.dart';
import '../../theme/app_theme.dart';
import '../widgets/avatar.dart';
import 'chat_detail_page.dart';

class ConversationsPage extends StatelessWidget {
  const ConversationsPage({
    required this.conversations,
    required this.recentTime,
    this.accountName = '我',
    this.accountAvatarAsset = 'assets/chat_media/my_avatar.png',
    super.key,
  });

  final List<Conversation> conversations;
  final String recentTime;
  final String accountName;
  final String? accountAvatarAsset;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: ListView.separated(
        key: const Key('fixed_conversation_list'),
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: conversations.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          thickness: .35,
          indent: 71,
          color: Color(0xFFE7E7E7),
        ),
        itemBuilder: (context, index) {
          final conversation = conversations[index];
          return ConversationTile(
            conversation: conversation,
            displayTime: index < 5 ? recentTime : conversation.time,
            enabled: index == 0,
            accountName: accountName,
            accountAvatarAsset: accountAvatarAsset,
          );
        },
      ),
    );
  }
}

class ConversationTile extends StatelessWidget {
  const ConversationTile({
    required this.conversation,
    required this.displayTime,
    required this.enabled,
    required this.accountName,
    required this.accountAvatarAsset,
    super.key,
  });

  final Conversation conversation;
  final String displayTime;
  final bool enabled;
  final String accountName;
  final String? accountAvatarAsset;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: enabled
            ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatDetailPage(
                      conversation: conversation,
                      accountName: accountName,
                      accountAvatarAsset: accountAvatarAsset,
                    ),
                  ),
                )
            : null,
        child: Semantics(
          button: enabled,
          label: '${conversation.name}，${conversation.preview}，$displayTime',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 70),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ConversationAvatar(
                          label: conversation.name,
                          color: conversation.avatarColor,
                          members: conversation.avatarMembers,
                          assetPath: conversation.avatarAsset,
                          size: 48),
                      if (conversation.unread > 0)
                        Positioned(
                          right: -7,
                          top: -6,
                          child: Container(
                            width: conversation.muted ? 11 : null,
                            height: conversation.muted ? 11 : null,
                            constraints: conversation.muted
                                ? const BoxConstraints()
                                : const BoxConstraints(
                                    minWidth: 18, minHeight: 18),
                            alignment: Alignment.center,
                            padding: conversation.muted
                                ? EdgeInsets.zero
                                : const EdgeInsets.symmetric(horizontal: 4),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFA5151),
                              shape: BoxShape.circle,
                            ),
                            child: conversation.muted
                                ? null
                                : Text(
                                    '${conversation.unread}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        height: 1),
                                  ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                conversation.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                conversation.preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, color: Color(0xFF999999)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        displayTime,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFB2B2B2)),
                      ),
                      const SizedBox(height: 10),
                      if (conversation.muted)
                        const Icon(Icons.notifications_off_outlined,
                            size: 15, color: Color(0xFFAAAAAA))
                      else
                        const SizedBox(height: 15),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
