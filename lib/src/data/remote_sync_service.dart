import 'package:flutter/services.dart';

import 'chat_import_service.dart';

class RemoteSyncConfig {
  const RemoteSyncConfig({
    required this.serverUrl,
    required this.deviceToken,
    this.lastVersion,
    this.lastSyncedAt,
  });

  final String serverUrl;
  final String deviceToken;
  final int? lastVersion;
  final String? lastSyncedAt;

  bool get isConfigured => serverUrl.isNotEmpty && deviceToken.isNotEmpty;
}

class RemoteSyncResult {
  const RemoteSyncResult({
    required this.archive,
    required this.version,
    required this.updatedAt,
    required this.changed,
  });

  final ImportedChatArchive archive;
  final int version;
  final String updatedAt;
  final bool changed;
}

class RemoteSyncService {
  const RemoteSyncService();

  static const _channel = MethodChannel(
    'com.localarchive.local_chat_archive/remote_sync',
  );
  static const _importService = ChatImportService();

  Future<RemoteSyncConfig> loadConfig() async {
    final value = await _channel.invokeMapMethod<String, Object?>(
      'loadRemoteConfig',
    );
    return RemoteSyncConfig(
      serverUrl: value?['serverUrl']?.toString() ?? '',
      deviceToken: value?['deviceToken']?.toString() ?? '',
      lastVersion: (value?['lastVersion'] as num?)?.toInt(),
      lastSyncedAt: value?['lastSyncedAt']?.toString(),
    );
  }

  Future<RemoteSyncConfig> saveConfig({
    required String serverUrl,
    required String deviceToken,
  }) async {
    final normalizedUrl = _normalizeServerUrl(serverUrl);
    final normalizedToken = deviceToken.trim();
    if (normalizedToken.length < 20) {
      throw const FormatException('设备同步密钥格式不正确');
    }
    await _channel.invokeMethod<void>('saveRemoteConfig', {
      'serverUrl': normalizedUrl,
      'deviceToken': normalizedToken,
    });
    return loadConfig();
  }

  Future<RemoteSyncResult> sync() async {
    final value = await _channel.invokeMapMethod<String, Object?>(
      'syncRemoteArchive',
    );
    if (value == null || value['content'] is! String) {
      throw const FormatException('服务器没有返回有效的聊天记录');
    }
    final content = value['content']! as String;
    final archive = _importService.parse(
      content,
      fileName: '远程聊天记录.json',
      byteLength: (value['byteLength'] as num?)?.toInt(),
    );
    return RemoteSyncResult(
      archive: archive,
      version: (value['version'] as num?)?.toInt() ?? 0,
      updatedAt: value['updatedAt']?.toString() ?? '',
      changed: value['changed'] != false,
    );
  }

  String _normalizeServerUrl(String value) {
    final text = value.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
      throw const FormatException('服务器地址格式不正确');
    }
    if (uri.scheme == 'https') return text;
    final localHosts = <String>{
      '127.0.0.1',
      'localhost',
      '10.0.2.2',
      '10.0.3.2',
    };
    if (uri.scheme != 'http' || !localHosts.contains(uri.host)) {
      throw const FormatException('公网服务器必须使用 HTTPS 地址');
    }
    return text;
  }
}
