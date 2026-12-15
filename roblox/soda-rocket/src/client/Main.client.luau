--!strict
-- クライアントの入口。入力（長押し・泡タップ・購入）を受け取り、演出と表示を担当する。
-- 勝ち負けに関わる計算はしない。サーバーから届いた結果を見せるだけにする。

local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

-- クライアントでは、ほかのスクリプトや共有フォルダがまだ届いていないことがあるので、必ず WaitForChild で待ってから使う
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local Rules = require(Shared:WaitForChild("Rules"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local SoundTester = require(script.Parent:WaitForChild("SoundTester"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Effects = require(script.Parent:WaitForChild("Effects"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
for _, name in {
	"ShakeStart",
	"ShakeRelease",
	"Boost",
	"Launched",
	"Landed",
	"FridgeUpdated",
	"Notify",
	"BuyUpgrade",
	"SetAuto",
	"Rebirth",
	"BuyCrown",
} do
	Remotes:WaitForChild(name)
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local refs = Ui.build()
Effects.init()

local GOLD = Color3.fromRGB(255, 215, 60)
local SODA = Color3.fromRGB(70, 170, 255)
local DANGER = Color3.fromRGB(255, 140, 90)
local lastTick = 0 -- 振っている間の「カチカチ」音を最後に鳴らした時刻
local lastCoins: number? = nil -- コインが増えた分を「+16」と浮かべるための、前回のコイン

-- 状態
local holding = false
local startedAt = 0
local flying = false
local cameraConnection: RBXScriptConnection? = nil
local autoStartedAt: number? = nil

-- 空の色を戻すための元の値
local baseClockTime = Lighting.ClockTime
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "AreaTint"
tint.Parent = Lighting

---------------------------------------------------------------------------
-- 表示の更新
---------------------------------------------------------------------------

--[[
	上の数字（コイン・毎秒コイン・最高到達）を属性から読み直して表示する。
]]
local function refreshStats()
	local coins = player:GetAttribute("Coins") :: number? or 0
	-- 増えたぶんを「+16」のように浮かび上がらせて、お金が入ってくる気持ちよさを見せる
	if lastCoins and coins > lastCoins then
		Effects.floatText("+" .. Format.number(coins - lastCoins), Color3.fromRGB(120, 230, 120), refs.coins)
	end
	lastCoins = coins
	refs.coins.Text = "コイン " .. Format.number(coins)
	refs.cps.Text = "+" .. Format.number(player:GetAttribute("Cps") :: number? or 0) .. " / 秒"
	refs.best.Text = "最高 " .. Format.height(player:GetAttribute("BestHeight") :: number? or 0)
end

--[[
	今のデータの形を、属性から組み立てる（ショップの価格計算に使う。表示専用）。
	@return 価格計算に必要な項目だけを持つデータ
]]
local function dataFromAttributes(): Rules.Data
	local data = Rules.newData()
	data.coins = player:GetAttribute("Coins") :: number? or 0
	data.powerLevel = player:GetAttribute("PowerLevel") :: number? or 0
	data.bottle = player:GetAttribute("Bottle") :: number? or 1
	data.flavor = player:GetAttribute("Flavor") :: number? or 1
	data.boostLevel = player:GetAttribute("BoostLevel") :: number? or 1
	data.slots = player:GetAttribute("Slots") :: number? or Config.StartSlots
	return data
end

--[[
	ショップの各行（今の強さ・次の価格・買えるかどうか）を更新する。
]]
local function refreshShop()
	local data = dataFromAttributes()
	local infos = {
		power = string.format("Lv %d  振る力 %s", data.powerLevel, Format.number(Config.power(data.powerLevel))),
		bottle = string.format("%s ×%s", Config.Bottles[data.bottle].name, tostring(Config.Bottles[data.bottle].mult)),
		flavor = string.format("%s 運×%s", Config.Flavors[data.flavor].name, tostring(Config.Flavors[data.flavor].luck)),
		boost = string.format("%d回 / 1回の飛行", data.boostLevel),
		slot = string.format("%d枠", data.slots),
	}
	for kind, row in refs.shopRows do
		row.info.Text = infos[kind] or ""
		local cost = Rules.upgradeCost(data, kind)
		if cost == nil then
			row.buy.Text = "最大"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		else
			row.buy.Text = Format.number(cost)
			row.buy.BackgroundColor3 = if data.coins >= cost then Color3.fromRGB(80, 190, 110) else Color3.fromRGB(190, 120, 120)
		end
	end
end

--[[
	冷蔵庫の一覧を描き直す。
	@param list サーバーから届いた冷蔵庫の中身（強い順）
]]
local function renderFridge(list: { { name: string, rarity: number, cps: number } })
	for _, child in refs.fridgeList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, pet in list do
		local rarity = Config.Rarities[pet.rarity]
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -8, 0, 40)
		row.BackgroundColor3 = rarity.color
		row.BackgroundTransparency = 0.55
		row.Parent = refs.fridgeList
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = row
		Ui.label({ Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -12, 0, 20), Text = pet.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		Ui.label({ Position = UDim2.fromOffset(6, 22), Size = UDim2.new(1, -12, 0, 16), Text = rarity.name .. "  +" .. Format.number(pet.cps) .. "/秒", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(70, 80, 100), Parent = row })
	end
	local slots = player:GetAttribute("TotalSlots") :: number? or Config.StartSlots
	refs.fridgeTitle.Text = string.format("冷蔵庫 %d/%d", #list, slots)
end

--[[
	フィズタイムの表示を、workspace の属性に合わせて出したり消したりする。
]]
local function refreshFizz()
	refs.fizzBanner.Visible = workspace:GetAttribute("FizzTime") == true
	-- 打ち上げ中は打ち上げの曲のまま。着地したときに場面の曲へ戻す
	if not flying then
		Sounds.setMood(if workspace:GetAttribute("FizzTime") == true then "fizz" else "lobby")
	end
end

--[[
	属性から数字を読む（無ければ fallback）。
	@param name 属性の名前
	@param fallback 無いときの値
	@return 数字
]]
local function attr(name: string, fallback: number): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

--[[
	転生パネル（条件・必要コイン・王冠ショップ）を更新する。
]]
local function refreshRebirth()
	local rebirths = attr("Rebirths", 0)
	local crowns = attr("Crowns", 0)
	local cost = Config.rebirthCost(rebirths)
	local need = Config.Layers[Config.RebirthLayer]
	local reached = attr("RunBest", 0) >= need.height
	local enough = attr("Coins", 0) >= cost
	local bonus = math.floor(Config.RebirthCoinBonus * rebirths * 100)
	refs.rebirthInfo.Text = string.format(
		"転生 %d回（コイン +%d%%）  王冠 %d個\n条件：%s に届く %s\n必要：%s コイン %s\nコインと腕トレ・ボトル・フレーバーは最初に戻る。アワっこと冷蔵庫の枠は残る。",
		rebirths,
		bonus,
		crowns,
		need.name,
		if reached then "✓" else "✗",
		Format.number(cost),
		if enough then "✓" else "✗"
	)
	refs.rebirthButton.BackgroundColor3 = if reached and enough then Color3.fromRGB(170, 110, 230) else Color3.fromRGB(170, 170, 170)

	for _, upgrade in Config.CrownUpgrades do
		local row = refs.crownRows[upgrade.id]
		local level = attr("Crown_" .. upgrade.id, 0)
		row.info.Text = string.format("%s +%d%%  (Lv %d)", upgrade.name, math.floor(level * upgrade.per * 100 + 0.5), level)
		if level >= upgrade.max then
			row.buy.Text = "最大"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		else
			local price = Config.crownCost(level)
			row.buy.Text = "王冠 " .. price
			row.buy.BackgroundColor3 = if crowns >= price then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(190, 120, 120)
		end
	end
end

--[[
	Robux ショップの各ボタンを更新する（持っているパス・購入済みのスターターパック・準備中の商品）。
]]
local function refreshStore()
	for key, row in refs.storeRows do
		local list = if row.kind == "pass" then Config.GamePasses else Config.Products
		local offer = Config.findOffer(list, key)
		if not offer then
			continue
		end
		if row.kind == "pass" and player:GetAttribute("Pass_" .. key) == true then
			row.buy.Text = "持ってる"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		elseif key == "starter" and player:GetAttribute("StarterBought") == true then
			row.buy.Text = "購入済み"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		elseif offer.random and player:GetAttribute("PaidRandomRestricted") ~= false then
			-- 運に関わる有料アイテムが制限されている国（または確認中）では売らない
			row.buy.Text = "販売なし"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		elseif offer.id == 0 then
			row.buy.Text = "準備中"
			row.buy.BackgroundColor3 = Color3.fromRGB(170, 170, 170)
		else
			row.buy.Text = "R$ " .. offer.price
			row.buy.BackgroundColor3 = Color3.fromRGB(80, 190, 110)
		end
	end
	refs.autoButton.Visible = player:GetAttribute("Pass_autoShake") == true
	local auto = player:GetAttribute("AutoShake") == true
	refs.autoButton.Text = if auto then "オート ON" else "オート OFF"
	refs.autoButton.BackgroundColor3 = if auto then Color3.fromRGB(80, 190, 110) else Color3.fromRGB(150, 150, 150)
end

--[[
	アワっこが出る確率（今の運）を、ショップのいちばん上に表示する。
	運に関わる商品を売るときは、プレイヤーが確率を確かめられるようにしておく。
	エリアは「これまでの最高到達」のエリアで計算する（実際の確率は着地したエリアで決まる）。
]]
local function refreshOdds()
	local data = dataFromAttributes()
	for _, pass in Config.GamePasses do
		data.passes[pass.key] = player:GetAttribute("Pass_" .. pass.key) == true
	end
	for _, upgrade in Config.CrownUpgrades do
		data.crownLevels[upgrade.id] = attr("Crown_" .. upgrade.id, 0)
	end
	data.luck2Until = attr("Luck2Until", 0)
	data.luck5Until = attr("Luck5Until", 0)
	local layerIndex = Rules.layerFor(attr("BestHeight", 0))
	local luck = Rules.luck(data, layerIndex, os.time())
	local lines = { string.format("アワっこが出る確率（%s・運×%.2f）", Config.Layers[layerIndex].name, luck) }
	for i, chance in Rules.rarityOdds(luck) do
		local percent = chance * 100
		local text = if percent >= 1 then string.format("%.1f%%", percent) else string.format("%.3f%%", percent)
		table.insert(lines, Config.Rarities[i].name .. "  " .. text)
	end
	local mutations = {}
	for _, mutation in Config.Mutations do
		table.insert(mutations, string.format("%s %s%%", mutation.name, tostring(mutation.chance * 100)))
	end
	table.insert(lines, "変異: " .. table.concat(mutations, " / ") .. "（フィズタイム中は2倍）")
	refs.oddsLabel.Text = table.concat(lines, "\n")
end

--[[
	秒を「12:34」の形にする。
	@param seconds 秒
	@return 文字
]]
local function mmss(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

--[[
	ブーストと暴発ガードの残りを、ゲージの上に表示する。
]]
local function refreshStatus()
	local now = os.time()
	local parts = {}
	local luck5 = attr("Luck5Until", 0) - now
	local luck2 = attr("Luck2Until", 0) - now
	if luck5 > 0 then
		table.insert(parts, "運×5 " .. mmss(luck5))
	elseif luck2 > 0 then
		table.insert(parts, "運×2 " .. mmss(luck2))
	end
	local guards = attr("BustGuards", 0)
	if guards > 0 then
		table.insert(parts, "暴発ガード あと" .. guards .. "回")
	end
	refs.status.Text = table.concat(parts, "   ")
end

--[[
	左のパネルを1つだけ開く。同じタブをもう一度押すと閉じる。
	@param target 開くパネル
]]
local function openPanel(target: GuiObject)
	local wasOpen = target.Visible
	refs.shopPanel.Visible = false
	refs.rebirthPanel.Visible = false
	refs.storePanel.Visible = false
	target.Visible = not wasOpen
end

---------------------------------------------------------------------------
-- 空の演出
---------------------------------------------------------------------------

--[[
	到達したエリアに合わせて空の時間帯と色味を変える。
	@param index エリア番号
]]
local function applyArea(index: number)
	local layer = Config.Layers[index]
	TweenService:Create(Lighting, TweenInfo.new(0.6), { ClockTime = layer.clockTime }):Play()
	TweenService:Create(tint, TweenInfo.new(0.6), { TintColor = layer.tint }):Play()
end

--[[
	空を地上の状態に戻す。
]]
local function resetSky()
	TweenService:Create(Lighting, TweenInfo.new(1), { ClockTime = baseClockTime }):Play()
	TweenService:Create(tint, TweenInfo.new(1), { TintColor = Color3.new(1, 1, 1) }):Play()
end

---------------------------------------------------------------------------
-- 追いシュワの泡
---------------------------------------------------------------------------

--[[
	画面のどこかに泡を出す。タップしたらサーバーに知らせる。少しすると消える。
	@param onTap タップされたときに呼ぶ関数
]]
local function spawnBubble(onTap: () -> ())
	local bubble = Ui.button({
		Name = "Bubble",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.25 + math.random() * 0.5, 0.3 + math.random() * 0.35),
		Size = UDim2.fromOffset(92, 92),
		Text = "シュワ!",
		BackgroundColor3 = Color3.fromRGB(140, 220, 255),
		ZIndex = 5,
		Parent = refs.bubbleLayer,
	})
	local corner = bubble:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(1, 0) -- まんまるにする
	end
	local used = false
	bubble.Activated:Connect(function()
		if used then
			return
		end
		used = true
		onTap()
		bubble.Text = "+15%"
		TweenService:Create(bubble, TweenInfo.new(0.3), { BackgroundTransparency = 1, TextTransparency = 1, Size = UDim2.fromOffset(140, 140) }):Play()
		task.delay(0.3, function()
			bubble:Destroy()
		end)
	end)
	task.delay(0.9, function()
		if not used and bubble.Parent then
			bubble:Destroy()
		end
	end)
end

---------------------------------------------------------------------------
-- 打ち上げ
---------------------------------------------------------------------------

--[[
	カメラをボトルに追従させる。
	@param bottle 追いかける Part（無ければ何もしない）
]]
local function followBottle(bottle: BasePart?)
	if not bottle then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	cameraConnection = RunService.RenderStepped:Connect(function()
		if not bottle.Parent then
			return
		end
		local target = bottle.Position
		camera.CFrame = CFrame.lookAt(target + Vector3.new(18, -10, 18), target + Vector3.new(0, 4, 0)) + Effects.shakeOffset()
	end)
end

--[[
	カメラをいつものキャラクター追従に戻す。
]]
local function releaseCamera()
	if cameraConnection then
		cameraConnection:Disconnect()
		cameraConnection = nil
	end
	camera.CameraType = Enum.CameraType.Custom
end

--[[
	打ち上げ中の演出をする。高さの数字は「最初ゆっくり、最後に一気に」増やす（対数で補間）。
	@param info サーバーからの発射情報
]]
local function playFlight(info: { base: number, busted: boolean, perfect: boolean, maxBoosts: number, bottle: BasePart? })
	flying = true
	refs.shakeButton.Text = "飛んでる！"
	refs.shakeButton.AutoButtonColor = false
	refs.altitude.Visible = true
	refs.areaBanner.Visible = false
	Sounds.play("launch")
	Sounds.setMood("flight")
	Effects.speedLines(true)
	Effects.fovKick(18)
	local bottlePos = if info.bottle then info.bottle.Position else nil
	if info.busted then
		Sounds.play("bust")
		Effects.banner("ブシャッ!! 暴発!", DANGER)
		Effects.flash(DANGER, 0.45)
		Effects.shake(1.4, 0.6)
		if bottlePos then
			Effects.burstAt(bottlePos, DANGER, 90)
		end
	elseif info.perfect then
		Sounds.play("perfect")
		Effects.banner("シュワ最高!!", GOLD)
		Effects.flash(Color3.new(1, 1, 1), 0.6)
		Effects.shake(0.9, 0.5)
		if bottlePos then
			Effects.burstAt(bottlePos, Color3.fromRGB(150, 220, 255), 80)
		end
	else
		Effects.banner("発射!!", Color3.fromRGB(120, 210, 255))
		Effects.shake(0.5, 0.35)
	end
	followBottle(info.bottle)

	local boosts = 0
	local function onTap()
		boosts += 1
		Sounds.play("boost", 1 + boosts * 0.1)
		Effects.fovKick(10)
		Effects.shake(0.35, 0.25)
		Remotes.Boost:FireServer()
	end
	-- 泡は飛行時間の中に均等に出す
	for i = 1, info.maxBoosts do
		task.delay(Config.FlightTime * i / (info.maxBoosts + 1) - 0.3, spawnBubble, onTap)
	end

	local started = os.clock()
	local currentArea = 1
	while flying do
		local t = math.clamp((os.clock() - started) / Config.FlightTime, 0, 1)
		local target = info.base * (1 + Config.BoostBonus * boosts)
		local shown = math.max(target, 1) ^ t
		refs.altitude.Text = Format.height(shown)
		Sounds.setIntensity(t)
		local area = Rules.layerFor(shown)
		if area > currentArea then
			currentArea = area
			applyArea(area)
			Sounds.play("area")
			-- エリアに入るたびに、でっかいテロップと、そのエリアの景色を目の前に飛ばす
			Effects.banner(Config.Layers[area].name .. " 到達!", Config.Layers[area].tint, "sub", 1)
			Effects.flash(Config.Layers[area].tint, 0.25)
			Effects.skyProps(area, if info.bottle and info.bottle.Parent then info.bottle.Position else camera.CFrame.Position)
		end
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

--[[
	着地の結果カードを出す。
	@param result サーバーからの着地情報
]]
local function showResult(result: { [string]: any })
	local card = refs.resultCard
	for _, child in card:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- 一番レアな子の色をカードの色にする（ダブル発射なら2匹）
	local pets = result.pets :: { { name: string, rarity: number, mutation: number, cps: number } }
	local best = pets[1]
	for _, pet in pets do
		if pet.rarity > best.rarity then
			best = pet
		end
	end
	card.BackgroundColor3 = Config.Rarities[best.rarity].color
	Ui.label({ Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 30), Text = Format.height(result.height) .. "  " .. Config.Layers[result.layer :: number].name, ZIndex = 7, Parent = card })
	local nameHeight = if #pets > 1 then 30 else 56
	for i, pet in pets do
		local rarity = Config.Rarities[pet.rarity]
		local y = 46 + (i - 1) * (nameHeight + 26)
		Ui.label({ Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, nameHeight), Text = pet.name, ZIndex = 7, Parent = card })
		Ui.label({ Position = UDim2.fromOffset(12, y + nameHeight), Size = UDim2.new(1, -24, 0, 22), Text = rarity.name .. "  +" .. Format.number(pet.cps) .. "/秒", ZIndex = 7, Parent = card })
	end
	if best.rarity >= 4 then
		Sounds.play("rare")
	end
	-- レア度が高いほど派手にする（光の粒 → 紙吹雪 → テロップと光の柱 → フラッシュ）
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rarityColor = Config.Rarities[best.rarity].color
	if root then
		Effects.burstAt(root.Position, rarityColor, 30 + best.rarity * 15)
	end
	if best.rarity >= 3 then
		Effects.confetti(15 + best.rarity * 15)
	end
	if best.rarity >= 4 then
		Effects.banner(Config.Rarities[best.rarity].name .. " 出現!!", rarityColor, "main", 1.6)
		Effects.shake(0.6 + (best.rarity - 4) * 0.4, 0.5)
		if root then
			Effects.beam(root.Position, rarityColor)
		end
	end
	if best.rarity >= 5 then
		Effects.flash(rarityColor, 0.5)
	end
	-- 2つ目のテロップは、いちばん大事なものを1つだけ出す（カンパイ > 変異 > 最高記録）
	local mutated = nil
	for _, pet in pets do
		if pet.mutation > 0 then
			mutated = pet
		end
	end
	if result.kanpai > 0 then
		Effects.banner("カンパイ!! ×" .. (result.kanpai + 1) .. "人", Color3.fromRGB(255, 200, 90), "sub", 1.4)
	elseif mutated then
		Effects.banner(Config.Mutations[mutated.mutation].name .. " 変異!!", Color3.fromRGB(255, 240, 150), "sub", 1.4)
	elseif result.record then
		Effects.banner("最高記録!!", Color3.new(1, 1, 1), "sub", 1.2)
	end
	local notes = {}
	if result.record then
		table.insert(notes, "最高記録！")
	end
	if result.boosts > 0 then
		table.insert(notes, "追いシュワ×" .. result.boosts)
	end
	if result.kanpai > 0 then
		table.insert(notes, "カンパイ×" .. (result.kanpai + 1) .. "人")
	end
	if result.sold > 0 then
		table.insert(notes, "いっぱいなので売却 +" .. Format.number(result.sold))
	end
	if result.canRebirth then
		table.insert(notes, "転生できるよ！")
	end
	Ui.label({ Position = UDim2.fromOffset(12, 172), Size = UDim2.new(1, -24, 0, 26), Text = table.concat(notes, "  "), TextColor3 = Color3.fromRGB(70, 60, 30), ZIndex = 7, Parent = card })
	card.Size = UDim2.fromOffset(380, 210)
	card.Visible = true
	Sounds.play("land")
	Ui.pop(card)
	task.delay(2.6, function()
		card.Visible = false
	end)
end

---------------------------------------------------------------------------
-- 入力
---------------------------------------------------------------------------

refs.shakeButton.MouseButton1Down:Connect(function()
	if holding or flying or player:GetAttribute("Loaded") ~= true then
		return
	end
	holding = true
	startedAt = os.clock()
	refs.shakeButton.Text = "ガマン…！"
	Sounds.play("shake")
	Remotes.ShakeStart:FireServer()
end)

-- 指がボタンの外に出ても「離した」を拾えるよう、画面全体の入力を見る
UserInputService.InputEnded:Connect(function(input)
	local kind = input.UserInputType
	if holding and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
		holding = false
		Remotes.ShakeRelease:FireServer(os.clock() - startedAt)
	end
end)

RunService.RenderStepped:Connect(function()
	local p = if holding then math.min((os.clock() - startedAt) / Config.FillTime, 1) else 0
	if not holding and player:GetAttribute("AutoShaking") == true then
		-- オートシェイク中は、サーバーが振っている様子をゲージで見せる
		autoStartedAt = autoStartedAt or os.clock()
		p = math.min((os.clock() - (autoStartedAt :: number)) / Config.FillTime, 1)
	else
		autoStartedAt = nil
	end
	refs.meterFill.Size = UDim2.fromScale(1, p)
	-- 黄色いゾーンに入ったら、ゲージを光らせて「今だ!」を出す
	local inPerfect = p >= Config.PerfectMin and p <= Config.PerfectMax
	refs.meterStroke.Transparency = if inPerfect then 0 else 1
	refs.meterFill.BackgroundColor3 = if inPerfect then GOLD elseif p > Config.DangerStart then DANGER else SODA
	refs.nowLabel.Visible = holding and inPerfect
	if holding then
		-- 振っている間は「カチカチ」がだんだん高くなり、画面も少しずつ揺れる
		if os.clock() - lastTick > 0.12 then
			lastTick = os.clock()
			Sounds.play("shake", 0.8 + p)
		end
		if p > 0.5 then
			Effects.shake(0.05 + p * 0.15, 0.1)
		end
	end
	-- 危ないゾーンに入ったら、ボトルが震えているようにボタンを揺らす
	if holding and p > Config.DangerStart then
		refs.shakeButton.Rotation = math.sin(os.clock() * 60) * 6 * p
	else
		refs.shakeButton.Rotation = 0
	end
	if refs.fizzBanner.Visible then
		local endsAt = workspace:GetAttribute("FizzEndsAt")
		local left = if typeof(endsAt) == "number" then math.max(0, math.floor(endsAt - workspace:GetServerTimeNow())) else 0
		refs.fizzBanner.Text = string.format("ゴールデンフィズタイム 残り %d秒（変異2倍）", left)
	end
end)

refs.shopToggle.Activated:Connect(function()
	openPanel(refs.shopPanel)
end)
refs.rebirthToggle.Activated:Connect(function()
	openPanel(refs.rebirthPanel)
end)
refs.storeToggle.Activated:Connect(function()
	openPanel(refs.storePanel)
end)

-- 転生は2回押しで確定する（うっかり押してリセットされないように）
local rebirthArmedUntil = 0
refs.rebirthButton.Activated:Connect(function()
	if os.clock() > rebirthArmedUntil then
		rebirthArmedUntil = os.clock() + 3
		refs.rebirthButton.Text = "もう一度押すと転生"
		task.delay(3, function()
			refs.rebirthButton.Text = "転生する"
		end)
		return
	end
	rebirthArmedUntil = 0
	refs.rebirthButton.Text = "転生する"
	local ok, reason = Remotes.Rebirth:InvokeServer()
	if ok then
		Sounds.play("rebirth")
		Effects.banner("転生!!", Color3.fromRGB(200, 140, 255), "main", 1.8)
		Effects.flash(Color3.fromRGB(200, 140, 255), 0.6)
		Effects.confetti(120)
		Effects.shake(1, 0.6)
	else
		Ui.toast(refs, reason or "転生できませんでした", Color3.fromRGB(200, 100, 100))
	end
end)

for id, row in refs.crownRows do
	row.buy.Activated:Connect(function()
		Ui.pop(row.buy)
		local ok, reason = Remotes.BuyCrown:InvokeServer(id)
		if ok then
			Sounds.play("buy")
		else
			Ui.toast(refs, reason or "買えませんでした", Color3.fromRGB(200, 100, 100))
		end
	end)
end

for key, row in refs.storeRows do
	row.buy.Activated:Connect(function()
		local list = if row.kind == "pass" then Config.GamePasses else Config.Products
		local offer = Config.findOffer(list, key)
		if not offer then
			return
		end
		if offer.id == 0 then
			Ui.toast(refs, "この商品はまだ準備中です（Config の id を設定してね）", Color3.fromRGB(150, 150, 150))
			return
		end
		if offer.random and player:GetAttribute("PaidRandomRestricted") ~= false then
			Ui.toast(refs, "この商品は、お住まいの地域では販売していません", Color3.fromRGB(150, 150, 150))
			return
		end
		if row.kind == "pass" then
			if player:GetAttribute("Pass_" .. key) ~= true then
				MarketplaceService:PromptGamePassPurchase(player, offer.id)
			end
		elseif not (key == "starter" and player:GetAttribute("StarterBought") == true) then
			MarketplaceService:PromptProductPurchase(player, offer.id)
		end
	end)
end

-- BGM のオン・オフ（効果音は鳴ったまま）
local musicOn = true
refs.musicToggle.Activated:Connect(function()
	musicOn = not musicOn
	Sounds.setMusicEnabled(musicOn)
	refs.musicToggle.Text = if musicOn then "♪ ON" else "♪ OFF"
	refs.musicToggle.BackgroundColor3 = if musicOn then Color3.fromRGB(60, 160, 230) else Color3.fromRGB(150, 150, 150)
end)

refs.autoButton.Activated:Connect(function()
	local on = player:GetAttribute("AutoShake") ~= true
	Remotes.SetAuto:FireServer(on)
end)

for kind, row in refs.shopRows do
	row.buy.Activated:Connect(function()
		Ui.pop(row.buy)
		local ok, reason = Remotes.BuyUpgrade:InvokeServer(kind)
		if ok then
			Sounds.play("buy")
			Effects.floatText("UP!", GOLD, row.buy)
		else
			Ui.toast(refs, reason or "買えませんでした", Color3.fromRGB(200, 100, 100))
		end
	end)
end

---------------------------------------------------------------------------
-- サーバーからの知らせ
---------------------------------------------------------------------------

Remotes.Launched.OnClientEvent:Connect(function(info)
	holding = false
	task.spawn(playFlight, info)
end)

Remotes.Landed.OnClientEvent:Connect(function(result)
	flying = false
	Effects.speedLines(false)
	releaseCamera()
	refs.altitude.Visible = false
	refs.areaBanner.Visible = false
	refs.shakeButton.Text = "長押しで ふる！"
	refs.shakeButton.AutoButtonColor = true
	for _, child in refs.bubbleLayer:GetChildren() do
		child:Destroy()
	end
	showResult(result)
	refreshFizz() -- BGM を広場（またはシュワシュワタイム）の曲に戻す
	task.delay(2.6, resetSky)
end)

Remotes.FridgeUpdated.OnClientEvent:Connect(renderFridge)

Remotes.Notify.OnClientEvent:Connect(function(text: string)
	Ui.toast(refs, text)
end)

for _, name in { "Coins", "Cps", "BestHeight" } do
	player:GetAttributeChangedSignal(name):Connect(refreshStats)
end
for _, name in { "Coins", "PowerLevel", "Bottle", "Flavor", "BoostLevel", "Slots" } do
	player:GetAttributeChangedSignal(name):Connect(refreshShop)
end
for _, name in { "Coins", "Rebirths", "Crowns", "RunBest", "Crown_height", "Crown_luck", "Crown_coin" } do
	player:GetAttributeChangedSignal(name):Connect(refreshRebirth)
end
for _, pass in Config.GamePasses do
	player:GetAttributeChangedSignal("Pass_" .. pass.key):Connect(refreshStore)
end
player:GetAttributeChangedSignal("StarterBought"):Connect(refreshStore)
player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(refreshStore)
player:GetAttributeChangedSignal("AutoShake"):Connect(refreshStore)
workspace:GetAttributeChangedSignal("FizzTime"):Connect(refreshFizz)

-- 運ブーストの残り時間は時間とともに減るので、0.5秒ごとに表示し直す
task.spawn(function()
	while true do
		refreshStatus()
		if refs.storePanel.Visible then
			refreshOdds()
		end
		task.wait(0.5)
	end
end)

-- チャットで VIP の人の名前の前に [VIP] を付ける
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local source = message.TextSource
	if source then
		local speaker = Players:GetPlayerByUserId(source.UserId)
		if speaker and speaker:GetAttribute("Pass_vip") == true then
			props.PrefixText = "<font color='#FFCD46'>[VIP]</font> " .. message.PrefixText
		end
	end
	return props
end

Effects.pulse(refs.shakeButton, 0.05)
refreshStats()
refreshShop()
refreshRebirth()
refreshStore()
Sounds.preload()
SoundTester.init() -- Studio のときだけ「音テスト」ボタンを出す
Sounds.startMusic()
refreshFizz()
Ui.toast(refs, "ボタンを長押しして、黄色いところで離そう！")
