--!strict
-- 効果音とBGMを鳴らすモジュール。
-- いまは Roblox に最初から入っている音を仮に使っている。
-- Creator Store（クリエイターストア）で好きな音を選び、"rbxassetid://数字" の形で SOUND_IDS を書き換えると差し替わる。
-- 音が見つからないときは、鳴らないだけでゲームは止まらない。

local SoundService = game:GetService("SoundService")

local Sounds = {}

-- 音の名前 → 音のID と、音量・高さ
local SOUND_IDS: { [string]: { id: string, volume: number, pitch: number } } = {
	shake = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4, pitch = 1.4 }, -- 振っている間
	launch = { id = "rbxasset://sounds/swoosh.wav", volume = 0.8, pitch = 0.8 }, -- 発射
	bust = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 1, pitch = 0.6 }, -- 暴発
	perfect = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.8, pitch = 1.5 }, -- シュワ最高
	boost = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.6, pitch = 1.2 }, -- 追いシュワ
	area = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5, pitch = 0.9 }, -- エリア到達
	land = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.8, pitch = 1.2 }, -- 着地
	rare = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 1, pitch = 0.7 }, -- エピック以上が出た
	buy = { id = "rbxasset://sounds/button.wav", volume = 0.6, pitch = 1 }, -- 購入
	rebirth = { id = "rbxasset://sounds/swoosh.wav", volume = 1, pitch = 0.5 }, -- 転生
	-- BGM は Creator Store で選んだ曲のIDを入れる（空のままなら流さない）
	bgm = { id = "", volume = 0.3, pitch = 1 },
}

local cache: { [string]: Sound } = {}

--[[
	音の名前から Sound を用意する（1回作ったら使い回す）。
	@param name 音の名前
	@return Sound。IDが空なら nil
]]
local function get(name: string): Sound?
	local info = SOUND_IDS[name]
	if not info or info.id == "" then
		return nil
	end
	local sound = cache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = info.id
		sound.Volume = info.volume
		sound.PlaybackSpeed = info.pitch
		sound.Parent = SoundService
		cache[name] = sound
	end
	return sound
end

--[[
	効果音を1回鳴らす。同じ音が重なっても途切れないよう、複製して鳴らす。
	@param name 音の名前
	@param pitch 音の高さの倍率（省略すると設定どおり）。ゲージがたまるほど高くする、などに使う
]]
function Sounds.play(name: string, pitch: number?)
	local sound = get(name)
	if not sound then
		return
	end
	local copy = sound:Clone()
	if pitch then
		copy.PlaybackSpeed = sound.PlaybackSpeed * pitch
	end
	copy.Parent = SoundService
	copy:Play()
	copy.Ended:Once(function()
		copy:Destroy()
	end)
	task.delay(10, function()
		if copy.Parent then
			copy:Destroy()
		end
	end)
end

--[[
	BGM を流し始める（ループ）。IDが空なら何もしない。
]]
function Sounds.startMusic()
	local sound = get("bgm")
	if sound then
		sound.Looped = true
		sound:Play()
	end
end

return Sounds
