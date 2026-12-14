--!strict
-- プレイヤーデータの読み込み・保存と、画面（属性・leaderstats）への反映を担当するモジュール。
-- 同じアカウントで2つのサーバーに入っても上書きしないよう、DataLock の「使用中ロック」を使って保存する。
-- データの中身を変えたあとは必ず PlayerData.sync を呼び、表示を最新にする。

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataLock = require(ReplicatedStorage.Shared.DataLock)
local Format = require(ReplicatedStorage.Shared.Format)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Remotes = ReplicatedStorage.Remotes

local STORE_NAME = "SodaRocket_v1"
local AUTOSAVE_SECONDS = 300
local RETRIES = 3
local LOCK_WAIT_TRIES = 6 -- ほかのサーバーがロックを外すのを待つ回数
local LOCK_WAIT_SECONDS = 5
local BEST_STAT = "最高到達"
local COINS_STAT = "コイン"
local REBIRTH_STAT = "転生"

local PlayerData = {}

-- 読み込みが終わったときに (player, data) で発火する。課金の確認や、連れ歩くアワっこの表示に使う。
PlayerData.loaded = Instance.new("BindableEvent")
-- 冷蔵庫の中身が変わったときに (player) で発火する。
PlayerData.fridgeChanged = Instance.new("BindableEvent")

local store: DataStore? = nil
local storeChecked = false
local cache: { [Player]: Rules.Data } = {}
local canSave: { [Player]: boolean } = {}

--[[
	サーバーID。Studio のテストでは JobId が空なので、代わりの文字を使う。
	@return サーバーID
]]
local function serverId(): string
	return if game.JobId ~= "" then game.JobId else "studio"
end

--[[
	DataStore を用意する。Studio で API が無効なときは保存なしで動かす（テスト用）。
	@return DataStore。使えなければ nil
]]
local function getStore(): DataStore?
	if storeChecked then
		return store
	end
	storeChecked = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStore が使えません。保存なしで動かします:", result)
	end
	return store
end

--[[
	失敗したら少し待って数回やり直す。DataStore の一時的なエラーに備える。
	@param fn 実行する関数
	@return 成功したか、結果またはエラー
]]
local function retry(fn: () -> any): (boolean, any)
	local ok, result = false, nil
	for attempt = 1, RETRIES do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		task.wait(attempt)
	end
	return false, result
end

--[[
	プレイヤーのデータを返す。読み込みがまだなら nil。
	@param player プレイヤー
	@return データ
]]
function PlayerData.get(player: Player): Rules.Data?
	return cache[player]
end

--[[
	データの中身を、プレイヤーの属性・leaderstats に反映する。
	クライアントの画面はこれを見て表示を更新する。
	@param player プレイヤー
]]
function PlayerData.sync(player: Player)
	local data = cache[player]
	if not data then
		return
	end
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("Cps", Rules.coinsPerSecond(data))
	player:SetAttribute("BestHeight", data.bestHeight)
	player:SetAttribute("RunBest", data.runBest)
	player:SetAttribute("PowerLevel", data.powerLevel)
	player:SetAttribute("Bottle", data.bottle)
	player:SetAttribute("Flavor", data.flavor)
	player:SetAttribute("BoostLevel", data.boostLevel)
	player:SetAttribute("Slots", data.slots)
	player:SetAttribute("TotalSlots", Rules.totalSlots(data))
	player:SetAttribute("PetCount", #data.pets)
	player:SetAttribute("Rebirths", data.rebirths)
	player:SetAttribute("Crowns", data.crowns)
	for _, upgrade in Config.CrownUpgrades do
		player:SetAttribute("Crown_" .. upgrade.id, data.crownLevels[upgrade.id] or 0)
	end
	player:SetAttribute("BustGuards", data.bustGuards)
	player:SetAttribute("Luck2Until", data.luck2Until)
	player:SetAttribute("Luck5Until", data.luck5Until)
	player:SetAttribute("StarterBought", data.starterBought)
	for _, pass in Config.GamePasses do
		player:SetAttribute("Pass_" .. pass.key, data.passes[pass.key] == true)
	end

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local best = stats:FindFirstChild(BEST_STAT) :: StringValue?
		local coins = stats:FindFirstChild(COINS_STAT) :: StringValue?
		local rebirths = stats:FindFirstChild(REBIRTH_STAT) :: IntValue?
		if best then
			best.Value = Format.height(data.bestHeight)
		end
		if coins then
			coins.Value = Format.number(data.coins)
		end
		if rebirths then
			rebirths.Value = data.rebirths
		end
	end
end

--[[
	冷蔵庫の中身をクライアントへ送る。アワっこや枠が変わったときだけ呼ぶ（毎秒は送らない）。
	@param player プレイヤー
]]
function PlayerData.sendFridge(player: Player)
	local data = cache[player]
	if not data then
		return
	end
	local list = {}
	for _, pet in Rules.fridge(data) do
		table.insert(list, {
			name = Rules.petName(pet),
			rarity = pet.rarity,
			cps = Rules.petCps(pet),
		})
	end
	Remotes.FridgeUpdated:FireClient(player, list)
	PlayerData.fridgeChanged:Fire(player)
end

--[[
	leaderstats（プレイヤー一覧に出る数字）を作る。
	@param player プレイヤー
]]
local function createLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local best = Instance.new("StringValue")
	best.Name = BEST_STAT
	best.Parent = stats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = REBIRTH_STAT
	rebirths.Parent = stats
	local coins = Instance.new("StringValue")
	coins.Name = COINS_STAT
	coins.Parent = stats
	stats.Parent = player
end

--[[
	ロックを取りながらデータを読む。ほかのサーバーが使用中なら、外れるまで少し待つ。
	@param ds DataStore
	@param key 保存キー
	@return 結果（"ok" / "locked" / "error"）と、読めたデータ
]]
local function acquire(ds: DataStore, key: string): (string, any)
	for _ = 1, LOCK_WAIT_TRIES do
		local acquired = nil
		local ok, err = retry(function()
			ds:UpdateAsync(key, function(stored)
				local record = DataLock.acquire(stored, serverId(), os.time())
				acquired = record
				return record -- nil を返すと書き込みは取り消される
			end)
			return true
		end)
		if not ok then
			warn("[PlayerData] 読み込みに失敗:", err)
			return "error", nil
		end
		if acquired then
			return "ok", (acquired :: any).data
		end
		task.wait(LOCK_WAIT_SECONDS)
	end
	return "locked", nil
end

--[[
	参加したプレイヤーのデータを読み込み、おかえりボーナスを渡す。
	@param player プレイヤー
]]
local function load(player: Player)
	local ds = getStore()
	local saved = nil
	if ds then
		local result, data = acquire(ds, "u_" .. player.UserId)
		if result == "locked" then
			player:Kick("ほかの場所でプレイ中です。そちらを終了してから、もう一度入ってください。")
			return
		elseif result == "error" then
			-- 読めないまま始めると、空のデータで上書き保存してしまう。保存を止めて知らせる。
			player:Kick("データを読み込めませんでした。少し待ってから、もう一度入ってください。")
			return
		end
		saved = data
		if not player.Parent then
			-- 読み込み中に抜けた。取ったロックをすぐ外さないと、15分間ほかのサーバーに入れなくなる
			pcall(function()
				ds:UpdateAsync("u_" .. player.UserId, function(stored)
					return DataLock.write(stored, serverId(), saved, os.time(), true)
				end)
			end)
			return
		end
		canSave[player] = true
	end
	if not player.Parent then
		return
	end

	local data = Rules.normalize(saved)
	cache[player] = data
	createLeaderstats(player)

	local bonus, seconds = Rules.offlineBonus(data, os.time())
	if bonus > 0 then
		data.coins += bonus
		local minutes = math.floor(seconds / 60)
		Remotes.Notify:FireClient(player, string.format("おかえり！ %d分のあいだに %s コイン たまっていたよ", minutes, Format.number(bonus)))
	end
	PlayerData.sync(player)
	PlayerData.sendFridge(player)
	player:SetAttribute("Loaded", true)
	PlayerData.loaded:Fire(player, data)
end

--[[
	プレイヤーのデータを保存する。自分のロックが無くなっていたら書かずにプレイヤーを外す。
	@param player プレイヤー
	@param release true ならロックを外す（退出時）
	@return 保存できたら true
]]
local function save(player: Player, release: boolean): boolean
	local data = cache[player]
	local ds = getStore()
	if not data then
		return false
	end
	if not ds then
		return RunService:IsStudio() -- 保存なしで動かしている Studio のテストでは、成功扱いにする
	end
	if not canSave[player] then
		return false
	end
	data.lastSeen = os.time()
	local written = false
	local ok, err = retry(function()
		ds:UpdateAsync("u_" .. player.UserId, function(stored)
			local record = DataLock.write(stored, serverId(), data, os.time(), release)
			written = record ~= nil
			return record
		end)
		return true
	end)
	if not ok then
		warn("[PlayerData] 保存に失敗:", err)
		return false
	end
	if not written then
		-- ほかのサーバーにロックを奪われた。これ以上このサーバーでは保存しない
		canSave[player] = false
		warn("[PlayerData] ロックが無くなったので保存しません:", player.UserId)
		if player.Parent then
			player:Kick("ほかの場所でプレイが始まったため、こちらを終了しました。")
		end
		return false
	end
	return true
end

--[[
	今すぐ保存する。Robux の購入を受け取ったときなど、確実に残したいときに使う。
	@param player プレイヤー
	@return 保存できたら true
]]
function PlayerData.saveNow(player: Player): boolean
	return save(player, false)
end

--[[
	参加・退出・サーバー終了・自動保存のイベントをつなぐ。サーバー起動時に1回だけ呼ぶ。
]]
function PlayerData.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player, true)
		cache[player] = nil
		canSave[player] = nil
	end)

	game:BindToClose(function()
		local threads = {}
		for _, player in Players:GetPlayers() do
			table.insert(threads, task.spawn(save, player, true))
		end
		-- 保存が終わるまで待つ（BindToClose は最大30秒まで待ってくれる）
		local deadline = os.clock() + 25
		while os.clock() < deadline do
			local running = false
			for _, thread in threads do
				if coroutine.status(thread) ~= "dead" then
					running = true
				end
			end
			if not running then
				break
			end
			task.wait(0.5)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player, false)
			end
		end
	end)
end

return PlayerData
