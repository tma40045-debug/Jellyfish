--!strict
-- 効果音とBGMを鳴らすモジュール。
-- いまは Roblox に最初から入っている音を仮に使っている。
-- Creator Store（クリエイターストア）で好きな音を選び、"rbxassetid://数字" の形で SOUND_IDS を書き換えると差し替わる。
-- 音が見つからないときは、鳴らないだけでゲームは止まらない。

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")

local Sounds = {}

-- 音の名前 → 音のID と、音量・高さ
local SOUND_IDS: { [string]: { id: string, volume: number, pitch: number } } = {
	shake = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4, pitch = 1.4 }, -- 振っている間
	launch = { id = "rbxassetid://12222084", volume = 0.8, pitch = 1 }, -- 発射
	bust = { id = "rbxassetid://112797079504478", volume = 0.8, pitch = 1 }, -- 暴発
	perfect = { id = "rbxassetid://114672007947933", volume = 0.8, pitch = 1 }, -- シュワ最高
	boost = { id = "rbxassetid://132673746791429", volume = 0.8, pitch = 1 }, -- 追いシュワ
	area = { id = "rbxassetid://3269957051", volume = 0.8, pitch = 1 }, -- エリア到達
	land = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.8, pitch = 1.2 }, -- 着地
	rare = { id = "rbxassetid://127039883737564", volume = 0.8, pitch = 1 }, -- エピック以上が出た
	buy = { id = "rbxassetid://80977935658780", volume = 0.8, pitch = 1 }, -- 購入
	rebirth = { id = "rbxassetid://132381858621446", volume = 0.8, pitch = 1 }, -- 転生
}

-- BGM。場面ごとに曲を切り替える。ツールボックスで選んだ曲のIDを "rbxassetid://数字" で入れる。
-- 空のままの場面は、広場の曲（lobby）を代わりに使う。lobby も空なら BGM は流れない。
local MUSIC: { [string]: { id: string, volume: number } } = {
	-- 広場の曲が決まるまでは、打ち上げの曲を小さめの音で流す
	lobby = { id = "rbxassetid://108685706888726", volume = 0.3 }, -- 広場：ノリのいい明るい曲
	flight = { id = "rbxassetid://108685706888726", volume = 0.6 }, -- 打ち上げ中：Galactic Emergence (Epic Sci-Fi Space EDM)
	fizz = { id = "", volume = 0.45 }, -- シュワシュワタイム中：お祭りっぽい曲
}

-- BGM の場面が切り替わるときのフェードの秒数
local FADE_SECONDS = 0.8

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

---------------------------------------------------------------------------
-- BGM
---------------------------------------------------------------------------

-- BGM をまとめる SoundGroup。オン・オフはこの音量で切り替える
local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "Music"
musicGroup.Volume = 1
musicGroup.Parent = SoundService

local tracks: { [string]: Sound } = {} -- 曲ID → Sound（同じ曲は1つだけ作る）
local currentMood = ""
local currentTrack: Sound? = nil

--[[
	場面の名前から、実際に流す曲の設定を決める。空の場面は lobby で代用する。
	@param mood 場面の名前（lobby / flight / fizz）
	@return 曲の設定。流せる曲がなければ nil
]]
local function resolveMusic(mood: string): { id: string, volume: number }?
	local info = MUSIC[mood]
	if info and info.id ~= "" then
		return info
	end
	local lobby = MUSIC.lobby
	if lobby.id ~= "" then
		-- 代用するときは、打ち上げ中だけ少し音を大きくして盛り上げる
		return { id = lobby.id, volume = if info then info.volume else lobby.volume }
	end
	return nil
end

--[[
	曲IDから、ループ再生用の Sound を用意する（1回作ったら使い回す）。
	@param id 曲のID
	@return Sound
]]
local function trackFor(id: string): Sound
	local sound = tracks[id]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "Bgm"
		sound.SoundId = id
		sound.Looped = true
		sound.Volume = 0
		sound.SoundGroup = musicGroup
		sound.Parent = SoundService
		tracks[id] = sound
	end
	return sound
end

--[[
	BGM の場面を切り替える。前の曲はフェードアウト、次の曲はフェードインする。
	同じ曲のまま場面だけ変わったときは、音量だけを動かす（曲は頭に戻らない）。
	@param mood 場面の名前（lobby / flight / fizz）
]]
function Sounds.setMood(mood: string)
	if mood == currentMood then
		return
	end
	currentMood = mood
	local info = resolveMusic(mood)
	local nextTrack = if info then trackFor(info.id) else nil
	local fade = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Sine)

	if currentTrack and currentTrack ~= nextTrack then
		local old = currentTrack
		local tween = TweenService:Create(old, fade, { Volume = 0 })
		tween.Completed:Once(function()
			-- フェード中にまたこの曲へ戻ってきたときは止めない
			if old ~= currentTrack then
				old:Pause()
			end
		end)
		tween:Play()
	end
	if nextTrack and info then
		if nextTrack ~= currentTrack then
			if mood == "flight" then
				-- 打ち上げの曲は毎回頭から（いちばん盛り上がるところを聞かせる）
				nextTrack.TimePosition = 0
			end
			if not nextTrack.IsPlaying then
				nextTrack:Resume()
				if not nextTrack.IsPlaying then
					nextTrack:Play()
				end
			end
		end
		-- 打ち上げで速くなった曲も、ここで元の速さに戻す
		TweenService:Create(nextTrack, fade, { Volume = info.volume, PlaybackSpeed = 1 }):Play()
	end
	currentTrack = nextTrack
end

--[[
	打ち上げ中の盛り上がり度を伝える。高く飛ぶほど曲を少し速く・高くする。
	@param value 0〜1（0 = 打ち上げ直後、1 = いちばん上）
]]
function Sounds.setIntensity(value: number)
	if currentTrack and currentMood == "flight" then
		currentTrack.PlaybackSpeed = 1 + 0.08 * math.clamp(value, 0, 1)
	end
end

--[[
	BGM のオン・オフを切り替える。効果音はそのまま鳴る。
	@param on true で流す
]]
function Sounds.setMusicEnabled(on: boolean)
	TweenService:Create(musicGroup, TweenInfo.new(0.3), { Volume = if on then 1 else 0 }):Play()
end

--[[
	BGM を流し始める（広場の曲から）。曲IDが全部空なら何もしない。
]]
function Sounds.startMusic()
	Sounds.setMood("lobby")
end

--[[
	効果音と BGM を全部先に読み込んでおく（最初の1回目から遅れずに鳴らすため）。
	読み込めなかった音は、出力（Output）に「[効果音] 読み込めない」と赤字で出す。
	IDの間違いや、作者の設定でこのゲームでは使えない音を見つけるのに使う。
]]
function Sounds.preload()
	task.spawn(function()
		local list: { Instance } = {}
		local names: { [string]: string } = {}
		for name, info in SOUND_IDS do
			local sound = get(name)
			if sound then
				table.insert(list, sound)
				names[info.id] = name
			end
		end
		for name, info in MUSIC do
			if info.id ~= "" then
				table.insert(list, trackFor(info.id))
				names[info.id] = "BGM " .. name
			end
		end
		local failed = 0
		ContentProvider:PreloadAsync(list, function(assetId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				failed += 1
				warn(string.format("[効果音] 読み込めない: %s (%s) %s", names[assetId] or "?", assetId, tostring(status)))
			end
		end)
		print(string.format("[効果音] 読み込みチェック完了：%d個中 %d個が読み込めませんでした", #list, failed))
	end)
end

return Sounds
