import 'package:flutter/material.dart';

import '../../data/mock_data.dart';
import '../../models/chat_models.dart';
import '../../theme/app_theme.dart';
import '../widgets/avatar.dart';
import 'chat_detail_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  String _query = '';

  List<_SearchResult> get _results {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return [];
    final results = <_SearchResult>[];
    for (final conversation in demoConversations) {
      if (conversation.name.toLowerCase().contains(needle) ||
          conversation.preview.toLowerCase().contains(needle)) {
        results.add(_SearchResult(conversation, null));
      }
      for (final message in conversation.messages) {
        if (message.content.toLowerCase().contains(needle)) {
          results.add(_SearchResult(conversation, message));
        }
      }
    }
    return results;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: '搜索联系人或聊天内容',
                  prefixIcon: const Icon(Icons.search_rounded, size: 21),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清除',
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.cancel_rounded, size: 19),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 9),
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消',
                  style: TextStyle(color: AppColors.textPrimary)),
            ),
          ],
        ),
      ),
      body: _query.isEmpty
          ? const _SearchSuggestions()
          : results.isEmpty
              ? const Center(
                  child: Text('没有找到相关记录',
                      style: TextStyle(color: AppColors.textSecondary)))
              : ListView.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: .5, indent: 76),
                  itemBuilder: (context, index) =>
                      _ResultTile(result: results[index]),
                ),
    );
  }
}

class _SearchResult {
  const _SearchResult(this.conversation, this.message);

  final Conversation conversation;
  final ChatMessage? message;
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result});

  final _SearchResult result;

  @override
  Widget build(BuildContext context) {
    final message = result.message;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: ChatAvatar(
          label: result.conversation.name,
          color: result.conversation.avatarColor),
      title: Text(result.conversation.name,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        message?.content ?? result.conversation.preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: message == null
          ? null
          : Text(message.time, style: Theme.of(context).textTheme.bodySmall),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => ChatDetailPage(conversation: result.conversation)),
      ),
    );
  }
}

class _SearchSuggestions extends StatelessWidget {
  const _SearchSuggestions();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 36),
      child: Column(
        children: [
          Text('搜索指定内容',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
          SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Suggestion(icon: Icons.person_outline_rounded, label: '联系人'),
              _Suggestion(
                  icon: Icons.chat_bubble_outline_rounded, label: '聊天记录'),
              _Suggestion(icon: Icons.image_outlined, label: '图片与文件'),
            ],
          ),
          SizedBox(height: 28),
          Text('所有搜索都在设备本地完成',
              style: TextStyle(fontSize: 12, color: Color(0xFF999999))),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.accent, size: 27),
        const SizedBox(height: 7),
        Text(label, style: const TextStyle(fontSize: 14)),
      ],
    );
  }
}
