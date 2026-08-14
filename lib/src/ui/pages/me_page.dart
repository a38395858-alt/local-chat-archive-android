import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/chat_import_service.dart';
import '../../data/remote_sync_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/avatar.dart';

class MePage extends StatelessWidget {
  const MePage({
    required this.onImport,
    required this.onExportTemplate,
    required this.importing,
    this.archive,
    this.remoteConfig,
    this.syncing = false,
    required this.onConfigureRemote,
    required this.onSyncRemote,
    super.key,
  });

  final Future<void> Function() onImport;
  final Future<void> Function() onExportTemplate;
  final bool importing;
  final ImportedChatArchive? archive;
  final RemoteSyncConfig? remoteConfig;
  final bool syncing;
  final Future<void> Function(String serverUrl, String deviceToken)
      onConfigureRemote;
  final Future<void> Function() onSyncRemote;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(24, 28, 20, 28),
          child: Row(
            children: [
              ChatAvatar(
                label: archive?.accountName ?? '本地用户',
                color: const Color(0xFF5B8DAF),
                assetPath:
                    archive?.accountAvatar ?? 'assets/chat_media/my_avatar.png',
                size: 66,
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(archive?.accountName ?? '本地用户',
                        style: const TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(
                        remoteConfig?.isConfigured == true
                            ? '已连接远程管理 · 同步后离线可看'
                            : '聊天记录保存在本机',
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Icon(
                remoteConfig?.isConfigured == true
                    ? Icons.cloud_done_outlined
                    : Icons.lock_outline_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        _SettingTile(
          key: const Key('remote_sync_config'),
          icon: Icons.cloud_outlined,
          title: '远程管理配置',
          trailingText: remoteConfig?.isConfigured == true ? '已配置' : '未配置',
          onTap: () => _showRemoteConfig(context),
        ),
        _SettingTile(
          key: const Key('remote_sync_now'),
          icon: Icons.sync_rounded,
          title: syncing ? '正在同步…' : '立即同步远程记录',
          trailingText: remoteConfig?.lastVersion == null
              ? null
              : '版本 ${remoteConfig!.lastVersion}',
          onTap: remoteConfig?.isConfigured == true && !syncing
              ? onSyncRemote
              : null,
        ),
        const SizedBox(height: 9),
        _SettingTile(
          key: const Key('import_chat_records'),
          icon: Icons.inventory_2_outlined,
          title: importing ? '正在导入…' : '导入聊天记录',
          trailingText: archive == null ? null : '${archive!.messageCount} 条',
          onTap: importing ? null : onImport,
        ),
        _SettingTile(
          key: const Key('export_chat_template'),
          icon: Icons.download_outlined,
          title: '导出格式模板',
          onTap: onExportTemplate,
        ),
        _SettingTile(
          icon: Icons.storage_rounded,
          title: '本地记录',
          trailingText: archive == null
              ? '尚未导入'
              : '${archive!.conversations.length} 个会话 · ${_sizeText(archive!.byteLength)}',
          onTap: () => _showArchiveInfo(context),
        ),
        const SizedBox(height: 9),
        _SettingTile(
          icon: Icons.info_outline_rounded,
          title: '导入格式说明',
          onTap: () => _showFormatHelp(context),
        ),
        _SettingTile(
          icon: Icons.info_outline_rounded,
          title: '关于本地聊记',
          onTap: () => showAboutDialog(
            context: context,
            applicationName: '本地聊记',
            applicationVersion: '0.7.0',
            applicationLegalese: '离线只读聊天记录查看器\n非腾讯官方产品，不提供即时通讯功能。',
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(30, 28, 30, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off_rounded, size: 15, color: Color(0xFF8A8A8A)),
              SizedBox(width: 6),
              Text('本地导入不会上传；远程同步仅连接已配置服务器',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8A8A8A))),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showRemoteConfig(BuildContext context) async {
    final serverController = TextEditingController(
      text: remoteConfig?.serverUrl ?? '',
    );
    final tokenController = TextEditingController(
      text: remoteConfig?.deviceToken ?? '',
    );
    String? errorText;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('远程管理配置'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '填写部署后的 HTTPS 服务器地址和设备同步密钥。管理密码不要填写到手机。',
                  style: TextStyle(height: 1.5),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: serverController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '服务器地址',
                    hintText: 'https://chat.example.com',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenController,
                  obscureText: true,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '设备同步密钥',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(errorText!,
                      style: const TextStyle(color: Colors.red, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await onConfigureRemote(
                    serverController.text,
                    tokenController.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } on FormatException catch (error) {
                  setDialogState(() => errorText = error.message);
                } on PlatformException catch (error) {
                  setDialogState(
                    () => errorText = error.message ?? '保存配置失败',
                  );
                }
              },
              child: const Text('保存并同步'),
            ),
          ],
        ),
      ),
    );
    serverController.dispose();
    tokenController.dispose();
  }

  void _showArchiveInfo(BuildContext context) {
    final current = archive;
    final message = current == null
        ? '还没有导入聊天记录。\n支持选择 JSON 或 NDJSON 文件。'
        : '文件：${current.fileName}\n会话：${current.conversations.length} 个\n消息：${current.messageCount} 条\n大小：${_sizeText(current.byteLength)}';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('本地记录'),
        content: Text(message, style: const TextStyle(height: 1.6)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('关闭')),
        ],
      ),
    );
  }

  void _showFormatHelp(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('导入格式',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              SizedBox(height: 14),
              Text(
                  '推荐先导出标准模板，按模板填写后再导入。标准 JSON 使用 schemaVersion: 1 和 conversations 数组。',
                  style: TextStyle(height: 1.55)),
              SizedBox(height: 10),
              SelectableText(
                '{"schemaVersion":1,"conversations":[{"name":"联系人","messages":[{"time":"10:26","kind":"text","content":"你好","isMine":false}]}]}',
                style: TextStyle(
                    fontSize: 12, height: 1.5, color: AppColors.textSecondary),
              ),
              SizedBox(height: 12),
              Text(
                  '必填：name、messages、普通消息的 content。可选：kind、senderName、detail、preview、memberCount。所有数据只保存在应用私有目录。',
                  style:
                      TextStyle(height: 1.55, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }

  String _sizeText(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
    super.key,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: ListTile(
        minTileHeight: 58,
        leading: Icon(icon, size: 25, color: const Color(0xFF4E8A68)),
        title: Text(title, style: const TextStyle(fontSize: 16)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingText != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Text(
                  trailingText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4B4B4)),
          ],
        ),
        shape: const Border(
            bottom: BorderSide(color: AppColors.divider, width: .5)),
        onTap: onTap,
      ),
    );
  }
}
