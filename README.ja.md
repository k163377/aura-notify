# aura-notify

JSON で書いた演出を ASUS Aura のデバイスで光らせる PowerShell スクリプトです。演出のあいだだけ Armoury Crate から照明を借りるので、終わればいつもの照明に戻ります。Claude Code の hooks など、通知として使うのに向いています。

## 導入

### 前提

- Windows に Armoury Crate が入っていること（確認したのは 6.7.6）。Armoury Crate が `http://127.0.0.1:27339/AuraSDK` で提供している、Aura Ready Game SDK の REST API を使います（[資料](https://www.asus.com/microsite/aurareadygamesdk/game_sdk_restful.html)）。
- Windows PowerShell 5.1。管理者権限は要りません。

### インストール

`aura-notify.ps1` を任意のフォルダに置き、絶対パスで呼び出します。

実行ポリシーのためにスクリプトが実行できない場合は、自分のユーザーにローカルのスクリプトの実行を許可し、ダウンロードしたファイルのブロックを解除してください。

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
Unblock-File C:\path\to\aura-notify.ps1
```

### Claude Code の hooks で使う

`~/.claude/settings.json` の hooks に、スクリプトと演出ファイルを絶対パスで書いたコマンドを登録します。例えば、許可待ちのときに演出を流すには次のようにします。

```json
{
  "hooks": {
    "Notification": [
      {
        "matcher": "permission_prompt",
        "hooks": [
          {
            "type": "command",
            "async": true,
            "command": "powershell.exe -NoProfile -File \"C:/path/to/aura-notify.ps1\" \"C:/path/to/effect.json\""
          }
        ]
      }
    ]
  }
}
```

`"async": true` にすると、Claude Code は演出が終わるのを待ちません。

## 使い方

自分で作った演出ファイル（書き方は次の節）を渡して実行します。

```powershell
aura-notify.ps1 effect.json
```

- 演出ファイルは複数指定でき、指定した順に流れます（`aura-notify.ps1 a.json b.json`）。
- うまく動かないときは `-Log` を付けると、`%TEMP%\aura-notify.log` にログを書きます。
- 途中で止まって照明が戻らないときは、`aura-notify.ps1 -Release` で元に戻せます。

## 演出ファイル

ステップを並べた JSON の配列です。各ステップで全 LED を `color` にし、`duration` ミリ秒維持します。

```json
[
  { "color": "#FF2000", "duration": 400 },
  { "color": "#000000", "duration": 250 },
  { "color": "#FF2000", "duration": 1500 }
]
```

| キー | 値 |
|---|---|
| `color` | `#RRGGBB` |
| `duration` | ミリ秒 |

- 消灯は `#000000`（すべて 0）で表せます。
- ファイルは複数指定できるので、演出をパーツに分けておき、組み合わせて使えます。例えば、点滅のパーツを 2 回並べてから、色を保つパーツを流す、といった使い方です。
- `duration` には色を送る時間も含みます。送るのにかかる時間は、メモリと ARGB ヘッダーがある場合で普段は約 70 ms、ときにはそれ以上です。演出全体の長さを保つため、間に合わなかったステップは飛ばします。なめらかに変化させるときは、75 ms 前後のステップで少しずつ色を変えてください。ASUS は、Aura の制御をおよそ 60 ms 間隔で行うよう推奨しています（[資料](https://www.asus.com/microsite/aurareadydevportal/tips.html)）。
- `examples/` にサンプルがあります。自分の演出ファイルは、git の管理対象外の `effects/` に置けます。

## 補足

- 演出のあいだ、Armoury Crate のいつもの照明は止まります。最後のステップが終わると元に戻ります。
- 演出が始まるのは、実行してから 6 秒ほど後です。Armoury Crate が照明を明け渡すのにそれだけかかるためです。
- 実行が重なったときは、順番に流れます。

## ライセンス

[MIT](LICENSE)。ASUS とは関係のない非公式のツールです。ASUS、Aura、Armoury Crate は ASUSTeK Computer Inc. の商標です。
