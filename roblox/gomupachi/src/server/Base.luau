--!strict
-- 秘密基地（プレイヤーごとの小さな庭）を作り、稼いでいるなかまをそこで歩き回らせるモジュール。
-- 基地はエリア1のデッキの後ろに並ぶ（デッキで振り返ると見える）。1サーバーに最大10か所。
-- なかまは数秒ごとに歩き、ときどき頭の上に「+コイン」を出す（コインは Economy が毎秒渡している。これは見た目）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Format)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Followers = require(script.Parent.Followers)
local Scenery = require(script.Parent.Scenery)

local Base = {}

local PLOT_SIZE = 26
local GROUND_TOP = -3
local PLOT_CENTERS = {
	Vector3.new(-64, 0, 42),
	Vector3.new(-32, 0, 42),
	Vector3.new(0, 0, 42),
	Vector3.new(32, 0, 42),
	Vector3.new(64, 0, 42),
	Vector3.new(-64, 0, 74),
	Vector3.new(-32, 0, 74),
	Vector3.new(0, 0, 74),
	Vector3.new(32, 0, 74),
	Vector3.new(64, 0, 74),
}

type Plot = { center: Vector3, folder: Folder, sign: TextLabel, pets: Folder, owner: Player? }

local plots: { Plot } = {}
local ownerPlot: { [Player]: Plot } = {}
local shownSignature: { [Player]: string } = {}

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
	基地の土地（芝生・木の柵・小屋・名前の看板）を1か所作る。持ち主がいないときは「空き地」と表示する。
	@param center 土地の中心（地面の高さは GROUND_TOP）
	@param index 番号
	@param parent 置く場所
	@return 土地
]]
local function buildPlot(center: Vector3, index: number, parent: Instance): Plot
	local folder = Instance.new("Folder")
	folder.Name = "Plot" .. index
	folder.Parent = parent
	local floorY = GROUND_TOP
	part({ Name = "Lawn", Size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE), CFrame = CFrame.new(center.X, floorY - 0.5, center.Z), Color = Color3.fromRGB(120, 200, 100), Material = Enum.Material.Grass, Parent = folder })
	-- 木の柵（デッキ側＝ -Z の真ん中は入り口として空ける）
	local half = PLOT_SIZE / 2
	local fence = Color3.fromRGB(230, 200, 150)
	part({ Name = "Fence", Size = Vector3.new(PLOT_SIZE, 2, 0.5), CFrame = CFrame.new(center.X, floorY + 1, center.Z + half), Color = fence, Material = Enum.Material.Wood, Parent = folder })
	for _, side in { -1, 1 } do
		part({ Name = "Fence", Size = Vector3.new(0.5, 2, PLOT_SIZE), CFrame = CFrame.new(center.X + side * half, floorY + 1, center.Z), Color = fence, Material = Enum.Material.Wood, Parent = folder })
		part({ Name = "Fence", Size = Vector3.new(half - 3, 2, 0.5), CFrame = CFrame.new(center.X + side * (half + 3) / 2, floorY + 1, center.Z - half), Color = fence, Material = Enum.Material.Wood, Parent = folder })
	end
	-- 奥の小屋（秘密基地っぽい、トタン屋根の小さな家）
	Scenery.house(Vector3.new(center.X + 6, floorY, center.Z + 7), Vector3.new(0, 0, -1), 9, 7, 6, false, index, folder)
	-- 入り口の看板（名前）
	local board = part({ Name = "NameBoard", Size = Vector3.new(12, 3, 0.4), CFrame = CFrame.new(center.X, floorY + 4.5, center.Z - half - 0.5), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood, Parent = folder })
	part({ Name = "Post", Size = Vector3.new(0.5, 4, 0.5), CFrame = CFrame.new(center.X - 5, floorY + 2, center.Z - half - 0.5), Color = Color3.fromRGB(120, 80, 50), Parent = folder })
	part({ Name = "Post", Size = Vector3.new(0.5, 4, 0.5), CFrame = CFrame.new(center.X + 5, floorY + 2, center.Z - half - 0.5), Color = Color3.fromRGB(120, 80, 50), Parent = folder })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 30
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = "あき地"
	label.Parent = gui
	local pets = Instance.new("Folder")
	pets.Name = "Nakama"
	pets.Parent = folder
	return { center = Vector3.new(center.X, floorY, center.Z), folder = folder, sign = label, pets = pets, owner = nil }
end

--[[
	基地の中の、なかまが歩ける場所をランダムに1つ選ぶ。
	@param plot 土地
	@return 地面の上の点
]]
local function randomSpot(plot: Plot): Vector3
	local range = PLOT_SIZE / 2 - 3
	return plot.center + Vector3.new((math.random() * 2 - 1) * range, 0, (math.random() * 2 - 1) * range)
end

--[[
	なかまの頭の上に「+コイン」を浮かべる（見た目だけ）。
	@param body なかまの体
	@param text 文字
]]
local function popCoins(body: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 30)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.MaxDistance = 80
	gui.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 210, 60)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	TweenService:Create(gui, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.3, function()
		gui:Destroy()
	end)
end

--[[
	基地のなかまを、今の秘密基地の顔ぶれに作り直す（顔ぶれが変わったときだけ）。
	@param player プレイヤー
]]
local function refresh(player: Player)
	local plot = ownerPlot[player]
	local data = PlayerData.get(player)
	if not plot or not data then
		return
	end
	local list = Rules.base(data)
	local parts = {}
	for _, n in list do
		table.insert(parts, Rules.dexKey(n))
	end
	local signature = table.concat(parts, ",")
	if shownSignature[player] == signature then
		return
	end
	shownSignature[player] = signature
	plot.pets:ClearAllChildren()
	for _, n in list do
		local body = Followers.makeModel(n)
		body.Anchored = true
		local spot = randomSpot(plot)
		body.CFrame = CFrame.new(spot + Vector3.new(0, body.Size.Y / 2 + 0.3, 0))
		body:SetAttribute("Cps", Rules.nakamaCps(n) * Rules.coinMultiplier(data))
		body.Parent = plot.pets
	end
end

--[[
	基地のなかまを、少しずつ歩かせ続ける（全部の基地をまとめて動かす）。
]]
local function wanderLoop()
	while true do
		task.wait(2)
		for _, plot in plots do
			for _, body in plot.pets:GetChildren() do
				if body:IsA("BasePart") and math.random() < 0.6 then
					local target = randomSpot(plot) + Vector3.new(0, body.Size.Y / 2 + 0.3, 0)
					local look = CFrame.lookAt(body.Position, Vector3.new(target.X, body.Position.Y, target.Z))
					body.CFrame = look
					TweenService:Create(body, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { CFrame = CFrame.new(target) * look.Rotation }):Play()
					if math.random() < 0.35 then
						local cps = body:GetAttribute("Cps")
						if type(cps) == "number" then
							popCoins(body, "+" .. Format.number(cps * 5))
						end
					end
				end
			end
		end
	end
end

--[[
	プレイヤーの基地に入る場所（入り口の前で、基地の方を向く）。
	@param player プレイヤー
	@return CFrame（基地を持っていなければ nil）
]]
function Base.standCFrame(player: Player): CFrame?
	local plot = ownerPlot[player]
	if not plot then
		return nil
	end
	local p = plot.center + Vector3.new(0, 4, -PLOT_SIZE / 2 - 4)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
end

--[[
	基地の土地を並べ、参加・退出・なかまの変化を見張る。サーバー起動時に1回だけ呼ぶ。
]]
function Base.start()
	local root = Instance.new("Folder")
	root.Name = "SecretBases"
	root.Parent = workspace
	for i, center in PLOT_CENTERS do
		plots[i] = buildPlot(center, i, root)
	end
	PlayerData.loaded.Event:Connect(function(player: Player)
		for _, plot in plots do
			if not plot.owner then
				plot.owner = player
				ownerPlot[player] = plot
				plot.sign.Text = player.DisplayName .. "の秘密基地"
				refresh(player)
				return
			end
		end
	end)
	PlayerData.nakamaChanged.Event:Connect(refresh)
	Players.PlayerRemoving:Connect(function(player)
		local plot = ownerPlot[player]
		if plot then
			plot.owner = nil
			plot.sign.Text = "あき地"
			plot.pets:ClearAllChildren()
		end
		ownerPlot[player] = nil
		shownSignature[player] = nil
	end)
	task.spawn(wanderLoop)
end

return Base
