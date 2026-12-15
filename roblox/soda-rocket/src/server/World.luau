--!strict
-- ソーダの公園（マップ）を作るモジュール。
-- 巨大ソーダボトル、泡の噴水、自動販売機、ゲート、風船、木、街灯、空いっぱいの泡で、にぎやかな場所にする。
-- Studio で手作業で作り直したくなったら、workspace に "Park" という名前のモデルを置けば、こちらは作られない。

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local World = {}

-- ソーダの味ごとの色（ボトルや風船に使う）
local FLAVOR_COLORS = {
	Color3.fromRGB(120, 70, 40), -- コーラ
	Color3.fromRGB(120, 220, 120), -- メロン
	Color3.fromRGB(110, 200, 255), -- ラムネ
	Color3.fromRGB(255, 160, 60), -- オレンジ
	Color3.fromRGB(180, 110, 230), -- グレープ
	Color3.fromRGB(255, 230, 90), -- レモン
	Color3.fromRGB(255, 120, 160), -- ピーチ
	Color3.fromRGB(90, 230, 210), -- ソーダ
}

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
	立てた円柱を作る（Roblox の円柱は横向きなので、Z 軸で90度回して立てる）。
	@param parent 置き場所
	@param position 中心の位置
	@param height 高さ
	@param diameter 直径
	@param color 色
	@param material 質感
	@return 作った Part
]]
local function column(parent: Instance, position: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Parent = parent,
	})
end

--[[
	部品に文字を貼る（看板や自動販売機の文字）。
	@param target 貼る部品
	@param face 貼る面
	@param text 文字
	@param color 文字の色
]]
local function writeText(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = gui
end

--[[
	泡を出し続ける仕掛けを付ける。
	@param target 付ける部品
	@param rate 1秒に出す泡の数
	@param speed 泡の速さ（最小・最大）
	@param size 泡の大きさ
	@param color 泡の色
]]
local function bubbles(target: BasePart, rate: number, speed: { number }, size: number, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Bubbles"
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new(size, size * 0.4)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.LightEmission = 0.4
	emitter.Lifetime = NumberRange.new(2, 4)
	emitter.Speed = NumberRange.new(speed[1], speed[2])
	emitter.SpreadAngle = Vector2.new(15, 15)
	emitter.Rate = rate
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = target
end

--[[
	巨大なソーダボトルの飾りを作る（てっぺんから泡が吹き出す）。
	@param parent 置き場所
	@param base 足もとの位置
	@param color ボトルの色
	@param height ボトルの高さ
]]
local function giantBottle(parent: Instance, base: Vector3, color: Color3, height: number)
	local diameter = height * 0.38
	local body = column(parent, base + Vector3.new(0, height / 2, 0), height, diameter, color, Enum.Material.Glass)
	body.Transparency = 0.25
	-- ラベル（白い帯）
	column(parent, base + Vector3.new(0, height * 0.45, 0), height * 0.25, diameter + 0.2, Color3.fromRGB(255, 255, 255))
	-- 首とキャップ
	column(parent, base + Vector3.new(0, height + height * 0.12, 0), height * 0.24, diameter * 0.45, color, Enum.Material.Glass).Transparency = 0.25
	local cap = column(parent, base + Vector3.new(0, height + height * 0.27, 0), height * 0.08, diameter * 0.55, Color3.fromRGB(230, 50, 60))
	-- 泡はキャップの上（＝ワールドの上方向）に出す。円柱を立てたので、上は部品の Right（+X）面になる
	local fizz = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, CanCollide = false, CanQuery = false, Position = cap.Position + Vector3.new(0, 1, 0), Parent = parent })
	bubbles(fizz, 10, { 10, 18 }, 1.4, color)
end

--[[
	泡があふれる噴水を作る。
	@param parent 置き場所
	@param center 中心の位置
]]
local function fountain(parent: Instance, center: Vector3)
	column(parent, center + Vector3.new(0, 0.6, 0), 1.2, 22, Color3.fromRGB(240, 240, 250), Enum.Material.Marble)
	local water = column(parent, center + Vector3.new(0, 1.15, 0), 0.2, 19, Color3.fromRGB(100, 200, 255), Enum.Material.Glass)
	water.Transparency = 0.3
	column(parent, center + Vector3.new(0, 4, 0), 6, 3, Color3.fromRGB(240, 240, 250), Enum.Material.Marble)
	local spout = part({ Size = Vector3.new(2, 1, 2), Transparency = 1, CanCollide = false, CanQuery = false, Position = center + Vector3.new(0, 7.5, 0), Parent = parent })
	local jet = Instance.new("ParticleEmitter")
	jet.Name = "Jet"
	jet.Color = ColorSequence.new(Color3.fromRGB(170, 230, 255), Color3.new(1, 1, 1))
	jet.Size = NumberSequence.new(1.2, 0.3)
	jet.Transparency = NumberSequence.new(0.1, 1)
	jet.Lifetime = NumberRange.new(1.2, 1.8)
	jet.Speed = NumberRange.new(22, 30)
	jet.SpreadAngle = Vector2.new(12, 12)
	jet.Acceleration = Vector3.new(0, -35, 0)
	jet.Rate = 80
	jet.EmissionDirection = Enum.NormalId.Top
	jet.Parent = spout
	bubbles(water, 8, { 2, 5 }, 1, Color3.fromRGB(170, 230, 255))
end

--[[
	ソーダの自動販売機を作る（光る正面に「SODA」）。
	@param parent 置き場所
	@param position 足もとの中心
	@param facing 正面を向ける先の位置
	@param color 本体の色
]]
local function vendingMachine(parent: Instance, position: Vector3, facing: Vector3, color: Color3)
	local cf = CFrame.lookAt(position + Vector3.new(0, 4.5, 0), Vector3.new(facing.X, position.Y + 4.5, facing.Z))
	part({ Size = Vector3.new(6, 9, 4), CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic, Parent = parent })
	local panel = part({ Size = Vector3.new(4.6, 5, 0.3), CFrame = cf * CFrame.new(0, 1, -2.1), Color = Color3.fromRGB(230, 250, 255), Material = Enum.Material.Neon, Parent = parent })
	writeText(panel, Enum.NormalId.Front, "SODA", color)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(200, 240, 255)
	light.Range = 14
	light.Parent = panel
end

--[[
	木を作る（幹と、丸い葉っぱ2つ）。
	@param parent 置き場所
	@param base 足もとの位置
	@param size 大きさの倍率
]]
local function tree(parent: Instance, base: Vector3, size: number)
	column(parent, base + Vector3.new(0, 4 * size, 0), 8 * size, 1.6 * size, Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
	part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 9 * size, Position = base + Vector3.new(0, 10 * size, 0), Color = Color3.fromRGB(80, 180, 90), Material = Enum.Material.Grass, Parent = parent })
	part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 6 * size, Position = base + Vector3.new(1.5 * size, 13.5 * size, 0.5 * size), Color = Color3.fromRGB(100, 200, 100), Material = Enum.Material.Grass, Parent = parent })
end

--[[
	ふわふわ上下する風船を作る。
	@param parent 置き場所
	@param position 風船の位置
	@param color 色
]]
local function balloon(parent: Instance, position: Vector3, color: Color3)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3.6, 3), Position = position, Color = color, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
	local string_ = part({ Size = Vector3.new(0.1, 5, 0.1), Position = position - Vector3.new(0, 4.3, 0), Color = Color3.fromRGB(240, 240, 240), CanCollide = false, Parent = parent })
	-- 風船とひもを一緒に、ゆっくり上下させる
	local offset = Vector3.new(0, 1.5, 0)
	local info = TweenInfo.new(2 + math.random() * 1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(ball, info, { Position = ball.Position + offset }):Play()
	TweenService:Create(string_, info, { Position = string_.Position + offset }):Play()
end

--[[
	光る街灯を作る。
	@param parent 置き場所
	@param base 足もとの位置
]]
local function lamp(parent: Instance, base: Vector3)
	column(parent, base + Vector3.new(0, 4, 0), 8, 0.6, Color3.fromRGB(60, 60, 80), Enum.Material.Metal)
	local bulb = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, Position = base + Vector3.new(0, 8.6, 0), Color = Color3.fromRGB(255, 240, 200), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 230, 180)
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = bulb
end

--[[
	ベンチを作る。
	@param parent 置き場所
	@param base 足もとの中心
	@param facing 座る向きの先
]]
local function bench(parent: Instance, base: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(base + Vector3.new(0, 1.5, 0), Vector3.new(facing.X, base.Y + 1.5, facing.Z))
	part({ Size = Vector3.new(6, 0.5, 2), CFrame = cf, Color = Color3.fromRGB(200, 120, 70), Material = Enum.Material.Wood, Parent = parent })
	part({ Size = Vector3.new(6, 2, 0.4), CFrame = cf * CFrame.new(0, 1.2, 0.8), Color = Color3.fromRGB(200, 120, 70), Material = Enum.Material.Wood, Parent = parent })
	part({ Size = Vector3.new(0.4, 1.5, 1.6), CFrame = cf * CFrame.new(-2.6, -0.8, 0), Color = Color3.fromRGB(60, 60, 80), Material = Enum.Material.Metal, Parent = parent })
	part({ Size = Vector3.new(0.4, 1.5, 1.6), CFrame = cf * CFrame.new(2.6, -0.8, 0), Color = Color3.fromRGB(60, 60, 80), Material = Enum.Material.Metal, Parent = parent })
end

--[[
	入り口の大きなゲート（タイトルが光る）を作る。
	@param parent 置き場所
	@param center 足もとの中心
]]
local function gate(parent: Instance, center: Vector3)
	-- 柱は、赤と白のしましまのソーダ缶
	for _, side in { -1, 1 } do
		local base = center + Vector3.new(side * 16, 0, 0)
		for i = 0, 5 do
			local color = if i % 2 == 0 then Color3.fromRGB(230, 50, 60) else Color3.fromRGB(255, 255, 255)
			column(parent, base + Vector3.new(0, 2 + i * 4, 0), 4, 5, color, Enum.Material.SmoothPlastic)
		end
		local top = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4, Position = base + Vector3.new(0, 26, 0), Color = Color3.fromRGB(255, 215, 60), Material = Enum.Material.Neon, Parent = parent })
		bubbles(top, 6, { 6, 10 }, 1.2, Color3.fromRGB(255, 240, 150))
	end
	local board = part({
		Size = Vector3.new(38, 7, 1.5),
		Position = center + Vector3.new(0, 21, 0),
		Color = Color3.fromRGB(60, 140, 255),
		Material = Enum.Material.SmoothPlastic,
		Parent = parent,
	})
	writeText(board, Enum.NormalId.Back, "シュワッと発射！ソーダロケット", Color3.fromRGB(255, 240, 120))
	writeText(board, Enum.NormalId.Front, "シュワッと発射！ソーダロケット", Color3.fromRGB(255, 240, 120))
	local glow = part({ Size = Vector3.new(39, 8, 0.8), Position = board.Position, Color = Color3.fromRGB(120, 220, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	glow.Transparency = 0.3
end

--[[
	発射広場を作る（光るふち、中央の発射台）。
	@param parent 置き場所
]]
local function plaza(parent: Instance)
	-- 光るふち（広場より少し大きい円を、少し下に置く）
	column(parent, Vector3.new(0, 0.05, 0), 1, 73, Color3.fromRGB(120, 230, 255), Enum.Material.Neon)
	-- 広場（みんなで同時に打つとカンパイコンボになる場所）
	local floor = column(parent, Vector3.new(0, 0.1, 0), 1, 70, Color3.fromRGB(150, 220, 255), Enum.Material.SmoothPlastic)
	floor.Name = "LaunchPlaza"
	-- 中央の発射台（白と水色の輪）
	column(parent, Vector3.new(0, 0.2, 0), 1, 22, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	column(parent, Vector3.new(0, 0.25, 0), 1, 17, Color3.fromRGB(70, 170, 255), Enum.Material.Neon)
	column(parent, Vector3.new(0, 0.3, 0), 1, 12, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
end

--[[
	空と光の設定（雲、ブルーム、色の鮮やかさ）。
]]
local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 160, 180)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Color = Color3.fromRGB(200, 230, 255)
		atmosphere.Decay = Color3.fromRGB(150, 200, 255)
		atmosphere.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 28
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChild("ParkColor") then
		local color = Instance.new("ColorCorrectionEffect")
		color.Name = "ParkColor"
		color.Saturation = 0.25
		color.Contrast = 0.05
		color.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.08
		rays.Parent = Lighting
	end
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.5
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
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
		Size = Vector3.new(420, 2, 420),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(110, 190, 90),
		Material = Enum.Material.Grass,
		Parent = park,
	})
	plaza(park)
	gate(park, Vector3.new(0, 0, -52))
	-- カンパイの説明の看板（スポーン地点から見える向き）
	local sign = part({ Name = "KanpaiSign", Size = Vector3.new(16, 5, 1), Position = Vector3.new(-30, 4, -30), Color = Color3.fromRGB(255, 250, 235), Parent = park })
	part({ Size = Vector3.new(0.8, 2, 0.8), Position = Vector3.new(-30, 0.8, -30), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood, Parent = park })
	writeText(sign, Enum.NormalId.Back, "みんなで3秒以内に打つと カンパイ！", Color3.fromRGB(40, 90, 160))

	-- 巨大ソーダボトルを、広場のまわりにぐるっと並べる（ゲートの前はあける）
	for i = 0, 7 do
		local angle = math.rad(22.5 + i * 45)
		local base = Vector3.new(math.sin(angle) * 50, 0, math.cos(angle) * 50)
		if base.Z > -40 or math.abs(base.X) > 20 then
			giantBottle(park, base, FLAVOR_COLORS[i + 1], 12 + (i % 3) * 4)
		end
	end

	-- 泡の噴水（左右）と、自動販売機（ゲートの両脇と、広場の横）
	fountain(park, Vector3.new(-70, 0, 0))
	fountain(park, Vector3.new(70, 0, 0))
	vendingMachine(park, Vector3.new(-26, 0, -50), Vector3.new(-26, 0, 0), Color3.fromRGB(230, 50, 60))
	vendingMachine(park, Vector3.new(26, 0, -50), Vector3.new(26, 0, 0), Color3.fromRGB(60, 140, 255))
	vendingMachine(park, Vector3.new(-45, 0, 40), Vector3.new(0, 0, 0), Color3.fromRGB(120, 200, 90))
	vendingMachine(park, Vector3.new(45, 0, 40), Vector3.new(0, 0, 0), Color3.fromRGB(255, 160, 60))

	-- 街灯とベンチ（広場のまわり）
	for i = 0, 7 do
		local angle = math.rad(i * 45)
		lamp(park, Vector3.new(math.sin(angle) * 40, 0, math.cos(angle) * 40))
	end
	for i = 0, 5 do
		-- 噴水（左右）とぶつからない角度に置く
		local angle = math.rad(i * 60)
		local base = Vector3.new(math.sin(angle) * 62, 0, math.cos(angle) * 62)
		bench(park, base, Vector3.zero)
	end

	-- 風船（広場の上にふわふわ）
	for i = 0, 11 do
		local angle = math.rad(i * 30 + 15)
		local radius = 30 + (i % 3) * 4
		balloon(park, Vector3.new(math.sin(angle) * radius, 14 + (i % 4) * 2.5, math.cos(angle) * radius), FLAVOR_COLORS[i % #FLAVOR_COLORS + 1])
	end

	-- 木（外側に、ひまわりの種のような並び方でまんべんなく）
	local golden = math.rad(137.5)
	for i = 1, 36 do
		local radius = 90 + (i / 36) * 100
		local angle = i * golden
		tree(park, Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius), 0.9 + (i % 4) * 0.2)
	end

	-- 公園じゅうに、ゆっくり空へのぼっていく泡
	local field = part({ Name = "BubbleField", Size = Vector3.new(220, 1, 220), Position = Vector3.new(0, 0.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = park })
	bubbles(field, 25, { 2, 5 }, 1.2, Color3.fromRGB(180, 230, 255))
	local fieldEmitter = field:FindFirstChild("Bubbles") :: ParticleEmitter
	fieldEmitter.Lifetime = NumberRange.new(6, 10)
	fieldEmitter.SpreadAngle = Vector2.new(5, 5)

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
	setupLighting()
end

return World
