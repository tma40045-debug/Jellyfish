--!strict
-- 振る → 発射 → 追いシュワ → 着地 → アワっこ獲得 を、すべてサーバーで判定するモジュール。
-- クライアントから来るのは「振り始めた」「離した」「泡をタップした」の3つだけで、
-- 高さや抽選の結果はクライアントに決めさせない（チート対策）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = ReplicatedStorage.Remotes

local LATENCY = 0.35 -- 通信の遅れとして認める秒数
local BOTTLE_RISE = 400 -- ボトルが実際に上がるスタッド数（見た目用。本当の高さは数字で見せる）
local BOOST_GRACE = 0.5 -- 着地の直前の追いシュワも受け付ける余裕（秒）

local LaunchService = {}

type Shake = { t0: number, bustAt: number }
type Flight = {
	base: number,
	boosts: number,
	maxBoosts: number,
	launchedAt: number,
	busted: boolean,
	perfect: boolean,
	bottle: BasePart?,
}
type LogEntry = { t: number, player: Player }

local rng = Random.new()
local shaking: { [Player]: Shake } = {}
local flights: { [Player]: Flight } = {}
local launchLog: { LogEntry } = {}
local autoOn: { [Player]: boolean } = {}

--[[
	ゴールデンフィズタイム中かどうか。FizzTime モジュールが workspace の属性で知らせる。
	@return フィズタイム中なら true
]]
local function isFizzTime(): boolean
	return workspace:GetAttribute("FizzTime") == true
end

--[[
	自分の発射の前後 KanpaiWindow 秒以内に打った「ほかの人」の数を数える。
	@param player 自分
	@param launchedAt 自分の発射時刻（os.clock）
	@return 人数
]]
local function countKanpai(player: Player, launchedAt: number): number
	local seen: { [Player]: boolean } = {}
	local count = 0
	for _, entry in launchLog do
		if entry.player ~= player and not seen[entry.player] and math.abs(entry.t - launchedAt) <= Config.KanpaiWindow then
			seen[entry.player] = true
			count += 1
		end
	end
	return count
end

--[[
	古い発射記録を捨てる。カンパイ判定に使うのは直近の記録だけなので、ためこまない。
	@param now 今の時刻（os.clock）
]]
local function pruneLog(now: number)
	for i = #launchLog, 1, -1 do
		if now - launchLog[i].t > Config.FlightTime + Config.KanpaiWindow * 2 then
			table.remove(launchLog, i)
		end
	end
end

--[[
	打ち上げるボトルの見た目を作り、上に飛ばす。ほかのプレイヤーにも見える。
	@param player 打ち上げた人
	@param busted 暴発かどうか（色を変える）
	@return ボトルの Part。キャラクターがいなければ nil
]]
local function spawnBottle(player: Player, busted: boolean, vip: boolean): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local bottle = Instance.new("Part")
	bottle.Name = player.Name .. "_Bottle"
	bottle.Shape = Enum.PartType.Cylinder
	bottle.Size = Vector3.new(4, 2, 2)
	bottle.Color = if busted
		then Color3.fromRGB(255, 120, 80)
		elseif vip then Color3.fromRGB(255, 205, 70)
		else Color3.fromRGB(120, 210, 255)
	bottle.Material = Enum.Material.Glass
	bottle.Transparency = 0.2
	bottle.Anchored = true
	bottle.CanCollide = false
	bottle.CanQuery = false
	-- 円柱は横向きなので、立てるために Z 軸で90度回す
	local start = CFrame.new(root.Position + root.CFrame.LookVector * 5 + Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	bottle.CFrame = start

	-- 赤いキャップ。ボトル本体に溶接して一緒に飛ばす
	local cap = Instance.new("Part")
	cap.Name = "Cap"
	cap.Shape = Enum.PartType.Cylinder
	cap.Size = Vector3.new(0.5, 1.3, 1.3)
	cap.Color = Color3.fromRGB(230, 60, 60)
	cap.CanCollide = false
	cap.CanQuery = false
	cap.Massless = true
	cap.CFrame = start * CFrame.new(2.25, 0, 0)
	cap.Parent = bottle
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = bottle
	weld.Part1 = cap
	weld.Parent = cap

	local trail = Instance.new("ParticleEmitter")
	trail.Name = "Fizz"
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 230, 255))
	trail.Size = NumberSequence.new(0.6, 0)
	trail.Lifetime = NumberRange.new(0.6, 1.2)
	trail.Rate = 60
	trail.Speed = NumberRange.new(6, 12)
	trail.SpreadAngle = Vector2.new(25, 25)
	trail.EmissionDirection = Enum.NormalId.Left -- 横倒しの円柱の「下」方向
	trail.Parent = bottle

	bottle.Parent = workspace
	local rise = TweenService:Create(
		bottle,
		TweenInfo.new(Config.FlightTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ CFrame = start + Vector3.new(0, BOTTLE_RISE, 0) }
	)
	rise:Play()
	return bottle
end

--[[
	着地：最終的な高さを決め、アワっこを抽選して渡す。
	@param player プレイヤー
	@param flight そのプレイヤーの飛行の記録
]]
local function land(player: Player, flight: Flight)
	if flights[player] ~= flight then
		return -- すでに処理済み、または抜けた
	end
	flights[player] = nil
	if flight.bottle then
		flight.bottle:Destroy()
	end
	local data = PlayerData.get(player)
	if not data or not player.Parent then
		return
	end

	local others = countKanpai(player, flight.launchedAt)
	local height = Rules.finalHeight(flight.base, flight.boosts, others)
	local layerIndex = Rules.layerFor(height)
	local luck = Rules.luck(data, layerIndex, os.time())
	local mutationMult = if isFizzTime() then Config.FizzMutationMult else 1

	-- ダブル発射のパスがあれば2匹出る
	local count = if data.passes.double then 2 else 1
	local pets = {}
	local sold = 0
	for _ = 1, count do
		local pet: Rules.Pet = {
			layer = layerIndex,
			rarity = Rules.rollRarity(luck, rng),
			mutation = Rules.rollMutation(mutationMult, rng),
		}
		sold += Rules.addPet(data, pet)
		-- レジェンド以上は、サーバーの全員にお知らせする（みんなの「自分も欲しい！」を引き出す）
		if pet.rarity >= 5 then
			Remotes.Notify:FireAllClients(string.format("%s さんが %s「%s」をゲット！", player.DisplayName, Config.Rarities[pet.rarity].name, Rules.petName(pet)))
		end
		table.insert(pets, {
			name = Rules.petName(pet),
			rarity = pet.rarity,
			mutation = pet.mutation,
			cps = Rules.petCps(pet),
		})
	end
	local isRecord = Rules.recordHeight(data, height)

	PlayerData.sync(player)
	PlayerData.sendFridge(player)
	Remotes.Landed:FireClient(player, {
		height = height,
		layer = layerIndex,
		pets = pets,
		boosts = flight.boosts,
		kanpai = others,
		busted = flight.busted,
		perfect = flight.perfect,
		record = isRecord,
		sold = sold,
		canRebirth = (Rules.canRebirth(data)),
	})
end

--[[
	発射：ゲージ量から最初の高さを計算し、飛行を始める。
	@param player プレイヤー
	@param p ゲージ量（0〜1）
	@param busted 暴発かどうか
]]
local function launch(player: Player, p: number, busted: boolean)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local now = os.clock()
	pruneLog(now)
	table.insert(launchLog, { t = now, player = player })

	local flight: Flight = {
		base = Rules.launchHeight(data, p, busted),
		boosts = 0,
		maxBoosts = data.boostLevel,
		launchedAt = now,
		busted = busted,
		perfect = Rules.isPerfect(p, busted),
		bottle = spawnBottle(player, busted, data.passes.vip == true),
	}
	flights[player] = flight
	Remotes.Launched:FireClient(player, {
		base = flight.base,
		busted = busted,
		perfect = flight.perfect,
		maxBoosts = flight.maxBoosts,
		bottle = flight.bottle,
	})
	task.delay(Config.FlightTime, land, player, flight)
end

--[[
	振り始めの合図を受け取る。暴発するゲージ量をここで決め、時間が来たら暴発させる。
	@param player プレイヤー
]]
local function onShakeStart(player: Player)
	if shaking[player] or flights[player] or not PlayerData.get(player) then
		return
	end
	-- 暴発ガードがあれば、運の暴発はなし（満タンまで振ったときだけ暴発）
	local data = PlayerData.get(player) :: Rules.Data
	local guarded = Rules.useBustGuard(data)
	if guarded then
		PlayerData.sync(player)
	end
	local shake: Shake = { t0 = os.clock(), bustAt = if guarded then 1 else Rules.rollBustAt(rng) }
	shaking[player] = shake
	-- 暴発の時刻を過ぎても離していなければ暴発（通信の遅れ分だけ待ってあげる）
	task.delay(shake.bustAt * Config.FillTime + LATENCY, function()
		if shaking[player] == shake then
			shaking[player] = nil
			launch(player, shake.bustAt, true)
		end
	end)
end

--[[
	離した合図を受け取って発射する。
	クライアントが申告する「押していた秒数」は、サーバーの経過時間から通信の遅れ分までしか信じない。
	@param player プレイヤー
	@param heldSeconds クライアントが測った、押していた秒数
]]
local function onShakeRelease(player: Player, heldSeconds: unknown)
	local shake = shaking[player]
	if not shake or typeof(heldSeconds) ~= "number" or heldSeconds ~= heldSeconds then
		return
	end
	shaking[player] = nil
	local elapsed = os.clock() - shake.t0
	local held = math.clamp(heldSeconds :: number, math.max(elapsed - LATENCY, 0), elapsed)
	local p = math.min(held / Config.FillTime, 1)
	if p >= shake.bustAt then
		launch(player, shake.bustAt, true)
	else
		launch(player, p, false)
	end
end

--[[
	追いシュワ（飛行中の泡タップ）を数える。回数の上限と飛行中かどうかだけを確かめる。
	@param player プレイヤー
]]
local function onBoost(player: Player)
	local flight = flights[player]
	if not flight then
		return
	end
	local elapsed = os.clock() - flight.launchedAt
	if flight.boosts < flight.maxBoosts and elapsed <= Config.FlightTime + BOOST_GRACE then
		flight.boosts += 1
	end
end

--[[
	オートシェイクの切り替え。ゲームパスを持っている人だけ有効にできる。
	オンの間はサーバーが自動で振って、決まったゲージ量で離す（「シュワ最高！」にはならない量）。
	@param player プレイヤー
	@param on オンにするなら true
]]
local function onSetAuto(player: Player, on: unknown)
	local data = PlayerData.get(player)
	if not data or not data.passes.autoShake or on ~= true then
		autoOn[player] = nil
		player:SetAttribute("AutoShake", false)
		return
	end
	if autoOn[player] then
		return
	end
	autoOn[player] = true
	player:SetAttribute("AutoShake", true)
	task.spawn(function()
		while autoOn[player] and player.Parent do
			if not shaking[player] and not flights[player] and PlayerData.get(player) then
				player:SetAttribute("AutoShaking", true)
				task.wait(Config.AutoShakeGauge * Config.FillTime)
				player:SetAttribute("AutoShaking", false)
				if autoOn[player] and player.Parent and not shaking[player] and not flights[player] then
					launch(player, Config.AutoShakeGauge, false)
				end
			end
			task.wait(0.5)
		end
	end)
end

--[[
	リモートイベントをつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function LaunchService.start()
	Remotes.ShakeStart.OnServerEvent:Connect(onShakeStart)
	Remotes.ShakeRelease.OnServerEvent:Connect(onShakeRelease)
	Remotes.Boost.OnServerEvent:Connect(onBoost)
	Remotes.SetAuto.OnServerEvent:Connect(onSetAuto)
	Players.PlayerRemoving:Connect(function(player)
		autoOn[player] = nil
		shaking[player] = nil
		local flight = flights[player]
		if flight and flight.bottle then
			flight.bottle:Destroy()
		end
		flights[player] = nil
	end)
end

return LaunchService
