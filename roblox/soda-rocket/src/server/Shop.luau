--!strict
-- 強化ショップ・転生・王冠ショップの受付。価格の確認と引き算は必ずサーバーで行う。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = ReplicatedStorage.Remotes

local Shop = {}

local KINDS = { power = true, bottle = true, flavor = true, boost = true, slot = true }

--[[
	コインで買う強化の購入リクエストを処理する。
	@param player 買う人
	@param kind 強化の種類（"power" など）
	@return 買えたか、だめならその理由
]]
local function onBuy(player: Player, kind: unknown): (boolean, string?)
	if typeof(kind) ~= "string" or not KINDS[kind :: string] then
		return false, "その強化はありません"
	end
	local data = PlayerData.get(player)
	if not data then
		return false, "データの読み込み中です"
	end
	local ok, reason = Rules.buyUpgrade(data, kind :: string)
	if ok then
		PlayerData.sync(player)
		if kind == "slot" then
			PlayerData.sendFridge(player)
		end
	end
	return ok, reason
end

--[[
	転生のリクエストを処理する。
	@param player 転生する人
	@return できたか、だめならその理由
]]
local function onRebirth(player: Player): (boolean, string?)
	local data = PlayerData.get(player)
	if not data then
		return false, "データの読み込み中です"
	end
	local ok, reason = Rules.rebirth(data)
	if ok then
		PlayerData.sync(player)
		PlayerData.sendFridge(player)
		PlayerData.saveNow(player)
		local bonus = math.floor(Config.RebirthCoinBonus * data.rebirths * 100)
		Remotes.Notify:FireAllClients(string.format("%s さんが %d回目の転生！", player.DisplayName, data.rebirths))
		Remotes.Notify:FireClient(player, string.format("王冠を1つゲット！ コイン収入 +%d%%（次の転生は %s コイン）", bonus, Format.number(Config.rebirthCost(data.rebirths))))
	end
	return ok, reason
end

--[[
	王冠ショップの購入リクエストを処理する。
	@param player 買う人
	@param id 強化の id（"height" / "luck" / "coin"）
	@return 買えたか、だめならその理由
]]
local function onBuyCrown(player: Player, id: unknown): (boolean, string?)
	if typeof(id) ~= "string" then
		return false, "その強化はありません"
	end
	local data = PlayerData.get(player)
	if not data then
		return false, "データの読み込み中です"
	end
	local ok, reason = Rules.buyCrownUpgrade(data, id :: string)
	if ok then
		PlayerData.sync(player)
	end
	return ok, reason
end

--[[
	購入用の RemoteFunction をつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function Shop.start()
	Remotes.BuyUpgrade.OnServerInvoke = onBuy
	Remotes.Rebirth.OnServerInvoke = onRebirth
	Remotes.BuyCrown.OnServerInvoke = onBuyCrown
end

return Shop
