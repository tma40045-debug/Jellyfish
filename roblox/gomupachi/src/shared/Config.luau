--!strict
-- ゲームの数値をすべてここに集めた設定モジュール。
-- バランスを変えたいときはこのファイルだけを直す（企画書「スリングショット・弾・強化の数値」と対応）。
-- Roblox の外でもテストできるよう、Vector3 などは使わず数字の配列で書く（大きさ = { 横, 高さ, 奥行き }）。

local Config = {}

---------------------------------------------------------------------------
-- 引っぱりゲージ（ゴム）
---------------------------------------------------------------------------

Config.PullTime = 1.1 -- ゲージがいっぱい（1.0）になるまでの秒数
Config.JustMin = 0.84 -- ここから…
Config.JustMax = 0.97 -- …ここまでで離すと「ジャスト！」
Config.JustBonus = 1.3 -- ジャストのときの威力の倍率
Config.SnapAt = 1.32 -- ゲージがここを超えるまで引き続けると、ゴムが「バチン！」と切れる
Config.SnapStun = 1.6 -- ゴムが切れたあと撃てない秒数
Config.MinPower = 0.45 -- ほとんど引かずに離したときの威力の割合

---------------------------------------------------------------------------
-- 弾の飛び方（見た目と当たり判定の両方で同じ数字を使う）
---------------------------------------------------------------------------

Config.ShotSpeed = 150 -- ゲージいっぱいのときの初速（スタッド/秒）
Config.ShotGravity = 70 -- 弾にかかる重力（Roblox の標準 196 より弱くして、ねらいやすくする）
Config.ShotMaxTime = 2.5 -- これより長く飛んだ弾は消す（秒）
Config.WeakMultiplier = 3 -- 弱点に当てたときのダメージ倍率
Config.ChainDamage = 0.5 -- 下の相手が壊れたとき、上に乗っていた相手が受けるダメージ（最大体力に対する割合）
Config.ComboWindow = 3 -- この秒数以内に次を壊すと、コンボがつながる

-- コンボの数で決まるランク（多い順に調べる）
Config.ComboRanks = {
	{ combo = 12, rank = "S" },
	{ combo = 8, rank = "A" },
	{ combo = 5, rank = "B" },
	{ combo = 3, rank = "C" },
	{ combo = 1, rank = "D" },
}

---------------------------------------------------------------------------
-- エリア（怪獣の住みかに近いほど、町がカチコチ）
---------------------------------------------------------------------------

export type TargetKind = {
	name: string,
	shape: string, -- "block" / "cylinder" / "ball" / "disc"（平たい円柱）
	size: { number }, -- { 横, 高さ, 奥行き }（スタッド）
	color: Color3,
	material: string, -- Enum.Material の名前
}

export type Area = {
	name: string,
	hp: number, -- ふつうの相手の体力
	ammo: number, -- 必要な弾の強さ（弾の段階）。これより弱い弾は「カキン！」と跳ね返される
	cps: number, -- このエリアのなかま（ふつう）が1秒に稼ぐコイン
	fragment: string, -- 壊すと手に入る欠片の名前（次の弾の材料）
	tint: Color3, -- 地面の色
	targets: { TargetKind },
	boss: TargetKind,
	nakama: { string }, -- 出てくるなかまの名前（レア度ごとに1つ。ふつう・レア・エピック・伝説）
}

Config.Areas = {
	{
		name = "土管の空き地",
		hp = 3,
		ammo = 1,
		cps = 1,
		fragment = "とうふの欠片",
		tint = Color3.fromRGB(120, 190, 90),
		targets = {
			{ name = "カチコチ豆腐", shape = "block", size = { 4, 3, 4 }, color = Color3.fromRGB(245, 245, 235), material = "SmoothPlastic" },
			{ name = "カチコチプリン", shape = "cylinder", size = { 3.5, 3, 3.5 }, color = Color3.fromRGB(250, 215, 90), material = "SmoothPlastic" },
			{ name = "カチコチこんにゃく", shape = "block", size = { 4, 2, 3 }, color = Color3.fromRGB(130, 125, 130), material = "SmoothPlastic" },
		},
		boss = { name = "巨大プリン", shape = "cylinder", size = { 12, 10, 12 }, color = Color3.fromRGB(250, 205, 70), material = "SmoothPlastic" },
		nakama = { "ぷるとうふ", "ぷりんちゃん", "こんにゃっこ", "キングプリン" },
	},
	{
		name = "駄菓子屋通り",
		hp = 30,
		ammo = 2,
		cps = 8,
		fragment = "せんべいの欠片",
		tint = Color3.fromRGB(215, 185, 120),
		targets = {
			{ name = "カチコチせんべい", shape = "disc", size = { 4, 1, 4 }, color = Color3.fromRGB(200, 140, 70), material = "Slate" },
			{ name = "カチコチラムネ瓶", shape = "cylinder", size = { 2, 5, 2 }, color = Color3.fromRGB(120, 210, 255), material = "Glass" },
			{ name = "カチコチ植木鉢", shape = "cylinder", size = { 3.5, 3, 3.5 }, color = Color3.fromRGB(205, 110, 70), material = "Slate" },
		},
		boss = { name = "めんこ大将", shape = "block", size = { 14, 12, 2 }, color = Color3.fromRGB(230, 70, 70), material = "SmoothPlastic" },
		nakama = { "パリせん", "ラムネっ子", "うえきばち丸", "めんこマスター" },
	},
	{
		name = "商店街",
		hp = 300,
		ammo = 3,
		cps = 60,
		fragment = "木の欠片",
		tint = Color3.fromRGB(170, 170, 180),
		targets = {
			{ name = "カチコチ木箱", shape = "block", size = { 4, 4, 4 }, color = Color3.fromRGB(170, 120, 70), material = "Wood" },
			{ name = "カチコチ看板", shape = "block", size = { 6, 4, 1 }, color = Color3.fromRGB(240, 220, 90), material = "Wood" },
			{ name = "カチコチブロック塀", shape = "block", size = { 8, 4, 1.5 }, color = Color3.fromRGB(180, 180, 175), material = "Concrete" },
		},
		boss = { name = "ちんどん屋ロボ", shape = "block", size = { 10, 14, 8 }, color = Color3.fromRGB(240, 90, 160), material = "Metal" },
		nakama = { "きばこん", "かんばんくん", "へいちゃん", "ちんどんロボ" },
	},
	{
		name = "工事現場",
		hp = 3000,
		ammo = 4,
		cps = 450,
		fragment = "レンガの欠片",
		tint = Color3.fromRGB(190, 150, 100),
		targets = {
			{ name = "カチコチレンガ", shape = "block", size = { 5, 2.5, 2.5 }, color = Color3.fromRGB(180, 80, 60), material = "Brick" },
			{ name = "カチコチ土管", shape = "cylinder", size = { 4, 6, 4 }, color = Color3.fromRGB(150, 150, 160), material = "Concrete" },
			{ name = "カチコチドラム缶", shape = "cylinder", size = { 3, 4.5, 3 }, color = Color3.fromRGB(60, 120, 200), material = "Metal" },
		},
		boss = { name = "ショベルカーくん", shape = "block", size = { 16, 10, 10 }, color = Color3.fromRGB(250, 190, 40), material = "Metal" },
		nakama = { "レンガっち", "どかんぼう", "ドラムくん", "ショベル親分" },
	},
	{
		name = "銭湯と港",
		hp = 30000,
		ammo = 5,
		cps = 3400,
		fragment = "鉄の欠片",
		tint = Color3.fromRGB(120, 170, 210),
		targets = {
			{ name = "カチコチタイル", shape = "block", size = { 4, 4, 1 }, color = Color3.fromRGB(200, 235, 245), material = "SmoothPlastic" },
			{ name = "カチコチコンテナ", shape = "block", size = { 8, 4, 4 }, color = Color3.fromRGB(200, 70, 50), material = "DiamondPlate" },
			{ name = "カチコチいかり", shape = "block", size = { 3, 5, 1 }, color = Color3.fromRGB(80, 80, 90), material = "Metal" },
		},
		boss = { name = "番台ガニ", shape = "ball", size = { 14, 14, 14 }, color = Color3.fromRGB(240, 100, 70), material = "SmoothPlastic" },
		nakama = { "タイルん", "コンテナーズ", "いかり坊", "ばんだいガニ" },
	},
	{
		name = "町工場",
		hp = 300000,
		ammo = 6,
		cps = 25000,
		fragment = "鋼の欠片",
		tint = Color3.fromRGB(140, 140, 150),
		targets = {
			{ name = "カチコチ鉄骨", shape = "block", size = { 8, 1.5, 1.5 }, color = Color3.fromRGB(110, 110, 120), material = "Metal" },
			{ name = "カチコチ金庫", shape = "block", size = { 4, 5, 4 }, color = Color3.fromRGB(70, 75, 85), material = "DiamondPlate" },
			{ name = "カチコチ自動販売機", shape = "block", size = { 4, 7, 3 }, color = Color3.fromRGB(230, 50, 60), material = "Metal" },
		},
		boss = { name = "プレス機ゴリラ", shape = "block", size = { 14, 16, 10 }, color = Color3.fromRGB(90, 90, 100), material = "DiamondPlate" },
		nakama = { "てっこつマン", "きんこさん", "じはんきくん", "プレスゴリラ" },
	},
	{
		name = "お城",
		hp = 3000000,
		ammo = 7,
		cps = 190000,
		fragment = "よろいの欠片",
		tint = Color3.fromRGB(150, 160, 130),
		targets = {
			{ name = "カチコチ石垣", shape = "block", size = { 6, 4, 4 }, color = Color3.fromRGB(150, 145, 135), material = "Cobblestone" },
			{ name = "カチコチよろい", shape = "block", size = { 3, 5, 2 }, color = Color3.fromRGB(60, 60, 80), material = "Metal" },
			{ name = "カチコチ大太鼓", shape = "cylinder", size = { 5, 4, 5 }, color = Color3.fromRGB(180, 60, 40), material = "Wood" },
		},
		boss = { name = "からくり武者", shape = "block", size = { 10, 18, 8 }, color = Color3.fromRGB(50, 50, 70), material = "Metal" },
		nakama = { "いしがき丸", "よろい侍", "どんどこ", "からくり大将" },
	},
	{
		name = "黄金御殿",
		hp = 30000000,
		ammo = 8,
		cps = 1400000,
		fragment = "金の欠片",
		tint = Color3.fromRGB(230, 200, 110),
		targets = {
			{ name = "カチコチ金のまねきねこ", shape = "block", size = { 3, 4, 3 }, color = Color3.fromRGB(255, 210, 60), material = "Foil" },
			{ name = "カチコチ金のしゃちほこ", shape = "block", size = { 2, 5, 4 }, color = Color3.fromRGB(255, 200, 50), material = "Foil" },
			{ name = "カチコチ小判の山", shape = "disc", size = { 5, 1.5, 5 }, color = Color3.fromRGB(250, 220, 80), material = "Foil" },
		},
		boss = { name = "黄金だるま", shape = "ball", size = { 16, 16, 16 }, color = Color3.fromRGB(255, 205, 40), material = "Foil" },
		nakama = { "まねきん", "しゃちっこ", "こばんちゃん", "おうごんだるま" },
	},
	{
		name = "氷の山",
		hp = 300000000,
		ammo = 9,
		cps = 10700000,
		fragment = "万年氷の欠片",
		tint = Color3.fromRGB(220, 240, 255),
		targets = {
			{ name = "カチコチ氷の巨像", shape = "block", size = { 4, 8, 3 }, color = Color3.fromRGB(180, 230, 255), material = "Ice" },
			{ name = "カチコチつらら", shape = "cylinder", size = { 1.5, 7, 1.5 }, color = Color3.fromRGB(200, 240, 255), material = "Ice" },
			{ name = "カチコチ雪玉", shape = "ball", size = { 4, 4, 4 }, color = Color3.fromRGB(250, 250, 255), material = "Snow" },
		},
		boss = { name = "雪だるま将軍", shape = "ball", size = { 18, 18, 18 }, color = Color3.fromRGB(245, 250, 255), material = "Snow" },
		nakama = { "こおりん", "つららっこ", "ゆきまる", "ゆきだるま将軍" },
	},
	{
		name = "ダイヤ火山",
		hp = 3000000000,
		ammo = 10,
		cps = 80000000,
		fragment = "ダイヤの欠片",
		tint = Color3.fromRGB(90, 60, 70),
		targets = {
			{ name = "ダイヤの岩", shape = "ball", size = { 5, 5, 5 }, color = Color3.fromRGB(150, 240, 255), material = "Glass" },
			{ name = "ダイヤの結晶", shape = "block", size = { 2, 7, 2 }, color = Color3.fromRGB(200, 250, 255), material = "Glass" },
			{ name = "ダイヤの柱", shape = "cylinder", size = { 3, 9, 3 }, color = Color3.fromRGB(130, 220, 255), material = "Glass" },
		},
		boss = { name = "カチコチ怪獣", shape = "block", size = { 18, 24, 14 }, color = Color3.fromRGB(110, 230, 255), material = "Glass" },
		nakama = { "ダイヤっこ", "けっしょうくん", "ダイヤばしら", "元・カチコチ怪獣" },
	},
}

Config.TargetsPerArea = 12 -- 1つのエリアに並ぶ相手の数（ボスは別）
Config.RespawnSeconds = 4 -- 壊れた相手がまた出てくるまでの秒数
Config.BossHpMultiplier = 40 -- ボスの体力は、そのエリアのふつうの相手の何倍か
Config.BossRespawnSeconds = 30
Config.BossFragments = 20 -- ボスを倒したときにもらえる欠片の数
Config.CoinsPerHp = 2 -- 壊したときにもらえるコイン = 体力 × この数
Config.SkillBonus = 1.5 -- ジャストか弱点でとどめを刺すと、コインがこの倍率になる

---------------------------------------------------------------------------
-- 弾（段階が上がるほど硬い相手を壊せる）
---------------------------------------------------------------------------

export type Ammo = {
	name: string,
	power: number, -- 1発の威力
	cost: number, -- 駄菓子屋の値段（コイン）
	craft: { area: number, count: number }?, -- 作るのに要る欠片（どのエリアの欠片を何個）
	color: Color3,
	size: number, -- 見た目の大きさ（スタッド）
}

Config.Ammo = {
	{ name = "小石", power = 1, cost = 0, color = Color3.fromRGB(150, 145, 140), size = 0.8 },
	{ name = "BB弾", power = 8, cost = 37500, color = Color3.fromRGB(255, 240, 90), size = 0.6 },
	{ name = "銀玉", power = 60, cost = 1200000, color = Color3.fromRGB(210, 215, 225), size = 0.7 },
	{ name = "ビー玉", power = 450, cost = 11200000, color = Color3.fromRGB(110, 210, 255), size = 0.9 },
	{ name = "レンガ弾", power = 3400, cost = 1.8e8, craft = { area = 4, count = 40 }, color = Color3.fromRGB(180, 80, 60), size = 1 },
	{ name = "鉄球", power = 25000, cost = 2.1e9, craft = { area = 5, count = 40 }, color = Color3.fromRGB(90, 90, 100), size = 1 },
	{ name = "鋼球", power = 190000, cost = 3e10, craft = { area = 6, count = 40 }, color = Color3.fromRGB(160, 170, 185), size = 1 },
	{ name = "よろい玉", power = 1400000, cost = 4.8e11, craft = { area = 7, count = 40 }, color = Color3.fromRGB(60, 60, 80), size = 1.1 },
	{ name = "金の玉", power = 10700000, cost = 8.64e12, craft = { area = 8, count = 40 }, color = Color3.fromRGB(255, 210, 60), size = 1.1 },
	{ name = "万年氷の弾", power = 80000000, cost = 1.44e14, craft = { area = 9, count = 40 }, color = Color3.fromRGB(190, 240, 255), size = 1.2 },
}

---------------------------------------------------------------------------
-- スリングショット本体（Y字のフレーム）とゴム
---------------------------------------------------------------------------

export type Frame = { name: string, multiplier: number, interval: number, cost: number, color: Color3, material: string }

Config.Frames = {
	{ name = "木の枝", multiplier = 1, interval = 1.0, cost = 0, color = Color3.fromRGB(140, 95, 55), material = "Wood" },
	{ name = "針金", multiplier = 2, interval = 0.95, cost = 72000, color = Color3.fromRGB(170, 170, 175), material = "Metal" },
	{ name = "プラスチック", multiplier = 4, interval = 0.9, cost = 2250000, color = Color3.fromRGB(255, 110, 150), material = "SmoothPlastic" },
	{ name = "竹", multiplier = 8, interval = 0.85, cost = 31500000, color = Color3.fromRGB(120, 190, 90), material = "Wood" },
	{ name = "鉄", multiplier = 16, interval = 0.8, cost = 3.6e8, color = Color3.fromRGB(110, 115, 125), material = "Metal" },
	{ name = "カーボン", multiplier = 32, interval = 0.7, cost = 5e9, color = Color3.fromRGB(40, 40, 45), material = "SmoothPlastic" },
	{ name = "金", multiplier = 64, interval = 0.6, cost = 1e11, color = Color3.fromRGB(255, 205, 50), material = "Foil" },
	{ name = "ダイヤ", multiplier = 128, interval = 0.5, cost = 2.16e12, color = Color3.fromRGB(150, 240, 255), material = "Glass" },
}

Config.RubberStep = 0.25 -- ゴムを1段階強くするごとに増える威力の割合
Config.RubberMax = 25
Config.RubberBaseCost = 300
Config.RubberCostGrowth = 1.7

---------------------------------------------------------------------------
-- なかま（壊した相手の中から出てくる。秘密基地でコインを稼ぐ）
---------------------------------------------------------------------------

Config.NakamaChance = 0.08 -- ふつうの相手を壊したときに、なかまが出る確率
Config.SkillNakamaChance = 0.15 -- ジャストか弱点でとどめを刺したときの確率
Config.BaseSlots = 6 -- 秘密基地で一緒に稼げるなかまの数（最初）
Config.MaxNakama = 80 -- 持てるなかまの最大数（超えたら弱い子から自然に旅立つ）
Config.FollowNakama = 3 -- 後ろについてくるなかまの数
Config.OfflineCapHours = 8 -- いない間に稼げる時間の上限
Config.OfflineRate = 0.5 -- いない間は、いるときの半分だけ稼ぐ

export type Rarity = { name: string, weight: number, multiplier: number, color: Color3 }

Config.Rarities = {
	{ name = "ふつう", weight = 62, multiplier = 1, color = Color3.fromRGB(200, 200, 200) },
	{ name = "レア", weight = 27, multiplier = 3, color = Color3.fromRGB(90, 170, 255) },
	{ name = "エピック", weight = 9, multiplier = 10, color = Color3.fromRGB(190, 100, 255) },
	{ name = "伝説", weight = 2, multiplier = 40, color = Color3.fromRGB(255, 200, 40) },
}
Config.SkillRarityBoost = 2 -- ジャストか弱点でとどめを刺すと、レア以上の重みがこの倍になる
Config.ShinyChance = 0.05 -- ジャスト「かつ」弱点でとどめを刺したとき、きらきらのなかまになる確率
Config.ShinyMultiplier = 3

---------------------------------------------------------------------------
-- 昭和グッズ（自分のアバターの上に付ける飾り。遊ぶと手に入る）
---------------------------------------------------------------------------

export type Goods = {
	key: string,
	name: string,
	slot: string, -- 付ける場所（"head" 頭 / "face" 顔 / "back" 背中）。場所ごとに1つだけ付けられる
	need: string, -- 手に入れる条件の種類（"dex" 図鑑の数 / "breaks" 壊した数 / "boss" 倒したボスの数 / "pass" ゲームパス）
	count: number, -- 条件の数（pass のときは使わない）
	pass: string?, -- need = "pass" のときのパスの key
	text: string, -- 条件の説明
}

Config.Goods = {
	{ key = "cap", name = "学生帽", slot = "head", need = "dex", count = 3, text = "なかまを3種類見つける" },
	{ key = "bandage", name = "ばんそうこう", slot = "face", need = "breaks", count = 100, text = "相手を100体壊す" },
	{ key = "cape", name = "風呂敷マント", slot = "back", need = "boss", count = 1, text = "ボスを1体倒す" },
	{ key = "ribbon", name = "赤いリボン", slot = "head", need = "dex", count = 8, text = "なかまを8種類見つける" },
	{ key = "bob", name = "おかっぱ頭", slot = "head", need = "dex", count = 15, text = "なかまを15種類見つける" },
	{ key = "goldcape", name = "金の風呂敷マント", slot = "back", need = "pass", count = 0, pass = "gold", text = "ゲームパス「金のスリングショット」" },
}
Config.GoodsSlots = { "head", "face", "back" }

--[[
	key から昭和グッズの設定を探す。
	@param key グッズの key
	@return 設定。無ければ nil
]]
function Config.findGoods(key: string): Goods?
	for _, goods in Config.Goods do
		if goods.key == key then
			return goods
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- はじめての人向け（最初の1分で「気持ちいい」を味わってもらう）
---------------------------------------------------------------------------

Config.TutorialBreaks = 3 -- 最初にこの数を壊すまでは、ダメージが大きくなる（豆腐が一撃で壊れる）
Config.TutorialMultiplier = 4
Config.FirstNakama = { area = 1, rarity = 2 } -- 最初の1体を壊すと、必ずこのなかまが出る

---------------------------------------------------------------------------
-- なかま図鑑（はじめて会ったなかまのごほうび）
---------------------------------------------------------------------------

Config.DexBonusMinutes = 3 -- はじめてのなかまに会うと、今のエリアで約この分数ぶんのコイン

---------------------------------------------------------------------------
-- 毎日のごほうび（ログインボーナスと、今日のミッション）
---------------------------------------------------------------------------

Config.DayOffsetHours = 9 -- 日付の切り替わりを日本時間の0時にする
Config.LoginMinutes = { 5, 8, 10, 15, 20, 25, 40 } -- 連続ログイン1〜7日目のコイン（今のエリアで約何分ぶんか）。8日目からは7日目と同じ
Config.MissionCount = 3
Config.MissionMinutes = 10 -- ミッション1つのごほうび（今のエリアで約何分ぶんか）

export type MissionDef = { kind: string, goal: number, text: string }

-- ミッションの候補。毎日この中から3つ選ばれる（日付で決まるので、その日は全員同じ）
Config.MissionPool = {
	{ kind = "breaks", goal = 40, text = "相手を40体壊す" },
	{ kind = "weak", goal = 15, text = "弱点に15回当てる" },
	{ kind = "just", goal = 20, text = "ジャストで20回当てる" },
	{ kind = "combo", goal = 6, text = "6コンボを出す" },
	{ kind = "nakama", goal = 3, text = "なかまを3体見つける" },
	{ kind = "boss", goal = 1, text = "ボスを1体倒す" },
	{ kind = "chain", goal = 5, text = "連鎖崩れで5体壊す" },
}

---------------------------------------------------------------------------
-- 季節のイベント（今は「冬のカチコチ祭り」。クリスマスからお正月まで）
---------------------------------------------------------------------------

Config.Event = {
	name = "冬のカチコチ祭り",
	endsAt = 1799334000, -- 2027年1月8日 0時（日本時間）に終わる
	spawnChance = 0.2, -- ふつうの置き場に、祭りの相手が出る確率
	nakamaChance = 0.35, -- 祭りの相手を壊したときに、限定なかまが出る確率
	cpsBonus = 1.5, -- 限定なかまは、同じレア度のなかまよりこの倍だけ多く稼ぐ
	targets = {
		{ name = "カチコチ雪だるま", shape = "ball", size = { 4, 4, 4 }, color = Color3.fromRGB(250, 250, 255), material = "Snow" },
		{ name = "カチコチプレゼント", shape = "block", size = { 3.5, 3.5, 3.5 }, color = Color3.fromRGB(220, 50, 60), material = "SmoothPlastic" },
	},
	nakama = { "ゆきとうふ", "トナカイぷりん", "サンタこんにゃく", "金のベル" }, -- レア度ごと
}

---------------------------------------------------------------------------
-- コード（SNS などで配る合言葉。入れるとコインがもらえる。1人1回）
---------------------------------------------------------------------------

Config.Codes = {
	GOMUPACHI = { minutes = 15, endsAt = 0 }, -- endsAt が 0 なら期限なし
	KACHIKOCHI = { minutes = 10, endsAt = 0 },
	WINTER2026 = { minutes = 30, endsAt = 1799334000 },
}

---------------------------------------------------------------------------
-- Robux の商品（ID が 0 のものは売らない。作ったら ID を入れる）
---------------------------------------------------------------------------

Config.GamePasses = {
	{ key = "coins2x", id = 0, name = "コイン2倍", price = 99, desc = "壊したときと、なかまが稼ぐコインがずっと2倍" },
	{ key = "base4", id = 0, name = "秘密基地の拡張", price = 99, desc = "一緒に稼げるなかまが +4" },
	{ key = "gold", id = 0, name = "金のスリングショット", price = 79, desc = "金色のスリングショットと、金の風呂敷マント。弾の跡も光る" },
}

Config.Products = {
	{ key = "coinsSmall", id = 0, name = "コインパック 小", price = 29, desc = "今のエリアで約10分ぶんのコイン", minutes = 10 },
	{ key = "coinsLarge", id = 0, name = "コインパック 大", price = 199, desc = "今のエリアで約1時間ぶんのコイン", minutes = 60 },
}

--[[
	key からゲームパスの設定を探す。
	@param key パスの key
	@return 設定。無ければ nil
]]
function Config.findPass(key: string): any?
	for _, pass in Config.GamePasses do
		if pass.key == key then
			return pass
		end
	end
	return nil
end

return Config
