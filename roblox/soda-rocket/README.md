# シュワッと発射！ソーダロケット

炭酸ボトルを振って空へ打ち上げ、飛んだ高さで出てくる「アワっこ」を集める Roblox ゲームです。
企画書の「1週目：遊べる最小版」と、2〜3週目の一部（強化ショップ、追いシュワ、変異、カンパイコンボ、フィズタイム、おかえりボーナス）が入っています。

## Studio で開く

いちばん簡単な方法：

1. `build/SodaRocket.rbxlx` を Roblox Studio で開く（ファイルをダブルクリックするか、Studio の File → Open from File）。
2. Play ボタンで遊べる。

保存も試すときは、一度 Roblox に公開してから Game Settings → Security → 「Enable Studio Access to API Services」をオンにする。
オフのままでも遊べるが、データは保存されない。

### Rojo で同期する（コードを編集しながら作る場合）

1. [Rojo](https://rojo.space/) と Studio の Rojo プラグインを入れる。
2. このフォルダで `rojo serve` を実行し、Studio のプラグインから Connect する。
3. `src/` のファイルを保存すると、Studio にすぐ反映される。

場所ファイルを作り直すときは `rojo build default.project.json -o build/SodaRocket.rbxlx`。

## 遊び方

1. 「長押しで ふる！」ボタンを押し続けると、右のゲージがたまる。
2. 黄色いところ（0.90〜0.98）で離すと「シュワ最高！」で高さ×1.3。欲張りすぎると暴発して高さ30%。
3. 飛んでいる間に出る「シュワ!」の泡をタップすると、1回ごとに高さ+15%。
4. 着地すると、届いたエリアのアワっこが出てくる。強い子から順に冷蔵庫に入り、毎秒コインを生む。
5. 左の「強化」で腕トレ・ボトル・フレーバー・追いシュワ・冷蔵庫の枠を買う。
6. 3秒以内にほかの人と一緒に打つと「カンパイ」で高さが伸びる（最大×1.6）。

複数人の動きは、Studio の Test → Clients and Servers で2〜3人を起動して確かめられる。

## ファイル構成

| 場所 | 中身 |
| --- | --- |
| `src/shared/Config.luau` | 数値をすべて集めたところ。バランス調整はここだけを直す |
| `src/shared/Rules.luau` | 計算と抽選のルール（高さ、暴発、レア度、冷蔵庫、強化） |
| `src/shared/Format.luau` | 「1.2万」「35億」のような数字の表示 |
| `src/server/LaunchService.luau` | 振る → 発射 → 追いシュワ → 着地 → アワっこ獲得（すべてサーバーで判定） |
| `src/server/PlayerData.luau` | データの読み込み・保存、おかえりボーナス、表示への反映 |
| `src/server/Economy.luau` | 毎秒コイン |
| `src/server/Shop.luau` | 強化ショップ |
| `src/server/FizzTime.luau` | ゴールデンフィズタイム（20分ごとに2分、変異2倍） |
| `src/server/World.luau` | 公園のマップ（Studio で作ったマップ `Park` があればそちらを使う） |
| `src/client/Ui.luau` | 画面の部品 |
| `src/client/Main.client.luau` | 入力と演出（ゲージ、打ち上げカメラ、泡、結果カード） |
| `tests/` | ルールのテストと、進み方のシミュレーション |

## テスト

Roblox の外で、ルール部分（`src/shared`）をテストできる。Rust が入っていれば次のコマンドで実行できる。

```sh
cargo build --release --manifest-path tools/luaurun/Cargo.toml
./tools/luaurun/target/release/luaurun tests/RulesSpec.luau   # ルールのテスト
./tools/luaurun/target/release/luaurun tests/Pacing.luau      # 各エリアに届くまでの時間のシミュレーション
./tools/luaurun/target/release/luaurun --check $(find src tests -name '*.luau')  # 構文チェック
```

`Config.luau` の数値を変えたら `tests/Pacing.luau` を実行して、エリア3まで約10分・エリア6まで約2時間になっているかを確かめる。

## まだ入っていないもの

- 転生（リボトル）と王冠ショップ
- Robux 課金（ゲームパス・開発者製品）
- エリア7〜10
- アワっこの3Dモデル、効果音、BGM
- 同じアカウントで2台同時に入ったときのデータ保護（公開前に ProfileStore などへ置き換える）
