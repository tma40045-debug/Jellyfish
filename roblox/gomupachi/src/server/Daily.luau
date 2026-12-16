--!strict
-- 毎日のごほうび（ログインボーナス・今日のミッション）と、コード、なかま図鑑の送信を担当するモジュール。
-- 計算は Rules に任せ、ここはデータの読み書きと画面への知らせだけを行う。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = ReplicatedStorage.Remotes

local Daily = {}

local pendingSend: { [Player]: boolean } = {}

--[[
	今日のミッションと連続ログイン日数を、画面へ送る。
	@param player プレイヤー
	@param loginCoins 今もらったログインボーナス（もらっていなければ nil）
]]
function Daily.send(player: Player, loginCoins: number?)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local missions = Rules.ensureMissions(data, os.time())
	local list = {}
	for i, mission in missions do
		table.insert(list, { text = mission.text, goal = mission.goal, progress = data.missionProgress[i], done = data.missionDone[i] })
	end
	Remotes.DailyUpdated:FireClient(player, { streak = data.streak, missions = list, loginCoins = loginCoins })
end

--[[
	図鑑に載っているなかまの見出しの一覧を、画面へ送る。
	@param player プレイヤー
]]
function Daily.sendDex(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local keys = {}
	for key in data.dex do
		table.insert(keys, key)
	end
	Remotes.DexUpdated:FireClient(player, keys)
end

--[[
	ミッションを進める。達成したらコインを渡して知らせる。
	@param player プレイヤー
	@param kind 何をしたか
	@param amount 増やす数（combo は今のコンボ数）
]]
function Daily.progress(player: Player, kind: string, amount: number)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local finished = Rules.addMissionProgress(data, kind, amount, os.time())
	for _, mission in finished do
		Remotes.Notify:FireClient(player, string.format("ミッション達成！「%s」 +%s コイン", mission.text, Format.number(mission.coins)))
	end
	if #finished > 0 then
		PlayerData.sync(player)
	end
	-- 1回壊すたびに何種類も進むので、送るのは少しまとめてから（0.3秒に1回まで）
	if not pendingSend[player] then
		pendingSend[player] = true
		task.delay(0.3, function()
			pendingSend[player] = nil
			if player.Parent then
				Daily.send(player)
			end
		end)
	end
end

--[[
	ログインボーナスを確かめて、今日まだなら渡す。
	@param player プレイヤー
]]
local function checkLogin(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local coins = Rules.claimLogin(data, os.time())
	if coins > 0 then
		PlayerData.sync(player)
		Daily.send(player, coins)
	end
end

--[[
	コードを使う（画面のコード入力から呼ばれる）。
	@param player プレイヤー
	@param input 入力された文字
	@return 成功したか、メッセージ
]]
local function redeem(player: Player, input: any): (boolean, string)
	local data = PlayerData.get(player)
	if not data or type(input) ~= "string" or #input > 40 then
		return false, "コードを入れてね"
	end
	local ok, message, coins = Rules.redeemCode(data, input, os.time())
	if ok then
		PlayerData.sync(player)
		return true, string.format("%s +%s コイン", message, Format.number(coins))
	end
	return false, message
end

--[[
	読み込み・コード・日付の変わり目をつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function Daily.start()
	PlayerData.loaded.Event:Connect(function(player: Player)
		Daily.sendDex(player)
		Daily.send(player)
		checkLogin(player)
	end)
	Remotes.RedeemCode.OnServerInvoke = redeem
	-- 遊んでいる間に日付が変わった人にも、ログインボーナスと新しいミッションを
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				if data and data.loginDay < Rules.dayNumber(os.time()) then
					checkLogin(player)
					Daily.send(player)
				end
			end
		end
	end)
end

return Daily
