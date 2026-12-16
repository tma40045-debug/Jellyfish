--!strict
-- 昭和グッズ（学生帽・ばんそうこう・風呂敷マントなど）を、自分のアバターの上に付けるモジュール。
-- アバターの服や髪はそのまま。グッズは遊んで手に入れ（図鑑・壊した数・ボス）、好きなものを付け外しできる。
-- 1つのグッズは小さな部品をいくつか組み合わせてできている。部品ごとに別々の飾り（Accessory）にして付けると、
-- Roblox がまとめて正しい位置に溶接してくれる（1つの飾りに部品を詰めると、ずれたり消えたりするため）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = ReplicatedStorage.Remotes

local Goods = {}

local PREFIX = "Showa_" -- このモジュールが付けた飾りの名前の頭

local BLACK = Color3.fromRGB(30, 30, 38)
local GOLD = Color3.fromRGB(255, 205, 60)
local RED = Color3.fromRGB(230, 40, 50)
local WHITE = Color3.fromRGB(250, 250, 250)

-- 部品1つ：形・大きさ・色と、「基準の位置」から見たずれ
type Piece = { size: Vector3, color: Color3, ball: boolean?, sphere: boolean?, material: Enum.Material?, offset: CFrame }
-- グッズの作り方：体のどこに付けるか、基準の位置（付け根から見た）、部品の一覧
type Recipe = { attachment: string, base: CFrame, pieces: { Piece } }

local RECIPES: { [string]: Recipe } = {
	-- 学生帽：頭のてっぺんの丸い帽子、前のつば、金の徽章
	cap = {
		attachment = "HatAttachment",
		base = CFrame.new(0, 0.1, 0),
		pieces = {
			{ size = Vector3.new(1.3, 0.6, 1.3), color = BLACK, sphere = true, offset = CFrame.new() },
			{ size = Vector3.new(1.15, 0.1, 0.6), color = BLACK, offset = CFrame.new(0, -0.18, -0.72) },
			{ size = Vector3.new(0.28, 0.28, 0.28), color = GOLD, ball = true, material = Enum.Material.Neon, offset = CFrame.new(0, 0, -0.62) },
		},
	},
	-- 赤いリボン：頭の右上に、左右の輪と結び目
	ribbon = {
		attachment = "HatAttachment",
		base = CFrame.new(0.35, 0.05, -0.15),
		pieces = {
			{ size = Vector3.new(0.6, 0.42, 0.16), color = RED, offset = CFrame.new(-0.25, 0, 0) * CFrame.Angles(0, 0, math.rad(25)) },
			{ size = Vector3.new(0.6, 0.42, 0.16), color = RED, offset = CFrame.new(0.25, 0, 0) * CFrame.Angles(0, 0, math.rad(-25)) },
			{ size = Vector3.new(0.24, 0.24, 0.24), color = RED, ball = true, offset = CFrame.new(0, 0, -0.04) },
		},
	},
	-- おかっぱ頭：まっすぐ切りそろえた黒髪（てっぺん・後ろ・横・前髪）
	bob = {
		attachment = "HatAttachment",
		base = CFrame.new(0, 0.05, 0),
		pieces = {
			{ size = Vector3.new(1.4, 0.75, 1.4), color = BLACK, sphere = true, offset = CFrame.new() },
			{ size = Vector3.new(1.34, 1.0, 0.36), color = BLACK, offset = CFrame.new(0, -0.55, 0.47) },
			{ size = Vector3.new(0.26, 0.9, 0.98), color = BLACK, offset = CFrame.new(-0.64, -0.45, 0.04) },
			{ size = Vector3.new(0.26, 0.9, 0.98), color = BLACK, offset = CFrame.new(0.64, -0.45, 0.04) },
			{ size = Vector3.new(1.18, 0.3, 0.2), color = BLACK, offset = CFrame.new(0, -0.2, -0.62) },
		},
	},
	-- ばんそうこう：ほっぺに、ななめに1枚
	bandage = {
		attachment = "FaceFrontAttachment",
		base = CFrame.new(0.3, -0.15, -0.03) * CFrame.Angles(0, 0, math.rad(25)),
		pieces = {
			{ size = Vector3.new(0.42, 0.14, 0.05), color = Color3.fromRGB(240, 200, 160), offset = CFrame.new() },
		},
	},
	-- 風呂敷マント：背中に赤い布と、白い水玉
	cape = {
		attachment = "BodyBackAttachment",
		base = CFrame.new(0, -0.5, 0.14) * CFrame.Angles(math.rad(-8), 0, 0),
		pieces = {
			{ size = Vector3.new(1.8, 2.2, 0.08), color = RED, offset = CFrame.new() },
			{ size = Vector3.new(0.32, 0.32, 0.32), color = WHITE, ball = true, offset = CFrame.new(-0.45, 0.45, 0.05) },
			{ size = Vector3.new(0.32, 0.32, 0.32), color = WHITE, ball = true, offset = CFrame.new(0.45, 0.1, 0.05) },
			{ size = Vector3.new(0.32, 0.32, 0.32), color = WHITE, ball = true, offset = CFrame.new(-0.2, -0.45, 0.05) },
			{ size = Vector3.new(0.32, 0.32, 0.32), color = WHITE, ball = true, offset = CFrame.new(0.4, -0.8, 0.05) },
		},
	},
	-- 金の風呂敷マント：光る金色の布
	goldcape = {
		attachment = "BodyBackAttachment",
		base = CFrame.new(0, -0.5, 0.14) * CFrame.Angles(math.rad(-8), 0, 0),
		pieces = {
			{ size = Vector3.new(1.8, 2.2, 0.08), color = GOLD, material = Enum.Material.Foil, offset = CFrame.new() },
			{ size = Vector3.new(0.4, 0.4, 0.4), color = Color3.fromRGB(255, 250, 200), ball = true, material = Enum.Material.Neon, offset = CFrame.new(0, 0.2, 0.06) },
		},
	},
}

--[[
	部品1つを、1つの飾り（Accessory）として作る。
	付け根（体の Attachment）から見て「基準の位置 × 部品のずれ」の場所に来るよう、持ち手側の Attachment を決める。
	@param name 名前
	@param recipe グッズの作り方
	@param piece 部品
	@return Accessory
]]
local function makePiece(name: string, recipe: Recipe, piece: Piece): Accessory
	local accessory = Instance.new("Accessory")
	accessory.Name = PREFIX .. name
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = piece.size
	handle.Color = piece.color
	handle.Material = piece.material or Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	if piece.ball then
		handle.Shape = Enum.PartType.Ball
	end
	handle.Parent = accessory
	if piece.sphere then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = handle
	end
	-- 持ち手の位置 = 付け根 × (基準 × ずれ)。だから持ち手側の Attachment は、その逆
	local attachment = Instance.new("Attachment")
	attachment.Name = recipe.attachment
	attachment.CFrame = (recipe.base * piece.offset):Inverse()
	attachment.Parent = handle
	return accessory
end

--[[
	このモジュールが付けた飾りを、すべて外す（アバターの持ち物には触らない）。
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
	プレイヤーのキャラクターに、今付けているグッズを付け直す。
	@param player プレイヤー
]]
function Goods.apply(player: Player)
	local data = PlayerData.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not character or not humanoid then
		return
	end
	removeOurs(character)
	for _, slot in Config.GoodsSlots do
		local key = data.wear[slot]
		local recipe = RECIPES[key]
		local goods = Config.findGoods(key)
		if recipe and goods and Rules.goodsUnlocked(data, goods) then
			for i, piece in recipe.pieces do
				humanoid:AddAccessory(makePiece(key .. i, recipe, piece))
			end
		end
	end
end

-- 前に送ったときに「手に入れていた」グッズ（新しく手に入ったときに知らせるため）
local known: { [Player]: { [string]: boolean } } = {}

--[[
	グッズの一覧（手に入れたか・付けているか）を画面へ送る。新しく手に入ったものがあれば知らせる。
	@param player プレイヤー
]]
function Goods.send(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local before = known[player]
	local now: { [string]: boolean } = {}
	local list = {}
	for _, goods in Config.Goods do
		local unlocked = Rules.goodsUnlocked(data, goods)
		now[goods.key] = unlocked
		table.insert(list, { key = goods.key, name = goods.name, text = goods.text, unlocked = unlocked, worn = data.wear[goods.slot] == goods.key })
		if before and unlocked and not before[goods.key] then
			Remotes.Notify:FireClient(player, string.format("昭和グッズ「%s」を手に入れた！ 右上の「飾り」から付けられるよ", goods.name))
		end
	end
	known[player] = now
	Remotes.GoodsUpdated:FireClient(player, list)
end

--[[
	グッズを付け外しする（画面の「飾り」から呼ばれる）。
	@param player プレイヤー
	@param key グッズの key
	@return 成功したか、メッセージ
]]
local function toggle(player: Player, key: any): (boolean, string)
	local data = PlayerData.get(player)
	if not data or type(key) ~= "string" then
		return false, "付けられません"
	end
	local ok, message = Rules.toggleWear(data, key)
	if ok then
		Goods.apply(player)
		Goods.send(player)
	end
	return ok, message
end

--[[
	出てくるたびにグッズを付け、手に入れたものを見張る。サーバー起動時に1回だけ呼ぶ。
]]
function Goods.start()
	Remotes.SetWear.OnServerInvoke = toggle
	local function watch(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			Goods.apply(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	PlayerData.loaded.Event:Connect(function(player: Player)
		Goods.apply(player)
		Goods.send(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
	-- 遊んでいる間に条件を満たしたら知らせる（数秒に1回見回る）
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				local before = known[player]
				if data and before then
					for _, goods in Config.Goods do
						if Rules.goodsUnlocked(data, goods) and not before[goods.key] then
							Goods.send(player)
							break
						end
					end
				end
			end
		end
	end)
end

return Goods
