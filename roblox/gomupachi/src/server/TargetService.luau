--!strict
-- 壊す相手（カチコチになった町のもの）を出し、ダメージを受け、壊れたらごほうびを配るモジュール。
-- 体力はサーバーだけが持つ。壊れたときは全員に知らせ、破片の演出は各自の画面だけで行う（重くしないため）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local World = require(script.Parent.World)
local PlayerData = require(script.Parent.PlayerData)
local Daily = require(script.Parent.Daily)
local Remotes = ReplicatedStorage.Remotes

local TargetService = {}

local BOSS_SHARE = 0.03 -- ボスに最大体力のこの割合以上ダメージを与えた人は、倒したことになる

type Target = {
	id: number,
	model: Model,
	body: BasePart,
	area: number,
	boss: boolean,
	kind: Config.TargetKind,
	hp: number,
	maxHp: number,
	slot: number, -- 置き場の番号（ボスは 0）
	event: boolean, -- 祭りの相手（限定なかまが出る）
	damageBy: { [Player]: number },
	bar: Frame,
}

local folder: Folder
local targets: { [number]: Target } = {}
local bySlot: { [string]: Target } = {} -- "エリア:置き場" → 今そこにいる相手
local nextId = 0
local combos: { [Player]: { count: number, last: number } } = {}

--[[
	固定のパーツを作る小さな道具。
	@param props 設定するプロパティ
	@return Part
]]
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

--[[
	相手の形から、パーツの大きさ・向きと、見た目の高さ・前面までの距離を決める。
	Roblox の円柱は横向き（X 軸）なので、立てたり正面に向けたりするために回す。
	@param kind 相手の種類
	@param scale 大きさの倍率
	@return パーツの大きさ、回転、高さ、前面までの距離
]]
local function shapeOf(kind: Config.TargetKind, scale: number): (Vector3, CFrame, number, number)
	local w, h, d = kind.size[1] * scale, kind.size[2] * scale, kind.size[3] * scale
	if kind.shape == "cylinder" then
		-- 縦に立てた円柱：直径 w、高さ h
		return Vector3.new(h, w, w), CFrame.Angles(0, 0, math.rad(90)), h, w / 2
	elseif kind.shape == "disc" then
		-- こちらを向いて立つ円盤（せんべい・小判）：直径 w、厚み h
		return Vector3.new(h, w, w), CFrame.Angles(0, math.rad(90), 0), w, h / 2
	elseif kind.shape == "ball" then
		return Vector3.new(w, w, w), CFrame.new(), w, w / 2
	end
	return Vector3.new(w, h, d), CFrame.new(), h, d / 2
end

--[[
	体力バーを頭の上に付ける。
	@param body 体のパーツ
	@param height 見た目の高さ
	@param boss ボスなら名前も出す
	@param name 名前
	@return バーの中身（体力の割合で横幅を変える）
]]
local function addHealthBar(body: BasePart, height: number, boss: boolean, name: string): Frame
	local gui = Instance.new("BillboardGui")
	gui.Name = "Hp"
	gui.Size = if boss then UDim2.fromScale(16, 2.4) else UDim2.fromScale(5, 0.6)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height / 2 + (if boss then 3 else 1.2), 0)
	gui.MaxDistance = if boss then 400 else 140
	gui.AlwaysOnTop = false
	gui.Parent = body
	if boss then
		local title = Instance.new("TextLabel")
		title.Size = UDim2.fromScale(1, 0.55)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 230, 90)
		title.TextStrokeTransparency = 0.2
		title.Text = "ボス：" .. name
		title.Parent = gui
	end
	local back = Instance.new("Frame")
	back.Size = if boss then UDim2.fromScale(1, 0.4) else UDim2.fromScale(1, 1)
	back.Position = if boss then UDim2.fromScale(0, 0.58) else UDim2.fromScale(0, 0)
	back.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if boss then Color3.fromRGB(255, 80, 80) else Color3.fromRGB(110, 230, 110)
	fill.BorderSizePixel = 0
	fill.Parent = back
	return fill
end

--[[
	相手を1つ作って置く。顔（目と「ムッ」とした口）と、光る弱点を正面に付ける。
	@param areaIndex エリア番号
	@param slotIndex 置き場の番号（ボスは 0）
	@param base 台の上面の中心
	@return 作った相手
]]
local function spawnTarget(areaIndex: number, slotIndex: number, base: CFrame): Target
	local area = Config.Areas[areaIndex]
	local boss = slotIndex == 0
	-- 祭りの期間中は、ふつうの置き場にときどき祭りの相手（雪だるま・プレゼント）が出る
	local event = not boss and Rules.eventActive(os.time()) and math.random() < Config.Event.spawnChance
	local kind = if boss then area.boss elseif event then Config.Event.targets[math.random(1, #Config.Event.targets)] else area.targets[math.random(1, #area.targets)]
	local size, turn, height, front = shapeOf(kind, 1)
	local center = base.Position + Vector3.new(0, height / 2, 0)

	nextId += 1
	local model = Instance.new("Model")
	model.Name = kind.name
	local body = part({
		Name = "Body",
		Shape = if kind.shape == "ball" then Enum.PartType.Ball elseif kind.shape == "block" then Enum.PartType.Block else Enum.PartType.Cylinder,
		Size = size,
		CFrame = CFrame.new(center) * turn,
		Color = kind.color,
		Material = (Enum.Material :: any)[kind.material] or Enum.Material.SmoothPlastic,
		Parent = model,
	})
	model.PrimaryPart = body

	-- 顔：大きさに合わせた目と口（正面 = デッキのある +Z 側）
	local s = math.min(size.Y, height, 8) / 4
	local faceZ = center.Z + front + 0.05
	for _, x in { -0.55, 0.55 } do
		part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5) * s, Color = Color3.fromRGB(30, 30, 40), CFrame = CFrame.new(center.X + x * s, center.Y + 0.35 * s, faceZ), CanCollide = false, Parent = model })
		-- 「ムッ」とした太い眉（ななめ）
		part({ Name = "Brow", Size = Vector3.new(0.6, 0.14, 0.1) * s, Color = Color3.fromRGB(30, 30, 40), CFrame = CFrame.new(center.X + x * s, center.Y + 0.75 * s, faceZ) * CFrame.Angles(0, 0, math.rad(if x < 0 then -20 else 20)), CanCollide = false, Parent = model })
	end
	part({ Name = "Mouth", Size = Vector3.new(0.7, 0.12, 0.1) * s, Color = Color3.fromRGB(30, 30, 40), CFrame = CFrame.new(center.X, center.Y - 0.35 * s, faceZ), CanCollide = false, Parent = model })

	-- 弱点：正面のどこかに光る点（毎回少しずつ場所が変わる）
	local weakSize = math.clamp(math.min(size.Y, height) * 0.28, 0.7, 3)
	local spread = math.max(math.min(size.Y, height) * 0.25, 0.3)
	local weakPos = Vector3.new(center.X + (math.random() - 0.5) * 2 * spread, center.Y + (math.random() - 0.5) * 2 * spread, faceZ + weakSize * 0.2)
	local weak = part({ Name = "Weak", Shape = Enum.PartType.Ball, Size = Vector3.new(weakSize, weakSize, weakSize), Color = Color3.fromRGB(255, 240, 120), Material = Enum.Material.Neon, CFrame = CFrame.new(weakPos), CanCollide = false, Parent = model })
	local light = Instance.new("PointLight")
	light.Color = weak.Color
	light.Range = 6
	light.Brightness = 2
	light.Parent = weak

	if event then
		-- 祭りの相手の目印：金色のリボンと、キラキラ
		part({ Name = "Ribbon", Size = Vector3.new(size.X + 0.1, size.Y * 0.18, size.Z + 0.1), CFrame = CFrame.new(center), Color = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Foil, CanCollide = false, Parent = model })
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 230, 120)
		sparkles.Parent = body
	end

	local maxHp = Rules.targetHp(areaIndex, boss)
	local bar = addHealthBar(body, height, boss, kind.name)
	model:SetAttribute("TargetId", nextId)
	model:SetAttribute("Area", areaIndex)
	model:SetAttribute("Boss", boss)
	model.Parent = folder

	local target: Target = {
		id = nextId,
		model = model,
		body = body,
		area = areaIndex,
		boss = boss,
		kind = kind,
		hp = maxHp,
		maxHp = maxHp,
		slot = slotIndex,
		event = event,
		damageBy = {},
		bar = bar,
	}
	targets[nextId] = target
	bySlot[areaIndex .. ":" .. slotIndex] = target
	return target
end

--[[
	置き場に相手を出す。上に積む置き場は、下の相手がいるときだけ、その上に乗せる。
	@param areaIndex エリア番号
	@param slotIndex 置き場の番号
	@return 出せたら true
]]
local function fillSlot(areaIndex: number, slotIndex: number): boolean
	if bySlot[areaIndex .. ":" .. slotIndex] then
		return true
	end
	local slot = World.slots(areaIndex)[slotIndex]
	local base = slot.cframe
	if slot.restsOn then
		local below = bySlot[areaIndex .. ":" .. slot.restsOn]
		if not below then
			return false
		end
		local _, _, belowHeight = shapeOf(below.kind, 1)
		base = CFrame.new(below.body.Position + Vector3.new(0, belowHeight / 2, 0))
	end
	spawnTarget(areaIndex, slotIndex, base)
	return true
end

--[[
	コンボを1つ進める（前に壊してから ComboWindow 秒以内なら続く）。
	@param player プレイヤー
	@return 今のコンボ数
]]
local function addCombo(player: Player): number
	local now = os.clock()
	local combo = combos[player]
	if combo and now - combo.last <= Config.ComboWindow then
		combo.count += 1
		combo.last = now
	else
		combo = { count = 1, last = now }
		combos[player] = combo
	end
	return combo.count
end

--[[
	1人にごほうび（コイン・欠片・なかま・ボス撃破）を渡し、画面に知らせる。
	@param player プレイヤー
	@param target 壊れた相手
	@param just とどめがジャストだったか（とどめを刺した本人だけ）
	@param weak とどめが弱点だったか（とどめを刺した本人だけ）
	@param chain 連鎖崩れで壊れたか
]]
local function reward(player: Player, target: Target, just: boolean, weak: boolean, chain: boolean)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local firstBreak = data.breaks == 0
	local skilled = just or weak
	local coins = Rules.breakCoins(data, target.area, target.boss, skilled)
	data.coins += coins
	data.breaks += 1
	Rules.addFragments(data, target.area, if target.boss then Config.BossFragments else 1)

	local combo = addCombo(player)
	if combo > data.bestCombo then
		data.bestCombo = combo
	end

	-- いちばん最初の1体からは、必ずなかまが出る（はじめての人に「集める楽しさ」をすぐ見せる）
	local nakama = if firstBreak then Rules.firstNakama() else Rules.rollNakama(target.area, target.boss, just, weak, nil, target.event)
	local nakamaInfo = nil
	if nakama then
		Rules.addNakama(data, nakama)
		local firstTime = Rules.discover(data, nakama)
		local bonus = if firstTime then Rules.minutesOfCoins(data, Config.DexBonusMinutes) else 0
		data.coins += bonus
		nakamaInfo = {
			name = Rules.nakamaName(nakama),
			rarity = nakama.rarity,
			shiny = nakama.shiny,
			event = nakama.event == true,
			cps = Rules.nakamaCps(nakama),
			firstTime = firstTime,
			bonus = bonus,
		}
		if firstTime then
			Daily.sendDex(player)
		end
	end

	local unlocked = nil
	if target.boss and Rules.beatBoss(data, target.area) then
		unlocked = data.unlocked
	end

	PlayerData.sync(player)
	if nakama then
		PlayerData.sendNakama(player)
	end
	-- 今日のミッションを進める
	Daily.progress(player, "breaks", 1)
	Daily.progress(player, "combo", combo)
	if nakama then
		Daily.progress(player, "nakama", 1)
	end
	if target.boss then
		Daily.progress(player, "boss", 1)
	end
	if chain then
		Daily.progress(player, "chain", 1)
	end
	Remotes.Reward:FireClient(player, {
		coins = coins,
		combo = combo,
		rank = Rules.comboRank(combo),
		nakama = nakamaInfo,
		boss = target.boss,
		bossName = if target.boss then target.kind.name else nil,
		unlocked = unlocked,
		unlockedName = if unlocked then Config.Areas[unlocked].name else nil,
		position = target.body.Position,
		tutorial = firstBreak,
	})
end

--[[
	相手を壊す。ごほうびを配り、全員の画面に破片を出させ、上に乗っていた相手を連鎖させる。
	@param target 壊れた相手
	@param killer とどめを刺したプレイヤー
	@param just とどめがジャストだったか
	@param weak とどめが弱点だったか
	@param chain 連鎖崩れで壊れたか
]]
local function breakTarget(target: Target, killer: Player?, just: boolean, weak: boolean, chain: boolean)
	if not targets[target.id] then
		return
	end
	targets[target.id] = nil
	bySlot[target.area .. ":" .. target.slot] = nil

	if target.boss then
		-- ボスは、十分にダメージを与えた全員が倒したことになる
		for player, dealt in target.damageBy do
			if player.Parent and dealt >= target.maxHp * BOSS_SHARE then
				reward(player, target, player == killer and just, player == killer and weak, false)
			end
		end
		local name = if killer then killer.DisplayName else "みんな"
		Remotes.Notify:FireAllClients(string.format("%s たちが ボス「%s」を元に戻した！", name, target.kind.name))
	elseif killer and killer.Parent then
		reward(killer, target, just, weak, chain)
	end

	local size, turn = shapeOf(target.kind, 1)
	Remotes.TargetBroken:FireAllClients({
		cframe = CFrame.new(target.body.Position) * turn,
		size = size,
		color = target.kind.color,
		material = target.kind.material,
		boss = target.boss,
		area = target.area,
		nakamaColor = Config.Areas[target.area].tint,
	})
	target.model:Destroy()

	-- 上に積まれていた相手は、支えを失って大きなダメージを受ける（連鎖崩落）
	if not target.boss then
		for i, slot in World.slots(target.area) do
			if slot.restsOn == target.slot then
				local above = bySlot[target.area .. ":" .. i]
				if above then
					task.delay(0.15, function()
						TargetService.damage(above, killer, above.maxHp * Config.ChainDamage, false, false, true)
					end)
				end
			end
		end
	end

	-- しばらくしたら、また出てくる
	task.delay(if target.boss then Config.BossRespawnSeconds else Config.RespawnSeconds, function()
		if target.boss then
			spawnTarget(target.area, 0, World.bossCFrame(target.area))
		else
			fillSlot(target.area, target.slot)
		end
	end)
end

--[[
	相手にダメージを与える。体力が0になったら壊す。
	@param target 相手
	@param player 撃ったプレイヤー（連鎖などで分からないときは nil）
	@param amount ダメージ
	@param just ジャストだったか
	@param weak 弱点だったか
	@param chain 連鎖崩れのダメージなら true
	@return 壊れたら true
]]
function TargetService.damage(target: Target, player: Player?, amount: number, just: boolean, weak: boolean, chain: boolean?): boolean
	if not targets[target.id] or amount <= 0 then
		return false
	end
	target.hp -= amount
	if player then
		target.damageBy[player] = (target.damageBy[player] or 0) + amount
	end
	target.bar.Size = UDim2.fromScale(math.clamp(target.hp / target.maxHp, 0, 1), 1)
	if target.hp <= 0 then
		breakTarget(target, player, just, weak, chain == true)
		return true
	end
	return false
end

--[[
	パーツから、それが属する相手を探す。
	@param instance 弾が当たったパーツ
	@return 相手（相手でなければ nil）
]]
function TargetService.fromPart(instance: Instance): Target?
	local model = instance:FindFirstAncestorOfClass("Model")
	local id = model and model:GetAttribute("TargetId")
	if type(id) == "number" then
		return targets[id]
	end
	return nil
end

--[[
	相手の置き場所のフォルダ（弾の当たり判定で使う）。
	@return フォルダ
]]
function TargetService.folder(): Folder
	return folder
end

--[[
	全エリアに相手を並べ、見張りを始める。サーバー起動時に1回だけ呼ぶ（World.build の後）。
]]
function TargetService.start()
	folder = Instance.new("Folder")
	folder.Name = "Targets"
	folder.Parent = workspace
	for areaIndex in Config.Areas do
		for slotIndex in World.slots(areaIndex) do
			fillSlot(areaIndex, slotIndex)
		end
		spawnTarget(areaIndex, 0, World.bossCFrame(areaIndex))
	end
	-- 上に積む置き場は、下が出たあとに埋まるので、ときどき見回って埋める
	task.spawn(function()
		while true do
			task.wait(Config.RespawnSeconds)
			for areaIndex in Config.Areas do
				for slotIndex in World.slots(areaIndex) do
					fillSlot(areaIndex, slotIndex)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		combos[player] = nil
		for _, target in targets do
			target.damageBy[player] = nil
		end
	end)
end

return TargetService
