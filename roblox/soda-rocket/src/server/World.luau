--!strict
-- 公園のマップ（地面・発射広場・看板）を作るモジュール。
-- Studio で手作業で作り直したくなったら、World.build の呼び出しを消して自由に作ってよい。

local Lighting = game:GetService("Lighting")

local World = {}

--[[
	部品を1つ作るための小さな関数。
	@param props 設定するプロパティ
	@return 作った Part
]]
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

--[[
	看板を作る。文字は SurfaceGui で表示する。
	@param parent 置き場所
	@param position 位置
	@param text 書く文字
]]
local function sign(parent: Instance, position: Vector3, text: string)
	local board = part({
		Name = "Sign",
		Size = Vector3.new(24, 8, 1),
		Position = position,
		Color = Color3.fromRGB(255, 250, 235),
		Parent = parent,
	})
	local gui = Instance.new("SurfaceGui")
	-- スポーン地点（+Z 側）から見える面に文字を出す
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(40, 90, 160)
	label.Parent = gui
end

--[[
	マップを作る。すでにあれば作らない（Studio で作ったマップを優先する）。
]]
function World.build()
	if workspace:FindFirstChild("Park") then
		return
	end
	local park = Instance.new("Model")
	park.Name = "Park"

	part({
		Name = "Ground",
		Size = Vector3.new(400, 2, 400),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(110, 190, 90),
		Material = Enum.Material.Grass,
		Parent = park,
	})
	-- 発射広場（みんなで同時に打つとカンパイコンボになる場所）
	part({
		Name = "LaunchPlaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 70, 70),
		CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(150, 220, 255),
		Material = Enum.Material.SmoothPlastic,
		Parent = park,
	})
	sign(park, Vector3.new(0, 10, -40), "シュワッと発射！ソーダロケット")
	sign(park, Vector3.new(-30, 10, -30), "みんなで3秒以内に打つと カンパイ！")

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Anchored = true
	spawnLocation.Size = Vector3.new(8, 1, 8)
	spawnLocation.Position = Vector3.new(0, 0.6, 20)
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Parent = park

	park.Parent = workspace

	Lighting.ClockTime = 14
	Lighting.Brightness = 2
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Color = Color3.fromRGB(200, 230, 255)
		atmosphere.Parent = Lighting
	end
end

return World
