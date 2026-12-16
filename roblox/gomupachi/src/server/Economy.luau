--!strict
-- 秘密基地のなかまが稼ぐコインを、毎秒渡すモジュール。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Rules)
local PlayerData = require(script.Parent.PlayerData)

local Economy = {}

--[[
	1秒ごとに、全員へ毎秒コインを渡すループを始める。サーバー起動時に1回だけ呼ぶ。
]]
function Economy.start()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				if data then
					data.coins += Rules.coinsPerSecond(data)
					PlayerData.sync(player)
				end
			end
		end
	end)
end

return Economy
