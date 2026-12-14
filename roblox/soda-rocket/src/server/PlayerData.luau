--!strict
-- プレイヤーデータの読み込み・保存と、画面（属性・leaderstats）への反映を担当するモジュール。
-- データの中身を変えたあとは必ず PlayerData.sync を呼び、表示を最新にする。

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Format = require(ReplicatedStorage.Shared.Format)
local Remotes = ReplicatedStorage.Remotes

local STORE_NAME = "SodaRocket_v1"
local AUTOSAVE_SECONDS = 300
local RETRIES = 3
local BEST_STAT = "最高到達"
local COINS_STAT = "コイン"

local PlayerData = {}

local store: DataStore? = nil
local cache: { [Player]: Rules.Data } = {}
local loadFailed: { [Player]: boolean } = {}

--[[
	DataStore を用意する。Studio で API が無効なときは保存なしで動かす（テスト用）。
	@return DataStore。使えなければ nil
]]
local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		return result
	end
	warn("[PlayerData] DataStore が使えません。保存なしで動かします:", result)
	return nil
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
	データの中身を、プレイヤーの属性・leaderstats・冷蔵庫の一覧に反映する。
	クライアントの画面はこれを見て表示を更新する。
	@param player プレイヤー
]]
function PlayerData.sync(player: Player)
	local data = cache[player]
	if not data then
		return
	end
	local cps = Rules.coinsPerSecond(data)
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("Cps", cps)
	player:SetAttribute("BestHeight", data.bestHeight)
	player:SetAttribute("PowerLevel", data.powerLevel)
	player:SetAttribute("Bottle", data.bottle)
	player:SetAttribute("Flavor", data.flavor)
	player:SetAttribute("BoostLevel", data.boostLevel)
	player:SetAttribute("Slots", data.slots)
	player:SetAttribute("PetCount", #data.pets)

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local best = stats:FindFirstChild(BEST_STAT) :: StringValue?
		local coins = stats:FindFirstChild(COINS_STAT) :: StringValue?
		if best then
			best.Value = Format.height(data.bestHeight)
		end
		if coins then
			coins.Value = Format.number(data.coins)
		end
	end
end

--[[
	冷蔵庫の中身をクライアントへ送る。アワっこが増えたときだけ呼ぶ（毎秒は送らない）。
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
	local coins = Instance.new("StringValue")
	coins.Name = COINS_STAT
	coins.Parent = stats
	stats.Parent = player
end

--[[
	参加したプレイヤーのデータを読み込み、おかえりボーナスを渡す。
	@param player プレイヤー
]]
local function load(player: Player)
	local ds = getStore()
	local saved = nil
	if ds then
		local ok, result = retry(function()
			return ds:GetAsync("u_" .. player.UserId)
		end)
		if not ok then
			-- 読めないまま始めると、空のデータで上書き保存してしまう。保存を止めて知らせる。
			loadFailed[player] = true
			warn("[PlayerData] 読み込みに失敗:", result)
			player:Kick("データを読み込めませんでした。少し待ってから、もう一度入ってください。")
			return
		end
		saved = result
	end
	if not player.Parent then
		return -- 読み込み中に抜けた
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
end

--[[
	プレイヤーのデータを保存する。
	@param player プレイヤー
]]
local function save(player: Player)
	local data = cache[player]
	local ds = getStore()
	if not data or not ds or loadFailed[player] then
		return
	end
	data.lastSeen = os.time()
	local ok, err = retry(function()
		ds:SetAsync("u_" .. player.UserId, data)
		return true
	end)
	if not ok then
		warn("[PlayerData] 保存に失敗:", err)
	end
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
		save(player)
		cache[player] = nil
		loadFailed[player] = nil
	end)

	game:BindToClose(function()
		local threads = {}
		for _, player in Players:GetPlayers() do
			table.insert(threads, task.spawn(save, player))
		end
		-- 保存が終わるまで少し待つ（BindToClose は最大30秒まで待ってくれる）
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
				task.spawn(save, player)
			end
		end
	end)
end

return PlayerData
