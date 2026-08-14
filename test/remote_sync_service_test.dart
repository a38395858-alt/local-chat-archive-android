import 'package:flutter_test/flutter_test.dart';
import 'package:local_chat_archive/src/data/remote_sync_service.dart';

void main() {
  const service = RemoteSyncService();

  test('公网服务器必须使用 HTTPS', () async {
    expect(
      () => service.saveConfig(
        serverUrl: 'http://example.com',
        deviceToken: '12345678901234567890',
      ),
      throwsFormatException,
    );
  });

  test('设备同步密钥不能过短', () async {
    expect(
      () => service.saveConfig(
        serverUrl: 'https://example.com',
        deviceToken: 'short',
      ),
      throwsFormatException,
    );
  });
}
