# iPad側アプリ（Flutter版）— WindowsからCodemagicでビルドする手順

## このフォルダの内容

```
flutter-ipad/
├── pubspec.yaml        … Flutterプロジェクトの設定（flutter_blue_plusを使用）
├── lib/main.dart       … iPad側の受信アプリ本体（Dart）
└── README.md           … このファイル
```

## 仕組み

- iPad側をFlutter（Dart）で作り直した。役割はセントラル（受信側）のみ。
- Android側はネイティブKotlinアプリのまま（別途ビルド中）。両者は同じUUID・同じ分割プロトコルで通信する。
- ビルドはWindowsではできないため、クラウドサービス「Codemagic」上のMacでビルドする。

## 必要なもの

1. Flutter SDK（WindowsのPCにインストールする。無料）
2. Codemagicのアカウント（無料枠あり。https://codemagic.io/）
3. Apple Developer Programへの登録（年99ドル）。iPadにアプリを入れるために必要
4. GitHubのアカウント（ソースコードをCodemagicに渡すため。無料）

## 手順

### 1. Flutterプロジェクトを作る

WindowsのPCで、コマンドプロンプトまたはPowerShellを開いて実行する：

```powershell
flutter create ble_message_ipad
cd ble_message_ipad
```

できたプロジェクトの `pubspec.yaml` と `lib/main.dart` を、このフォルダの同名ファイルで置き換える。

### 2. iOS用の設定を追加する

`ios/Runner/Info.plist` に以下を追加する（Bluetoothの使用目的の表示）：

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Androidから送られた文字列を表示するためBluetoothを使います</string>
```

### 3. GitHubに上げる

プロジェクトをGitHubの新しいリポジトリにプッシュする。

### 4. Codemagicでビルドする

1. Codemagicにログインし、GitHubリポジトリを連携する
2. ワークフローを「iOS」で作成し、以下を設定する：
   - Flutterのバージョン（pubspec.yamlの環境に合わせる）
   - 署名：Apple Developerのアカウントと証明書をCodemagicに登録する
   - ビルド対象：iOS（IPAを生成する）
3. 「Start build」を押す。クラウド上のMacでビルドされ、IPAファイルがダウンロードできる

### 5. iPadにインストールする

- TestFlight経由：CodemagicからApp Store ConnectにIPAを送り、TestFlightでiPadにインストールする（Apple Developer登録が必要）
- または、AltStoreを使ったサイドロード（無料だが7日ごとに更新が必要）

## 注意点

- iPadにアプリを入れるには、最終的にApple Developer Program（年99ドル）の登録が必要です。Codemagicの無料枠だけでは、署名なしのIPAは作れません。
- 通信距離は約10m、長い文章は分割して送るため数秒かかることがあります。
- 受信中はアプリを開いたままにしてください。バックグラウンドでは受信が止まることがあります。
