--!strict
-- キャラクターの右手に、Y字のスリングショット（ゴムパチ）を持たせるモジュール。
-- 本体の段階で色と質感が変わり、ゲームパス「金のスリングショット」を持っていれば金色になる。
-- 見た目だけで、当たり判定には使わない。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Slingshot = {}

local GOLD = Color3.fromRGB(255, 205, 50)

--[[
	見た目だけの小さな部品を作って、手に溶接する。
	@param hand 手のパーツ
	@param size 大きさ
	@param offset 手から見た位置と向き
	@param color 色
	@param material 質感
	@param parent 入れ物
	@return 作った部品
]]
local function piece(hand: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = hand.CFrame * offset
	p.Parent = parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = p
	weld.Parent = p
	return p
end

--[[
	プレイヤーの今のスリングショットを作り直す（本体を買い替えたとき・パスを買ったとき）。
	@param player プレイヤー
]]
function Slingshot.refresh(player: Player)
	local character = player.Character
	local data = PlayerData.get(player)
	if not character or not data then
		return
	end
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end
	local old = character:FindFirstChild("Gomupachi")
	if old then
		old:Destroy()
	end
	local frame = Config.Frames[data.frame]
	local gold = data.passes.gold == true
	local color = if gold then GOLD else frame.color
	local material = if gold then Enum.Material.Foil else ((Enum.Material :: any)[frame.material] or Enum.Material.Wood)

	local model = Instance.new("Model")
	model.Name = "Gomupachi"
	-- 持ち手（手から上へのびる棒）と、Y字の2本の先
	local handle = piece(hand, Vector3.new(0.35, 1.4, 0.35), CFrame.new(0, -0.2, -0.6), color, material, model)
	local left = piece(hand, Vector3.new(0.25, 1.1, 0.25), CFrame.new(-0.35, 0.8, -0.6) * CFrame.Angles(0, 0, math.rad(25)), color, material, model)
	local right = piece(hand, Vector3.new(0.25, 1.1, 0.25), CFrame.new(0.35, 0.8, -0.6) * CFrame.Angles(0, 0, math.rad(-25)), color, material, model)
	handle.Name = "Handle"

	-- ゴム（2本の先をつなぐ線）
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = left
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0.5, 0)
	a1.Parent = right
	local band = Instance.new("Beam")
	band.Name = "Band"
	band.Attachment0 = a0
	band.Attachment1 = a1
	band.Width0 = 0.12
	band.Width1 = 0.12
	band.Color = ColorSequence.new(Color3.fromRGB(230, 80, 80))
	band.FaceCamera = true
	band.Parent = left
	model.Parent = character
end

--[[
	キャラクターが出るたびにスリングショットを持たせる。サーバー起動時に1回だけ呼ぶ。
]]
function Slingshot.start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.2)
			Slingshot.refresh(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- 読み込みが終わった時点のキャラクターにも持たせる
	PlayerData.loaded.Event:Connect(function(player: Player)
		Slingshot.refresh(player)
	end)
end

return Slingshot
