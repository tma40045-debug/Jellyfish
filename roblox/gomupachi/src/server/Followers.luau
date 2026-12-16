--!strict
-- 秘密基地の強いなかま（上位 Config.FollowNakama 匹）を、プレイヤーの横について歩かせる。
-- 見た目はパーツを組み合わせて作る（モデルを用意しなくても動く）。
-- 本物の3Dモデルに差し替えたいときは、Followers.makeModel の中身を「モデルを複製する」処理に変えればよい。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)

local Followers = {}

-- 体の色。エリアごとに少しずつ違う色にして、同じレア度でも見分けやすくする
local LAYER_COLORS = {
	Color3.fromRGB(150, 220, 255),
	Color3.fromRGB(255, 200, 150),
	Color3.fromRGB(240, 240, 255),
	Color3.fromRGB(200, 170, 255),
	Color3.fromRGB(160, 255, 200),
	Color3.fromRGB(170, 230, 255),
	Color3.fromRGB(255, 180, 220),
	Color3.fromRGB(150, 160, 255),
	Color3.fromRGB(120, 90, 170),
	Color3.fromRGB(255, 245, 170),
}

-- 並ぶ位置（キャラクターから見たずれ。+Z が後ろ＝カメラ側）
-- 後ろはカメラをふさぎ、前は弾の通り道になるので、左右に並べる
local OFFSETS = {
	Vector3.new(-4.5, 1, 0.5),
	Vector3.new(4.5, 1, 0.5),
	Vector3.new(-8, 1.5, 1),
}

local folders: { [Player]: Folder } = {}
local rootFolder: Folder? = nil

--[[
	ついてくるなかまを入れる大きなフォルダ（弾の当たり判定から外すために1か所にまとめる）。
	@return フォルダ
]]
function Followers.root(): Folder
	if not rootFolder then
		local f = Instance.new("Folder")
		f.Name = "Followers"
		f.Parent = workspace
		rootFolder = f
	end
	return rootFolder :: Folder
end
local shown: { [Player]: string } = {} -- 今連れているなかまの組み合わせ（変わらなければ作り直さない）

--[[
	体に小さな部品（目・ほっぺ）を溶接する。
	@param body 体のパーツ
	@param size 部品の大きさ
	@param offset 体の中心からのずれ
	@param color 色
]]
local function attach(body: BasePart, size: number, offset: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(size, size, size)
	p.Color = color
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = body.CFrame * CFrame.new(offset)
	p.Parent = body
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = p
	weld.Parent = p
end

--[[
	アワっこ1匹の見た目を作る。大きさはレア度で、色はエリアで、キラキラは変異で変わる。
	@param pet アワっこ
	@return 体のパーツ（目などはこの子として付く）
]]
function Followers.makeModel(pet: Rules.Nakama): BasePart
	local size = 1.2 + pet.rarity * 0.25
	local body = Instance.new("Part")
	body.Name = "Pet"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(size, size, size)
	body.Color = LAYER_COLORS[pet.area] or Color3.new(1, 1, 1)
	body.Material = Enum.Material.Glass
	body.Transparency = 0.15
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Massless = true
	body.CFrame = CFrame.new(0, -500, 0)

	-- 目とほっぺ（-Z が正面）
	attach(body, size * 0.18, Vector3.new(-size * 0.18, size * 0.1, -size * 0.42), Color3.fromRGB(30, 30, 40))
	attach(body, size * 0.18, Vector3.new(size * 0.18, size * 0.1, -size * 0.42), Color3.fromRGB(30, 30, 40))
	attach(body, size * 0.14, Vector3.new(-size * 0.3, -size * 0.08, -size * 0.36), Color3.fromRGB(255, 150, 170))
	attach(body, size * 0.14, Vector3.new(size * 0.3, -size * 0.08, -size * 0.36), Color3.fromRGB(255, 150, 170))

	-- レア度の色の光
	local light = Instance.new("PointLight")
	light.Color = Config.Rarities[pet.rarity].color
	light.Brightness = 0.5 + pet.rarity * 0.3
	light.Range = 4 + pet.rarity
	light.Parent = body

	if pet.shiny then
		-- きらきらのなかまは、光る体とキラキラをまとう
		body.Material = Enum.Material.Neon
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 230, 90)
		sparkles.Parent = body
	end

	-- 名前
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(140, 22)
	tag.StudsOffset = Vector3.new(0, size * 0.5 + 0.8, 0)
	tag.MaxDistance = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = Rules.nakamaName(pet)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Config.Rarities[pet.rarity].color
	label.TextStrokeTransparency = 0.3
	label.Parent = tag
	tag.Parent = body
	return body
end

--[[
	アワっこをキャラクターの決まった位置に、ふわっとついて来させる。
	@param body アワっこの体
	@param root キャラクターの HumanoidRootPart
	@param offset キャラクターから見た位置
]]
local function follow(body: BasePart, root: BasePart, offset: Vector3)
	local petAttachment = Instance.new("Attachment")
	petAttachment.Parent = body
	local target = Instance.new("Attachment")
	target.Name = "PetSlot"
	target.Position = offset
	target.Parent = root

	local align = Instance.new("AlignPosition")
	align.Attachment0 = petAttachment
	align.Attachment1 = target
	align.MaxForce = 5000
	align.Responsiveness = 18
	align.Parent = body

	local turn = Instance.new("AlignOrientation")
	turn.Attachment0 = petAttachment
	turn.Attachment1 = target
	turn.MaxTorque = 5000
	turn.Responsiveness = 18
	turn.Parent = body

	-- 消えるときに、キャラクター側の目印も一緒に消す
	body.Destroying:Connect(function()
		target:Destroy()
	end)
end

--[[
	連れて歩くアワっこの組み合わせを、比べやすい文字にする。
	@param data プレイヤーデータ
	@return 「エリア-レア度-変異」を並べた文字
]]
local function signature(data: Rules.Data): string
	local parts = {}
	for i, pet in Rules.base(data) do
		if i > Config.FollowNakama then
			break
		end
		table.insert(parts, string.format("%d-%d-%s", pet.area, pet.rarity, tostring(pet.shiny)))
	end
	return table.concat(parts, ",")
end

--[[
	プレイヤーが連れているアワっこを、今の冷蔵庫の上位に作り直す。
	@param player プレイヤー
	@param force true なら組み合わせが同じでも作り直す（キャラクターが出直したとき）
]]
local function refresh(player: Player, force: boolean?)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local sig = signature(data)
	if not force and shown[player] == sig and folders[player] then
		return
	end
	shown[player] = sig
	local old = folders[player]
	if old then
		old:Destroy()
		folders[player] = nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = player.Name .. "_Nakama"
	folder.Parent = Followers.root()
	folders[player] = folder

	for i, pet in Rules.base(data) do
		if i > Config.FollowNakama then
			break
		end
		local offset = OFFSETS[i] or Vector3.new(-4.5 - i, 1, -i)
		local body = Followers.makeModel(pet)
		body.CFrame = root.CFrame * CFrame.new(offset)
		body.Parent = folder
		follow(body, root, offset)
		-- 本人のパソコンで動きを計算させると、なめらかについて来る
		pcall(function()
			body:SetNetworkOwner(player)
		end)
	end
end

--[[
	読み込み・冷蔵庫の変化・キャラクターの出現に合わせて作り直す。サーバー起動時に1回だけ呼ぶ。
]]
function Followers.start()
	PlayerData.loaded.Event:Connect(function(player: Player)
		refresh(player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			refresh(player, true)
		end)
	end)
	PlayerData.nakamaChanged.Event:Connect(function(player: Player)
		refresh(player, false)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local folder = folders[player]
		if folder then
			folder:Destroy()
		end
		folders[player] = nil
		shown[player] = nil
	end)
end

return Followers
