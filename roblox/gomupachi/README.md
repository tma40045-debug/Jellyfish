# ゴムパチ！カチコチ怪獣をぶっこわせ（第3弾）

カチコチ怪獣に固められた昭和の町を、ゴムパチ（スリングショット）で壊して元に戻すゲーム。
壊すと中から「なかま」が出てきて、秘密基地でコインを稼ぐ。企画書は Claude の「第3弾 スリングショット企画書」。

## 今入っているもの（最初の遊べる版）

- ねらう → 長押しで引く → 黄色で離す（ジャスト）→ 弱点に当てる、の撃ち方（引きすぎるとゴムが切れる）
- 10エリア（土管の空き地〜ダイヤ火山）、各エリア12体の相手とボス。ボスを倒すと次のエリアが開く
- 弾が弱いと「カキン！」と跳ね返される。弾は駄菓子屋で買う（エリア5からは欠片で作る）
- 強化：ゴム（威力）と本体（木の枝〜ダイヤ）
- なかま：壊すとときどき出る。ジャストや弱点でとどめを刺すとレアが出やすい（お金で買うくじは無し）
- 秘密基地の強いなかまがコインを稼ぐ（いない間も半分だけ稼ぐ）。上位3匹は横についてくる
- 上に積んだ相手は、下を壊すと連鎖して崩れる。続けて壊すとコンボ（D〜S）
- 破片が飛び散る演出、ダメージの数字、テロップ、BGM・効果音、Studio だけの音テスト
- セーブ（二重ログイン対策つき）、ゲームパス・開発者製品（ID は 0 のまま。作ったら Config に入れる）

## まだ入っていないもの

- 毎日のタイムアタックとランキング、ゴースト
- 15分ごとのカチコチ怪獣（サーバー全員のボス戦）、みんなで引く巨大ゴムパチ
- 転生（町の感謝メダル）
- 秘密基地の建物（今はパネルの一覧と、ついてくる3匹だけ）
- 専用の BGM・効果音（今はソーダロケットの音を使っている）

## 開き方

`build/Gomupachi.rbxlx` を Roblox Studio で開いて ▶ プレイ。
ソーダロケットとは別のゲームとして公開する（「新しいバーチャル空間を作成」）。

## 操作

- パソコン：マウスでねらって、左ボタンを長押し → 離す
- スマホ：画面の真ん中の印でねらい（画面をなぞってカメラを回す）、「長押しで引く！」ボタンを長押し → 離す

## ファイル

| 場所 | 中身 |
| --- | --- |
| `src/shared/Config.luau` | 数値（エリア・弾・本体・なかま・商品） |
| `src/shared/Rules.luau` | 計算と抽選（テストできる純粋な関数） |
| `src/shared/Ballistics.luau` | 弾の飛び方（サーバーと画面で同じ式） |
| `src/server/ShotService.luau` | 撃つ・当たり判定（サーバーで決める） |
| `src/server/TargetService.luau` | 相手の出現・体力・破壊・ごほうび |
| `src/server/World.luau` | 町の組み立て |
| `src/client/Main.client.luau` | ねらい・ゲージ・弾の見た目・画面の更新 |

## テスト

ソーダロケットの `tools/luaurun` を使う（先に `cargo build --release --manifest-path ../soda-rocket/tools/luaurun/Cargo.toml`）。

```sh
../soda-rocket/tools/luaurun/target/release/luaurun tests/RulesSpec.luau     # ルールのテスト
../soda-rocket/tools/luaurun/target/release/luaurun tests/DataLockSpec.luau  # セーブのロックのテスト
../soda-rocket/tools/luaurun/target/release/luaurun tests/Pacing.luau        # 各エリアに着くまでの時間
selene src
rojo build -o build/Gomupachi.rbxlx
```

進む速さの今の結果（シミュレーション）：エリア3まで約17分、エリア5まで約1時間16分、エリア10まで約13時間40分。
