--!strict
-- 着がえ（昭和はじめの子どもの姿）を、キャラクターに着せるモジュール。
--   ゴム太：学生帽（金の徽章）、ほっぺの絆創膏、白いランニング、紺の半ズボン、下駄、赤い風呂敷マント
--   パチ子：赤いリボンのおかっぱ、白いブラウス、赤い吊りスカート、白いソックス、赤いくつ
--   自分のアバター：Roblox で着ているそのままの姿
-- 服と飾りを外してから、体の部位の色で服を表し、パーツで作った帽子や髪を付ける（素材のアップロードはいらない）。
-- 肌の色は、その人のアバターの顔の色をそのまま使う。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Slingshot = require(script.Parent.Slingshot)
local Remotes = ReplicatedStorage.Remotes

local Costume = {}

local PREFIX = "Showa_" -- このモジュールが付けた飾りの名前の頭
local originals: { [Player]: HumanoidDescription } = {} -- 着がえる前の、その人のアバター
local dressed: { [Player]: boolean } = {} -- 今のキャラクターを着がえさせたか

--[[
	飾り（Accessory）を1つ作る。持ち手（Handle）と、そこに溶接した小さな部品でできている。
	@param name 名前
	@param attachmentName 体のどこに付けるか（HatAttachment など）
	@param attach 持ち手から見た、付け根の位置と向き
	@param handleProps 持ち手の設定
	@param sphere 持ち手を丸く（球の形に）するなら true
	@param extras 持ち手に溶接する部品（{ props, offset } の一覧。offset は持ち手から見た位置）
	@return Accessory
]]
local function makeAccessory(name: string, attachmentName: string, attach: CFrame, handleProps: { [string]: any }, sphere: boolean, extras: { { props: { [string]: any }, offset: CFrame } }): Accessory
	local accessory = Instance.new("Accessory")
	accessory.Name = PREFIX .. name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	for key, value in handleProps do
		(handle :: any)[key] = value
	end
	handle.CFrame = CFrame.new()
	handle.Parent = accessory
	if sphere then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = handle
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = attachmentName
	attachment.CFrame = attach
	attachment.Parent = handle
	for i, extra in extras do
		local p = Instance.new("Part")
		p.Name = name .. i
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		for key, value in extra.props do
			(p :: any)[key] = value
		end
		p.CFrame = handle.CFrame * extra.offset
		p.Parent = accessory
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
	end
	return accessory
end

local BLACK = Color3.fromRGB(30, 30, 38)
local GOLD = Color3.fromRGB(255, 205, 60)
local RED = Color3.fromRGB(205, 40, 45)
local WHITE = Color3.fromRGB(250, 250, 250)

--[[
	ゴム太の飾り：学生帽・絆創膏・風呂敷マント。
	@return 飾りの一覧
]]
local function boyAccessories(): { Accessory }
	-- 学生帽：頭のてっぺんに丸い帽子、前につば、真ん中に金の徽章
	local cap = makeAccessory("Cap", "HatAttachment", CFrame.new(0, -0.1, 0), { Size = Vector3.new(1.3, 0.6, 1.3), Color = BLACK }, true, {
		{ props = { Size = Vector3.new(1.1, 0.08, 0.55), Color = BLACK }, offset = CFrame.new(0, -0.2, -0.75) },
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.26, 0.26, 0.26), Color = GOLD, Material = Enum.Material.Neon }, offset = CFrame.new(0, 0, -0.62) },
	})
	-- 絆創膏：ほっぺに、ななめに1枚
	local bandage = makeAccessory("Bandage", "FaceFrontAttachment", CFrame.Angles(0, 0, math.rad(-25)) * CFrame.new(-0.3, 0.15, 0.03), { Size = Vector3.new(0.4, 0.13, 0.05), Color = Color3.fromRGB(235, 200, 160) }, false, {})
	-- 風呂敷マント：背中に赤い布と白い水玉
	local cape = makeAccessory("Cape", "BodyBackAttachment", CFrame.Angles(math.rad(8), 0, 0) * CFrame.new(0, 0.5, -0.12), { Size = Vector3.new(1.8, 2.2, 0.08), Color = RED, Material = Enum.Material.Fabric }, false, {
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Color = WHITE }, offset = CFrame.new(-0.45, 0.4, 0.04) },
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Color = WHITE }, offset = CFrame.new(0.45, 0.1, 0.04) },
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Color = WHITE }, offset = CFrame.new(-0.2, -0.5, 0.04) },
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Color = WHITE }, offset = CFrame.new(0.4, -0.8, 0.04) },
	})
	return { cap, bandage, cape }
end

--[[
	パチ子の飾り：おかっぱの髪と赤いリボン。
	@return 飾りの一覧
]]
local function girlAccessories(): { Accessory }
	local hair = makeAccessory("Hair", "HatAttachment", CFrame.new(0, -0.08, 0), { Size = Vector3.new(1.38, 0.75, 1.38), Color = BLACK }, true, {
		-- 後ろ髪・横の髪・前髪（まっすぐ切りそろえたおかっぱ）
		{ props = { Size = Vector3.new(1.32, 1.0, 0.35), Color = BLACK }, offset = CFrame.new(0, -0.55, 0.45) },
		{ props = { Size = Vector3.new(0.25, 0.85, 0.95), Color = BLACK }, offset = CFrame.new(-0.62, -0.45, 0.05) },
		{ props = { Size = Vector3.new(0.25, 0.85, 0.95), Color = BLACK }, offset = CFrame.new(0.62, -0.45, 0.05) },
		{ props = { Size = Vector3.new(1.15, 0.28, 0.18), Color = BLACK }, offset = CFrame.new(0, -0.22, -0.6) },
		-- 赤いリボン（右上に）
		{ props = { Size = Vector3.new(0.45, 0.32, 0.12), Color = RED }, offset = CFrame.new(0.3, 0.3, -0.3) * CFrame.Angles(0, 0, math.rad(25)) },
		{ props = { Size = Vector3.new(0.45, 0.32, 0.12), Color = RED }, offset = CFrame.new(0.68, 0.3, -0.3) * CFrame.Angles(0, 0, math.rad(-25)) },
		{ props = { Shape = Enum.PartType.Ball, Size = Vector3.new(0.2, 0.2, 0.2), Color = RED }, offset = CFrame.new(0.49, 0.3, -0.34) },
	})
	return { hair }
end

--[[
	このモジュールが付けた飾りを外す。
	@param character キャラクター
]]
local function removeOurs(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") and string.sub(child.Name, 1, #PREFIX) == PREFIX then
			child:Destroy()
		end
	end
end

--[[
	体の部位を、服の色に塗る（部位の名前は R15。R6 なら近い部位を塗る）。
	@param character キャラクター
	@param costume 着がえの設定
	@param skin 肌の色
]]
local function paint(character: Model, costume: Config.Costume, skin: Color3)
	local colors: { [string]: Color3 } = {
		UpperTorso = costume.shirt,
		Torso = costume.shirt,
		LowerTorso = costume.shorts,
		LeftUpperLeg = costume.shorts,
		RightUpperLeg = costume.shorts,
		LeftLowerLeg = costume.shins or skin,
		RightLowerLeg = costume.shins or skin,
		LeftFoot = costume.feet,
		RightFoot = costume.feet,
		["Left Leg"] = costume.shorts,
		["Right Leg"] = costume.shorts,
		LeftUpperArm = costume.arms or skin,
		RightUpperArm = costume.arms or skin,
		LeftLowerArm = skin,
		RightLowerArm = skin,
		LeftHand = skin,
		RightHand = skin,
		["Left Arm"] = costume.arms or skin,
		["Right Arm"] = costume.arms or skin,
	}
	for partName, color in colors do
		local p = character:FindFirstChild(partName)
		if p and p:IsA("BasePart") then
			p.Color = color
		end
	end
end

--[[
	プレイヤーの今のキャラクターに、選んでいる着がえを着せる。
	@param player プレイヤー
]]
function Costume.apply(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not character or not humanoid then
		return
	end
	local original = originals[player]
	if not original then
		local ok, desc = pcall(function()
			return humanoid:GetAppliedDescription()
		end)
		if not ok then
			return
		end
		original = desc
		originals[player] = desc
	end
	removeOurs(character)

	local costume = Config.findCostume(data.costume)
	if not costume then
		-- 自分のアバター（またはまだ選んでいない）：着がえさせていたときだけ、もとの姿に戻す
		if dressed[player] then
			dressed[player] = nil
			pcall(function()
				humanoid:ApplyDescription((original :: HumanoidDescription):Clone())
			end)
			Slingshot.refresh(player)
		end
		return
	end

	-- 服・Tシャツ・飾り（髪や帽子も）を外した姿にする。体の形と顔はその人のまま
	local desc = (original :: HumanoidDescription):Clone()
	desc.Shirt = 0
	desc.Pants = 0
	desc.GraphicTShirt = 0
	for _, field in { "HatAccessory", "HairAccessory", "FaceAccessory", "NeckAccessory", "ShouldersAccessory", "FrontAccessory", "BackAccessory", "WaistAccessory" } do
		(desc :: any)[field] = ""
	end
	pcall(function()
		desc:SetAccessories({}, true)
	end)
	local ok, err = pcall(function()
		humanoid:ApplyDescription(desc)
	end)
	if not ok then
		warn("[Costume] 着がえに失敗:", err)
		return
	end
	if player.Character ~= character then
		return -- 着がえの間に出直した
	end

	local head = character:FindFirstChild("Head")
	local skin = if head and head:IsA("BasePart") then head.Color else Color3.fromRGB(245, 205, 170)
	paint(character, costume, skin)
	dressed[player] = true
	local list = if costume.key == "girl" then girlAccessories() else boyAccessories()
	for _, accessory in list do
		humanoid:AddAccessory(accessory)
	end
	Slingshot.refresh(player)
end

--[[
	着がえを選ぶ（画面の「着がえ」から呼ばれる）。
	@param player プレイヤー
	@param key 着がえの key
	@return 成功したか、メッセージ
]]
local function choose(player: Player, key: any): (boolean, string)
	local data = PlayerData.get(player)
	if not data or type(key) ~= "string" or not Rules.validCostume(key) then
		return false, "選べません"
	end
	data.costume = key
	PlayerData.sync(player)
	task.spawn(Costume.apply, player)
	local costume = Config.findCostume(key)
	return true, if costume then costume.name .. "に着がえた！" else "自分のアバターに戻した！"
end

--[[
	出てくるたびに着がえさせる。サーバー起動時に1回だけ呼ぶ。
]]
function Costume.start()
	Remotes.SetCostume.OnServerInvoke = choose
	local function watch(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			originals[player] = nil -- 出直すたびに、その時点のアバターを覚え直す
			dressed[player] = nil
			Costume.apply(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	PlayerData.loaded.Event:Connect(function(player: Player)
		Costume.apply(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		originals[player] = nil
		dressed[player] = nil
	end)
end

return Costume
