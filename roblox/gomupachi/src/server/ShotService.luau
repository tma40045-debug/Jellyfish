--!strict
-- ゴムを引く・離す（撃つ）を受け取り、弾の飛び方と当たり判定をサーバーで決めるモジュール。
-- 手元から届くのは「ねらった点」と「引いていた秒数」だけ。引いた秒数はサーバーの時計で確かめ、
-- 威力・飛び方・当たり・ダメージはすべてここで決める（チートで一撃にされないため）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ballistics = require(ReplicatedStorage.Shared.Ballistics)
local PlayerData = require(script.Parent.PlayerData)
local Daily = require(script.Parent.Daily)
local TargetService = require(script.Parent.TargetService)
local Followers = require(script.Parent.Followers)
local Remotes = ReplicatedStorage.Remotes

local ShotService = {}

local STEP = 1 / 60 -- 当たり判定を調べる間隔（秒）
local LATENCY_SLACK = 0.35 -- 通信の遅れとして認める秒数
local MAX_AIM_DISTANCE = 600

local pullStarted: { [Player]: number } = {}
local lastShot: { [Player]: number } = {}
local stunnedUntil: { [Player]: number } = {}

--[[
	値が普通の数か（NaN や無限大ではないか）。
	@param n 調べる値
	@return 普通の数なら true
]]
local function finite(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

--[[
	弾の通り道をたどって、最初に当たったものを探す。
	@param origin 撃ち出す点
	@param velocity 最初の速度
	@param ignore 当たり判定から外すもの（撃った人のキャラクターなど）
	@return 当たった結果（無ければ nil）と、当たるまでの秒数
]]
local function trace(origin: Vector3, velocity: Vector3, ignore: { Instance }): (RaycastResult?, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local t = 0
	local from = origin
	while t < Config.ShotMaxTime do
		t += STEP
		local to = Ballistics.positionAt(origin, velocity, t)
		local hit = workspace:Raycast(from, to - from, params)
		if hit then
			return hit, t
		end
		from = to
	end
	return nil, t
end

--[[
	ゴムを引き始めた（ボタンを押した）。
	@param player プレイヤー
]]
local function onPullStart(player: Player)
	if os.clock() < (stunnedUntil[player] or 0) then
		return
	end
	pullStarted[player] = os.clock()
end

--[[
	ゴムを離した（撃った）。サーバーで確かめてから弾を飛ばす。
	@param player プレイヤー
	@param aim ねらった点
	@param clientHeld 手元で数えた、引いていた秒数
]]
local function onShoot(player: Player, aim: any, clientHeld: any)
	local started = pullStarted[player]
	pullStarted[player] = nil
	local data = PlayerData.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not started or not data or not root or typeof(aim) ~= "Vector3" or not finite(clientHeld) then
		return
	end
	if not (finite(aim.X) and finite(aim.Y) and finite(aim.Z)) or (aim - root.Position).Magnitude > MAX_AIM_DISTANCE then
		return
	end
	local now = os.clock()
	-- 連射しすぎない（本体ごとの間隔。少しだけ余裕を見る）
	if now - (lastShot[player] or 0) < Config.Frames[data.frame].interval * 0.85 then
		return
	end

	-- 引いていた秒数：手元の値を信じるのは、サーバーで測った時間の範囲内だけ
	local elapsed = now - started
	local held = math.clamp(clientHeld, math.max(elapsed - LATENCY_SLACK, 0), elapsed)
	local ratio = Rules.pullRatio(held)
	if Rules.isSnap(ratio) then
		stunnedUntil[player] = now + Config.SnapStun
		Remotes.ShotResult:FireClient(player, { kind = "snap" })
		return
	end
	lastShot[player] = now

	local origin = Ballistics.muzzle(root, aim)
	local velocity = Ballistics.launchVelocity(origin, aim, Rules.speedFactor(ratio))
	-- まわりの人の画面にも、同じ弾を飛ばしてもらう
	Remotes.ShotFired:FireAllClients(player.UserId, origin, velocity, data.ammo, data.passes.gold == true)

	local ignore: { Instance } = { Followers.root() }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local hit, flightTime = trace(origin, velocity, ignore)
	local target = hit and TargetService.fromPart(hit.Instance)

	-- ダメージは、弾が見た目で届く時間に合わせて与える
	task.delay(flightTime, function()
		if not hit then
			Remotes.ShotResult:FireClient(player, { kind = "miss" })
			return
		end
		if not target then
			Remotes.ShotResult:FireClient(player, { kind = "miss", position = hit.Position })
			return
		end
		local weak = hit.Instance.Name == "Weak"
		local damage, just = Rules.shotDamage(data, target.area, ratio, weak)
		if damage <= 0 then
			local need = Config.Ammo[Config.Areas[target.area].ammo]
			Remotes.ShotResult:FireClient(player, { kind = "kakin", position = hit.Position, need = need.name, boss = target.boss })
			return
		end
		-- はじめのうちは大きなダメージ（最初の豆腐が一撃で壊れる）
		damage *= Rules.tutorialMultiplier(data)
		if weak then
			Daily.progress(player, "weak", 1)
		end
		if just then
			Daily.progress(player, "just", 1)
		end
		local broke = TargetService.damage(target, player, damage, just, weak)
		Remotes.ShotResult:FireClient(player, {
			kind = "hit",
			position = hit.Position,
			damage = damage,
			weak = weak,
			just = just,
			broke = broke,
			boss = target.boss,
		})
	end)
end

--[[
	リモートをつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function ShotService.start()
	Remotes.PullStart.OnServerEvent:Connect(onPullStart)
	Remotes.Shoot.OnServerEvent:Connect(onShoot)
	Players.PlayerRemoving:Connect(function(player)
		pullStarted[player] = nil
		lastShot[player] = nil
		stunnedUntil[player] = nil
	end)
end

return ShotService
