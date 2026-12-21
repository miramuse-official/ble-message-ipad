import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// Android側と共通のUUID（android/BlePeripheral.kt と同じ値）
const String serviceUuid = "0000ABCD-0000-1000-8000-00805F9B34FB";
const String messageCharUuid = "0000ABCE-0000-1000-8000-00805F9B34FB";

void main() {
  runApp(const BleMessageApp());
}

class BleMessageApp extends StatelessWidget {
  const BleMessageApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BLEメッセージ受信',
      theme: ThemeData(useMaterial3: true),
      home: const ReceivePage(),
    );
  }
}

class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key});

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  String _receivedText = '（まだ何も届いていません）';
  String _status = 'Bluetoothを準備中…';
  BluetoothDevice? _device;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<List<int>>? _notifySubscription;
  StreamSubscription<bool>? _scanningSubscription;
  bool _isConnecting = false;
  bool _scanWatcherAdded = false;

  // 受信した断片をためる場所
  final Map<int, Uint8List> _chunks = {};
  int _expectedTotalLength = 0;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _notifySubscription?.cancel();
    _scanningSubscription?.cancel();
    _device?.disconnect();
    super.dispose();
  }

  /// Android（ペリフェラル）を探す
  /// タイムアウトなしで探し続け、止まったら自動で再開する
  Future<void> _startScan() async {
    if (_isConnecting) return;
    setState(() => _status = 'Androidを探しています…');

    // Bluetoothがオンになるまで待つ
    await FlutterBluePlus.adapterState
        .where((state) => state == BluetoothAdapterState.on)
        .first;

    await FlutterBluePlus.stopScan();
    _scanSubscription?.cancel();
    _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
      if (_isConnecting || _device != null) return;
      for (final result in results) {
        _connect(result.device);
        break; // 最初に見つけた機器に接続する
      }
    });

    // スキャンが止まったら自動で探し直す（1回だけ登録）
    if (!_scanWatcherAdded) {
      _scanWatcherAdded = true;
      _scanningSubscription = FlutterBluePlus.isScanning.listen((scanning) {
        if (!scanning && _device == null && !_isConnecting) {
          _startScan();
        }
      });
    }

    // timeoutを指定しない＝止まるまで探し続ける
    await FlutterBluePlus.startScan(
      withServices: [Guid(serviceUuid)],
    );
  }

  /// 見つけたAndroidに接続し、通知を受け取る準備をする
  Future<void> _connect(BluetoothDevice device) async {
    if (_isConnecting || _device != null) return;
    _isConnecting = true;
    await FlutterBluePlus.stopScan();
    _scanSubscription?.cancel();
    _device = device;

    _connectionSubscription =
        device.connectionState.listen((state) async {
      if (state == BluetoothConnectionState.connected) {
        _isConnecting = false;
        setState(() => _status = '接続しました。メッセージを待っています…');
        await _subscribe(device);
      } else if (state == BluetoothConnectionState.disconnected) {
        _isConnecting = false;
        _device = null;
        setState(() {
          _status = '切断されました。再検索します…';
        });
        _startScan(); // 切れたら再び探す
      }
    });

    try {
      await device.connect(autoConnect: false);
    } catch (_) {
      _isConnecting = false;
      _device = null;
      _startScan();
    }
  }

  /// メッセージ用キャラクタリスティックを見つけて通知を購読する
  Future<void> _subscribe(BluetoothDevice device) async {
    final services = await device.discoverServices();
    for (final service in services) {
      if (service.uuid.toString().toLowerCase() != serviceUuid) continue;
      for (final characteristic in service.characteristics) {
        if (characteristic.uuid.toString().toLowerCase() !=
            messageCharUuid) {
          continue;
        }
        await characteristic.setNotifyValue(true);
        _notifySubscription =
            characteristic.onValueReceived.listen(_handleFrame);
        return;
      }
    }
  }

  /// 届いた断片（フレーム）を組み立てる
  /// フレーム構成：[全体の長さ 2バイト][チャンク番号 1バイト][データ]
  void _handleFrame(List<int> data) {
    if (data.length < 3) return;
    final totalLength = (data[0] << 8) | data[1];
    final chunkIndex = data[2];
    final payload = Uint8List.fromList(data.sublist(3));

    // 新しい文字列の始まりなら、ためていた断片をリセットする
    if (chunkIndex == 0) {
      _chunks.clear();
      _expectedTotalLength = totalLength;
    }
    _chunks[chunkIndex] = payload;

    // ためたデータの合計が全体の長さに達したら文字列に戻す
    final assembledSize =
        _chunks.values.fold<int>(0, (sum, chunk) => sum + chunk.length);
    if (assembledSize < _expectedTotalLength || _expectedTotalLength == 0) {
      return;
    }

    final full = BytesBuilder();
    for (final index in _chunks.keys.toList()..sort()) {
      full.add(_chunks[index]!);
    }
    final bytes = full.toBytes().sublist(0, _expectedTotalLength);
    final text = utf8.decode(bytes, allowMalformed: true);
    _chunks.clear();

    setState(() {
      _receivedText = text;
      _status = '受信：${DateTime.now().toLocal()}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BLEメッセージ受信')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_status, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () async {
                await FlutterBluePlus.stopScan();
                _device = null;
                _isConnecting = false;
                _startScan();
              },
              child: const Text('再検索する'),
            ),
            const SizedBox(height: 12),
            const Text('届いたメッセージ', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _receivedText,
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
