--!strict
-- クライアントの入口。入力（長押し・泡タップ・購入）を受け取り、演出と表示を担当する。
-- 勝ち負けに関わる計算はしない。サーバーから届いた結果を見せるだけにする。

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ui = require(script.Parent.Ui)
local Remotes = ReplicatedStorage.Remotes

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local refs = Ui.build()

-- 状態
local holding = false
local startedAt = 0
local flying = false
local cameraConnection: RBXScriptConnection? = nil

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
	refs.coins.Text = "コイン " .. Format.number(player:GetAttribute("Coins") :: number? or 0)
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
	local slots = player:GetAttribute("Slots") :: number? or Config.StartSlots
	refs.fridgeTitle.Text = string.format("冷蔵庫 %d/%d", #list, slots)
end

--[[
	フィズタイムの表示を、workspace の属性に合わせて出したり消したりする。
]]
local function refreshFizz()
	refs.fizzBanner.Visible = workspace:GetAttribute("FizzTime") == true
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
		camera.CFrame = CFrame.lookAt(target + Vector3.new(18, -10, 18), target + Vector3.new(0, 4, 0))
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
	if info.busted then
		Ui.toast(refs, "ブシャッ！ 暴発！（高さ30%）", Color3.fromRGB(255, 120, 80))
	elseif info.perfect then
		Ui.toast(refs, "シュワ最高！ 高さ×1.3", Color3.fromRGB(255, 190, 40))
	end
	followBottle(info.bottle)

	local boosts = 0
	local function onTap()
		boosts += 1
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
		local area = Rules.layerFor(shown)
		if area > currentArea then
			currentArea = area
			applyArea(area)
			refs.areaBanner.Text = Config.Layers[area].name .. " に到達！"
			refs.areaBanner.Visible = true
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
	local rarity = Config.Rarities[result.rarity :: number]
	card.BackgroundColor3 = rarity.color
	Ui.label({ Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 30), Text = Format.height(result.height) .. "  " .. Config.Layers[result.layer :: number].name, ZIndex = 7, Parent = card })
	Ui.label({ Position = UDim2.fromOffset(12, 48), Size = UDim2.new(1, -24, 0, 56), Text = result.petName, ZIndex = 7, Parent = card })
	Ui.label({ Position = UDim2.fromOffset(12, 108), Size = UDim2.new(1, -24, 0, 28), Text = rarity.name .. "  +" .. Format.number(result.cps) .. "/秒", ZIndex = 7, Parent = card })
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
		table.insert(notes, "いっぱいなので1匹売却 +" .. Format.number(result.sold))
	end
	Ui.label({ Position = UDim2.fromOffset(12, 144), Size = UDim2.new(1, -24, 0, 26), Text = table.concat(notes, "  "), TextColor3 = Color3.fromRGB(70, 60, 30), ZIndex = 7, Parent = card })
	card.Visible = true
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
	refs.meterFill.Size = UDim2.fromScale(1, p)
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
	refs.shopPanel.Visible = not refs.shopPanel.Visible
end)

for kind, row in refs.shopRows do
	row.buy.Activated:Connect(function()
		Ui.pop(row.buy)
		local ok, reason = Remotes.BuyUpgrade:InvokeServer(kind)
		if not ok then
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
	releaseCamera()
	refs.altitude.Visible = false
	refs.areaBanner.Visible = false
	refs.shakeButton.Text = "長押しで ふる！"
	refs.shakeButton.AutoButtonColor = true
	for _, child in refs.bubbleLayer:GetChildren() do
		child:Destroy()
	end
	showResult(result)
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
workspace:GetAttributeChangedSignal("FizzTime"):Connect(refreshFizz)

refreshStats()
refreshShop()
refreshFizz()
Ui.toast(refs, "ボタンを長押しして、黄色いところで離そう！")
