--!strict
-- Robux の課金（ゲームパスと開発者製品）を扱うモジュール。
-- 商品の ID は Config.GamePasses / Config.Products に書く。ID が 0 の商品は売らない。
--
-- 開発者製品は Roblox の決まりに従い、次の順で処理する。
--   1. すでに処理した購入ID なら「付与済み」と返す（二重付与を防ぐ）
--   2. 中身を渡し、購入IDを覚える
--   3. すぐ保存し、保存できたときだけ「付与済み」と返す（できなければ Roblox が後でもう一度呼ぶ）

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local FizzTime = require(script.Parent.FizzTime)
local Remotes = ReplicatedStorage.Remotes

local Monetization = {}

--[[
	ID からゲームパスの設定を探す。
	@param id ゲームパスID
	@return 設定。無ければ nil
]]
local function passById(id: number): any?
	for _, pass in Config.GamePasses do
		if pass.id ~= 0 and pass.id == id then
			return pass
		end
	end
	return nil
end

--[[
	ID から開発者製品の設定を探す。
	@param id 製品ID
	@return 設定。無ければ nil
]]
local function productById(id: number): any?
	for _, product in Config.Products do
		if product.id ~= 0 and product.id == id then
			return product
		end
	end
	return nil
end

--[[
	VIP の名札を頭の上に付ける。
	@param character キャラクター
]]
local function addVipTag(character: Model)
	local head = character:WaitForChild("Head", 10) :: BasePart?
	if not head or head:FindFirstChild("VipTag") then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "VipTag"
	tag.Size = UDim2.fromOffset(80, 28)
	tag.StudsOffset = Vector3.new(0, 2.6, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
	label.Text = "VIP"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(90, 60, 0)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	label.Parent = tag
	tag.Parent = head
end

--[[
	ゲームパスを持っていることをデータに反映し、見た目や枠を更新する。
	@param player プレイヤー
	@param key パスの key
]]
local function applyPass(player: Player, key: string)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	data.passes[key] = true
	PlayerData.sync(player)
	if key == "fridge4" then
		PlayerData.sendFridge(player)
	elseif key == "vip" and player.Character then
		task.spawn(addVipTag, player.Character)
	end
end

--[[
	参加したときに、持っているゲームパスを Roblox に確認する。
	@param player プレイヤー
	@param data プレイヤーデータ
]]
local function checkPasses(player: Player, data: Rules.Data)
	-- 運に関わる有料アイテムが、このプレイヤーの国で制限されているかを確かめる。
	-- 確かめられなかったときは、安全のため「制限あり」として扱う。
	local policyOk, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	local restricted = not policyOk or (policy :: any).ArePaidRandomItemsRestricted == true
	player:SetAttribute("PaidRandomRestricted", restricted)

	for _, pass in Config.GamePasses do
		if pass.id ~= 0 and not data.passes[pass.key] then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and owns then
				applyPass(player, pass.key)
			end
		end
	end
	if data.passes.vip then
		player.CharacterAdded:Connect(addVipTag)
		if player.Character then
			task.spawn(addVipTag, player.Character)
		end
	end
end

--[[
	開発者製品の購入を処理する（Roblox から呼ばれる）。
	@param receipt 購入情報
	@return 付与済みか、まだか
]]
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and PlayerData.get(player)
	local product = productById(receipt.ProductId)
	if not player or not data or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if Rules.hasReceipt(data, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if product.key == "fizz" then
		FizzTime.trigger(Config.FizzPurchaseSeconds, player.DisplayName)
	elseif not Rules.grantProduct(data, product.key, os.time()) then
		warn("[Monetization] 中身が決まっていない商品:", product.key)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Rules.rememberReceipt(data, purchaseId)
	PlayerData.sync(player)
	PlayerData.sendFridge(player)

	if not PlayerData.saveNow(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Remotes.Notify:FireClient(player, product.name .. " を受け取りました。ありがとう！")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

--[[
	購入の受け取りと、ゲームパスの確認をつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function Monetization.start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local pass = passById(passId)
		if purchased and pass then
			applyPass(player, pass.key)
			Remotes.Notify:FireClient(player, pass.name .. " を手に入れました。ありがとう！")
			if pass.key == "vip" then
				player.CharacterAdded:Connect(addVipTag)
			end
		end
	end)

	PlayerData.loaded.Event:Connect(checkPasses)
end

return Monetization
