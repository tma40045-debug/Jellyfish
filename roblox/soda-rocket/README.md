# シュワッと発射！ソーダロケット

炭酸ボトルを振って空へ打ち上げ、飛んだ高さで出てくる「アワっこ」を集める Roblox ゲームです。
企画書の内容（10エリア・60種類のアワっこ・強化・転生・王冠ショップ・Robux課金・定期イベント）がすべて入っています。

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
4. 着地すると、届いたエリアのアワっこが出てくる。強い子から順に冷蔵庫に入り、毎秒コインを生む。上位3匹は後ろについて歩く。
5. 左の「強化」で腕トレ・ボトル・フレーバー・追いシュワ・冷蔵庫の枠を買う。
6. 3秒以内にほかの人と一緒に打つと「カンパイ」で高さが伸びる（最大×1.6）。
7. 月のサイダー湖（40,000 m）に届いたら「転生」できる。コインと強化は最初に戻るが、収入が増えて王冠がもらえる。王冠で「高さ・運・コイン」をずっと強くできる。

複数人の動きは、Studio の Test → Clients and Servers で2〜3人を起動して確かめられる。

## 公開して売る前にやること

### 1. 課金の商品を登録する

1. [Creator Hub](https://create.roblox.com/) で自分のゲームを開き、Monetization → Passes でゲームパスを6つ、Developer Products で開発者製品を7つ作る。
   名前・説明・価格は `src/shared/Config.luau` の `Config.GamePasses` と `Config.Products` を参考にする。
2. 発行された ID を、`Config.luau` の同じ商品の `id = 0` のところに書き込む。
3. `price` は画面に出す目安なので、Creator Hub で決めた価格と同じ数字にそろえる。

ID が 0 の商品は、ショップに「準備中」と出て買えない。

| ゲームパス | 目安の価格 | 効果 |
| --- | --- | --- |
| VIP | 99 R$ | 名前の上とチャットに VIP マーク、金色のボトル |
| 冷蔵庫+4 | 149 R$ | 冷蔵庫の枠がずっと4つ増える |
| オートシェイク | 199 R$ | 自動で振って発射（最高ボーナスはなし） |
| コイン2倍 | 299 R$ | 毎秒コインがずっと2倍 |
| ラッキーフレーバー | 349 R$ | 運がずっと×1.5 |
| ダブル発射 | 399 R$ | 1回でアワっこが2匹出る |

| 開発者製品 | 目安の価格 | 効果 |
| --- | --- | --- |
| スターターパック | 79 R$ | 運×2を30分、レア確定1匹、冷蔵庫+1（中身は1回だけ） |
| 暴発ガード×10 | 29 R$ | 次の10回は運の暴発なし |
| 運ブースト（小） | 39 R$ | 運×2を15分 |
| 運ブースト（大） | 99 R$ | 運×5を15分 |
| コインパック（小） | 49 R$ | 今の毎秒コインの10分ぶん |
| コインパック（大） | 199 R$ | 今の毎秒コインの1時間ぶん |
| フィズタイム発動 | 149 R$ | サーバー全員に5分間フィズタイム |

Robux でガチャ（中身がランダムな商品）は売っていない。Roblox のルールで、ランダムな中身を売るときは事前に確率を見せる必要があるため。

### 2. 効果音と BGM を差し替える

いまは Roblox に最初から入っている音を仮に使っている。
Creator Store（クリエイターストア）で好きな音を選び、`src/client/Sounds.luau` の `SOUND_IDS` を `"rbxassetid://数字"` に書き換える。BGM（`bgm`）は空なので、曲のIDを入れると流れる。

### 3. そのほか

- Game Settings で年齢区分のアンケート（Experience Questionnaire）に答える。
- アイコンとサムネイル（コーラが噴き出す瞬間がおすすめ）を用意する。
- 発売直後は、テスト用に自分のアカウントで全部の商品を1回ずつ買って、受け取れるか確かめる（Studio のテストでは Robux は減らない）。

## データの保護

同じアカウントで2つのサーバーに同時に入ったとき、古いデータで新しいデータを上書きしないように「使用中ロック」をかけて保存している（`src/shared/DataLock.luau`）。
あとから入ったほうは、先に入っているほうが終わるまで待ち、30秒待っても終わらなければ「ほかの場所でプレイ中」と表示して入れない。
サーバーが落ちてロックが残った場合は、15分たつと自動で外れる。

Robux の購入は、購入IDを覚えてから保存し、保存できたときだけ「受け取り済み」と Roblox に返す。そのため二重にもらったり、払ったのにもらえなかったりしない。

## ファイル構成

| 場所 | 中身 |
| --- | --- |
| `src/shared/Config.luau` | 数値・名前・商品をすべて集めたところ。バランス調整はここだけを直す |
| `src/shared/Rules.luau` | 計算と抽選のルール（高さ、暴発、運、冷蔵庫、強化、転生、王冠、課金の効果） |
| `src/shared/DataLock.luau` | セーブの使用中ロック |
| `src/shared/Format.luau` | 「1.2万」「35億」のような数字の表示 |
| `src/server/LaunchService.luau` | 振る → 発射 → 追いシュワ → 着地 → アワっこ獲得、オートシェイク（すべてサーバーで判定） |
| `src/server/PlayerData.luau` | データの読み込み・保存、おかえりボーナス、表示への反映 |
| `src/server/Monetization.luau` | ゲームパスと開発者製品 |
| `src/server/Shop.luau` | 強化ショップ・転生・王冠ショップ |
| `src/server/PetFollowers.luau` | 後ろについて歩くアワっこの3D表示 |
| `src/server/Economy.luau` | 毎秒コイン |
| `src/server/FizzTime.luau` | ゴールデンフィズタイム（20分ごとに2分、課金でも発動） |
| `src/server/World.luau` | 公園のマップ（Studio で作ったマップ `Park` があればそちらを使う） |
| `src/client/Ui.luau` | 画面の部品 |
| `src/client/Main.client.luau` | 入力と演出（ゲージ、打ち上げカメラ、泡、結果カード、ショップ、転生） |
| `src/client/Sounds.luau` | 効果音と BGM |
| `tests/` | ルールとロックのテスト、進み方のシミュレーション |

## テスト

Roblox の外で、ルール部分（`src/shared`）をテストできる。Rust が入っていれば次のコマンドで実行できる。

```sh
cargo build --release --manifest-path tools/luaurun/Cargo.toml
./tools/luaurun/target/release/luaurun tests/RulesSpec.luau     # ルールのテスト
./tools/luaurun/target/release/luaurun tests/DataLockSpec.luau  # セーブのロックのテスト
./tools/luaurun/target/release/luaurun tests/Pacing.luau        # 各エリアに届くまでの時間のシミュレーション
./tools/luaurun/target/release/luaurun --check $(find src tests -name '*.luau')  # 構文チェック
```

`Config.luau` の数値を変えたら `tests/Pacing.luau` を実行して、エリア3まで約10分・エリア6まで約2時間・エリア10まで約13時間になっているかを確かめる。

## まだ入っていないもの

- アワっこのトレード（企画書ではエリア6で解放）
- 本物の3Dモデル（いまはパーツを組み合わせた丸い体。`PetFollowers.luau` の `makePetModel` を差し替える）
