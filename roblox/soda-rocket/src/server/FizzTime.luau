--!strict
-- ゴールデンフィズタイム（定期イベント）。一定時間ごとに始まり、その間は変異が出やすくなる。
-- Robux の「フィズタイム発動」でも始まる。すでに始まっていれば時間を延長する。
-- 状態は workspace の属性 "FizzTime" と "FizzEndsAt" でサーバーとクライアントに伝える。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage.Remotes

local FizzTime = {}

--[[
	フィズタイムを始める（または延長する）。時間が来たら終わらせる。
	@param duration 続ける秒数
	@param buyer 課金で発動した人の名前（定期イベントなら nil）
]]
function FizzTime.trigger(duration: number, buyer: string?)
	local now = workspace:GetServerTimeNow()
	local endsAt = workspace:GetAttribute("FizzEndsAt")
	local base = if workspace:GetAttribute("FizzTime") == true and typeof(endsAt) == "number" then math.max(endsAt, now) else now
	workspace:SetAttribute("FizzTime", true)
	workspace:SetAttribute("FizzEndsAt", base + duration)
	if buyer then
		Remotes.Notify:FireAllClients(buyer .. " さんがフィズタイムを発動！ みんな変異が2倍出やすいよ")
	else
		Remotes.Notify:FireAllClients("ゴールデンフィズタイム！ 変異が2倍出やすいよ")
	end
	task.delay(base + duration - now, function()
		-- 途中で延長されていたら、まだ終わらせない
		local current = workspace:GetAttribute("FizzEndsAt")
		if typeof(current) ~= "number" or current <= workspace:GetServerTimeNow() + 0.5 then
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
