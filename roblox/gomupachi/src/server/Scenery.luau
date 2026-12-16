--!strict
-- 町の「にぎやかし」（見た目だけの飾り）を作るモジュール。World.build から呼ばれる。
--   ・壊し場の両側に並ぶ昭和の家とお店（屋根・窓・のれん・看板）
--   ・電柱と電線、壊し場の上にわたした旗（万国旗）、木
--   ・エリアごとの大きな目印（大木・駄菓子屋・商店街のアーチ・クレーン・灯台・工場・お城・黄金御殿・雪山・火山）
-- どれも当たり判定に関係ない場所に置き、弾が当たっても何も起きない。

local Scenery = {}

local GROUND_TOP = -3 -- 壊し場の地面の上面
local OUTER_TOP = -4 -- 壊し場の外（町全体の大きな地面）の上面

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
	三角の屋根用のくさび形パーツを作る。
	@param props 設定するプロパティ
	@return WedgePart
]]
local function wedge(props: { [string]: any }): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanTouch = false
	for key, value in props do
		(w :: any)[key] = value
	end
	return w
end

--[[
	パーツの面に文字を書く（看板・のれん）。
	@param target 書く先のパーツ
	@param face どの面に書くか
	@param text 文字
	@param color 文字の色
]]
local function write(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.PixelsPerStud = 30
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
end

-- 家の壁と屋根の色（昭和の町らしい、少しくすんだ色）
local WALLS = {
	Color3.fromRGB(235, 225, 200),
	Color3.fromRGB(200, 170, 130),
	Color3.fromRGB(180, 200, 190),
	Color3.fromRGB(230, 200, 170),
	Color3.fromRGB(210, 210, 215),
}
local ROOFS = {
	Color3.fromRGB(70, 90, 140),
	Color3.fromRGB(150, 60, 50),
	Color3.fromRGB(80, 80, 85),
	Color3.fromRGB(60, 110, 90),
}
local SHOP_NAMES = { "だがし", "たばこ", "米", "魚", "八百屋", "パン", "銭湯", "ラムネ", "おもちゃ", "本" }
local NOREN = { Color3.fromRGB(40, 70, 140), Color3.fromRGB(180, 40, 40), Color3.fromRGB(40, 120, 70) }

--[[
	昭和の家（またはお店）を1軒建てる。正面（のれん・窓）は front の向き。
	@param base 1階の床の中心（地面の高さ）
	@param front 正面の向き（+X か -X）
	@param w 正面の幅
	@param d 奥行き
	@param h 壁の高さ
	@param shop お店なら看板とのれんを付ける
	@param seed 色や看板を選ぶための番号
	@param parent 置く場所
]]
function Scenery.house(base: Vector3, front: Vector3, w: number, d: number, h: number, shop: boolean, seed: number, parent: Instance)
	local look = CFrame.lookAt(base, base + front) -- -Z が正面
	local wall = WALLS[(seed % #WALLS) + 1]
	local roof = ROOFS[(seed % #ROOFS) + 1]
	part({ Name = "House", Size = Vector3.new(w, h, d), CFrame = look * CFrame.new(0, h / 2, 0), Color = wall, Material = Enum.Material.Plaster, Parent = parent })
	-- 切妻屋根：2つのくさびを背中合わせに
	local rh = math.min(w, d) * 0.35
	wedge({ Name = "Roof", Size = Vector3.new(w + 1, rh, d / 2 + 0.5), CFrame = look * CFrame.new(0, h + rh / 2, -d / 4 - 0.25), Color = roof, Material = Enum.Material.Slate, Parent = parent })
	wedge({ Name = "Roof", Size = Vector3.new(w + 1, rh, d / 2 + 0.5), CFrame = look * CFrame.new(0, h + rh / 2, d / 4 + 0.25) * CFrame.Angles(0, math.pi, 0), Color = roof, Material = Enum.Material.Slate, Parent = parent })
	-- 2階の窓
	for _, x in { -w / 4, w / 4 } do
		part({ Name = "Window", Size = Vector3.new(w / 5, h / 5, 0.2), CFrame = look * CFrame.new(x, h * 0.72, -d / 2 - 0.1), Color = Color3.fromRGB(120, 170, 210), Material = Enum.Material.Glass, Parent = parent })
	end
	if shop then
		-- のれんと、ひさし、看板
		local noren = part({ Name = "Noren", Size = Vector3.new(w * 0.6, h * 0.22, 0.2), CFrame = look * CFrame.new(0, h * 0.38, -d / 2 - 0.15), Color = NOREN[(seed % #NOREN) + 1], Material = Enum.Material.Fabric, Parent = parent })
		write(noren, Enum.NormalId.Front, SHOP_NAMES[(seed % #SHOP_NAMES) + 1], Color3.new(1, 1, 1))
		part({ Name = "Awning", Size = Vector3.new(w, 0.3, 2.4), CFrame = look * CFrame.new(0, h * 0.52, -d / 2 - 1.2) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(230, 90, 80), Parent = parent })
	else
		part({ Name = "Door", Size = Vector3.new(w / 4, h * 0.4, 0.2), CFrame = look * CFrame.new(0, h * 0.2, -d / 2 - 0.1), Color = Color3.fromRGB(110, 80, 60), Material = Enum.Material.Wood, Parent = parent })
	end
end

--[[
	木を1本立てる（幹と、丸い葉のかたまり）。
	@param base 根元
	@param scale 大きさ
	@param parent 置く場所
]]
function Scenery.tree(base: Vector3, scale: number, parent: Instance)
	local trunkH = 6 * scale
	part({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(trunkH, 1.4 * scale, 1.4 * scale), CFrame = CFrame.new(base + Vector3.new(0, trunkH / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 85, 55), Material = Enum.Material.Wood, Parent = parent })
	for i, offset in { Vector3.new(0, 0, 0), Vector3.new(1.6, -0.8, 0.6), Vector3.new(-1.4, -0.6, -0.8) } do
		local r = (5 - i * 0.6) * scale
		part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(r, r, r), Position = base + Vector3.new(0, trunkH + r * 0.3, 0) + offset * scale, Color = Color3.fromRGB(70, 150 + i * 10, 70), Material = Enum.Material.Grass, CanCollide = false, Parent = parent })
	end
end

--[[
	電柱を1本立てる。
	@param base 根元
	@param parent 置く場所
	@return 電線をつなぐ点（いちばん上の腕木）
]]
local function pole(base: Vector3, parent: Instance): Vector3
	local h = 18
	part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 0.9, 0.9), CFrame = CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(150, 140, 125), Material = Enum.Material.Concrete, Parent = parent })
	part({ Name = "CrossArm", Size = Vector3.new(0.5, 0.4, 4), CFrame = CFrame.new(base + Vector3.new(0, h - 1, 0)), Color = Color3.fromRGB(90, 80, 70), Parent = parent })
	return base + Vector3.new(0, h - 0.8, 0)
end

--[[
	2点の間に、細い線（電線・旗のロープ）をわたす。
	@param a 始まり
	@param b 終わり
	@param color 色
	@param parent 置く場所
]]
local function wire(a: Vector3, b: Vector3, color: Color3, parent: Instance)
	local length = (b - a).Magnitude
	part({ Name = "Wire", Size = Vector3.new(0.12, 0.12, length), CFrame = CFrame.lookAt((a + b) / 2, b), Color = color, CanCollide = false, CanQuery = false, Parent = parent })
end

local FLAG_COLORS = {
	Color3.fromRGB(240, 80, 80),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(110, 210, 110),
	Color3.fromRGB(255, 140, 200),
}

--[[
	左右の塀の上に、三角の旗をぶら下げたロープをわたす（運動会の万国旗のように）。
	@param left 左の端
	@param right 右の端
	@param parent 置く場所
]]
local function bunting(left: Vector3, right: Vector3, parent: Instance)
	wire(left, right, Color3.fromRGB(240, 240, 240), parent)
	local count = math.floor((right - left).Magnitude / 3)
	for i = 1, count - 1 do
		local p = left:Lerp(right, i / count) - Vector3.new(0, 0.8, 0)
		wedge({ Name = "Flag", Size = Vector3.new(0.1, 1.4, 1.2), CFrame = CFrame.new(p) * CFrame.Angles(math.pi, math.rad(90), 0), Color = FLAG_COLORS[(i % #FLAG_COLORS) + 1], CanCollide = false, CanQuery = false, Parent = parent })
	end
end

---------------------------------------------------------------------------
-- エリアごとの大きな目印（ボスの奥に見える）
---------------------------------------------------------------------------

--[[
	大きな目印を1つ建てる。
	@param index エリア番号
	@param at 地面の中心
	@param parent 置く場所
]]
local function landmark(index: number, at: Vector3, parent: Instance)
	if index == 1 then
		-- 空き地の大きな木と、積んだ土管
		Scenery.tree(at, 3.2, parent)
		for i, offset in { Vector3.new(-16, 3, 6), Vector3.new(-9, 3, 6), Vector3.new(-12.5, 9, 6) } do
			part({ Name = "Dokan" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(14, 6.5, 6.5), CFrame = CFrame.new(at + offset) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Concrete, Parent = parent })
		end
	elseif index == 2 then
		-- 大きな駄菓子屋
		Scenery.house(at, Vector3.new(0, 0, 1), 44, 18, 20, true, 0, parent)
		local sign = part({ Name = "BigSign", Size = Vector3.new(30, 6, 1), CFrame = CFrame.new(at + Vector3.new(0, 25, 10)), Color = Color3.fromRGB(240, 220, 90), Parent = parent })
		write(sign, Enum.NormalId.Back, "だがしや", Color3.fromRGB(200, 50, 50))
	elseif index == 3 then
		-- 商店街の入り口のアーチと、ちょうちん
		for _, x in { -22, 22 } do
			part({ Name = "Pillar", Size = Vector3.new(3, 28, 3), CFrame = CFrame.new(at + Vector3.new(x, 14, 0)), Color = Color3.fromRGB(200, 60, 60), Parent = parent })
		end
		local beam = part({ Name = "ArchSign", Size = Vector3.new(50, 6, 2), CFrame = CFrame.new(at + Vector3.new(0, 30, 0)), Color = Color3.fromRGB(250, 240, 220), Parent = parent })
		write(beam, Enum.NormalId.Back, "カチコチ商店街", Color3.fromRGB(200, 50, 50))
		for x = -18, 18, 6 do
			part({ Name = "Chochin", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 3, 2.4), Position = at + Vector3.new(x, 25, 1.5), Color = Color3.fromRGB(240, 70, 60), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
		end
	elseif index == 4 then
		-- クレーン（塔と腕とフック）
		part({ Name = "CraneTower", Size = Vector3.new(4, 60, 4), CFrame = CFrame.new(at + Vector3.new(0, 30, 0)), Color = Color3.fromRGB(250, 190, 40), Material = Enum.Material.Metal, Parent = parent })
		part({ Name = "CraneJib", Size = Vector3.new(56, 3, 3), CFrame = CFrame.new(at + Vector3.new(14, 60, 0)), Color = Color3.fromRGB(250, 190, 40), Material = Enum.Material.Metal, Parent = parent })
		wire(at + Vector3.new(36, 58, 0), at + Vector3.new(36, 30, 0), Color3.fromRGB(40, 40, 40), parent)
		part({ Name = "Hook", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(at + Vector3.new(36, 29, 0)), Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal, Parent = parent })
		for i = 1, 6 do
			part({ Name = "Cone", Size = Vector3.new(1.4, 2.4, 1.4), CFrame = CFrame.new(at + Vector3.new(-20 + i * 6, 1.2, 14)), Color = Color3.fromRGB(255, 120, 40), Parent = parent })
		end
	elseif index == 5 then
		-- 海と灯台
		part({ Name = "Sea", Size = Vector3.new(160, 1, 60), CFrame = CFrame.new(at + Vector3.new(0, 0.2, -10)), Color = Color3.fromRGB(60, 140, 220), Material = Enum.Material.Glass, Transparency = 0.2, Parent = parent })
		for i = 0, 5 do
			part({ Name = "Lighthouse", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7, 9 - i * 0.6, 9 - i * 0.6), CFrame = CFrame.new(at + Vector3.new(-24, 3.5 + i * 7, -4)) * CFrame.Angles(0, 0, math.rad(90)), Color = if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(220, 60, 60), Parent = parent })
		end
		part({ Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), Position = at + Vector3.new(-24, 45, -4), Color = Color3.fromRGB(255, 240, 150), Material = Enum.Material.Neon, Parent = parent })
		part({ Name = "Boat", Size = Vector3.new(20, 4, 7), CFrame = CFrame.new(at + Vector3.new(18, 2, -6)), Color = Color3.fromRGB(240, 240, 240), Parent = parent })
	elseif index == 6 then
		-- 工場と、煙の出る煙突
		part({ Name = "Factory", Size = Vector3.new(50, 18, 20), CFrame = CFrame.new(at + Vector3.new(0, 9, 0)), Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.CorrodedMetal, Parent = parent })
		for _, x in { -16, 0, 16 } do
			local chimney = part({ Name = "Chimney", Shape = Enum.PartType.Cylinder, Size = Vector3.new(26, 4, 4), CFrame = CFrame.new(at + Vector3.new(x, 31, 2)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(170, 80, 70), Material = Enum.Material.Brick, Parent = parent })
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(200, 200, 200)
			smoke.Size = 8
			smoke.RiseVelocity = 6
			smoke.Parent = chimney
		end
	elseif index == 7 or index == 8 then
		-- お城（7）と黄金御殿（8）：石垣の上に、屋根を重ねた天守
		local gold = index == 8
		local wallColor = if gold then Color3.fromRGB(255, 215, 80) else Color3.fromRGB(245, 245, 240)
		local roofColor = if gold then Color3.fromRGB(230, 170, 30) else Color3.fromRGB(60, 70, 90)
		part({ Name = "Stonewall", Size = Vector3.new(48, 10, 30), CFrame = CFrame.new(at + Vector3.new(0, 5, 0)), Color = Color3.fromRGB(150, 145, 135), Material = Enum.Material.Cobblestone, Parent = parent })
		for tier = 0, 2 do
			local w = 34 - tier * 9
			local y = 10 + tier * 11
			part({ Name = "Keep", Size = Vector3.new(w, 8, w * 0.6), CFrame = CFrame.new(at + Vector3.new(0, y + 4, 0)), Color = wallColor, Material = if gold then Enum.Material.Foil else Enum.Material.Plaster, Parent = parent })
			part({ Name = "KeepRoof", Size = Vector3.new(w + 6, 1.5, w * 0.6 + 6), CFrame = CFrame.new(at + Vector3.new(0, y + 8.75, 0)), Color = roofColor, Material = if gold then Enum.Material.Foil else Enum.Material.Slate, Parent = parent })
		end
		for _, x in { -5, 5 } do
			part({ Name = "Shachihoko", Size = Vector3.new(1.5, 3, 2.5), CFrame = CFrame.new(at + Vector3.new(x, 43, 0)), Color = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Foil, Parent = parent })
		end
	elseif index == 9 then
		-- 雪山と、雪をかぶった木
		for i, size in { 90, 60, 34 } do
			wedge({ Name = "Snow", Size = Vector3.new(size, size * 0.6, size * 0.5), CFrame = CFrame.new(at + Vector3.new((i - 2) * 14, size * 0.3, 0)), Color = Color3.fromRGB(245, 250, 255), Material = Enum.Material.Snow, Parent = parent })
			wedge({ Name = "Snow", Size = Vector3.new(size, size * 0.6, size * 0.5), CFrame = CFrame.new(at + Vector3.new((i - 2) * 14, size * 0.3, -size * 0.5)) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(235, 245, 255), Material = Enum.Material.Snow, Parent = parent })
		end
	elseif index == 10 then
		-- 火山：重ねた円柱で山を作り、てっぺんに光る溶岩と煙
		for i = 0, 6 do
			local r = 80 - i * 10
			part({ Name = "Volcano", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, r, r), CFrame = CFrame.new(at + Vector3.new(0, 4 + i * 8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(80 - i * 4, 55, 55), Material = Enum.Material.Basalt, Parent = parent })
		end
		local lava = part({ Name = "Lava", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 18, 18), CFrame = CFrame.new(at + Vector3.new(0, 56.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, Parent = parent })
		local fire = Instance.new("Fire")
		fire.Size = 25
		fire.Heat = 20
		fire.Parent = lava
		local smoke = Instance.new("Smoke")
		smoke.Size = 30
		smoke.RiseVelocity = 10
		smoke.Color = Color3.fromRGB(90, 80, 80)
		smoke.Parent = lava
		for i = 1, 5 do
			part({ Name = "Crystal", Size = Vector3.new(3, 8 + i * 2, 3), CFrame = CFrame.new(at + Vector3.new(-30 + i * 12, 6, 34)) * CFrame.Angles(0, math.rad(i * 30), math.rad(12)), Color = Color3.fromRGB(150, 240, 255), Material = Enum.Material.Glass, Transparency = 0.2, Parent = parent })
		end
	end
end

--[[
	エリア1つぶんの飾りを作る。
	@param index エリア番号
	@param origin エリアのデッキの中心（World.deckPosition）
	@param parent 置く場所
]]
function Scenery.decorateArea(index: number, origin: Vector3, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = parent
	local ground = Vector3.new(origin.X, GROUND_TOP, origin.Z)
	local outer = Vector3.new(origin.X, OUTER_TOP, origin.Z)

	-- 両側に家とお店を並べる（塀の外。正面は壊し場の方）
	local seed = index * 7
	for _, side in { -1, 1 } do
		for z = 6, -126, -19 do
			seed += 1
			local w = 14 + (seed % 3) * 2
			local h = 10 + (seed % 4) * 2
			Scenery.house(outer + Vector3.new(side * 58, 0, z), Vector3.new(-side, 0, 0), w, 12, h, seed % 2 == 0, seed, folder)
		end
	end

	-- 電柱と電線（塀の内側の角）
	for _, side in { -1, 1 } do
		local last: Vector3? = nil
		for z = 0, -120, -40 do
			local top = pole(ground + Vector3.new(side * 42, 0, z), folder)
			if last then
				wire(last, top, Color3.fromRGB(40, 40, 40), folder)
			end
			last = top
		end
	end

	-- 壊し場の上の旗（手前と奥の2本）
	for _, z in { -22, -64 } do
		bunting(ground + Vector3.new(-42, 15, z), ground + Vector3.new(42, 15, z), folder)
	end

	-- デッキの両わきの木
	Scenery.tree(ground + Vector3.new(-34, 0, 10), 1.2, folder)
	Scenery.tree(ground + Vector3.new(34, 0, 12), 1.1, folder)

	-- ボスの奥の大きな目印
	landmark(index, outer + Vector3.new(0, 0, -168), folder)
end

--[[
	冬の祭りの飾り：降る雪と、デッキの横のクリスマスツリー（祭りの期間だけ呼ばれる）。
	@param origin エリアのデッキの中心
	@param parent 置く場所
]]
function Scenery.winter(origin: Vector3, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Winter"
	folder.Parent = parent
	-- 雪：壊し場の上の、見えない板から降らせる
	local cloud = part({ Name = "SnowCloud", Size = Vector3.new(90, 1, 150), CFrame = CFrame.new(origin + Vector3.new(0, 40, -60)), Transparency = 1, CanCollide = false, CanQuery = false, Parent = folder })
	local snow = Instance.new("ParticleEmitter")
	snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
	snow.Size = NumberSequence.new(0.35)
	snow.Lifetime = NumberRange.new(8, 10)
	snow.Rate = 40
	snow.Speed = NumberRange.new(4, 6)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.SpreadAngle = Vector2.new(15, 15)
	snow.LightEmission = 0.3
	snow.Parent = cloud
	-- クリスマスツリー（重ねた円柱の木、光る飾り玉、てっぺんの星）
	local base = Vector3.new(origin.X + 22, GROUND_TOP, origin.Z + 14)
	part({ Name = "TreeTrunk", Size = Vector3.new(1.5, 3, 1.5), CFrame = CFrame.new(base + Vector3.new(0, 1.5, 0)), Color = Color3.fromRGB(110, 75, 50), Material = Enum.Material.Wood, Parent = folder })
	for i = 0, 3 do
		local r = 9 - i * 2
		part({ Name = "TreeLayer", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, r, r), CFrame = CFrame.new(base + Vector3.new(0, 4 + i * 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 130, 70), Material = Enum.Material.Grass, Parent = folder })
	end
	for i = 1, 12 do
		local angle = i * 2.4
		local y = 3.5 + (i % 4) * 2.8
		local radius = (9 - (i % 4) * 2) / 2 + 0.2
		part({ Name = "Ornament", Shape = Enum.PartType.Ball, Size = Vector3.new(0.8, 0.8, 0.8), Position = base + Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius), Color = FLAG_COLORS[(i % #FLAG_COLORS) + 1], Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
	end
	part({ Name = "Star", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), Position = base + Vector3.new(0, 15.5, 0), Color = Color3.fromRGB(255, 220, 60), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
end

--[[
	空に雲を出す（町全体で1回だけ）。
]]
function Scenery.sky()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
end

return Scenery
