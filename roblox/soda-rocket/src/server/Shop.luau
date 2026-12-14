--!strict
-- 強化ショップ。価格の確認とコインの引き算は必ずサーバーで行う。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = ReplicatedStorage.Remotes

local Shop = {}

local KINDS = { power = true, bottle = true, flavor = true, boost = true, slot = true }

--[[
	クライアントからの購入リクエストを処理する。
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
	購入用の RemoteFunction をつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function Shop.start()
	Remotes.BuyUpgrade.OnServerInvoke = onBuy
end

return Shop
