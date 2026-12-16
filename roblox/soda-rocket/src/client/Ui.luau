--!strict
-- 画面（ScreenGui）をコードで組み立てるモジュール。
-- ボタンの位置や色を変えたいときはここだけを直す。見た目の部品は小さな関数にまとめて使い回す。

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Ui = {}

local FONT = Enum.Font.FredokaOne
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(30, 50, 80)
local SODA = Color3.fromRGB(70, 170, 255)
local PANEL = Color3.fromRGB(255, 255, 255)

--[[
	角丸の枠を付ける。
	@param parent 付ける先
	@param radius 角の丸さ（ピクセル）
]]
local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

--[[
	文字のラベルを作る。
	@param props 設定するプロパティ
	@return TextLabel
]]
local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = INK
	l.TextScaled = true
	for key, value in props do
		(l :: any)[key] = value
	end
	return l
end

--[[
	ボタンを作る。
	@param props 設定するプロパティ
	@return TextButton
]]
local function button(props: { [string]: any }): TextButton
	local b = Instance.new("TextButton")
	b.Font = FONT
	b.TextColor3 = WHITE
	b.TextScaled = true
	b.AutoButtonColor = true
	b.BackgroundColor3 = SODA
	for key, value in props do
		(b :: any)[key] = value
	end
	round(b, 12)
	return b
end

--[[
	白い角丸のパネルを作る。
	@param props 設定するプロパティ
	@return Frame
]]
local function panel(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 0.1
	for key, value in props do
		(f :: any)[key] = value
	end
	round(f, 14)
	return f
end

export type Refs = {
	gui: ScreenGui,
	coins: TextLabel,
	cps: TextLabel,
	best: TextLabel,
	shakeButton: TextButton,
	meter: Frame,
	meterStroke: UIStroke,
	nowLabel: TextLabel,
	meterFill: Frame,
	altitude: TextLabel,
	areaBanner: TextLabel,
	fizzBanner: TextLabel,
	fridgeList: ScrollingFrame,
	fridgeTitle: TextLabel,
	shopRows: { [string]: { info: TextLabel, buy: TextButton } },
	shopPanel: Frame,
	shopToggle: TextButton,
	rebirthToggle: TextButton,
	storeToggle: TextButton,
	musicToggle: TextButton,
	rebirthPanel: Frame,
	rebirthInfo: TextLabel,
	rebirthButton: TextButton,
	crownRows: { [string]: { info: TextLabel, buy: TextButton } },
	storePanel: ScrollingFrame,
	storeRows: { [string]: { buy: TextButton, kind: string } },
	oddsLabel: TextLabel,
	autoButton: TextButton,
	status: TextLabel,
	bubbleLayer: Frame,
	resultCard: Frame,
	toastHolder: Frame,
}

--[[
	ゲージの中に、危険ゾーンと「シュワ最高！」ゾーンの目印を描く。
	ゲージは下から上へ伸びるので、p の位置は「下から p の割合」になる。
	@param meter ゲージの外枠
]]
local function drawMeterZones(meter: Frame)
	local danger = Instance.new("Frame")
	danger.Name = "Danger"
	danger.BorderSizePixel = 0
	danger.BackgroundColor3 = Color3.fromRGB(255, 140, 90)
	danger.BackgroundTransparency = 0.5
	danger.AnchorPoint = Vector2.new(0, 1)
	danger.Position = UDim2.fromScale(0, 1 - Config.DangerStart)
	danger.Size = UDim2.fromScale(1, 1 - Config.DangerStart)
	danger.ZIndex = 1
	danger.Parent = meter

	local perfect = Instance.new("Frame")
	perfect.Name = "Perfect"
	perfect.BorderSizePixel = 0
	perfect.BackgroundColor3 = Color3.fromRGB(255, 215, 60)
	perfect.AnchorPoint = Vector2.new(0, 1)
	perfect.Position = UDim2.fromScale(0, 1 - Config.PerfectMin)
	perfect.Size = UDim2.fromScale(1, Config.PerfectMax - Config.PerfectMin)
	perfect.ZIndex = 1
	perfect.Parent = meter
end

--[[
	画面全体を作って、あとで使う部品の参照を返す。
	@return 部品の参照
]]
function Ui.build(): Refs
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SodaRocketGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- スマホでも見やすいように、画面の高さに合わせて全体を縮める
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local camera = workspace.CurrentCamera
	local function rescale()
		-- 縦が狭い画面（スマホの横向き・Studio の小さな画面）では、全体をもっと小さくする
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.35, 1.2)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	-- 上：コイン・毎秒コイン・最高到達
	local top = panel({ Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(460, 64), Parent = gui })
	local coins = label({ Name = "Coins", Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(200, 34), Text = "0", TextXAlignment = Enum.TextXAlignment.Left, Parent = top })
	local cps = label({ Name = "Cps", Position = UDim2.fromOffset(12, 38), Size = UDim2.fromOffset(200, 20), Text = "+0 / 秒", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(60, 140, 60), Parent = top })
	local best = label({ Name = "Best", Position = UDim2.fromOffset(220, 10), Size = UDim2.fromOffset(228, 44), Text = "最高 0 m", TextXAlignment = Enum.TextXAlignment.Right, Parent = top })

	-- 下中央：ふるボタンとゲージ
	local shakeButton = button({ Name = "ShakeButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(220, 90), Text = "長押しでふる！", Parent = gui })
	-- 文字は1行・固定の大きさにする（自動縮小だと2行に割れたり、1行指定で消えたりするため）。
	-- 画面全体の UIScale で一緒に拡大縮小されるので、小さい画面でもはみ出さない
	shakeButton.TextScaled = false
	shakeButton.TextWrapped = false
	shakeButton.TextSize = 30
	local meter = panel({ Name = "Meter", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 126, 1, -24), Size = UDim2.fromOffset(36, 200), BackgroundColor3 = Color3.fromRGB(220, 235, 250), ClipsDescendants = true, Parent = gui })
	drawMeterZones(meter)
	-- 黄色いゾーンに入ったときに光らせる枠（ふだんは見えない）
	local meterStroke = Instance.new("UIStroke")
	meterStroke.Thickness = 4
	meterStroke.Color = Color3.fromRGB(255, 215, 60)
	meterStroke.Transparency = 1
	meterStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	meterStroke.Parent = meter
	-- 黄色いゾーンのあいだだけ出す「今だ!」
	local nowLabel = label({ Name = "Now", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 168, 1, -180), Size = UDim2.fromOffset(120, 44), Text = "今だ!", TextColor3 = Color3.fromRGB(255, 215, 60), TextStrokeTransparency = 0, Visible = false, Parent = gui })
	local meterFill = Instance.new("Frame")
	meterFill.Name = "Fill"
	meterFill.BorderSizePixel = 0
	meterFill.AnchorPoint = Vector2.new(0, 1)
	meterFill.Position = UDim2.fromScale(0, 1)
	meterFill.Size = UDim2.fromScale(1, 0)
	meterFill.BackgroundColor3 = SODA
	meterFill.BackgroundTransparency = 0.2
	meterFill.ZIndex = 2
	meterFill.Parent = meter

	-- 中央：打ち上げ中の高さと、エリア到達の表示
	local altitude = label({ Name = "Altitude", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(560, 96), Text = "", TextColor3 = WHITE, TextStrokeTransparency = 0, Visible = false, Parent = gui })
	local areaBanner = label({ Name = "AreaBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 165), Size = UDim2.fromOffset(500, 44), Text = "", TextColor3 = Color3.fromRGB(255, 240, 120), TextStrokeTransparency = 0.2, Visible = false, Parent = gui })
	local fizzBanner = label({ Name = "FizzBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), Size = UDim2.fromOffset(460, 26), Text = "", TextColor3 = Color3.fromRGB(255, 200, 40), TextStrokeTransparency = 0.3, Visible = false, Parent = gui })

	-- 右：冷蔵庫
	local fridge = panel({ Name = "Fridge", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(230, 320), Parent = gui })
	local fridgeTitle = label({ Name = "Title", Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28), Text = "冷蔵庫 0/4", Parent = fridge })
	local fridgeList = Instance.new("ScrollingFrame")
	fridgeList.Name = "List"
	fridgeList.BackgroundTransparency = 1
	fridgeList.BorderSizePixel = 0
	fridgeList.Position = UDim2.fromOffset(8, 40)
	fridgeList.Size = UDim2.new(1, -16, 1, -48)
	fridgeList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fridgeList.CanvasSize = UDim2.new()
	fridgeList.ScrollBarThickness = 6
	fridgeList.Parent = fridge
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = fridgeList

	-- 左：強化ショップ（開閉できる）
	-- 左下のタブ：強化 / 転生 / ショップ（Robux）。押すとそのパネルだけが開く
	-- 左上は Roblox のメニューボタンと重なるので使わない
	local shopToggle = button({ Name = "ShopToggle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -128), Size = UDim2.fromOffset(94, 44), Text = "強化", BackgroundColor3 = Color3.fromRGB(255, 150, 60), Parent = gui })
	local rebirthToggle = button({ Name = "RebirthToggle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -76), Size = UDim2.fromOffset(94, 44), Text = "転生", BackgroundColor3 = Color3.fromRGB(170, 110, 230), Parent = gui })
	local storeToggle = button({ Name = "StoreToggle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -24), Size = UDim2.fromOffset(94, 44), Text = "ショップ", BackgroundColor3 = Color3.fromRGB(80, 190, 110), Parent = gui })
	-- BGM のオン・オフ（タブの一番上）
	local musicToggle = button({ Name = "MusicToggle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -180), Size = UDim2.fromOffset(94, 44), Text = "♪ ON", BackgroundColor3 = Color3.fromRGB(60, 160, 230), Parent = gui })
	-- パネルは最初は閉じておき、タブを押したときだけ開く（狭い画面でゲームが隠れないように）
	local shopPanel = panel({ Name = "Shop", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 110, 1, -24), Size = UDim2.fromOffset(300, 380), Visible = false, Parent = gui })
	local shopLayout = Instance.new("UIListLayout")
	shopLayout.Padding = UDim.new(0, 6)
	shopLayout.SortOrder = Enum.SortOrder.LayoutOrder
	shopLayout.Parent = shopPanel
	local shopPadding = Instance.new("UIPadding")
	shopPadding.PaddingTop = UDim.new(0, 8)
	shopPadding.PaddingLeft = UDim.new(0, 8)
	shopPadding.PaddingRight = UDim.new(0, 8)
	shopPadding.Parent = shopPanel

	local shopRows = {}
	local order = { { "power", "腕トレ" }, { "bottle", "ボトル" }, { "flavor", "フレーバー" }, { "boost", "追いシュワ" }, { "slot", "冷蔵庫の枠" } }
	for i, entry in order do
		local kind, title = entry[1], entry[2]
		local row = Instance.new("Frame")
		row.Name = kind
		row.LayoutOrder = i
		row.BackgroundColor3 = Color3.fromRGB(235, 245, 255)
		row.Size = UDim2.new(1, 0, 0, 66)
		row.Parent = shopPanel
		round(row, 10)
		label({ Name = "Title", Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(150, 26), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local info = label({ Name = "Info", Position = UDim2.fromOffset(8, 32), Size = UDim2.fromOffset(160, 26), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(90, 110, 140), Parent = row })
		local buy = button({ Name = "Buy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(108, 48), Text = "", BackgroundColor3 = Color3.fromRGB(80, 190, 110), Parent = row })
		shopRows[kind] = { info = info, buy = buy }
	end

	-- 転生パネル（転生ボタンと王冠ショップ）
	local rebirthPanel = panel({ Name = "Rebirth", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 110, 1, -24), Size = UDim2.fromOffset(300, 380), Visible = false, Parent = gui })
	local rebirthInfo = label({ Name = "Info", Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 92), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextScaled = false, TextSize = 16, TextWrapped = true, Parent = rebirthPanel })
	local rebirthButton = button({ Name = "RebirthButton", Position = UDim2.fromOffset(10, 104), Size = UDim2.new(1, -20, 0, 50), Text = "転生する", BackgroundColor3 = Color3.fromRGB(170, 110, 230), Parent = rebirthPanel })
	label({ Name = "CrownTitle", Position = UDim2.fromOffset(10, 162), Size = UDim2.new(1, -20, 0, 26), Text = "王冠ショップ（ずっと残る）", Parent = rebirthPanel })
	local crownRows = {}
	for i, upgrade in Config.CrownUpgrades do
		local row = Instance.new("Frame")
		row.Name = upgrade.id
		row.Position = UDim2.fromOffset(10, 192 + (i - 1) * 60)
		row.Size = UDim2.new(1, -20, 0, 54)
		row.BackgroundColor3 = Color3.fromRGB(245, 235, 255)
		row.Parent = rebirthPanel
		round(row, 10)
		local info = label({ Name = "Info", Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(160, 42), Text = upgrade.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local buy = button({ Name = "Buy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(96, 40), Text = "", BackgroundColor3 = Color3.fromRGB(255, 190, 60), Parent = row })
		crownRows[upgrade.id] = { info = info, buy = buy }
	end

	-- Robux ショップ（ゲームパスと開発者製品）
	local storePanel = Instance.new("ScrollingFrame")
	storePanel.Name = "Store"
	storePanel.AnchorPoint = Vector2.new(0, 1)
	storePanel.Position = UDim2.new(0, 110, 1, -24)
	storePanel.Size = UDim2.fromOffset(300, 380)
	storePanel.BackgroundColor3 = PANEL
	storePanel.BackgroundTransparency = 0.1
	storePanel.BorderSizePixel = 0
	storePanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	storePanel.CanvasSize = UDim2.new()
	storePanel.ScrollBarThickness = 6
	storePanel.Visible = false
	storePanel.Parent = gui
	round(storePanel, 14)
	local storeLayout = Instance.new("UIListLayout")
	storeLayout.Padding = UDim.new(0, 6)
	storeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	storeLayout.Parent = storePanel
	local storePadding = Instance.new("UIPadding")
	storePadding.PaddingTop = UDim.new(0, 8)
	storePadding.PaddingBottom = UDim.new(0, 8)
	storePadding.PaddingLeft = UDim.new(0, 8)
	storePadding.PaddingRight = UDim.new(0, 14)
	storePadding.Parent = storePanel
	-- いちばん上に、アワっこが出る確率（今の運）を表示する
	local oddsLabel = label({
		Name = "Odds",
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(235, 245, 255),
		Text = "",
		TextScaled = false,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = storePanel,
	})
	round(oddsLabel, 10)
	local oddsPadding = Instance.new("UIPadding")
	oddsPadding.PaddingTop = UDim.new(0, 6)
	oddsPadding.PaddingBottom = UDim.new(0, 6)
	oddsPadding.PaddingLeft = UDim.new(0, 8)
	oddsPadding.PaddingRight = UDim.new(0, 8)
	oddsPadding.Parent = oddsLabel

	local storeRows = {}
	local storeOrder = 0
	for _, group in { { kind = "pass", list = Config.GamePasses }, { kind = "product", list = Config.Products } } do
		for _, offer in group.list do
			storeOrder += 1
			local row = Instance.new("Frame")
			row.Name = offer.key
			row.LayoutOrder = storeOrder
			row.Size = UDim2.new(1, 0, 0, 70)
			row.BackgroundColor3 = if group.kind == "pass" then Color3.fromRGB(255, 245, 215) else Color3.fromRGB(230, 250, 235)
			row.Parent = storePanel
			round(row, 10)
			label({ Name = "Title", Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(170, 24), Text = offer.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
			label({ Name = "Desc", Position = UDim2.fromOffset(8, 30), Size = UDim2.fromOffset(170, 36), Text = offer.desc, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextScaled = false, TextSize = 12, TextWrapped = true, TextColor3 = Color3.fromRGB(90, 110, 140), Parent = row })
			local buy = button({ Name = "Buy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(86, 44), Text = "R$ " .. offer.price, BackgroundColor3 = Color3.fromRGB(80, 190, 110), Parent = row })
			storeRows[offer.key] = { buy = buy, kind = group.kind }
		end
	end

	-- オートシェイクの切り替え（パスを持っている人だけに見える）
	local autoButton = button({ Name = "AutoButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -126, 1, -24), Size = UDim2.fromOffset(110, 50), Text = "オート OFF", BackgroundColor3 = Color3.fromRGB(150, 150, 150), Visible = false, Parent = gui })

	-- ブーストや暴発ガードの残り（あるときだけ文字が出る）
	local status = label({ Name = "Status", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.fromOffset(460, 24), Text = "", TextColor3 = WHITE, TextStrokeTransparency = 0.3, Parent = gui })

	-- 追いシュワの泡を出す層（画面全体）
	local bubbleLayer = Instance.new("Frame")
	bubbleLayer.Name = "Bubbles"
	bubbleLayer.BackgroundTransparency = 1
	bubbleLayer.Size = UDim2.fromScale(1, 1)
	bubbleLayer.ZIndex = 5
	bubbleLayer.Parent = gui

	-- 着地の結果カード
	local resultCard = panel({ Name = "Result", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(380, 210), Visible = false, ZIndex = 6, Parent = gui })

	-- お知らせ（下から順に積む）
	local toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 1)
	toastHolder.Position = UDim2.new(0.5, 0, 1, -150)
	toastHolder.Size = UDim2.fromOffset(520, 200)
	toastHolder.ZIndex = 7
	toastHolder.Parent = gui
	local toastLayout = Instance.new("UIListLayout")
	toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Parent = toastHolder

	gui.Parent = player:WaitForChild("PlayerGui")

	return {
		gui = gui,
		coins = coins,
		cps = cps,
		best = best,
		shakeButton = shakeButton,
		meter = meter,
		meterStroke = meterStroke,
		nowLabel = nowLabel,
		meterFill = meterFill,
		altitude = altitude,
		areaBanner = areaBanner,
		fizzBanner = fizzBanner,
		fridgeList = fridgeList,
		fridgeTitle = fridgeTitle,
		shopRows = shopRows,
		shopPanel = shopPanel,
		shopToggle = shopToggle,
		rebirthToggle = rebirthToggle,
		storeToggle = storeToggle,
		musicToggle = musicToggle,
		rebirthPanel = rebirthPanel,
		rebirthInfo = rebirthInfo,
		rebirthButton = rebirthButton,
		crownRows = crownRows,
		storePanel = storePanel,
		storeRows = storeRows,
		oddsLabel = oddsLabel,
		autoButton = autoButton,
		status = status,
		bubbleLayer = bubbleLayer,
		resultCard = resultCard,
		toastHolder = toastHolder,
	}
end

local toastCount = 0

--[[
	画面の下に短いお知らせを出し、数秒で消す。
	@param refs Ui.build の戻り値
	@param text 表示する文字
	@param color 背景の色（省略すると水色）
]]
function Ui.toast(refs: Refs, text: string, color: Color3?)
	toastCount += 1
	local t = panel({ Name = "Toast", LayoutOrder = toastCount, Size = UDim2.fromOffset(500, 40), BackgroundColor3 = color or Color3.fromRGB(70, 170, 255), BackgroundTransparency = 0.05, ZIndex = 7, Parent = refs.toastHolder })
	label({ Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Text = text, TextColor3 = WHITE, ZIndex = 8, Parent = t })
	task.delay(3, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		t:Destroy()
	end)
end

-- pop する前の本来の大きさ。連打で縮んだまま戻らないよう、最初の大きさを覚えておく
local popBaseSizes: { [GuiObject]: UDim2 } = setmetatable({}, { __mode = "k" }) :: any

--[[
	ボタンを押したときに、ぷにっと縮んで戻るアニメーション。
	@param target 動かす部品
]]
function Ui.pop(target: GuiObject)
	local size = popBaseSizes[target] or target.Size
	popBaseSizes[target] = size
	local small = UDim2.new(size.X.Scale * 0.9, size.X.Offset * 0.9, size.Y.Scale * 0.9, size.Y.Offset * 0.9)
	target.Size = small
	TweenService:Create(target, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = size }):Play()
end

Ui.label = label
Ui.button = button
Ui.panel = panel

return Ui
