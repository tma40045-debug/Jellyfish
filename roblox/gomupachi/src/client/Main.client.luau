--!strict
-- 手元（クライアント）の入口。ねらい・ゴムを引く操作・ゲージ・弾の見た目・画面の更新・演出をまとめて動かす。
-- 結果（当たり・ダメージ・ごほうび）はサーバーが決め、ここは見せ方だけを担当する。

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local Format = require(Shared:WaitForChild("Format"))
local Ballistics = require(Shared:WaitForChild("Ballistics"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local SoundTester = require(script.Parent:WaitForChild("SoundTester"))
local PullPose = require(script.Parent:WaitForChild("PullPose"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local GoodsPanel = require(script.Parent:WaitForChild("GoodsPanel"))

local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local Remotes = {
	PullStart = RemotesFolder:WaitForChild("PullStart") :: RemoteEvent,
	Shoot = RemotesFolder:WaitForChild("Shoot") :: RemoteEvent,
	ShotFired = RemotesFolder:WaitForChild("ShotFired") :: RemoteEvent,
	ShotResult = RemotesFolder:WaitForChild("ShotResult") :: RemoteEvent,
	TargetBroken = RemotesFolder:WaitForChild("TargetBroken") :: RemoteEvent,
	Reward = RemotesFolder:WaitForChild("Reward") :: RemoteEvent,
	NakamaUpdated = RemotesFolder:WaitForChild("NakamaUpdated") :: RemoteEvent,
	Notify = RemotesFolder:WaitForChild("Notify") :: RemoteEvent,
	Buy = RemotesFolder:WaitForChild("Buy") :: RemoteFunction,
	Teleport = RemotesFolder:WaitForChild("Teleport") :: RemoteFunction,
	DailyUpdated = RemotesFolder:WaitForChild("DailyUpdated") :: RemoteEvent,
	DexUpdated = RemotesFolder:WaitForChild("DexUpdated") :: RemoteEvent,
	RedeemCode = RemotesFolder:WaitForChild("RedeemCode") :: RemoteFunction,
	SetWear = RemotesFolder:WaitForChild("SetWear") :: RemoteFunction,
	GoodsUpdated = RemotesFolder:WaitForChild("GoodsUpdated") :: RemoteEvent,
}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local GOLD = Color3.fromRGB(255, 205, 50)
local DANGER = Color3.fromRGB(240, 80, 80)
local AREA_SPACING = 220 -- World.luau と同じ値（今どのエリアにいるかを位置から求める）
local PREVIEW_DOTS = 14

Effects.init()
PullPose.init()
local refs = Ui.build()

local pulling = false
local pullStart = 0
local pullByButton = false -- ボタンで引き始めたか（パソコンでボタンを使ったときは画面の真ん中をねらう）
local pullInput: InputObject? = nil -- 引き始めた指やボタン（その指が離れたときに撃つ）
local stunnedUntil = 0
local lastShot = 0
local lastTick = 0
local comboShownAt = 0
local lastKakinToast = 0
local openKey: string? = nil
local lastBossHit = -100 -- 最後にボスへ弾を当てた時刻（ボス戦の曲に切り替えるため）
local BOSS_MUSIC_SECONDS = 8 -- ボスに当ててから、この秒数はボス戦の曲を流す

---------------------------------------------------------------------------
-- 見た目だけの入れ物（ねらいの点線・自分の弾）
---------------------------------------------------------------------------

local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalShots"
fxFolder.Parent = workspace

local previewDots: { Part } = {}
for i = 1, PREVIEW_DOTS do
	local dot = Instance.new("Part")
	dot.Name = "AimDot"
	dot.Shape = Enum.PartType.Ball
	dot.Size = Vector3.new(0.35, 0.35, 0.35) * (1 - i / (PREVIEW_DOTS * 1.6))
	dot.Material = Enum.Material.Neon
	dot.Color = Color3.fromRGB(255, 255, 255)
	dot.Anchored = true
	dot.CanCollide = false
	dot.CanQuery = false
	dot.CanTouch = false
	dot.Transparency = 1
	dot.Parent = fxFolder
	previewDots[i] = dot
end

--[[
	ねらいの当たり判定から外すもの（自分のキャラクター・破片・ついてくるなかま・見た目の弾）。
	@return 外すものの一覧
]]
local function ignoreList(): { Instance }
	local list: { Instance } = { fxFolder }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	for _, name in { "Debris", "Followers" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

--[[
	パソコン（マウスでねらう）かどうか。
	@return マウスでねらうなら true
]]
local function usesMouse(): boolean
	return UserInputService.MouseEnabled and not UserInputService.TouchEnabled
end

--[[
	ねらいの目印がある画面上の位置（ビューポートの座標）。
	@return 画面上の点
]]
local function aimScreenPoint(): Vector2
	if usesMouse() and not pullByButton then
		return UserInputService:GetMouseLocation()
	end
	local size = camera.ViewportSize
	return Vector2.new(size.X * 0.5, size.Y * 0.45 + GuiService:GetGuiInset().Y)
end

--[[
	ねらっている3Dの点を求める（目印の先にある最初の物、何もなければ遠くの点）。
	@return ねらう点
]]
local function aimPoint(): Vector3
	local screen = aimScreenPoint()
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreList()
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	return if hit then hit.Position else ray.Origin + ray.Direction * 200
end

--[[
	自分のキャラクターの HumanoidRootPart。
	@return パーツ（いなければ nil）
]]
local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- 弾の見た目
---------------------------------------------------------------------------

--[[
	弾を1つ飛ばして見せる（当たり判定はサーバー。ここでは何かにぶつかったら止めて消すだけ）。
	@param origin 撃ち出す点
	@param velocity 最初の速度
	@param ammoTier 弾の段階（色と大きさ）
	@param gold 金のスリングショットなら光る跡を付ける
]]
local function flyProjectile(origin: Vector3, velocity: Vector3, ammoTier: number, gold: boolean)
	local ammo = Config.Ammo[ammoTier] or Config.Ammo[1]
	local ball = Instance.new("Part")
	ball.Name = "Shot"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(ammo.size, ammo.size, ammo.size)
	ball.Color = ammo.color
	ball.Material = if gold then Enum.Material.Neon else Enum.Material.SmoothPlastic
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CFrame = CFrame.new(origin)
	ball.Parent = fxFolder
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, ammo.size * 0.3, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -ammo.size * 0.3, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.25
	trail.Color = ColorSequence.new(if gold then GOLD else Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = if gold then 1 else 0.3
	trail.Parent = ball

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreList()
	task.spawn(function()
		local started = os.clock()
		local from = origin
		while true do
			local t = os.clock() - started
			local to = Ballistics.positionAt(origin, velocity, t)
			local hit = workspace:Raycast(from, to - from, params)
			if hit then
				ball.Position = hit.Position
				break
			end
			ball.Position = to
			from = to
			if t > Config.ShotMaxTime then
				break
			end
			RunService.RenderStepped:Wait()
		end
		ball.Transparency = 1
		task.delay(0.3, function()
			ball:Destroy()
		end)
	end)
end

---------------------------------------------------------------------------
-- ゴムを引く・離す
---------------------------------------------------------------------------

--[[
	ゲージを空に戻す。
]]
local function resetMeter()
	refs.meterFill.Size = UDim2.fromScale(0.5, 0)
	refs.meterStroke.Enabled = false
	refs.justLabel.Visible = false
	for _, dot in previewDots do
		dot.Transparency = 1
	end
end

--[[
	ゴムを引き始める。
	@param byButton 画面のボタンで引き始めたなら true
]]
local function startPull(byButton: boolean, input: InputObject)
	local now = os.clock()
	local frame = Config.Frames[player:GetAttribute("Frame") or 1] or Config.Frames[1]
	if pulling or now < stunnedUntil or now - lastShot < frame.interval or not rootPart() then
		return
	end
	pulling = true
	pullByButton = byButton
	pullInput = input
	pullStart = now
	lastTick = 0
	Remotes.PullStart:FireServer()
	local ammo = Config.Ammo[player:GetAttribute("Ammo") or 1] or Config.Ammo[1]
	PullPose.begin(ammo.color, ammo.size)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = false -- 引いている間は、ねらう方を向き続ける
	end
end

--[[
	ゴムを離して撃つ。手元ですぐ弾を飛ばして見せ、結果はサーバーからの返事で見せる。
]]
local function release()
	if not pulling then
		return
	end
	pulling = false
	pullInput = nil
	local now = os.clock()
	local held = now - pullStart
	local aim = aimPoint()
	Remotes.Shoot:FireServer(aim, held)
	PullPose.finish()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
	end
	resetMeter()

	local ratio = Rules.pullRatio(held)
	local root = rootPart()
	if Rules.isSnap(ratio) or not root then
		return -- 切れたことはサーバーからの返事で見せる
	end
	lastShot = now
	local origin = Ballistics.muzzle(root, aim)
	flyProjectile(origin, Ballistics.launchVelocity(origin, aim, Rules.speedFactor(ratio)), player:GetAttribute("Ammo") or 1, player:GetAttribute("Pass_gold") == true)
	Sounds.play("shoot", 0.9 + 0.3 * math.min(ratio, 1))
	Effects.fovKick(4)
	if Rules.isJust(ratio) then
		Sounds.play("just")
		Effects.banner("ジャスト！", GOLD, "sub", 0.6)
	end
end

-- パソコン：マウスの左ボタンで引く（画面のボタンの上で押したときは、ボタンのほうが動く）
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		startPull(false, input)
	end
end)
-- スマホ・パソコン共通：画面のボタンを長押しして引く
refs.shootButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		Ui.pop(refs.shootButton)
		startPull(true, input)
	end
end)
-- 引き始めた指（またはマウスのボタン）が離れたら撃つ。指がボタンの外にずれても離した時点で撃てる
UserInputService.InputEnded:Connect(function(input)
	if pulling and (input == pullInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		release()
	end
end)

--[[
	毎フレーム：目印を動かし、引いている間はゲージ・ねらいの点線・体の向きを更新する。
]]
RunService.RenderStepped:Connect(function(dt: number)
	local screen = aimScreenPoint()
	local inset = GuiService:GetGuiInset()
	refs.crosshair.Position = UDim2.fromOffset(screen.X - inset.X, screen.Y - inset.Y)

	local now = os.clock()
	if now < stunnedUntil then
		refs.status.Text = "ゴムを直し中…"
	elseif refs.status.Text == "ゴムを直し中…" then
		refs.status.Text = ""
	end
	if now - comboShownAt > Config.ComboWindow then
		refs.combo.Text = ""
	end
	if not pulling then
		return
	end

	local ratio = Rules.pullRatio(now - pullStart)
	PullPose.update(ratio, dt)
	refs.meterFill.Size = UDim2.fromScale(0.5, math.min(ratio, Config.SnapAt) / Config.SnapAt)
	local just = Rules.isJust(ratio)
	refs.meterFill.BackgroundColor3 = if ratio > 1 then DANGER elseif just then GOLD else Color3.fromRGB(70, 150, 255)
	refs.meterStroke.Enabled = just
	refs.justLabel.Visible = just
	-- 引くほど高くなる「キリキリ」音
	if now - lastTick > 0.12 then
		lastTick = now
		Sounds.play("pull", 0.7 + math.min(ratio, 1.3) * 0.6)
	end
	if Rules.isSnap(ratio) then
		release() -- 引きすぎ。離さなくても切れる
		return
	end

	-- 体をねらう方へ向け、弾の通り道を点線で見せる
	local root = rootPart()
	if root then
		local aim = aimPoint()
		local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
		if flat.Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
		local origin = Ballistics.muzzle(root, aim)
		local velocity = Ballistics.launchVelocity(origin, aim, Rules.speedFactor(ratio))
		local flight = math.max((aim - origin).Magnitude / math.max(velocity.Magnitude, 1), 0.2)
		for i, dot in previewDots do
			dot.Position = Ballistics.positionAt(origin, velocity, flight * i / PREVIEW_DOTS)
			dot.Transparency = 0.15 + 0.5 * i / PREVIEW_DOTS
			dot.Color = if just then GOLD else Color3.new(1, 1, 1)
		end
	end
end)

---------------------------------------------------------------------------
-- 画面の数字を更新する
---------------------------------------------------------------------------

--[[
	コインと、なかまの稼ぎを表示し直す。
]]
local function refreshStats()
	refs.coins.Text = "コイン " .. Format.number(player:GetAttribute("Coins") or 0)
	refs.cps.Text = "+" .. Format.number(player:GetAttribute("Cps") or 0) .. " / 秒"
end

--[[
	強化パネル（ゴム・本体）を表示し直す。
]]
local function refreshUpgrade()
	local coins = player:GetAttribute("Coins") or 0
	local rubber = player:GetAttribute("Rubber") or 0
	local frameIndex = player:GetAttribute("Frame") or 1
	if rubber >= Config.RubberMax then
		refs.rubberInfo.Text = string.format("ゴム Lv.%d（最大）\n威力 ×%.2f", rubber, 1 + Config.RubberStep * rubber)
		refs.rubberBuy.Text = "最大"
		refs.rubberBuy.AutoButtonColor = false
	else
		local cost = Rules.rubberCost(rubber)
		refs.rubberInfo.Text = string.format("ゴム Lv.%d → %d\n威力 ×%.2f → ×%.2f\n%s コイン", rubber, rubber + 1, 1 + Config.RubberStep * rubber, 1 + Config.RubberStep * (rubber + 1), Format.number(cost))
		refs.rubberBuy.Text = if coins >= cost then "買う" else "足りない"
		refs.rubberBuy.AutoButtonColor = coins >= cost
	end
	local now = Config.Frames[frameIndex]
	local nextFrame = Config.Frames[frameIndex + 1]
	if nextFrame then
		refs.frameInfo.Text = string.format("本体：%s → %s\nダメージ ×%d → ×%d\n%s コイン", now.name, nextFrame.name, now.multiplier, nextFrame.multiplier, Format.number(nextFrame.cost))
		refs.frameBuy.Text = if coins >= nextFrame.cost then "買う" else "足りない"
	else
		refs.frameInfo.Text = string.format("本体：%s（最強）\nダメージ ×%d", now.name, now.multiplier)
		refs.frameBuy.Text = "最強"
	end
end

--[[
	弾パネルを表示し直す。
]]
local function refreshAmmo()
	local coins = player:GetAttribute("Coins") or 0
	local tier = player:GetAttribute("Ammo") or 1
	local ammo = Config.Ammo[tier]
	refs.ammoNow.Text = string.format("今の弾：%s（威力 %s）", ammo.name, Format.number(ammo.power))
	local nextAmmo = Config.Ammo[tier + 1]
	if not nextAmmo then
		refs.ammoInfo.Text = "いちばん強い弾を持っている！"
		refs.ammoBuy.Text = "最強"
		return
	end
	local lines = { string.format("次：%s（威力 %s）", nextAmmo.name, Format.number(nextAmmo.power)), Format.number(nextAmmo.cost) .. " コイン" }
	local enough = coins >= nextAmmo.cost
	if nextAmmo.craft then
		local have = player:GetAttribute("Frag_" .. nextAmmo.craft.area) or 0
		table.insert(lines, string.format("%s %d / %d", Config.Areas[nextAmmo.craft.area].fragment, have, nextAmmo.craft.count))
		enough = enough and have >= nextAmmo.craft.count
	end
	refs.ammoInfo.Text = table.concat(lines, "\n")
	refs.ammoBuy.Text = if enough then (if nextAmmo.craft then "作る" else "買う") else "足りない"
end

--[[
	エリアパネルを表示し直す（開いているか・必要な弾・ボスを倒したか）。
]]
local function refreshAreas()
	local unlocked = player:GetAttribute("Unlocked") or 1
	for i, row in refs.areaRows do
		local area = Config.Areas[i]
		local need = Config.Ammo[area.ammo].name
		local beaten = player:GetAttribute("Boss_" .. i) == true
		if i <= unlocked then
			row.info.Text = string.format("%d. %s\n必要な弾：%s%s", i, area.name, need, if beaten then "　ボス撃破済み" else "")
			row.go.Text = "行く"
			row.go.BackgroundColor3 = Color3.fromRGB(90, 150, 230)
		else
			row.info.Text = string.format("%d. ？？？\n前のエリアのボスを倒すと開く", i)
			row.go.Text = "🔒"
			row.go.BackgroundColor3 = Color3.fromRGB(160, 160, 160)
		end
	end
end

--[[
	パネルを開く（同じタブをもう一度押したら閉じる）。
	@param key パネルの名前
]]
local function openPanel(key: string)
	openKey = if openKey == key then nil else key
	for name, p in refs.panels do
		p.Visible = name == openKey
	end
end

for key, tab in refs.tabs do
	tab.Activated:Connect(function()
		Ui.pop(tab)
		openPanel(key)
	end)
end

--[[
	買い物をサーバーに頼み、結果を知らせる。
	@param kind 何を買うか
	@param buttonRef 押したボタン
]]
local function buy(kind: string, buttonRef: TextButton)
	Ui.pop(buttonRef)
	local ok, message = Remotes.Buy:InvokeServer(kind)
	if ok then
		Sounds.play("buy")
		Effects.floatText("UP!", GOLD, buttonRef)
		Ui.toast(refs, message, Color3.fromRGB(80, 190, 110))
	else
		Ui.toast(refs, message)
	end
end
refs.rubberBuy.Activated:Connect(function()
	buy("rubber", refs.rubberBuy)
end)
refs.frameBuy.Activated:Connect(function()
	buy("frame", refs.frameBuy)
end)
refs.ammoBuy.Activated:Connect(function()
	buy("ammo", refs.ammoBuy)
end)

for i, row in refs.areaRows do
	row.go.Activated:Connect(function()
		Ui.pop(row.go)
		local ok, message = Remotes.Teleport:InvokeServer(i)
		if ok then
			openPanel("area")
			Sounds.play("area")
			Effects.banner(string.format("エリア%d %s", i, message), Config.Areas[i].tint, "main", 1.2)
		else
			Ui.toast(refs, message)
		end
	end)
end

-- 秘密基地へ行く
refs.baseButton.Activated:Connect(function()
	Ui.pop(refs.baseButton)
	local ok, message = Remotes.Teleport:InvokeServer(0)
	if ok then
		openPanel("nakama")
		Sounds.play("area")
		Effects.banner("秘密基地", Color3.fromRGB(120, 220, 120), "main", 1)
	else
		Ui.toast(refs, message)
	end
end)

-- コードを使う
refs.codeButton.Activated:Connect(function()
	Ui.pop(refs.codeButton)
	local ok, message = Remotes.RedeemCode:InvokeServer(refs.codeBox.Text)
	if ok then
		Sounds.play("buy")
		Effects.confetti(40)
		refs.codeBox.Text = ""
		Ui.toast(refs, message, Color3.fromRGB(240, 170, 40))
	else
		Ui.toast(refs, message)
	end
end)

--[[
	図鑑のマスを描き直す。
	@param keys 会ったことのあるなかまの見出しの一覧
]]
local function renderDex(keys: { string })
	local found: { [string]: boolean } = {}
	for _, key in keys do
		found[key] = true
	end
	local count = 0
	for key, cell in refs.dexCells do
		local a, r = string.match(key, "^(%w+):(%d+)$")
		local rarity = tonumber(r) or 1
		local name = if a == "e" then Config.Event.nakama[rarity] else Config.Areas[tonumber(a) or 1].nakama[rarity]
		if found[key] then
			cell.Text = (if found["s:" .. key] then "✨" else "") .. name
			cell.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			if a ~= "e" then
				count += 1
			end
		else
			cell.Text = "？？？"
			cell.BackgroundColor3 = Color3.fromRGB(225, 225, 232)
		end
	end
	refs.dexTitle.Text = string.format("見つけたなかま %d / %d", count, #Config.Areas * #Config.Rarities)
end

-- BGM のオン・オフ（効果音は鳴ったまま）
local musicOn = true
refs.musicToggle.Activated:Connect(function()
	musicOn = not musicOn
	Sounds.setMusicEnabled(musicOn)
	refs.musicToggle.Text = if musicOn then "♪ ON" else "♪ OFF"
	refs.musicToggle.BackgroundColor3 = if musicOn then Color3.fromRGB(60, 160, 230) else Color3.fromRGB(150, 150, 150)
end)

---------------------------------------------------------------------------
-- サーバーからの知らせ
---------------------------------------------------------------------------

-- ほかの人が撃った弾も見えるようにする（自分の弾は手元ですでに飛ばしている）
Remotes.ShotFired.OnClientEvent:Connect(function(userId: number, origin: Vector3, velocity: Vector3, ammoTier: number, gold: boolean)
	if userId ~= player.UserId then
		flyProjectile(origin, velocity, ammoTier, gold)
	end
end)

Remotes.ShotResult.OnClientEvent:Connect(function(result: { [string]: any })
	if result.boss then
		lastBossHit = os.clock()
	end
	if result.kind == "snap" then
		stunnedUntil = os.clock() + Config.SnapStun
		Sounds.play("snap")
		Effects.banner("バチン！ ゴムが切れた", DANGER, "sub", 0.9)
		Effects.shake(0.6, 0.3)
	elseif result.kind == "kakin" then
		Sounds.play("kakin")
		Effects.worldText(result.position, "カキン！", Color3.fromRGB(200, 200, 210), false)
		if os.clock() - lastKakinToast > 4 then
			lastKakinToast = os.clock()
			Ui.toast(refs, string.format("弾が弱くて跳ね返された！ %sが必要（弾タブ）", result.need))
		end
	elseif result.kind == "hit" then
		local amount = Format.number(math.max(1, math.floor(result.damage)))
		if result.weak then
			Sounds.play("weak")
			Effects.worldText(result.position, "弱点! " .. amount, GOLD, true)
			Effects.shake(0.35, 0.2)
		else
			Sounds.play("hit", 0.9 + math.random() * 0.3)
			Effects.worldText(result.position, amount, Color3.new(1, 1, 1), false)
		end
	end
end)

Remotes.TargetBroken.OnClientEvent:Connect(function(info: { [string]: any })
	Effects.debris(info.cframe, info.size, info.color, info.material, if info.boss then 4 else 3)
	Effects.burstAt(info.cframe.Position, info.color, if info.boss then 140 else 40)
	local root = rootPart()
	local near = root ~= nil and (root.Position - info.cframe.Position).Magnitude < 180
	if near then
		Sounds.play("break", if info.boss then 0.7 else 0.9 + math.random() * 0.3)
		Effects.shake(if info.boss then 1.2 else 0.25, if info.boss then 0.6 else 0.15)
	end
end)

Remotes.Reward.OnClientEvent:Connect(function(info: { [string]: any })
	Effects.floatText("+" .. Format.number(info.coins), GOLD, refs.coins)
	if info.combo >= 2 then
		refs.combo.Text = string.format("%dコンボ  %s", info.combo, info.rank)
		comboShownAt = os.clock()
		Ui.pop(refs.combo)
	end
	if info.nakama then
		local n = info.nakama
		local rarity = Config.Rarities[n.rarity]
		Sounds.play("nakama")
		if info.tutorial then
			Effects.banner("やった！ はじめてのなかま！", GOLD, "main", 1.8)
			Effects.confetti(60)
		else
			Effects.banner(string.format("なかま「%s」！", n.name), rarity.color, "main", 1.1)
		end
		Ui.toast(refs, string.format("%s（%s）が秘密基地に来た！ +%s/秒", n.name, rarity.name, Format.number(n.cps)), rarity.color)
		if n.firstTime then
			Effects.banner("はじめて会った！ 図鑑に登録", Color3.fromRGB(120, 230, 230), "sub", 1.4)
			if n.bonus > 0 then
				Ui.toast(refs, string.format("図鑑ボーナス +%s コイン", Format.number(n.bonus)), Color3.fromRGB(40, 170, 170))
			end
		end
		if n.rarity >= 3 or n.shiny then
			Effects.beam(info.position, rarity.color)
			Effects.confetti(50)
			Effects.flash(rarity.color, 0.35)
		end
	end
	if info.boss then
		lastBossHit = -100 -- 倒したら、ふだんの曲に戻す
		Sounds.play("boss")
		Effects.banner(string.format("ボス「%s」撃破!!", info.bossName), GOLD, "main", 1.6)
		Effects.confetti(90)
		Effects.flash(Color3.new(1, 1, 1), 0.6)
	end
	if info.unlocked then
		Sounds.play("area")
		Effects.banner(string.format("エリア%d「%s」が開いた！", info.unlocked, info.unlockedName), Color3.fromRGB(120, 220, 255), "sub", 2)
		Ui.toast(refs, "左下の「エリア」から行けるよ！", Color3.fromRGB(90, 150, 230))
	end
end)

Remotes.NakamaUpdated.OnClientEvent:Connect(function(list: { any })
	Ui.renderNakama(refs, list)
	refs.nakamaTitle.Text = string.format("一緒に稼ぐ %d / %d　（なかま全部 %d）", #list, player:GetAttribute("BaseSlots") or Config.BaseSlots, player:GetAttribute("NakamaCount") or #list)
end)

Remotes.DailyUpdated.OnClientEvent:Connect(function(info: { [string]: any })
	refs.streakLabel.Text = string.format("連続ログイン %d日目", math.max(info.streak, 1))
	for i, row in refs.missionRows do
		local mission = info.missions[i]
		if mission then
			row.label.Text = mission.text
			row.fill.Size = UDim2.fromScale(math.clamp(mission.progress / mission.goal, 0, 1), 1)
			row.state.Text = if mission.done then "達成！" else string.format("%d/%d", mission.progress, mission.goal)
			row.state.TextColor3 = if mission.done then Color3.fromRGB(70, 170, 80) else Color3.fromRGB(110, 110, 130)
		end
	end
	if info.loginCoins then
		Sounds.play("buy")
		Effects.banner(string.format("ログインボーナス %d日目！", info.streak), GOLD, "main", 1.6)
		Ui.toast(refs, string.format("ログインボーナス +%s コイン（明日も来ると増えるよ）", Format.number(info.loginCoins)), Color3.fromRGB(240, 170, 40))
	end
end)

Remotes.DexUpdated.OnClientEvent:Connect(renderDex)

Remotes.Notify.OnClientEvent:Connect(function(text: string)
	Ui.toast(refs, text, Color3.fromRGB(90, 150, 230))
end)

for _, name in { "Coins", "Cps" } do
	player:GetAttributeChangedSignal(name):Connect(refreshStats)
end
for _, name in { "Coins", "Rubber", "Frame", "Ammo" } do
	player:GetAttributeChangedSignal(name):Connect(refreshUpgrade)
	player:GetAttributeChangedSignal(name):Connect(refreshAmmo)
end
player:GetAttributeChangedSignal("Unlocked"):Connect(refreshAreas)
for i in Config.Areas do
	player:GetAttributeChangedSignal("Boss_" .. i):Connect(refreshAreas)
	player:GetAttributeChangedSignal("Frag_" .. i):Connect(refreshAmmo)
end

-- 今いるエリアの名前を、立っている場所から求めて表示する
task.spawn(function()
	while true do
		local root = rootPart()
		if root then
			local index = math.clamp(math.floor(root.Position.X / AREA_SPACING + 0.5) + 1, 1, #Config.Areas)
			refs.areaName.Text = Config.Areas[index].name
		end
		-- ボスと戦っている間だけ、ボス戦の曲にする
		Sounds.setMood(if os.clock() - lastBossHit < BOSS_MUSIC_SECONDS then "boss" else "lobby")
		task.wait(0.5)
	end
end)

Effects.pulse(refs.shootButton, 0.04)
refreshStats()
refreshUpgrade()
refreshAmmo()
refreshAreas()
Sounds.preload()
Sounds.startMusic()
SoundTester.init() -- Studio のときだけ「音テスト」ボタンを出す
Tutorial.start(refs.hint, refs.tabs.upgrade)
-- 昭和グッズ：押したら付け外しをサーバーに頼む
local renderGoods = GoodsPanel.init(function(key: string)
	local ok, message = Remotes.SetWear:InvokeServer(key)
	if ok then
		Sounds.play("buy")
		Ui.toast(refs, message, Color3.fromRGB(235, 80, 80))
	else
		Ui.toast(refs, message)
	end
end)
Remotes.GoodsUpdated.OnClientEvent:Connect(renderGoods)
renderDex({})
