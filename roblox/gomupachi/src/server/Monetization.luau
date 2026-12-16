--!strict
-- Robux の課金（ゲームパスと開発者製品）を扱うモジュール。
-- 商品の ID は Config.GamePasses / Config.Products に書く。ID が 0 の商品は売らない。
-- このゲームは「中身がランダムな有料アイテム」を売らないので、地域ごとの制限の確認はいらない。
--
-- 開発者製品は Roblox の決まりに従い、次の順で処理する。
--   1. すでに処理した購入ID なら「付与済み」と返す（二重付与を防ぐ）
--   2. 中身を渡し、購入IDを覚える
--   3. すぐ保存し、保存できたときだけ「付与済み」と返す（できなければ Roblox が後でもう一度呼ぶ）

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Slingshot = require(script.Parent.Slingshot)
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
	if key == "base4" then
		PlayerData.sendNakama(player)
	elseif key == "gold" then
		Slingshot.refresh(player)
	end
end

--[[
	参加したときに、持っているゲームパスを Roblox に確認する。
	@param player プレイヤー
	@param data プレイヤーデータ
]]
local function checkPasses(player: Player, data: Rules.Data)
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
	if not Rules.grantProduct(data, product.key) then
		warn("[Monetization] 中身が決まっていない商品:", product.key)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Rules.rememberReceipt(data, purchaseId)
	PlayerData.sync(player)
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
		end
	end)
	PlayerData.loaded.Event:Connect(checkPasses)
end

return Monetization
