--!strict
-- ゲームの数値をすべてここに集めたモジュール。
-- バランス調整はこのファイルだけで済むようにして、ほかのスクリプトに数字を直書きしない。

local Config = {}

-- 数値は tests/Pacing.luau のシミュレーションで、エリア3まで約10分・エリア6まで約2時間になるよう調整した。

-- 空のエリア。height に届くとそのエリアに入る。
-- luck = 運の倍率、income = そのエリアのアワっこの収入倍率。
-- clockTime / tint は打ち上げ中の空の見た目（クライアントの演出用）。
Config.Layers = {
	{ name = "公園", height = 0, luck = 1.0, income = 1, clockTime = 14, tint = Color3.fromRGB(255, 255, 255) },
	{ name = "ビルの屋上", height = 50, luck = 1.2, income = 2, clockTime = 15.5, tint = Color3.fromRGB(255, 240, 220) },
	{ name = "雲の上", height = 300, luck = 1.5, income = 4, clockTime = 16.5, tint = Color3.fromRGB(230, 245, 255) },
	{ name = "カミナリ雲", height = 1500, luck = 2, income = 8, clockTime = 17.8, tint = Color3.fromRGB(200, 180, 255) },
	{ name = "オーロラ", height = 8000, luck = 3, income = 16, clockTime = 20, tint = Color3.fromRGB(170, 255, 210) },
	{ name = "月のサイダー湖", height = 40000, luck = 5, income = 32, clockTime = 0, tint = Color3.fromRGB(160, 230, 255) },
}

-- レア度。weight = 基本の重み、k = 運の効き方（運^k を重みに掛ける）、cps = 毎秒コインの基本値。
Config.Rarities = {
	{ name = "コモン", weight = 60, k = 0.0, cps = 1, color = Color3.fromRGB(200, 200, 200) },
	{ name = "アンコモン", weight = 25, k = 0.3, cps = 3, color = Color3.fromRGB(120, 220, 120) },
	{ name = "レア", weight = 10, k = 0.6, cps = 10, color = Color3.fromRGB(90, 160, 255) },
	{ name = "エピック", weight = 4, k = 0.9, cps = 40, color = Color3.fromRGB(190, 110, 255) },
	{ name = "レジェンド", weight = 0.9, k = 1.2, cps = 200, color = Color3.fromRGB(255, 190, 60) },
	{ name = "ミシック", weight = 0.1, k = 1.5, cps = 1500, color = Color3.fromRGB(255, 90, 140) },
}

-- アワっこの名前。PetNames[エリア番号][レア度番号]。
Config.PetNames = {
	{ "シュワネコ", "アワワン", "ラムネズミ", "サイダーリス", "コーラクマ", "キングシュワ" },
	{ "ハトソーダ", "アンテナアワ", "ネオンフィズ", "ビルスライム", "スカイボトル", "トップシュワドラ" },
	{ "クモアワ", "ワタアメフィズ", "シャボンウサギ", "ニジシャボン", "フワフワペガサス", "クラウドキング" },
	{ "ゴロゴロアワ", "ピリピリソーダ", "イナズマフグ", "サンダーシュワ", "ライジンボトル", "カミナリドラゴン" },
	{ "ヒカリアワ", "ユラユラフィズ", "オーロラジカ", "ミドリシャボン", "ポーラーフェニックス", "オーロラクイーン" },
	{ "ツキアワ", "サイダーガニ", "ウサギソーダ", "クレーターフィズ", "ルナボトル", "ツキノシュワオウ" },
}

-- 変異。レアな順に並べる（上から順に判定する）。chance は1回あたりの確率。
Config.Mutations = {
	{ name = "ギャラクシー", chance = 0.001, mult = 25 },
	{ name = "ニジイロ", chance = 0.005, mult = 10 },
	{ name = "キラキラ", chance = 0.02, mult = 4 },
	{ name = "キンキン", chance = 0.05, mult = 2 },
}

-- ガマン勝負（振る→暴発）の数値
Config.FillTime = 2.0 -- ゲージが0から1になるまでの秒数
Config.DangerStart = 0.85 -- ここから暴発の危険がある
Config.BustRate = 0.8 -- 暴発の確率 = (p - DangerStart) * BustRate（Tickごと）。0.96で離すと約12%で暴発
Config.PerfectMin = 0.90 -- 「シュワ最高！」の範囲
Config.PerfectMax = 0.98
Config.PerfectBonus = 1.3
Config.BustPenalty = 0.3 -- 暴発したときの高さの割合
Config.Tick = 0.1 -- 暴発判定の間隔（秒）

-- 飛行
Config.FlightTime = 5 -- 打ち上げ演出の秒数
Config.BoostBonus = 0.15 -- 追いシュワ1回あたりの高さボーナス
Config.MaxBoostLevel = 5

-- カンパイコンボ
Config.KanpaiWindow = 3 -- 前後この秒数以内に打った人を数える
Config.KanpaiBonus = 0.15 -- 1人あたりの高さボーナス
Config.KanpaiMaxPeople = 4 -- ボーナスの対象になる人数の上限（最大 ×1.6）

-- ボトル（高さの倍率）。最初の1つは持っている状態から始まる。
Config.Bottles = {
	{ name = "500ml", mult = 1, cost = 0 },
	{ name = "1.5L", mult = 1.5, cost = 300_000 },
	{ name = "2L", mult = 2, cost = 6_000_000 },
	{ name = "業務用タンク", mult = 3, cost = 300_000_000 },
	{ name = "消防車タンク", mult = 5, cost = 12_000_000_000 },
}

-- フレーバー（運の倍率）
Config.Flavors = {
	{ name = "ラムネ", luck = 1, cost = 0 },
	{ name = "コーラ", luck = 1.3, cost = 60_000 },
	{ name = "メロン", luck = 1.6, cost = 3_000_000 },
	{ name = "エナジー", luck = 2, cost = 120_000_000 },
	{ name = "宇宙サイダー", luck = 3, cost = 6_000_000_000 },
}

-- 追いシュワの回数を増やす価格。BoostCosts[今の回数] で次の回数に上がる。
Config.BoostCosts = { 30_000, 600_000, 12_000_000, 240_000_000 }

-- 冷蔵庫
Config.StartSlots = 4
Config.MaxSlots = 12
Config.MaxPets = 100 -- 持てるアワっこの上限。超えたら一番弱い子を自動で売る
Config.SellSeconds = 20 -- 自動売却の値段 = 毎秒コイン × この秒数

-- 経済
Config.StartCoins = 100
Config.MaxPowerLevel = 100
Config.OfflineRate = 0.3 -- 離れていた時間のうち、もらえる割合
Config.OfflineMaxSeconds = 8 * 60 * 60

-- ゴールデンフィズタイム
Config.FizzInterval = 20 * 60 -- 何秒ごとに始まるか
Config.FizzDuration = 120 -- 何秒続くか
Config.FizzMutationMult = 2

--[[
	腕トレのレベルから振る力を出す。
	@param level 腕トレのレベル（0から）
	@return 振る力 P
]]
function Config.power(level: number): number
	return 10 * 1.2 ^ level
end

--[[
	腕トレを level から level+1 に上げる価格。
	@param level 今の腕トレのレベル
	@return 必要なコイン
]]
function Config.powerCost(level: number): number
	return math.floor(120 * 1.42 ^ level)
end

--[[
	冷蔵庫の枠を1つ増やす価格。増やした回数ごとに6倍になる。
	@param slots 今の枠の数
	@return 必要なコイン
]]
function Config.slotCost(slots: number): number
	return math.floor(6_000 * 6 ^ (slots - Config.StartSlots))
end

return Config
