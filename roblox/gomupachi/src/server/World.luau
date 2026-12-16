--!strict
-- 町（10のエリア）を、ゲーム開始時にコードで組み立てるモジュール。
-- 各エリアは「撃つ台（デッキ）」と、その先に相手が並ぶ「壊し場」でできている。
-- デッキから見て前（-Z の向き）に相手が並ぶ。エリアは X 方向に横一列に並べる。

local Lighting = game:GetService("Lighting")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules)
local Scenery = require(script.Parent.Scenery)

local World = {}

local AREA_SPACING = 220 -- エリア同士の間隔（流れ弾がとなりのエリアに届かない距離）
local FIELD_LENGTH = 150
local GROUND_TOP = -3 -- 地面の上面の高さ（台はここから立てる）

export type Slot = { cframe: CFrame, restsOn: number? }

--[[
	エリアのデッキ（撃つ台）の中心。
	@param areaIndex エリア番号
	@return 位置
]]
function World.deckPosition(areaIndex: number): Vector3
	return Vector3.new((areaIndex - 1) * AREA_SPACING, 3, 0)
end

--[[
	エリアに入ったときに立つ場所（デッキの上で、前を向く）。
	@param areaIndex エリア番号
	@return CFrame
]]
function World.standCFrame(areaIndex: number): CFrame
	local p = World.deckPosition(areaIndex) + Vector3.new(0, 4, 2)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

--[[
	ふつうの相手を置く場所の一覧（12か所）。後ろの列ほど遠く、台が高い。
	9〜12番目は1〜4番目の「上に積んだ」場所で、下が壊れると連鎖して崩れる。
	置く高さは相手の大きさで変わるので、ここでは台の上面の中心を返す。
	@param areaIndex エリア番号
	@return 置き場の配列
]]
function World.slots(areaIndex: number): { Slot }
	local origin = World.deckPosition(areaIndex)
	local list: { Slot } = {}
	local rows = {
		{ z = -32, y = 0, xs = { -15, -5, 5, 15 } },
		{ z = -52, y = 3, xs = { -18, -6, 6, 18 } },
	}
	for _, row in rows do
		for _, x in row.xs do
			table.insert(list, { cframe = CFrame.new(origin + Vector3.new(x, row.y, row.z)), restsOn = nil })
		end
	end
	-- 3列目（いちばん遠い、高い台）
	for _, x in { -10, 10 } do
		table.insert(list, { cframe = CFrame.new(origin + Vector3.new(x, 8, -76)), restsOn = nil })
	end
	-- 1列目の上に積む4つ（y は下の相手の上に乗せるので、置くときに計算し直す）
	for i = 1, 2 do
		table.insert(list, { cframe = list[i + 1].cframe, restsOn = i + 1 })
	end
	return list
end

--[[
	ボスの立つ場所（いちばん奥の真ん中）。
	@param areaIndex エリア番号
	@return 台の上面の中心
]]
function World.bossCFrame(areaIndex: number): CFrame
	return CFrame.new(World.deckPosition(areaIndex) + Vector3.new(0, 2, -112))
end

--[[
	固定のパーツを作る小さな道具。
	@param props 設定するプロパティ
	@return Part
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
	看板（板に文字）を作る。
	@param cframe 板の位置と向き（文字は板の前面＝ +Z 側から読める）
	@param size 板の大きさ
	@param text 文字
	@param color 板の色
	@param parent 置く場所
]]
local function sign(cframe: CFrame, size: Vector3, text: string, color: Color3, parent: Instance)
	local board = part({ Name = "Sign", Size = size, CFrame = cframe, Color = color, Parent = parent })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
end

--[[
	エリア1つぶん（地面・デッキ・相手の台・看板・まわりの飾り）を作る。
	@param index エリア番号
	@param parent 置く場所
]]
local function buildArea(index: number, parent: Instance)
	local area = Config.Areas[index]
	local folder = Instance.new("Folder")
	folder.Name = string.format("Area%02d", index)
	folder.Parent = parent
	local origin = World.deckPosition(index)

	-- 地面（エリアごとの色）
	part({
		Name = "Field",
		Size = Vector3.new(90, 1, FIELD_LENGTH),
		CFrame = CFrame.new(origin + Vector3.new(0, -3.5, -FIELD_LENGTH / 2 + 15)),
		Color = area.tint,
		Material = Enum.Material.Grass,
		Parent = folder,
	})
	-- デッキ（撃つ台）。地面から上面（origin.Y + 1）まで立てる
	local deckTop = origin.Y + 1
	part({
		Name = "Deck",
		Size = Vector3.new(30, deckTop - GROUND_TOP, 12),
		CFrame = CFrame.new(origin.X, (deckTop + GROUND_TOP) / 2, origin.Z + 4),
		Color = Color3.fromRGB(240, 200, 120),
		Material = Enum.Material.WoodPlanks,
		Parent = folder,
	})
	-- デッキの前の柵（ここから先には降りない目印）
	part({
		Name = "Rail",
		Size = Vector3.new(30, 1.2, 0.6),
		CFrame = CFrame.new(origin + Vector3.new(0, 1.6, -2)),
		Color = Color3.fromRGB(255, 255, 255),
		CanQuery = false,
		Parent = folder,
	})
	-- エリア名の大きな看板（ボスの後ろの空に浮かべて、デッキから読めるようにする）
	sign(CFrame.new(origin + Vector3.new(0, 26, -132)), Vector3.new(44, 8, 1), string.format("エリア%d  %s", index, area.name), Color3.fromRGB(240, 90, 90), folder)

	-- 相手を乗せる台（地面から、置き場の高さまで）
	for i, slot in World.slots(index) do
		if not slot.restsOn then
			local height = slot.cframe.Position.Y - GROUND_TOP
			part({
				Name = "Pedestal" .. i,
				Size = Vector3.new(6, height, 6),
				CFrame = CFrame.new(slot.cframe.Position - Vector3.new(0, height / 2, 0)),
				Color = Color3.fromRGB(150, 120, 90),
				Material = Enum.Material.WoodPlanks,
				Parent = folder,
			})
		end
	end
	-- ボスの台（地面から、ボスの立つ高さまで）
	local bossTop = World.bossCFrame(index).Position.Y
	part({
		Name = "BossStage",
		Size = Vector3.new(30, bossTop - GROUND_TOP, 24),
		CFrame = World.bossCFrame(index) - Vector3.new(0, (bossTop - GROUND_TOP) / 2, 0),
		Color = Color3.fromRGB(90, 70, 110),
		Material = Enum.Material.Slate,
		Parent = folder,
	})

	-- 両側の塀（となりのエリアとの仕切り。昭和の町らしいブロック塀）
	for _, side in { -1, 1 } do
		part({
			Name = "Wall",
			Size = Vector3.new(2, 8, FIELD_LENGTH),
			CFrame = CFrame.new(origin + Vector3.new(side * 46, 1, -FIELD_LENGTH / 2 + 15)),
			Color = Color3.fromRGB(200, 195, 185),
			Material = Enum.Material.Concrete,
			Parent = folder,
		})
	end
	-- 家並み・電柱・旗・大きな目印などの飾り（祭りの期間は雪とツリーも）
	Scenery.decorateArea(index, origin, folder)
	if Rules.eventActive(os.time()) then
		Scenery.winter(origin, folder)
	end

	-- エリア1だけ、空き地らしく土管を3本積む
	if index == 1 then
		-- 下の2本は地面に置き（中心 = 地面 + 半径）、上の1本はその間に乗せる
		local low = GROUND_TOP + 2.75 - origin.Y
		for i, offset in { Vector3.new(-30, low, 8), Vector3.new(-24, low, 8), Vector3.new(-27, low + 4.75, 8) } do
			local pipe = part({
				Name = "Dokan" .. i,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(10, 5.5, 5.5),
				Color = Color3.fromRGB(150, 150, 160),
				Material = Enum.Material.Concrete,
				Parent = folder,
			})
			pipe.CFrame = CFrame.new(origin + offset) * CFrame.Angles(0, math.rad(90), 0)
		end
	end
end

--[[
	空・光・霧を、明るく見やすい昼の町にする。
]]
local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Color = Color3.fromRGB(200, 225, 255)
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local color = Instance.new("ColorCorrectionEffect")
	color.Saturation = 0.15
	color.Contrast = 0.05
	color.Parent = Lighting
end

--[[
	町全体を作る。サーバー起動時に1回だけ呼ぶ。
]]
function World.build()
	setupLighting()
	Scenery.sky()
	local root = Instance.new("Folder")
	root.Name = "Town"
	root.Parent = workspace

	-- 全エリアの下に敷く大きな地面（落ちないように）
	part({
		Name = "Ground",
		Size = Vector3.new(AREA_SPACING * #Config.Areas + 200, 2, 400),
		CFrame = CFrame.new(Vector3.new((#Config.Areas - 1) * AREA_SPACING / 2, -5, -40)),
		Color = Color3.fromRGB(110, 170, 80),
		Material = Enum.Material.Grass,
		Parent = root,
	})
	for i in Config.Areas do
		buildArea(i, root)
	end

	-- 最初に出てくる場所：エリア1のデッキの上で、前を向く
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 6)
	spawn.CFrame = CFrame.new(World.deckPosition(1) + Vector3.new(0, 1.1, 5))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = root
end

return World
