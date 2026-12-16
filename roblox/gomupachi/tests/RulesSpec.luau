--!nocheck
-- Rules・Config のテスト。ダメージ・弾の段階・ゲージ・なかま・強化・課金の計算が企画書どおりかを確かめる。
-- 実行: luaurun tests/RulesSpec.luau （roblox/gomupachi で実行する）

ROOT = ROOT or "."
local load = compile(readfile(ROOT .. "/tests/loader.luau"), "loader")()
local Config = load("Config")
local Rules = load("Rules")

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
	決まった順に値を返す乱数の偽物を作る。
	@param values 返す値の列（最後まで行ったら最後の値をくり返す）
	@return 乱数
]]
local function seq(values)
	local i = 0
	return function()
		i = math.min(i + 1, #values)
		return values[i]
	end
end

test("Config: エリア・弾・本体の数がそろっている", function()
	eq(#Config.Areas, 10)
	eq(#Config.Ammo, 10)
	eq(#Config.Frames, 8)
	for i, area in Config.Areas do
		eq(area.ammo, i) -- エリアNには N段階目の弾が要る
		eq(#area.targets, 3)
		eq(#area.nakama, #Config.Rarities)
		if i > 1 then
			eq(area.hp, Config.Areas[i - 1].hp * 10) -- 体力は1エリアごとに10倍
		end
	end
end)

test("Config: エリア5からの弾は、前のエリアの欠片で作る", function()
	for tier, ammo in Config.Ammo do
		if tier >= 5 then
			assert(ammo.craft, "tier " .. tier .. " needs craft")
			eq(ammo.craft.area, tier - 1)
		else
			eq(ammo.craft, nil)
		end
	end
end)

test("normalize: 空や壊れた値でも使える形になる", function()
	local d = Rules.normalize(nil)
	eq(d.coins, 0)
	eq(d.ammo, 1)
	d = Rules.normalize({ coins = -5, ammo = 99, frame = 0 / 0, nakama = { { area = 1, rarity = 2 }, { area = 99, rarity = 1 }, "x" }, frags = { ["1"] = 3.7 } })
	eq(d.coins, 0)
	eq(d.ammo, #Config.Ammo)
	eq(d.frame, 1)
	eq(#d.nakama, 1)
	eq(d.nakama[1].shiny, false)
	eq(d.frags["1"], 3)
end)

test("ゲージ：ジャストの範囲・切れる位置・速さ", function()
	eq(Rules.isJust(Config.JustMin), true)
	eq(Rules.isJust(Config.JustMax), true)
	eq(Rules.isJust(Config.JustMin - 0.01), false)
	eq(Rules.isSnap(Config.SnapAt), true)
	eq(Rules.isSnap(1.2), false)
	near(Rules.speedFactor(0), Config.MinPower)
	near(Rules.speedFactor(1), 1)
	near(Rules.speedFactor(1.3), 1) -- 引きすぎても速くはならない
	near(Rules.pullRatio(Config.PullTime), 1)
end)

test("ダメージ：弾が弱いと「カキン」で0", function()
	local d = Rules.newData()
	local damage = Rules.shotDamage(d, 2, 1, false)
	eq(damage, 0)
	eq(Rules.canDamage(2, 2), true)
end)

test("ダメージ：弾 × 本体 × ゴム × 引き具合 × ジャスト × 弱点", function()
	local d = Rules.newData()
	d.ammo, d.frame, d.rubber = 2, 2, 4
	local base = Config.Ammo[2].power * Config.Frames[2].multiplier * (1 + Config.RubberStep * 4)
	near(Rules.shotDamage(d, 1, 1, false), base)
	local justDamage, just = Rules.shotDamage(d, 1, 0.9, false)
	eq(just, true)
	near(justDamage, base * Rules.speedFactor(0.9) * Config.JustBonus)
	near(Rules.shotDamage(d, 1, 1, true), base * Config.WeakMultiplier)
end)

test("エリア1：最初の小石で豆腐が2〜3発で壊れる", function()
	local d = Rules.newData()
	local full = Rules.shotDamage(d, 1, 1, false)
	local just = Rules.shotDamage(d, 1, 0.9, false)
	eq(math.ceil(Config.Areas[1].hp / full), 3)
	eq(math.ceil(Config.Areas[1].hp / just), 3)
	eq(math.ceil(Config.Areas[1].hp / Rules.shotDamage(d, 1, 0.9, true)), 1) -- 弱点＋ジャストなら一撃
end)

test("コイン：体力 × 2、腕前ボーナス、2倍パス", function()
	local d = Rules.newData()
	eq(Rules.breakCoins(d, 1, false, false), 6)
	eq(Rules.breakCoins(d, 1, false, true), 9)
	eq(Rules.breakCoins(d, 1, true, false), 3 * Config.BossHpMultiplier * 2)
	d.passes.coins2x = true
	eq(Rules.breakCoins(d, 1, false, false), 12)
end)

test("コンボのランク", function()
	eq(Rules.comboRank(0), "")
	eq(Rules.comboRank(1), "D")
	eq(Rules.comboRank(5), "B")
	eq(Rules.comboRank(30), "S")
end)

test("強化：ゴム・本体はコインで、足りなければ買えない", function()
	local d = Rules.newData()
	local ok = Rules.buyRubber(d)
	eq(ok, false)
	d.coins = 1e6
	eq(Rules.buyRubber(d), true)
	eq(d.rubber, 1)
	eq(d.coins, 1e6 - Rules.rubberCost(0))
	eq(Rules.buyFrame(d), true)
	eq(d.frame, 2)
	d.rubber = Config.RubberMax
	eq(Rules.buyRubber(d), false)
end)

test("弾：4段階目までは買う、5段階目から欠片が要る", function()
	local d = Rules.newData()
	d.coins = 1e12
	for _ = 1, 3 do
		eq(Rules.buyAmmo(d), true)
	end
	eq(d.ammo, 4)
	local ok, reason = Rules.buyAmmo(d)
	eq(ok, false)
	assert(string.find(reason, Config.Areas[4].fragment, 1, true), reason)
	Rules.addFragments(d, 4, 40)
	eq(Rules.buyAmmo(d), true)
	eq(d.ammo, 5)
	eq(d.frags["4"], 0)
end)

test("ボスを倒すと次のエリアが開く（2回目は開かない）", function()
	local d = Rules.newData()
	eq(Rules.beatBoss(d, 1), true)
	eq(d.unlocked, 2)
	eq(Rules.beatBoss(d, 1), false)
	eq(d.bossBeaten["1"], true)
	d.unlocked = 10
	eq(Rules.beatBoss(d, 10), false)
	eq(d.unlocked, 10)
end)

test("なかま：ふつうは NakamaChance、腕前なら SkillNakamaChance。ボスは必ずエピック以上", function()
	eq(Rules.rollNakama(1, false, false, false, seq({ Config.NakamaChance - 0.01, 0 })) ~= nil, true)
	eq(Rules.rollNakama(1, false, false, false, seq({ Config.NakamaChance + 0.01 })), nil)
	eq(Rules.rollNakama(1, false, true, false, seq({ Config.SkillNakamaChance - 0.01, 0 })) ~= nil, true)
	eq(Rules.rollNakama(1, false, true, false, seq({ Config.SkillNakamaChance + 0.01 })), nil)
	local boss = Rules.rollNakama(3, true, false, false, seq({ 0 }))
	eq(boss.rarity, 3)
	eq(boss.area, 3)
end)

test("なかま：きらきらはジャストかつ弱点のときだけ", function()
	local n = Rules.rollNakama(1, false, true, true, seq({ 0, 0, 0 }))
	eq(n.shiny, true)
	n = Rules.rollNakama(1, false, true, false, seq({ 0, 0, 0 }))
	eq(n.shiny, false)
end)

test("なかま：レア度の抽選は重みどおり（腕前で上が出やすい）", function()
	eq(Rules.rollRarity(false, seq({ 0 })), 1)
	eq(Rules.rollRarity(false, seq({ 0.999 })), #Config.Rarities)
	-- 0.65 の位置は、ふつうなら「レア」、腕前なら「レア」より上の方へずれる
	local plain = Rules.rollRarity(false, seq({ 0.7 }))
	local skilled = Rules.rollRarity(true, seq({ 0.7 }))
	assert(skilled >= plain, "skilled should not be lower")
end)

test("秘密基地：強い順に枠の数だけ稼ぐ", function()
	local d = Rules.newData()
	for i = 1, 8 do
		Rules.addNakama(d, { area = 1, rarity = if i == 8 then 4 else 1, shiny = false })
	end
	eq(#Rules.base(d), Config.BaseSlots)
	eq(Rules.base(d)[1].rarity, 4)
	near(Rules.coinsPerSecond(d), Config.Areas[1].cps * (Config.Rarities[4].multiplier + Config.BaseSlots - 1))
	d.passes.base4 = true
	eq(Rules.baseSlots(d), Config.BaseSlots + 4)
end)

test("なかまが多すぎたら、いちばん弱い子が旅立つ", function()
	local d = Rules.newData()
	for _ = 1, Config.MaxNakama do
		Rules.addNakama(d, { area = 2, rarity = 1, shiny = false })
	end
	local gone = Rules.addNakama(d, { area = 1, rarity = 1, shiny = false })
	eq(#d.nakama, Config.MaxNakama)
	eq(gone.area, 1)
end)

test("いない間のコインは半分・8時間まで", function()
	local d = Rules.newData()
	Rules.addNakama(d, { area = 1, rarity = 1, shiny = false })
	d.lastSeen = 1000
	local coins, seconds = Rules.offlineBonus(d, 1000 + 100)
	eq(seconds, 100)
	eq(coins, math.floor(Config.Areas[1].cps * 100 * Config.OfflineRate))
	local _, capped = Rules.offlineBonus(d, 1000 + 999999)
	eq(capped, Config.OfflineCapHours * 3600)
	eq(Rules.offlineBonus(Rules.newData(), 5000), 0)
end)

test("課金：コインパックと購入IDの記録", function()
	local d = Rules.newData()
	eq(Rules.grantProduct(d, "coinsSmall"), true)
	assert(d.coins > 0)
	eq(Rules.grantProduct(d, "nope"), false)
	Rules.rememberReceipt(d, "a")
	eq(Rules.hasReceipt(d, "a"), true)
	for i = 1, 60 do
		Rules.rememberReceipt(d, tostring(i))
	end
	eq(#d.receipts, 50)
	eq(Rules.hasReceipt(d, "a"), false)
end)

test("課金：パスと商品の key が重ならない", function()
	local seen = {}
	for _, list in { Config.GamePasses, Config.Products } do
		for _, offer in list do
			assert(not seen[offer.key], "duplicate " .. offer.key)
			seen[offer.key] = true
			assert(offer.price > 0 and type(offer.id) == "number", offer.key)
		end
	end
	eq(Config.findPass("coins2x").price, 99)
	eq(Config.findPass("nope"), nil)
end)

test("はじめて：最初の数体はダメージ4倍、最初のなかまは必ずレア", function()
	local d = Rules.newData()
	eq(Rules.tutorialMultiplier(d), Config.TutorialMultiplier)
	-- 小石でいっぱいに引けば、豆腐が一撃
	assert(Rules.shotDamage(d, 1, 1, false) * Rules.tutorialMultiplier(d) >= Config.Areas[1].hp)
	d.breaks = Config.TutorialBreaks
	eq(Rules.tutorialMultiplier(d), 1)
	local first = Rules.firstNakama()
	eq(first.rarity, Config.FirstNakama.rarity)
end)

test("図鑑：はじめて会ったときだけ true、きらきらと祭りは別の見出し", function()
	local d = Rules.newData()
	eq(Rules.discover(d, { area = 2, rarity = 1, shiny = false }), true)
	eq(Rules.discover(d, { area = 2, rarity = 1, shiny = false }), false)
	eq(Rules.discover(d, { area = 2, rarity = 1, shiny = true }), true)
	eq(Rules.discover(d, { area = 2, rarity = 1, shiny = false, event = true }), true)
	local found, total = Rules.dexProgress(d)
	eq(found, 1)
	eq(total, 40)
end)

test("ログインボーナス：1日1回、連続日数で増え、途切れたら1日目に戻る", function()
	local d = Rules.newData()
	local day = 86400 * 20000
	local coins, streak = Rules.claimLogin(d, day)
	assert(coins > 0)
	eq(streak, 1)
	eq(Rules.claimLogin(d, day + 3600), 0) -- 同じ日はもらえない
	local _, s2 = Rules.claimLogin(d, day + 86400)
	eq(s2, 2)
	local _, s3 = Rules.claimLogin(d, day + 86400 * 3)
	eq(s3, 1)
end)

test("日付は日本時間の0時で変わる", function()
	local utcMidnight = 86400 * 20000
	eq(Rules.dayNumber(utcMidnight - 9 * 3600 - 1), Rules.dayNumber(utcMidnight - 9 * 3600) - 1)
end)

test("ミッション：その日の3つは毎回同じで、重ならない", function()
	local a = Rules.dailyMissions(12345)
	local b = Rules.dailyMissions(12345)
	eq(#a, Config.MissionCount)
	local seen = {}
	for i, m in a do
		eq(m.kind, b[i].kind)
		assert(not seen[m.kind], "duplicate mission")
		seen[m.kind] = true
	end
end)

test("ミッション：達成でコイン、日付が変わるとリセット", function()
	local d = Rules.newData()
	local now = 86400 * 20000
	local missions = Rules.ensureMissions(d, now)
	local target = missions[1]
	local amount = if target.kind == "combo" then target.goal else 1
	local finished = {}
	for _ = 1, (if target.kind == "combo" then 1 else target.goal) do
		finished = Rules.addMissionProgress(d, target.kind, amount, now)
	end
	eq(#finished, 1)
	eq(d.missionDone[1], true)
	assert(d.coins > 0)
	eq(#Rules.addMissionProgress(d, target.kind, amount, now), 0) -- 2回は達成しない
	Rules.ensureMissions(d, now + 86400)
	eq(d.missionDone[1], false)
	eq(d.missionProgress[1], 0)
end)

test("コード：大文字小文字を気にせず1回だけ、期限切れは使えない", function()
	local d = Rules.newData()
	local ok, _, coins = Rules.redeemCode(d, " gomupachi ", 0)
	eq(ok, true)
	assert(coins > 0)
	eq((Rules.redeemCode(d, "GOMUPACHI", 0)), false)
	eq((Rules.redeemCode(d, "NOPE", 0)), false)
	eq((Rules.redeemCode(d, "WINTER2026", Config.Codes.WINTER2026.endsAt)), false)
end)

test("祭り：限定なかまは祭りの名前で、稼ぎが多い", function()
	local n = Rules.rollNakama(3, false, false, false, seq({ 0, 0 }), true)
	eq(n.event, true)
	eq(Rules.nakamaName(n), Config.Event.nakama[n.rarity])
	near(Rules.nakamaCps(n), Config.Areas[3].cps * Config.Rarities[n.rarity].multiplier * Config.Event.cpsBonus)
	eq(Rules.rollNakama(3, false, false, false, seq({ 0.99 }), true), nil)
	eq(Rules.eventActive(Config.Event.endsAt - 1), true)
	eq(Rules.eventActive(Config.Event.endsAt), false)
end)

test("normalize：新しい項目も読み直せる", function()
	local d = Rules.normalize({ dex = { ["1:1"] = true, [5] = true }, codes = { GOMUPACHI = true }, streak = 3, loginDay = 10, missionProgress = { 4, "x" }, missionDone = { true }, nakama = { { area = 1, rarity = 1, event = true } } })
	eq(d.dex["1:1"], true)
	eq(d.codes.GOMUPACHI, true)
	eq(d.streak, 3)
	eq(d.missionProgress[1], 4)
	eq(d.missionProgress[2], 0)
	eq(d.missionDone[1], true)
	eq(d.missionDone[2], false)
	eq(d.nakama[1].event, true)
end)

test("昭和グッズ：条件を満たすと付けられ、同じ場所は入れかわる", function()
	local d = Rules.newData()
	local ok = Rules.toggleWear(d, "cap")
	eq(ok, false)
	for area = 1, 3 do
		Rules.discover(d, { area = area, rarity = 1, shiny = false })
	end
	eq(Rules.toggleWear(d, "cap"), true)
	eq(d.wear.head, "cap")
	eq(Rules.toggleWear(d, "cap"), true) -- もう一度で外す
	eq(d.wear.head, "")
	eq(Rules.toggleWear(d, "goldcape"), false)
	d.passes.gold = true
	eq(Rules.toggleWear(d, "goldcape"), true)
	eq(d.wear.back, "goldcape")
	Rules.beatBoss(d, 1)
	eq(Rules.toggleWear(d, "cape"), true)
	eq(d.wear.back, "cape") -- 金のマントと入れかわる
	eq(Rules.toggleWear(d, "nope"), false)
end)

test("normalize：付けているグッズは、場所が合うものだけ残る", function()
	local d = Rules.normalize({ wear = { head = "cap", face = "cape", back = "ninja" } })
	eq(d.wear.head, "cap")
	eq(d.wear.face, "")
	eq(d.wear.back, "")
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
