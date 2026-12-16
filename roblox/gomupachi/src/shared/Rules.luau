--!strict
-- ゲームのルール（計算と抽選）だけを集めた純粋なモジュール。
-- Roblox の機能（Instance など）は使わないので、Roblox の外でもテストできる（tests/RulesSpec.luau）。
-- サーバーはここの関数で結果を決め、クライアントは表示（ゲージ・値段）にだけ使う。

local Config = require(script.Parent:WaitForChild("Config"))

local Rules = {}

export type Nakama = { area: number, rarity: number, shiny: boolean, event: boolean? } -- event = 祭りの限定なかま

export type Data = {
	version: number,
	coins: number,
	rubber: number, -- ゴムの強さ（0〜）
	frame: number, -- スリングショット本体の段階（1〜）
	ammo: number, -- 持っているいちばん強い弾の段階（1〜）。撃つときは常にこれを使う
	unlocked: number, -- 行けるいちばん奥のエリア
	bossBeaten: { [string]: boolean }, -- 倒したボス（キーはエリア番号の文字列。DataStore に保存できる形にするため）
	frags: { [string]: number }, -- 欠片の数（キーはエリア番号の文字列）
	nakama: { Nakama },
	passes: { [string]: boolean },
	receipts: { string },
	lastSeen: number,
	breaks: number, -- 壊した数（合計）
	bestCombo: number,
	dex: { [string]: boolean }, -- 会ったことのあるなかま（Rules.dexKey）
	loginDay: number, -- 最後にログインボーナスをもらった日（Rules.dayNumber）
	streak: number, -- 連続ログイン日数
	missionDay: number, -- 今のミッションがどの日のものか
	missionProgress: { number },
	missionDone: { boolean },
	codes: { [string]: boolean }, -- 使ったコード
	wear: { [string]: string }, -- 付けている昭和グッズ（付ける場所 → グッズの key。"" は何も付けていない）
}

-- 乱数を返す関数（0以上1未満）。テストでは決まった値を返す関数に差し替える
export type Rng = () -> number

local function defaultRng(): number
	return math.random()
end

---------------------------------------------------------------------------
-- データ
---------------------------------------------------------------------------

--[[
	はじめて遊ぶ人のデータを作る。
	@return 新しいデータ
]]
function Rules.newData(): Data
	return {
		version = 1,
		coins = 0,
		rubber = 0,
		frame = 1,
		ammo = 1,
		unlocked = 1,
		bossBeaten = {},
		frags = {},
		nakama = {},
		passes = {},
		receipts = {},
		lastSeen = 0,
		breaks = 0,
		bestCombo = 0,
		dex = {},
		loginDay = 0,
		streak = 0,
		missionDay = 0,
		missionProgress = {},
		missionDone = {},
		codes = {},
		wear = { head = "", face = "", back = "" },
	}
end

--[[
	保存されていたデータを、今のゲームで使える形にそろえる。
	足りない項目は初期値で埋め、範囲外の値は丸める（古いセーブや壊れた値に備える）。
	@param saved DataStore から読んだ値（nil もありうる）
	@return そろえたデータ
]]
function Rules.normalize(saved: any): Data
	local data = Rules.newData()
	if type(saved) ~= "table" then
		return data
	end
	local function num(value: any, fallback: number, lo: number, hi: number): number
		if type(value) ~= "number" or value ~= value then
			return fallback
		end
		return math.clamp(value, lo, hi)
	end
	data.coins = num(saved.coins, 0, 0, 1e30)
	data.rubber = math.floor(num(saved.rubber, 0, 0, Config.RubberMax))
	data.frame = math.floor(num(saved.frame, 1, 1, #Config.Frames))
	data.ammo = math.floor(num(saved.ammo, 1, 1, #Config.Ammo))
	data.unlocked = math.floor(num(saved.unlocked, 1, 1, #Config.Areas))
	data.lastSeen = num(saved.lastSeen, 0, 0, 1e12)
	data.breaks = math.floor(num(saved.breaks, 0, 0, 1e15))
	data.bestCombo = math.floor(num(saved.bestCombo, 0, 0, 1e9))
	if type(saved.bossBeaten) == "table" then
		for key, value in saved.bossBeaten do
			if type(key) == "string" and value == true then
				data.bossBeaten[key] = true
			end
		end
	end
	if type(saved.frags) == "table" then
		for key, value in saved.frags do
			if type(key) == "string" and type(value) == "number" then
				data.frags[key] = math.max(0, math.floor(value))
			end
		end
	end
	if type(saved.nakama) == "table" then
		for _, n in saved.nakama do
			if type(n) == "table" and Config.Areas[n.area] and Config.Rarities[n.rarity] then
				table.insert(data.nakama, { area = n.area, rarity = n.rarity, shiny = n.shiny == true, event = n.event == true or nil })
			end
		end
	end
	for _, key in { "dex", "codes" } do
		local source = saved[key]
		if type(source) == "table" then
			for k, v in source do
				if type(k) == "string" and v == true then
					(data :: any)[key][k] = true
				end
			end
		end
	end
	if type(saved.wear) == "table" then
		for _, slot in Config.GoodsSlots do
			local key = saved.wear[slot]
			local goods = type(key) == "string" and Config.findGoods(key)
			if goods and goods.slot == slot then
				data.wear[slot] = key
			end
		end
	end
	data.loginDay = math.floor(num(saved.loginDay, 0, 0, 1e7))
	data.streak = math.floor(num(saved.streak, 0, 0, 1e6))
	data.missionDay = math.floor(num(saved.missionDay, 0, 0, 1e7))
	for i = 1, Config.MissionCount do
		local progress = type(saved.missionProgress) == "table" and saved.missionProgress[i]
		data.missionProgress[i] = math.floor(num(progress, 0, 0, 1e9))
		data.missionDone[i] = type(saved.missionDone) == "table" and saved.missionDone[i] == true
	end
	if type(saved.passes) == "table" then
		for key, value in saved.passes do
			if type(key) == "string" and value == true then
				data.passes[key] = true
			end
		end
	end
	if type(saved.receipts) == "table" then
		for _, id in saved.receipts do
			if type(id) == "string" then
				table.insert(data.receipts, id)
			end
		end
	end
	return data
end

---------------------------------------------------------------------------
-- 引っぱりゲージ
---------------------------------------------------------------------------

--[[
	引いていた秒数を、ゲージの位置（0〜。1でいっぱい）に直す。
	@param held 引いていた秒数
	@return ゲージの位置
]]
function Rules.pullRatio(held: number): number
	return math.max(held, 0) / Config.PullTime
end

--[[
	引きすぎてゴムが切れたか。
	@param ratio ゲージの位置
	@return 切れたら true
]]
function Rules.isSnap(ratio: number): boolean
	return ratio >= Config.SnapAt
end

--[[
	「ジャスト！」の範囲で離したか。
	@param ratio ゲージの位置
	@return ジャストなら true
]]
function Rules.isJust(ratio: number): boolean
	return ratio >= Config.JustMin and ratio <= Config.JustMax
end

--[[
	ゲージの位置から、弾の速さの割合を決める（少ししか引かないと近くにしか飛ばない）。
	いっぱいを超えて引いても、速さは増えない。
	@param ratio ゲージの位置
	@return 速さの割合（MinPower〜1）
]]
function Rules.speedFactor(ratio: number): number
	return Config.MinPower + (1 - Config.MinPower) * math.clamp(ratio, 0, 1)
end

---------------------------------------------------------------------------
-- 威力とダメージ
---------------------------------------------------------------------------

--[[
	ゴムの強さによる威力の倍率。
	@param data プレイヤーデータ
	@return 倍率
]]
function Rules.rubberMultiplier(data: Data): number
	return 1 + Config.RubberStep * data.rubber
end

--[[
	その弾で、そのエリアの相手にダメージを与えられるか（弾が弱いと「カキン！」と跳ね返される）。
	@param ammoTier 弾の段階
	@param areaIndex エリア番号
	@return 与えられるなら true
]]
function Rules.canDamage(ammoTier: number, areaIndex: number): boolean
	local area = Config.Areas[areaIndex]
	return area ~= nil and ammoTier >= area.ammo
end

--[[
	1発のダメージを計算する。
	@param data プレイヤーデータ
	@param areaIndex 当たった相手のエリア
	@param ratio 離したときのゲージの位置
	@param weak 弱点に当たったか
	@return ダメージ（跳ね返されたら 0）、ジャストだったか
]]
function Rules.shotDamage(data: Data, areaIndex: number, ratio: number, weak: boolean): (number, boolean)
	if not Rules.canDamage(data.ammo, areaIndex) then
		return 0, false
	end
	local just = Rules.isJust(ratio)
	local damage = Config.Ammo[data.ammo].power
		* Config.Frames[data.frame].multiplier
		* Rules.rubberMultiplier(data)
		* Rules.speedFactor(ratio)
	if just then
		damage *= Config.JustBonus
	end
	if weak then
		damage *= Config.WeakMultiplier
	end
	return damage, just
end

--[[
	相手の最大体力。
	@param areaIndex エリア番号
	@param boss ボスなら true
	@return 体力
]]
function Rules.targetHp(areaIndex: number, boss: boolean): number
	local hp = Config.Areas[areaIndex].hp
	return if boss then hp * Config.BossHpMultiplier else hp
end

--[[
	コインの倍率（ゲームパス「コイン2倍」など）。
	@param data プレイヤーデータ
	@return 倍率
]]
function Rules.coinMultiplier(data: Data): number
	return if data.passes.coins2x then 2 else 1
end

--[[
	相手を壊したときにもらえるコイン。
	@param data プレイヤーデータ
	@param areaIndex エリア番号
	@param boss ボスなら true
	@param skilled ジャストか弱点でとどめを刺したなら true
	@return コイン
]]
function Rules.breakCoins(data: Data, areaIndex: number, boss: boolean, skilled: boolean): number
	local coins = Rules.targetHp(areaIndex, boss) * Config.CoinsPerHp
	if skilled then
		coins *= Config.SkillBonus
	end
	return math.floor(coins * Rules.coinMultiplier(data))
end

--[[
	コンボの数からランク（D〜S）を決める。
	@param combo 続けて壊した数
	@return ランクの文字。0 なら空文字
]]
function Rules.comboRank(combo: number): string
	for _, entry in Config.ComboRanks do
		if combo >= entry.combo then
			return entry.rank
		end
	end
	return ""
end

---------------------------------------------------------------------------
-- 強化（ゴム・本体・弾）
---------------------------------------------------------------------------

--[[
	ゴムを次の段階にする値段。
	@param level 今の段階
	@return 値段（コイン）
]]
function Rules.rubberCost(level: number): number
	return math.floor(Config.RubberBaseCost * Config.RubberCostGrowth ^ level)
end

--[[
	ゴムを1段階強くする。
	@param data プレイヤーデータ
	@return 成功したか、失敗の理由
]]
function Rules.buyRubber(data: Data): (boolean, string?)
	if data.rubber >= Config.RubberMax then
		return false, "これ以上は強くできません"
	end
	local cost = Rules.rubberCost(data.rubber)
	if data.coins < cost then
		return false, "コインが足りません"
	end
	data.coins -= cost
	data.rubber += 1
	return true, nil
end

--[[
	スリングショット本体を次の段階にする。
	@param data プレイヤーデータ
	@return 成功したか、失敗の理由
]]
function Rules.buyFrame(data: Data): (boolean, string?)
	local nextFrame = Config.Frames[data.frame + 1]
	if not nextFrame then
		return false, "いちばん強い本体です"
	end
	if data.coins < nextFrame.cost then
		return false, "コインが足りません"
	end
	data.coins -= nextFrame.cost
	data.frame += 1
	return true, nil
end

--[[
	次の弾を手に入れるのに必要なもの（コインと欠片）。
	@param data プレイヤーデータ
	@return 次の弾の設定（無ければ nil）
]]
function Rules.nextAmmo(data: Data): Config.Ammo?
	return Config.Ammo[data.ammo + 1]
end

--[[
	次の段階の弾を、駄菓子屋で買うか、欠片から作る。
	@param data プレイヤーデータ
	@return 成功したか、失敗の理由
]]
function Rules.buyAmmo(data: Data): (boolean, string?)
	local ammo = Rules.nextAmmo(data)
	if not ammo then
		return false, "いちばん強い弾です"
	end
	if data.coins < ammo.cost then
		return false, "コインが足りません"
	end
	local craft = ammo.craft
	if craft then
		local key = tostring(craft.area)
		if (data.frags[key] or 0) < craft.count then
			return false, Config.Areas[craft.area].fragment .. "が足りません"
		end
		data.frags[key] -= craft.count
	end
	data.coins -= ammo.cost
	data.ammo += 1
	return true, nil
end

--[[
	欠片を増やす。
	@param data プレイヤーデータ
	@param areaIndex どのエリアの欠片か
	@param count 数
]]
function Rules.addFragments(data: Data, areaIndex: number, count: number)
	local key = tostring(areaIndex)
	data.frags[key] = (data.frags[key] or 0) + count
end

--[[
	ボスを倒したことを記録し、次のエリアを開ける。
	@param data プレイヤーデータ
	@param areaIndex 倒したボスのエリア
	@return 新しいエリアが開いたら true
]]
function Rules.beatBoss(data: Data, areaIndex: number): boolean
	data.bossBeaten[tostring(areaIndex)] = true
	local nextArea = math.min(areaIndex + 1, #Config.Areas)
	if nextArea > data.unlocked then
		data.unlocked = nextArea
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- なかま
---------------------------------------------------------------------------

--[[
	なかまのレア度を抽選する。ジャストや弱点でとどめを刺すと、レア以上が出やすい。
	（お金で買える抽選ではなく、腕前のごほうび）
	@param skilled ジャストか弱点でとどめを刺したか
	@param rng 乱数
	@return レア度の番号（1〜）
]]
function Rules.rollRarity(skilled: boolean, rng: Rng?): number
	local random = rng or defaultRng
	local weights = {}
	local total = 0
	for i, rarity in Config.Rarities do
		local w = rarity.weight
		if skilled and i > 1 then
			w *= Config.SkillRarityBoost
		end
		weights[i] = w
		total += w
	end
	local pick = random() * total
	for i, w in weights do
		pick -= w
		if pick < 0 then
			return i
		end
	end
	return #Config.Rarities
end

--[[
	相手を壊したときに、なかまが出るかを決める。
	@param areaIndex エリア番号
	@param boss ボスなら必ず出る（伝説が出やすい）
	@param just ジャストでとどめを刺したか
	@param weak 弱点でとどめを刺したか
	@param rng 乱数
	@param eventTarget 祭りの相手なら true（限定なかまが出る）
	@return 出たなかま。出なければ nil
]]
function Rules.rollNakama(areaIndex: number, boss: boolean, just: boolean, weak: boolean, rng: Rng?, eventTarget: boolean?): Nakama?
	local random = rng or defaultRng
	local skilled = just or weak
	if eventTarget then
		if random() >= Config.Event.nakamaChance then
			return nil
		end
		return { area = areaIndex, rarity = Rules.rollRarity(skilled, random), shiny = just and weak and random() < Config.ShinyChance, event = true }
	end
	if not boss then
		local chance = if skilled then Config.SkillNakamaChance else Config.NakamaChance
		if random() >= chance then
			return nil
		end
	end
	local rarity = Rules.rollRarity(skilled or boss, random)
	if boss then
		rarity = math.max(rarity, 3) -- ボスからはエピック以上
	end
	local shiny = just and weak and random() < Config.ShinyChance
	return { area = areaIndex, rarity = rarity, shiny = shiny }
end

--[[
	なかま1匹が1秒に稼ぐコイン。
	@param n なかま
	@return コイン/秒
]]
function Rules.nakamaCps(n: Nakama): number
	local cps = Config.Areas[n.area].cps * Config.Rarities[n.rarity].multiplier
	if n.shiny then
		cps *= Config.ShinyMultiplier
	end
	if n.event then
		cps *= Config.Event.cpsBonus
	end
	return cps
end

--[[
	なかまの名前（エリアとレア度で決まる。きらきらなら頭に付ける）。
	@param n なかま
	@return 名前
]]
function Rules.nakamaName(n: Nakama): string
	local name = if n.event then Config.Event.nakama[n.rarity] else Config.Areas[n.area].nakama[n.rarity]
	name = name or "なかま"
	return if n.shiny then "きらきら" .. name else name
end

--[[
	秘密基地で一緒に稼げるなかまの数。
	@param data プレイヤーデータ
	@return 枠の数
]]
function Rules.baseSlots(data: Data): number
	return Config.BaseSlots + (if data.passes.base4 then 4 else 0)
end

--[[
	なかまを、稼ぐ量が多い順に並べた番号の一覧。
	@param data プレイヤーデータ
	@return 番号の配列
]]
function Rules.sortedNakama(data: Data): { number }
	local order = {}
	for i in data.nakama do
		table.insert(order, i)
	end
	table.sort(order, function(a, b)
		local ca, cb = Rules.nakamaCps(data.nakama[a]), Rules.nakamaCps(data.nakama[b])
		if ca == cb then
			return a < b
		end
		return ca > cb
	end)
	return order
end

--[[
	秘密基地で稼いでいるなかま（強い順に、枠の数だけ）。
	@param data プレイヤーデータ
	@return なかまの配列
]]
function Rules.base(data: Data): { Nakama }
	local list = {}
	for _, i in Rules.sortedNakama(data) do
		if #list >= Rules.baseSlots(data) then
			break
		end
		table.insert(list, data.nakama[i])
	end
	return list
end

--[[
	秘密基地のなかまが1秒に稼ぐコインの合計。
	@param data プレイヤーデータ
	@return コイン/秒
]]
function Rules.coinsPerSecond(data: Data): number
	local total = 0
	for _, n in Rules.base(data) do
		total += Rules.nakamaCps(n)
	end
	return total * Rules.coinMultiplier(data)
end

--[[
	なかまを仲間に加える。持てる数を超えたら、いちばん稼がない子が旅立つ。
	@param data プレイヤーデータ
	@param n 加えるなかま
	@return 旅立ったなかま（いなければ nil）
]]
function Rules.addNakama(data: Data, n: Nakama): Nakama?
	table.insert(data.nakama, n)
	if #data.nakama <= Config.MaxNakama then
		return nil
	end
	local order = Rules.sortedNakama(data)
	local weakest = order[#order]
	return table.remove(data.nakama, weakest)
end

--[[
	いない間に、なかまが稼いでいたコイン。
	@param data プレイヤーデータ
	@param now 今の時刻（os.time）
	@return コイン、いなかった秒数
]]
function Rules.offlineBonus(data: Data, now: number): (number, number)
	if data.lastSeen <= 0 or now <= data.lastSeen then
		return 0, 0
	end
	local seconds = math.min(now - data.lastSeen, Config.OfflineCapHours * 3600)
	return math.floor(Rules.coinsPerSecond(data) * seconds * Config.OfflineRate), seconds
end

---------------------------------------------------------------------------
-- 昭和グッズ
---------------------------------------------------------------------------

--[[
	そのグッズを手に入れているか（条件を満たしているか）。
	@param data プレイヤーデータ
	@param goods グッズの設定
	@return 手に入れていれば true
]]
function Rules.goodsUnlocked(data: Data, goods: Config.Goods): boolean
	if goods.need == "dex" then
		return (Rules.dexProgress(data)) >= goods.count
	elseif goods.need == "breaks" then
		return data.breaks >= goods.count
	elseif goods.need == "boss" then
		local beaten = 0
		for _ in data.bossBeaten do
			beaten += 1
		end
		return beaten >= goods.count
	elseif goods.need == "pass" then
		return goods.pass ~= nil and data.passes[goods.pass] == true
	end
	return false
end

--[[
	グッズを付ける。もう付けていれば外す（同じ場所に付けていた物とは入れかわる）。
	@param data プレイヤーデータ
	@param key グッズの key
	@return 成功したか、メッセージ
]]
function Rules.toggleWear(data: Data, key: string): (boolean, string)
	local goods = Config.findGoods(key)
	if not goods then
		return false, "そのグッズはありません"
	end
	if data.wear[goods.slot] == key then
		data.wear[goods.slot] = ""
		return true, goods.name .. "を外した"
	end
	if not Rules.goodsUnlocked(data, goods) then
		return false, "まだ手に入れていません（" .. goods.text .. "）"
	end
	data.wear[goods.slot] = key
	return true, goods.name .. "を付けた！"
end

---------------------------------------------------------------------------
-- はじめての人向け
---------------------------------------------------------------------------

--[[
	はじめのうちだけダメージを大きくする倍率（最初の数体が一撃で壊れて、気持ちよさがすぐ分かるように）。
	@param data プレイヤーデータ
	@return 倍率
]]
function Rules.tutorialMultiplier(data: Data): number
	return if data.breaks < Config.TutorialBreaks then Config.TutorialMultiplier else 1
end

--[[
	最初の1体を壊したときに、必ずもらえるなかま。
	@return なかま
]]
function Rules.firstNakama(): Nakama
	return { area = Config.FirstNakama.area, rarity = Config.FirstNakama.rarity, shiny = false }
end

---------------------------------------------------------------------------
-- なかま図鑑
---------------------------------------------------------------------------

--[[
	図鑑の見出し（どのなかまか）を表す文字。きらきらは別の見出しにする。
	@param n なかま
	@return 見出し（例 "3:2"、"e:1"、"s:3:2"）
]]
function Rules.dexKey(n: Nakama): string
	local key = if n.event then "e:" .. n.rarity else n.area .. ":" .. n.rarity
	return if n.shiny then "s:" .. key else key
end

--[[
	なかまを図鑑に載せる。
	@param data プレイヤーデータ
	@param n なかま
	@return はじめて会ったなら true
]]
function Rules.discover(data: Data, n: Nakama): boolean
	local key = Rules.dexKey(n)
	if data.dex[key] then
		return false
	end
	data.dex[key] = true
	return true
end

--[[
	図鑑のふつうのなかま（きらきら・祭りを除く）が、いくつ埋まっているか。
	@param data プレイヤーデータ
	@return 見つけた数、全部の数
]]
function Rules.dexProgress(data: Data): (number, number)
	local found = 0
	for area in Config.Areas do
		for rarity in Config.Rarities do
			if data.dex[area .. ":" .. rarity] then
				found += 1
			end
		end
	end
	return found, #Config.Areas * #Config.Rarities
end

---------------------------------------------------------------------------
-- 毎日のごほうび
---------------------------------------------------------------------------

--[[
	時刻から「何日目か」を出す（日本時間の0時で切り替わる）。
	@param now 時刻（os.time）
	@return 日の番号
]]
function Rules.dayNumber(now: number): number
	return math.floor((now + Config.DayOffsetHours * 3600) / 86400)
end

--[[
	今のエリアで、約 minutes 分遊んだぶんのコイン（ごほうびの量の目安）。
	@param data プレイヤーデータ
	@param minutes 分
	@return コイン
]]
function Rules.minutesOfCoins(data: Data, minutes: number): number
	return Rules.coinPackAmount(data, minutes)
end

--[[
	ログインボーナスを受け取る。今日まだ受け取っていなければ、連続日数を数えてコインを渡す。
	@param data プレイヤーデータ
	@param now 時刻（os.time）
	@return 渡したコイン（今日はもう受け取っていたら 0）、連続日数
]]
function Rules.claimLogin(data: Data, now: number): (number, number)
	local today = Rules.dayNumber(now)
	if data.loginDay >= today then
		return 0, data.streak
	end
	data.streak = if data.loginDay == today - 1 then data.streak + 1 else 1
	data.loginDay = today
	local minutes = Config.LoginMinutes[math.min(data.streak, #Config.LoginMinutes)]
	local coins = Rules.minutesOfCoins(data, minutes)
	data.coins += coins
	return coins, data.streak
end

--[[
	その日のミッション3つ（日付で決まるので、その日は全員同じ）。
	@param day 日の番号
	@return ミッションの一覧
]]
function Rules.dailyMissions(day: number): { Config.MissionDef }
	local pool = table.clone(Config.MissionPool)
	local picked = {}
	local seed = day
	for _ = 1, math.min(Config.MissionCount, #pool) do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local index = (seed % #pool) + 1
		table.insert(picked, table.remove(pool, index))
	end
	return picked
end

--[[
	日付が変わっていたら、ミッションの進み具合を0に戻す。
	@param data プレイヤーデータ
	@param now 時刻（os.time）
	@return 今日のミッション
]]
function Rules.ensureMissions(data: Data, now: number): { Config.MissionDef }
	local today = Rules.dayNumber(now)
	if data.missionDay ~= today then
		data.missionDay = today
		for i = 1, Config.MissionCount do
			data.missionProgress[i] = 0
			data.missionDone[i] = false
		end
	end
	return Rules.dailyMissions(today)
end

--[[
	ミッションを進める。達成したらその場でコインを渡す。
	@param data プレイヤーデータ
	@param kind 何をしたか（"breaks" / "weak" / "just" / "combo" / "nakama" / "boss" / "chain"）
	@param amount 増やす数（combo のときは「今のコンボ数」）
	@param now 時刻（os.time）
	@return 達成したミッション（{ text, coins } の一覧。なければ空）
]]
function Rules.addMissionProgress(data: Data, kind: string, amount: number, now: number): { { text: string, coins: number } }
	local missions = Rules.ensureMissions(data, now)
	local finished = {}
	for i, mission in missions do
		if mission.kind == kind and not data.missionDone[i] then
			if kind == "combo" then
				data.missionProgress[i] = math.max(data.missionProgress[i], amount)
			else
				data.missionProgress[i] += amount
			end
			if data.missionProgress[i] >= mission.goal then
				data.missionProgress[i] = mission.goal
				data.missionDone[i] = true
				local coins = Rules.minutesOfCoins(data, Config.MissionMinutes)
				data.coins += coins
				table.insert(finished, { text = mission.text, coins = coins })
			end
		end
	end
	return finished
end

---------------------------------------------------------------------------
-- コード
---------------------------------------------------------------------------

--[[
	コードを使う（1人1回、期限つきのものもある）。
	@param data プレイヤーデータ
	@param input 入力された文字（大文字・小文字やまわりの空白は気にしない）
	@param now 時刻（os.time）
	@return 成功したか、メッセージ、渡したコイン
]]
function Rules.redeemCode(data: Data, input: string, now: number): (boolean, string, number)
	local code = string.upper((string.gsub(input, "%s", "")))
	local info = Config.Codes[code]
	if not info then
		return false, "そのコードは見つかりません", 0
	end
	if info.endsAt > 0 and now >= info.endsAt then
		return false, "そのコードは期限が切れています", 0
	end
	if data.codes[code] then
		return false, "そのコードはもう使いました", 0
	end
	data.codes[code] = true
	local coins = Rules.minutesOfCoins(data, info.minutes)
	data.coins += coins
	return true, "コードを使った！", coins
end

---------------------------------------------------------------------------
-- 季節のイベント
---------------------------------------------------------------------------

--[[
	祭りをやっている最中か。
	@param now 時刻（os.time）
	@return やっていれば true
]]
function Rules.eventActive(now: number): boolean
	return now < Config.Event.endsAt
end

---------------------------------------------------------------------------
-- 課金の受け取り
---------------------------------------------------------------------------

--[[
	コインパックで渡すコインの量。今のエリアで遊んだときの稼ぎを目安にする。
	@param data プレイヤーデータ
	@param minutes 何分ぶんか
	@return コイン
]]
function Rules.coinPackAmount(data: Data, minutes: number): number
	-- 3秒に1つ壊すペースと、なかまの稼ぎの合計を目安にする
	local playRate = Rules.targetHp(data.unlocked, false) * Config.CoinsPerHp / 3
	return math.floor((playRate + Rules.coinsPerSecond(data)) * 60 * minutes)
end

--[[
	開発者製品の中身を渡す。
	@param data プレイヤーデータ
	@param key 商品の key
	@return 渡せたら true（知らない商品なら false）
]]
function Rules.grantProduct(data: Data, key: string): boolean
	for _, product in Config.Products do
		if product.key == key then
			data.coins += Rules.coinPackAmount(data, product.minutes)
			return true
		end
	end
	return false
end

--[[
	この購入をもう処理したか（同じ購入で二重に渡さないため）。
	@param data プレイヤーデータ
	@param purchaseId 購入ID
	@return 処理済みなら true
]]
function Rules.hasReceipt(data: Data, purchaseId: string): boolean
	return table.find(data.receipts, purchaseId) ~= nil
end

--[[
	処理した購入IDを覚える。古いものから50件だけ残す。
	@param data プレイヤーデータ
	@param purchaseId 購入ID
]]
function Rules.rememberReceipt(data: Data, purchaseId: string)
	table.insert(data.receipts, purchaseId)
	while #data.receipts > 50 do
		table.remove(data.receipts, 1)
	end
end

return Rules
