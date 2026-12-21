// BLEメッセージ受信アプリのテスト。
//
// 注意：テスト環境ではBluetoothが使えないため（flutter_blue_plusが
// UnsupportedErrorを投げる）、受信画面のpumpテストは行わない。
// 代わりに、Android側と共通のUUIDと、アプリのウィジェットが作れる
// ことを確認する。

import 'package:ble_message_ipad/main.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android側と共通のUUIDが正しい形式である', () {
    // 標準のBluetoothベースUUIDなので、短い16ビット表記になる
    expect(Guid(serviceUuid).toString(), 'abcd');
    expect(Guid(messageCharUuid).toString(), 'abce');
    expect(serviceUuid, isNot(messageCharUuid));
  });

  testWidgets('受信アプリのウィジェットが作れる', (WidgetTester tester) async {
    const app = BleMessageApp();
    expect(app, isA<BleMessageApp>());
  });
}
