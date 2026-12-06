<div align="center">

<h1>AndroidAuto-launcher</h1>

<p><b>Android Auto の Desktop Head Unit（DHU） を Windows でワンクリック起動するバッチファイルです。</b><br>
<code>adb forward</code> と DHU 本体の起動を <code>dhu.bat</code> 1 本にまとめています。</p>

<p>
<a href="#事前準備初回のみ"><b>事前準備</b></a> ·
<a href="#使い方"><b>使い方</b></a> ·
<a href="#トラブルシューティング"><b>トラブルシューティング</b></a>
</p>

<p>
<img src="https://img.shields.io/badge/Windows-.bat-3DDC84?style=flat" alt="Windows .bat">
<img src="https://img.shields.io/badge/Android%20Auto-DHU-3DDC84?style=flat" alt="Android Auto DHU">
<a href="LICENSE"><img src="https://img.shields.io/github/license/kotaooka/AndroidAuto-launcher?style=flat&color=3DDC84" alt="License"></a>
</p>

</div>

## 動作環境

- Windows 11 / PowerShell またはエクスプローラーからのダブルクリック
- Android SDK（既定パス `%LOCALAPPDATA%\Android\Sdk`）
  - SDK Platform-Tools（`adb`）
  - Android Auto Desktop Head Unit Emulator（SDK Manager の「SDK Tools」タブで導入）
- Android Auto が入った Android 端末と USB ケーブル

## 事前準備（初回のみ）

1. **端末で USB デバッグを有効化**
   設定 → デバイス情報 → ビルド番号を 7 回タップ → 開発者向けオプション → USB デバッグを ON。
2. **Android Auto の開発者モードを有効化**
   Android Auto の設定画面で「バージョン」を 10 回タップ → 開発者向け設定を有効化。
3. **SDK Manager で DHU を導入**
   Android Studio → SDK Manager → SDK Tools → 「Android Auto Desktop Head Unit Emulator」にチェック。
   `%LOCALAPPDATA%\Android\Sdk\extras\google\auto\desktop-head-unit.exe` が存在すれば OK。

## 使い方

1. 端末を PC に USB 接続し、USB デバッグを許可する。
2. Android Auto の右上メニュー（︙）→ **「ヘッドユニット サーバーを起動」** を実行する。
3. `dhu.bat` をダブルクリック、または PowerShell から実行する。

```powershell
.\dhu.bat
```

引数はそのまま `desktop-head-unit.exe` に渡されます（`%*`）。DHU のオプションは公式ドキュメントを参照してください。

```powershell
.\dhu.bat --help
```

## 処理の流れ

```mermaid
flowchart TD
    A["dhu.bat を実行"] --> B["adb を探す<br>PATH → SDK 内 platform-tools"]
    B --> C{"desktop-head-unit.exe<br>がある？"}
    C -- ない --> E1["エラー表示して終了"]
    C -- ある --> D{"ANDROID_SERIAL<br>が設定済み？"}
    D -- はい --> G["接続先に決定"]
    D -- いいえ --> F{"状態が device の<br>端末は何台？"}
    F -- 0 台 --> E2["adb devices の結果を<br>表示して終了"]
    F -- 1 台 --> G
    F -- 2 台以上 --> S["一覧から番号で選ぶ<br>（Enter で USB 実機）"]
    S -- 正しい番号 --> G
    S -- 誤った番号 --> E1
    G --> H{"adb get-state<br>で接続を確認"}
    H -- 失敗 --> E2
    H -- 成功 --> I["adb forward<br>tcp:5277 tcp:5277"]
    I -- 失敗 --> E1
    I -- 成功 --> J["DHU を起動"]
    J -- 異常終了 --> E3["終了コードを表示して一時停止"]
```

| 手順 | 内容 | 失敗時 |
|---|---|---|
| 1 | `adb` を探す（PATH 優先、無ければ SDK 内 `platform-tools\adb.exe`） | — |
| 2 | `desktop-head-unit.exe` の存在確認 | エラー表示して終了 |
| 3 | 接続先の端末を決める（下記「複数の端末がつながっている場合」） | `adb devices` の結果を表示して終了 |
| 4 | `adb -s <シリアル> get-state` で端末接続確認 | `adb devices` の結果を表示して終了 |
| 5 | `adb -s <シリアル> forward tcp:5277 tcp:5277`（ヘッドユニットサーバーへの転送） | エラー表示して終了 |
| 6 | DHU のディレクトリへ移動して起動 | 異常終了したら終了コードを表示して一時停止 |

エラーで終わるときは `pause` で止まるので、ダブルクリックで起動してもメッセージを読めます。

### 複数の端末がつながっている場合

`adb devices` に複数の端末が並んでいる場合（Wi-Fi 接続の端末やエミュレーターなど）は、次の順で接続先を決めます。

1. 環境変数 `ANDROID_SERIAL` が設定されていればその端末を使う。
2. 状態が `device` の端末が 1 台ならそれを使う。
3. 2 台以上なら一覧を表示し、番号で選ぶ。USB 接続の実機（シリアルが `IP:ポート`・`._adb-tls-` を含むワイヤレスデバッグ名・`emulator-` のいずれでもないもの）があれば、Enter だけでその端末を選べる。

```
接続先の端末を選んでください。
  1: ABC123XYZ0  [USB]
  2: 192.168.0.10:5555  [Wi-Fi]
  3: 192.168.0.11:5555  [Wi-Fi]
  4: emulator-5554  [エミュレータ]
番号 [Enter で 1]:
```

接続先を固定したい場合は、先にシリアルを指定してから実行します。

```powershell
$env:ANDROID_SERIAL = "ABC123XYZ0"
.\dhu.bat
```

## トラブルシューティング

| 症状 | 原因と対処 |
|---|---|
| `[エラー] DHU が見つかりません` | DHU 未導入、または SDK が既定パス以外。`dhu.bat` の `set "SDK=..."` の行を実際のパスに書き換える。 |
| `[エラー] スマホが認識されていません` | 一緒に表示される `adb devices` の結果を見る。一覧が空ならケーブルが充電専用かドライバ未導入。`unauthorized` ならスマホ側で USB デバッグを許可。`offline` なら USB を挿し直す。 |
| DHU が「Waiting for phone」のまま | 端末側でヘッドユニットサーバーが止まっている。Android Auto のメニューから起動し直す。 |
| 文字化けする | `dhu.bat` は UTF-8（CRLF）で保存し、`chcp 65001` でコードページを切り替えている。編集時は UTF-8 のまま保存する（Shift_JIS で保存すると日本語メッセージが化ける）。 |

## 参考

- Android Developers: Test Android apps for cars using the Desktop Head Unit
  https://developer.android.com/training/cars/testing/dhu

## ファイル構成

```
AndroidAuto-launcher/
├── dhu.bat     起動用バッチ
└── README.md
```
