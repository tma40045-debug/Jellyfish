--!nocheck
-- Rules・Format・Config のテスト。ゲームの計算と抽選が企画書の数値どおりかを確かめる。
-- 実行: luaurun tests/RulesSpec.luau （roblox/soda-rocket で実行する）

ROOT = ROOT or "."
local load = compile(readfile(ROOT .. "/tests/loader.luau"), "loader")()
local Config = load("Config")
local Rules = load("Rules")
local Format = load("Format")

local passed, failed = 0, 0

--[[
	1つのテストを実行して、結果を表示する。
	@param name テスト名
	@param fn テスト本体（失敗したら error を投げる）
]]
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok   " .. name)
	else
		failed += 1
		print("FAIL " .. name .. "\n     " .. tostring(err))
	end
end

--[[
	2つの値が同じかを確かめる。
	@param actual 実際の値
	@param expected 期待する値
]]
local function eq(actual, expected)
	if actual ~= expected then
		error(string.format("expected %s, got %s", tostring(expected), tostring(actual)), 2)
	end
end

--[[
	2つの数がほぼ同じかを確かめる。
	@param actual 実際の値
	@param expected 期待する値
	@param tolerance 許す差
]]
local function near(actual, expected, tolerance)
	if math.abs(actual - expected) > (tolerance or 1e-9) then
		error(string.format("expected %s (±%s), got %s", tostring(expected), tostring(tolerance), tostring(actual)), 2)
	end
end

--[[
	いつも同じ値を返す乱数の偽物を作る。
	@param value 返す値
	@return 乱数
]]
local function fixedRng(value)
	return {
		NextNumber = function()
			return value
		end,
	}
end

test("Format: 1万未満はカンマ区切り", function()
	eq(Format.number(0), "0")
	eq(Format.number(999), "999")
	eq(Format.number(1234), "1,234")
	eq(Format.number(9999.9), "9,999")
end)

test("Format: 万・億・兆", function()
	eq(Format.number(12345), "1.2万")
	eq(Format.number(10000), "1万")
	eq(Format.number(1_000_000), "100万")
	eq(Format.number(123_456_789), "1.2億")
	eq(Format.number(2_000_000_000), "20億")
	eq(Format.number(1e12), "1兆")
	eq(Format.height(40000), "4万 m")
end)

test("運×1 の確率は企画書の基本確率と同じ", function()
	local odds = Rules.rarityOdds(1)
	near(odds[1], 0.60, 1e-9)
	near(odds[2], 0.25, 1e-9)
	near(odds[3], 0.10, 1e-9)
	near(odds[4], 0.04, 1e-9)
	near(odds[5], 0.009, 1e-9)
	near(odds[6], 0.001, 1e-9)
end)

test("運×5 でミシック約0.7%、レジェンド約4%（企画書の例）", function()
	local odds = Rules.rarityOdds(5)
	near(odds[6], 0.0074, 0.0005)
	near(odds[5], 0.041, 0.002)
	local total = 0
	for _, p in odds do
		total += p
	end
	near(total, 1, 1e-9)
end)

test("運が上がるほどミシックは出やすくなる", function()
	local previous = 0
	for _, luck in { 1, 1.5, 2, 3, 5, 10 } do
		local mythic = Rules.rarityOdds(luck)[6]
		assert(mythic > previous, "luck " .. luck)
		previous = mythic
	end
end)

test("rollRarity: 乱数の端でも範囲内", function()
	eq(Rules.rollRarity(1, fixedRng(0)), 1)
	eq(Rules.rollRarity(1, fixedRng(0.9995)), 6)
	eq(Rules.rollRarity(1, fixedRng(0.999999999)), 6)
end)

test("暴発の確率: 0.85以下は0、0.95で8%", function()
	eq(Rules.bustChance(0.5), 0)
	eq(Rules.bustChance(0.85), 0)
	near(Rules.bustChance(0.95), 0.08, 1e-9)
end)

test("rollBustAt: 運が良ければ満タンまで暴発しない／最悪なら0.9で暴発", function()
	eq(Rules.rollBustAt(fixedRng(0.999)), 1)
	near(Rules.rollBustAt(fixedRng(0)), 0.90, 1e-9)
end)

test("シュワ最高を狙うと10〜15%くらいで暴発する（企画書の数値）", function()
	local seed = 12345
	-- 決まった順の乱数（線形合同法）。テストの結果が毎回同じになる
	local fake = {
		NextNumber = function()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end,
	}
	local busts, trials = 0, 20000
	for _ = 1, trials do
		-- 黄色ゾーンの真ん中（0.96）で離す人が暴発する割合
		if Rules.rollBustAt(fake) <= 0.96 then
			busts += 1
		end
	end
	local rate = busts / trials
	assert(rate > 0.10 and rate < 0.15, "rate " .. rate)
end)

test("ゲージの倍率: 最高は×1.3、暴発は×0.3", function()
	near(Rules.shakeFactor(0.95, false), 0.95 ^ 1.5 * 1.3, 1e-9)
	near(Rules.shakeFactor(0.8, false), 0.8 ^ 1.5, 1e-9)
	near(Rules.shakeFactor(0.95, true), 0.95 ^ 1.5 * 0.3, 1e-9)
	eq(Rules.isPerfect(0.95, false), true)
	eq(Rules.isPerfect(0.99, false), false)
	eq(Rules.isPerfect(0.95, true), false)
end)

test("高さからエリアを決める", function()
	eq(Rules.layerFor(0), 1)
	eq(Rules.layerFor(49.9), 1)
	eq(Rules.layerFor(50), 2)
	eq(Rules.layerFor(1500), 4)
	eq(Rules.layerFor(40000), 6)
	eq(Rules.layerFor(1e12), #Config.Layers)
end)

test("カンパイは最大×1.6、追いシュワは1回+15%", function()
	near(Rules.kanpaiMultiplier(0), 1, 1e-9)
	near(Rules.kanpaiMultiplier(2), 1.3, 1e-9)
	near(Rules.kanpaiMultiplier(10), 1.6, 1e-9)
	near(Rules.finalHeight(100, 2, 1), 100 * 1.3 * 1.15, 1e-9)
end)

test("発射の高さ = 振る力 × ゲージ倍率 × ボトル", function()
	local data = Rules.newData()
	data.powerLevel = 10
	data.bottle = 2
	near(Rules.launchHeight(data, 1, false), 10 * 1.2 ^ 10 * 1 * 1.5, 1e-6)
end)

test("normalize: 空や壊れたセーブでも安全な値になる", function()
	local fresh = Rules.normalize(nil)
	eq(fresh.coins, Config.StartCoins)
	eq(fresh.slots, Config.StartSlots)
	local fixed = Rules.normalize({
		coins = -5,
		powerLevel = 1e9,
		bottle = 0 / 0,
		slots = 99,
		pets = { { layer = 99, rarity = 3, mutation = 2 }, "ゴミ", { layer = 1 } },
	})
	eq(fixed.coins, 0)
	eq(fixed.powerLevel, Config.MaxPowerLevel)
	eq(fixed.bottle, 1)
	eq(fixed.slots, Config.MaxSlots)
	eq(#fixed.pets, 2)
	eq(fixed.pets[1].layer, #Config.Layers)
	eq(fixed.pets[2].rarity, 1)
end)

test("冷蔵庫には強い順に枠の数だけ入る", function()
	local data = Rules.newData()
	data.slots = 2
	data.pets = {
		{ layer = 1, rarity = 1, mutation = 0 }, -- 1
		{ layer = 2, rarity = 3, mutation = 0 }, -- レア10 × エリア2の収入倍率
		{ layer = 1, rarity = 2, mutation = 4 }, -- アンコモン3 × キンキン2 = 6
	}
	local fridge = Rules.fridge(data)
	eq(#fridge, 2)
	eq(fridge[1].rarity, 3)
	eq(fridge[2].mutation, 4)
	eq(Rules.coinsPerSecond(data), 10 * Config.Layers[2].income + 6)
end)

test("上限を超えたら一番弱い子を売る", function()
	local data = Rules.newData()
	data.coins = 0
	for _ = 1, Config.MaxPets do
		Rules.addPet(data, { layer = 2, rarity = 1, mutation = 0 }) -- 毎秒3
	end
	local sold = Rules.addPet(data, { layer = 1, rarity = 1, mutation = 0 }) -- 毎秒1（一番弱い）
	eq(#data.pets, Config.MaxPets)
	eq(sold, 1 * Config.SellSeconds)
	eq(data.coins, sold)
	for _, pet in data.pets do
		eq(pet.layer, 2)
	end
end)

test("強化: コインが足りないと何も変わらない／足りれば買える", function()
	local data = Rules.newData()
	data.coins = 10
	local ok, reason = Rules.buyUpgrade(data, "power")
	eq(ok, false)
	eq(reason, "コインが足りません")
	eq(data.powerLevel, 0)
	data.coins = 1000
	ok = Rules.buyUpgrade(data, "power")
	eq(ok, true)
	eq(data.powerLevel, 1)
	eq(data.coins, 1000 - Config.powerCost(0))
end)

test("強化: 最大まで上げたら価格は nil", function()
	local data = Rules.newData()
	data.bottle = #Config.Bottles
	data.flavor = #Config.Flavors
	data.boostLevel = Config.MaxBoostLevel
	data.slots = Config.MaxSlots
	data.powerLevel = Config.MaxPowerLevel
	for _, kind in { "power", "bottle", "flavor", "boost", "slot" } do
		eq(Rules.upgradeCost(data, kind), nil)
	end
	eq(Rules.upgradeCost(data, "unknown"), nil)
end)

test("おかえりボーナスは30%、最大8時間", function()
	local data = Rules.newData()
	data.pets = { { layer = 1, rarity = 3, mutation = 0 } } -- 毎秒10
	data.lastSeen = 1000
	local bonus, seconds = Rules.offlineBonus(data, 1000 + 600)
	eq(seconds, 600)
	eq(bonus, math.floor(10 * 600 * 0.3))
	bonus, seconds = Rules.offlineBonus(data, 1000 + 999999)
	eq(seconds, Config.OfflineMaxSeconds)
	data.lastSeen = 0
	eq((Rules.offlineBonus(data, 5000)), 0)
end)

test("どのエリア・レア度にもアワっこの名前がある", function()
	for layer = 1, #Config.Layers do
		for rarity = 1, #Config.Rarities do
			assert(type(Config.PetNames[layer][rarity]) == "string", layer .. "-" .. rarity)
		end
	end
end)

test("王冠・ゲームパス・ブーストが運に掛かる", function()
	local data = Rules.newData()
	data.flavor = 2 -- コーラ ×1.3
	near(Rules.luck(data, 3, 1000), 1.5 * 1.3, 1e-9)
	data.passes.lucky = true
	data.crownLevels.luck = 4 -- +20%
	data.luck2Until = 2000
	near(Rules.luck(data, 3, 1000), 1.5 * 1.3 * 1.5 * 1.2 * 2, 1e-9)
	data.luck5Until = 1500
	eq(Rules.boostLuck(data, 1000), 5)
	eq(Rules.boostLuck(data, 1600), 2)
	eq(Rules.boostLuck(data, 2500), 1)
end)

test("王冠の高さボーナスが発射の高さに掛かる", function()
	local data = Rules.newData()
	local before = Rules.launchHeight(data, 1, false)
	data.crownLevels.height = 2 -- +10%
	near(Rules.launchHeight(data, 1, false), before * 1.1, 1e-9)
end)

test("冷蔵庫の枠 = 買った枠 + スターター + 冷蔵庫+4パス", function()
	local data = Rules.newData()
	eq(Rules.totalSlots(data), Config.StartSlots)
	data.bonusSlots = 1
	data.passes.fridge4 = true
	eq(Rules.totalSlots(data), Config.StartSlots + 1 + 4)
end)

test("コイン倍率 = 転生 × 王冠 × コイン2倍パス", function()
	local data = Rules.newData()
	data.pets = { { layer = 1, rarity = 3, mutation = 0 } } -- 毎秒10
	eq(Rules.coinsPerSecond(data), 10)
	data.rebirths = 2 -- +100%
	data.crownLevels.coin = 1 -- +10%
	data.passes.coins2x = true
	near(Rules.coinsPerSecond(data), 10 * 2 * 1.1 * 2, 1e-9)
end)

test("転生: 条件がそろわないとできない", function()
	local data = Rules.newData()
	data.coins = 1e12
	local ok, reason = Rules.rebirth(data)
	eq(ok, false)
	assert(string.find(reason, Config.Layers[Config.RebirthLayer].name, 1, true), reason)
	data.runBest = Config.Layers[Config.RebirthLayer].height
	data.coins = Config.rebirthCost(0) - 1
	ok, reason = Rules.rebirth(data)
	eq(ok, false)
	eq(reason, "コインが足りません")
end)

test("転生: 強化とコインは戻り、アワっこ・枠・追いシュワは残る", function()
	local data = Rules.newData()
	data.runBest = 50000
	data.bestHeight = 50000
	data.coins = Config.rebirthCost(0) + 5
	data.powerLevel = 40
	data.bottle = 3
	data.flavor = 3
	data.boostLevel = 4
	data.slots = 8
	data.pets = { { layer = 6, rarity = 5, mutation = 0 } }
	eq((Rules.rebirth(data)), true)
	eq(data.rebirths, 1)
	eq(data.crowns, 1)
	eq(data.coins, Config.StartCoins)
	eq(data.powerLevel, 0)
	eq(data.bottle, 1)
	eq(data.flavor, 1)
	eq(data.runBest, 0)
	eq(data.bestHeight, 50000)
	eq(data.boostLevel, 4)
	eq(data.slots, 8)
	eq(#data.pets, 1)
	eq(Config.rebirthCost(1), Config.RebirthBaseCost * Config.RebirthCostGrowth)
end)

test("王冠ショップ: 5レベルごとに値段が1つ上がり、最大で止まる", function()
	local data = Rules.newData()
	data.crowns = 100
	for _ = 1, 5 do
		eq(Rules.crownUpgradeCost(data, "coin"), 1)
		eq((Rules.buyCrownUpgrade(data, "coin")), true)
	end
	eq(Rules.crownUpgradeCost(data, "coin"), 2)
	data.crownLevels.coin = 20
	eq(Rules.crownUpgradeCost(data, "coin"), nil)
	data.crowns = 0
	local ok, reason = Rules.buyCrownUpgrade(data, "luck")
	eq(ok, false)
	eq(reason, "王冠が足りません")
	eq(Rules.crownUpgradeCost(data, "nope"), nil)
end)

test("暴発ガードは1回ずつ減る", function()
	local data = Rules.newData()
	eq(Rules.useBustGuard(data), false)
	data.bustGuards = 2
	eq(Rules.useBustGuard(data), true)
	eq(Rules.useBustGuard(data), true)
	eq(Rules.useBustGuard(data), false)
end)

test("運ブーストは残り時間に足される", function()
	local data = Rules.newData()
	Rules.addLuckBoost(data, "luck2", 900, 1000)
	eq(data.luck2Until, 1900)
	Rules.addLuckBoost(data, "luck2", 900, 1500)
	eq(data.luck2Until, 2800)
	Rules.addLuckBoost(data, "luck5", 900, 5000)
	eq(data.luck5Until, 5900)
end)

test("スターターパック: 1回目だけレア確定と枠、2回目からは運ブーストだけ", function()
	local data = Rules.newData()
	data.bestHeight = 400 -- 雲の上
	eq(Rules.grantProduct(data, "starter", 1000), true)
	eq(#data.pets, 1)
	eq(data.pets[1].rarity, 3)
	eq(data.pets[1].layer, 3)
	eq(data.bonusSlots, 1)
	eq(data.starterBought, true)
	eq(data.luck2Until, 1000 + Config.StarterLuckSeconds)
	eq(Rules.grantProduct(data, "starter", 1000), true)
	eq(#data.pets, 1)
	eq(data.luck2Until, 1000 + Config.StarterLuckSeconds * 2)
end)

test("コインパックは最低保証あり、知らない商品は false", function()
	local data = Rules.newData()
	data.coins = 0
	eq(Rules.grantProduct(data, "coinsSmall", 0), true)
	eq(data.coins, Config.CoinPackMinimum)
	data.pets = { { layer = 6, rarity = 6, mutation = 0 } } -- 1500 × 32
	data.coins = 0
	eq(Rules.grantProduct(data, "coinsLarge", 0), true)
	eq(data.coins, 1500 * 32 * Config.CoinPackLargeSeconds)
	eq(Rules.grantProduct(data, "bustGuard", 0), true)
	eq(data.bustGuards, Config.BustGuardCount)
	eq(Rules.grantProduct(data, "fizz", 0), false)
	eq(Rules.grantProduct(data, "unknown", 0), false)
end)

test("購入IDを覚えて二重付与を防ぐ。古いものから忘れる", function()
	local data = Rules.newData()
	eq(Rules.hasReceipt(data, "a"), false)
	Rules.rememberReceipt(data, "a")
	eq(Rules.hasReceipt(data, "a"), true)
	for i = 1, Config.ReceiptMemory do
		Rules.rememberReceipt(data, "x" .. i)
	end
	eq(#data.receipts, Config.ReceiptMemory)
	eq(Rules.hasReceipt(data, "a"), false)
	eq(Rules.hasReceipt(data, "x" .. Config.ReceiptMemory), true)
end)

test("normalize: 新しい項目も壊れた値から守る", function()
	local data = Rules.normalize({
		rebirths = 3,
		crowns = -1,
		crownLevels = { height = 99, luck = "x" },
		passes = { vip = true, hack = true, coins2x = "yes" },
		bonusSlots = 5,
		receipts = { "p1", 5, "p2" },
		starterBought = 1,
	})
	eq(data.rebirths, 3)
	eq(data.crowns, 0)
	eq(data.crownLevels.height, 20)
	eq(data.crownLevels.luck, 0)
	eq(data.passes.vip, true)
	eq(data.passes.hack, nil)
	eq(data.passes.coins2x, nil)
	eq(data.bonusSlots, 1)
	eq(#data.receipts, 2)
	eq(data.starterBought, false)
end)

test("Robux の商品は key が重複せず、価格が決まっている", function()
	local seen = {}
	for _, list in { Config.GamePasses, Config.Products } do
		for _, offer in list do
			assert(not seen[offer.key], "duplicate " .. offer.key)
			seen[offer.key] = true
			assert(offer.price > 0 and type(offer.id) == "number", offer.key)
		end
	end
	eq(Config.findOffer(Config.Products, "fizz").price, 149)
	eq(Config.findOffer(Config.Products, "nope"), nil)
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
