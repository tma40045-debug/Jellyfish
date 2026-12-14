--!strict
-- ゴールデンフィズタイム（定期イベント）。一定時間ごとに始まり、その間は変異が出やすくなる。
-- 状態は workspace の属性 "FizzTime" と "FizzEndsAt" でサーバーとクライアントに伝える。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage.Remotes

local FizzTime = {}

--[[
	フィズタイムを始めて、時間が来たら終わらせる。
	@param duration 続ける秒数
]]
function FizzTime.trigger(duration: number)
	workspace:SetAttribute("FizzTime", true)
	workspace:SetAttribute("FizzEndsAt", workspace:GetServerTimeNow() + duration)
	Remotes.Notify:FireAllClients("ゴールデンフィズタイム！ 変異が2倍出やすいよ")
	task.delay(duration, function()
		-- 途中で延長されていたら（課金で再発動など）まだ終わらせない
		local endsAt = workspace:GetAttribute("FizzEndsAt")
		if typeof(endsAt) ~= "number" or endsAt <= workspace:GetServerTimeNow() + 0.5 then
			workspace:SetAttribute("FizzTime", false)
		end
	end)
end

--[[
	定期的にフィズタイムを起こすループを始める。サーバー起動時に1回だけ呼ぶ。
]]
function FizzTime.start()
	workspace:SetAttribute("FizzTime", false)
	task.spawn(function()
		while true do
			task.wait(Config.FizzInterval)
			FizzTime.trigger(Config.FizzDuration)
		end
	end)
end

return FizzTime
