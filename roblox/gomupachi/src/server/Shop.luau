--!strict
-- コインでの買い物（ゴム・本体・弾）と、エリアへの移動を受け付けるモジュール。
-- 値段や条件の判定は Rules に任せ、ここは受け取りと結果の返事だけを担当する。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Slingshot = require(script.Parent.Slingshot)
local World = require(script.Parent.World)
local Base = require(script.Parent.Base)
local Remotes = ReplicatedStorage.Remotes

local Shop = {}

--[[
	買い物を1つ処理する。
	@param player プレイヤー
	@param kind 何を買うか（"rubber" / "frame" / "ammo"）
	@return 成功したか、メッセージ
]]
local function buy(player: Player, kind: any): (boolean, string)
	local data = PlayerData.get(player)
	if not data then
		return false, "まだ読み込み中です"
	end
	local ok, reason
	if kind == "rubber" then
		ok, reason = Rules.buyRubber(data)
	elseif kind == "frame" then
		ok, reason = Rules.buyFrame(data)
	elseif kind == "ammo" then
		ok, reason = Rules.buyAmmo(data)
	else
		return false, "知らない買い物です"
	end
	if not ok then
		return false, reason or "買えませんでした"
	end
	PlayerData.sync(player)
	if kind == "frame" then
		Slingshot.refresh(player)
		return true, Config.Frames[data.frame].name .. "のスリングショットになった！"
	elseif kind == "ammo" then
		return true, Config.Ammo[data.ammo].name .. "を手に入れた！"
	end
	return true, "ゴムが強くなった！"
end

--[[
	エリアへ移動する（開いているエリアだけ）。0 なら自分の秘密基地へ。
	@param player プレイヤー
	@param areaIndex 行きたいエリア（0 = 秘密基地）
	@return 成功したか、メッセージ
]]
local function teleport(player: Player, areaIndex: any): (boolean, string)
	local data = PlayerData.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not data or not root or type(areaIndex) ~= "number" then
		return false, "移動できません"
	end
	if areaIndex == 0 then
		-- 0 は自分の秘密基地
		local stand = Base.standCFrame(player)
		if not stand then
			return false, "秘密基地の土地がいっぱいです"
		end
		(character :: Model):PivotTo(stand)
		return true, "秘密基地"
	end
	if not Config.Areas[areaIndex] then
		return false, "移動できません"
	end
	if areaIndex > data.unlocked then
		return false, "まだ行けません。前のエリアのボスを倒そう"
	end
	(character :: Model):PivotTo(World.standCFrame(areaIndex))
	return true, Config.Areas[areaIndex].name
end

--[[
	リモートをつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function Shop.start()
	Remotes.Buy.OnServerInvoke = buy
	Remotes.Teleport.OnServerInvoke = teleport
end

return Shop
