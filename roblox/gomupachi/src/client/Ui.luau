--!strict
-- 画面（ScreenGui）をコードで組み立てるモジュール。
-- ボタンの位置や色を変えたいときはここだけを直す。見た目の部品は小さな関数にまとめて使い回す。
-- 中身の数字（コイン・値段など）は Main.client が書き込む。

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local Ui = {}

local FONT = Enum.Font.FredokaOne
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(40, 40, 70)
local RED = Color3.fromRGB(235, 80, 80)
local PANEL = Color3.fromRGB(255, 250, 240)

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
	b.BackgroundColor3 = RED
	for key, value in props do
		(b :: any)[key] = value
	end
	round(b, 12)
	return b
end

--[[
	クリーム色の角丸パネルを作る。
	@param props 設定するプロパティ
	@return Frame
]]
local function panel(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 0.05
	for key, value in props do
		(f :: any)[key] = value
	end
	round(f, 14)
	return f
end

--[[
	強化・弾のパネルの1行（説明と、買うボタン）。
	@param parent パネル
	@param y 上からの位置
	@return 説明のラベル、買うボタン
]]
local function shopRow(parent: Frame, y: number): (TextLabel, TextButton)
	local row = panel({ Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, 96), BackgroundColor3 = WHITE, Parent = parent })
	local info = label({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -120, 1, -12), TextScaled = false, TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "", Parent = row })
	local buy = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(100, 56), BackgroundColor3 = Color3.fromRGB(80, 190, 110), Text = "買う", Parent = row })
	return info, buy
end

export type AreaRow = { info: TextLabel, go: TextButton }
export type MissionRow = { label: TextLabel, fill: Frame, state: TextLabel }

export type Refs = {
	gui: ScreenGui,
	coins: TextLabel,
	cps: TextLabel,
	areaName: TextLabel,
	crosshair: Frame,
	shootButton: TextButton,
	meter: Frame,
	meterFill: Frame,
	meterStroke: UIStroke,
	justLabel: TextLabel,
	combo: TextLabel,
	status: TextLabel,
	musicToggle: TextButton,
	tabs: { [string]: TextButton },
	panels: { [string]: Frame },
	rubberInfo: TextLabel,
	rubberBuy: TextButton,
	frameInfo: TextLabel,
	frameBuy: TextButton,
	ammoNow: TextLabel,
	ammoInfo: TextLabel,
	ammoBuy: TextButton,
	areaRows: { AreaRow },
	nakamaTitle: TextLabel,
	nakamaList: ScrollingFrame,
	baseButton: TextButton,
	streakLabel: TextLabel,
	missionRows: { MissionRow },
	codeBox: TextBox,
	codeButton: TextButton,
	dexTitle: TextLabel,
	dexCells: { [string]: TextLabel },
	hint: TextLabel,
	toastHolder: Frame,
}

--[[
	画面全体を組み立てる。最初に1回だけ呼ぶ。
	@return 画面の部品への参照
]]
function Ui.build(): Refs
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "GomupachiUi"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- 画面の大きさに合わせて全体を拡大縮小する（小さい画面でも重ならないように）
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local camera = workspace.CurrentCamera
	local function rescale()
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.4, 1.2)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	-- 上：コインと、なかまの稼ぎと、今いるエリア
	local top = panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(420, 70), Parent = gui })
	local coins = label({ Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(240, 36), Text = "コイン 0", TextXAlignment = Enum.TextXAlignment.Left, Parent = top })
	local cps = label({ Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(240, 24), Text = "+0 / 秒", TextColor3 = Color3.fromRGB(70, 160, 80), TextXAlignment = Enum.TextXAlignment.Left, Parent = top })
	local areaName = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(150, 50), Text = "", TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Right, Parent = top })

	-- ねらいの目印（パソコンはマウスの位置、スマホは画面の真ん中）
	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(34, 34)
	crosshair.BackgroundTransparency = 1
	crosshair.Position = UDim2.fromScale(0.5, 0.45)
	crosshair.Parent = gui
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = WHITE
	ring.Parent = crosshair
	round(crosshair, 17)
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BackgroundColor3 = RED
	dot.Parent = crosshair
	round(dot, 3)

	-- 下：引くボタン（文字は1行・固定の大きさ。UIScale で一緒に縮む）
	local shootButton = button({ Name = "ShootButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(230, 90), Text = "長押しで引く！", Parent = gui })
	shootButton.TextScaled = false
	shootButton.TextWrapped = false
	shootButton.TextSize = 30

	-- ゲージ（下から上へ伸びる）。上の赤いところまで引くとゴムが切れる
	local meter = panel({ Name = "Meter", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 130, 1, -24), Size = UDim2.fromOffset(30, 170), BackgroundColor3 = Color3.fromRGB(230, 230, 235), Parent = gui })
	local function zone(from: number, to: number, color: Color3, name: string)
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 0.25
		f.AnchorPoint = Vector2.new(0, 1)
		f.Position = UDim2.fromScale(0, 1 - from / Config.SnapAt)
		f.Size = UDim2.fromScale(1, (to - from) / Config.SnapAt)
		f.Parent = meter
	end
	zone(Config.JustMin, Config.JustMax, Color3.fromRGB(255, 210, 60), "Just")
	zone(1, Config.SnapAt, Color3.fromRGB(240, 80, 80), "Danger")
	local meterFill = Instance.new("Frame")
	meterFill.Name = "Fill"
	meterFill.AnchorPoint = Vector2.new(0, 1)
	meterFill.Position = UDim2.fromScale(0.25, 1)
	meterFill.Size = UDim2.fromScale(0.5, 0)
	meterFill.BackgroundColor3 = Color3.fromRGB(70, 150, 255)
	meterFill.BorderSizePixel = 0
	meterFill.Parent = meter
	local meterStroke = Instance.new("UIStroke")
	meterStroke.Thickness = 4
	meterStroke.Color = Color3.fromRGB(255, 210, 60)
	meterStroke.Enabled = false
	meterStroke.Parent = meter
	local justLabel = label({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 1 - (Config.JustMin + Config.JustMax) / 2 / Config.SnapAt, 0), Size = UDim2.fromOffset(90, 30), Text = "今だ!", TextColor3 = Color3.fromRGB(255, 200, 40), TextStrokeTransparency = 0.2, Visible = false, Parent = meter })

	-- 右：コンボ
	local combo = label({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.4, 0), Size = UDim2.fromOffset(220, 60), Text = "", TextColor3 = Color3.fromRGB(255, 200, 40), TextStrokeTransparency = 0.1, TextXAlignment = Enum.TextXAlignment.Right, Parent = gui })

	-- 下の少し上：状態（ゴムを直し中など）
	local status = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -122), Size = UDim2.fromOffset(460, 26), Text = "", TextColor3 = WHITE, TextStrokeTransparency = 0.3, Parent = gui })

	-- 左下：タブ（上から ♪・強化・弾・エリア・なかま）
	local tabs: { [string]: TextButton } = {}
	local tabDefs = {
		{ key = "daily", text = "ごほうび", color = Color3.fromRGB(240, 170, 40) },
		{ key = "dex", text = "図鑑", color = Color3.fromRGB(40, 170, 170) },
		{ key = "nakama", text = "なかま", color = Color3.fromRGB(80, 190, 110) },
		{ key = "area", text = "エリア", color = Color3.fromRGB(90, 150, 230) },
		{ key = "ammo", text = "弾", color = Color3.fromRGB(170, 110, 230) },
		{ key = "upgrade", text = "強化", color = Color3.fromRGB(255, 150, 60) },
	}
	for i, def in tabDefs do
		tabs[def.key] = button({ Name = "Tab_" .. def.key, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -24 - (i - 1) * 52), Size = UDim2.fromOffset(94, 44), Text = def.text, BackgroundColor3 = def.color, Parent = gui })
	end
	local musicToggle = button({ Name = "MusicToggle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -24 - #tabDefs * 52), Size = UDim2.fromOffset(94, 44), Text = "♪ ON", BackgroundColor3 = Color3.fromRGB(60, 160, 230), Parent = gui })

	-- パネル（タブを押すと開く。同時に開くのは1つだけ）
	local panels: { [string]: Frame } = {}
	local function makePanel(key: string, title: string): Frame
		local p = panel({ Name = "Panel_" .. key, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 110, 1, -24), Size = UDim2.fromOffset(330, 420), Visible = false, Parent = gui })
		label({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 32), Text = title, Parent = p })
		panels[key] = p
		return p
	end

	local upgrade = makePanel("upgrade", "強化")
	local rubberInfo, rubberBuy = shopRow(upgrade, 48)
	local frameInfo, frameBuy = shopRow(upgrade, 152)
	label({ Position = UDim2.fromOffset(12, 260), Size = UDim2.new(1, -24, 0, 150), TextScaled = false, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 110, 130), Text = "ゴム：引く力が強くなって、ダメージが増える。\n本体：ダメージが2倍になり、連射も少し速くなる。\n\n弱点（光る点）に当てると3倍、黄色いところで離すと「ジャスト！」で1.3倍。", Parent = upgrade })

	local ammoPanel = makePanel("ammo", "弾")
	local ammoNow = label({ Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 30), Text = "", TextColor3 = Color3.fromRGB(120, 80, 200), Parent = ammoPanel })
	local ammoInfo, ammoBuy = shopRow(ammoPanel, 80)
	label({ Position = UDim2.fromOffset(12, 186), Size = UDim2.new(1, -24, 0, 220), TextScaled = false, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 110, 130), Text = "弾が弱いと、硬い相手には「カキン！」と跳ね返される。\n次のエリアに進むには、強い弾が必要。\n\nエリア5からの弾は、駄菓子屋では売っていない。前のエリアで壊したものの欠片を集めて作る！", Parent = ammoPanel })

	local areaPanel = makePanel("area", "エリア")
	local areaScroll = Instance.new("ScrollingFrame")
	areaScroll.Position = UDim2.fromOffset(8, 44)
	areaScroll.Size = UDim2.new(1, -16, 1, -52)
	areaScroll.BackgroundTransparency = 1
	areaScroll.BorderSizePixel = 0
	areaScroll.ScrollBarThickness = 6
	areaScroll.CanvasSize = UDim2.fromOffset(0, #Config.Areas * 70)
	areaScroll.Parent = areaPanel
	local areaRows: { AreaRow } = {}
	for i, area in Config.Areas do
		local row = panel({ Position = UDim2.fromOffset(2, (i - 1) * 70), Size = UDim2.new(1, -12, 0, 64), BackgroundColor3 = WHITE, Parent = areaScroll })
		local info = label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -100, 1, -8), TextScaled = false, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = string.format("%d. %s", i, area.name), Parent = row })
		local go = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(80, 44), Text = "行く", BackgroundColor3 = Color3.fromRGB(90, 150, 230), Parent = row })
		areaRows[i] = { info = info, go = go }
	end

	local nakamaPanel = makePanel("nakama", "秘密基地のなかま")
	local nakamaTitle = label({ Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 24), TextColor3 = Color3.fromRGB(70, 160, 80), Text = "", Parent = nakamaPanel })
	local baseButton = button({ Position = UDim2.fromOffset(12, 70), Size = UDim2.new(1, -24, 0, 40), Text = "秘密基地へ行く", BackgroundColor3 = Color3.fromRGB(80, 190, 110), Parent = nakamaPanel })
	local nakamaList = Instance.new("ScrollingFrame")
	nakamaList.Position = UDim2.fromOffset(8, 118)
	nakamaList.Size = UDim2.new(1, -16, 1, -126)
	nakamaList.BackgroundTransparency = 1
	nakamaList.BorderSizePixel = 0
	nakamaList.ScrollBarThickness = 6
	nakamaList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	nakamaList.CanvasSize = UDim2.new()
	nakamaList.Parent = nakamaPanel
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = nakamaList

	-- ごほうび：連続ログイン、今日のミッション、コード入力
	local dailyPanel = makePanel("daily", "ごほうび")
	local streakLabel = label({ Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 26), Text = "連続ログイン 1日目", TextColor3 = Color3.fromRGB(220, 140, 20), Parent = dailyPanel })
	label({ Position = UDim2.fromOffset(12, 74), Size = UDim2.new(1, -24, 0, 22), Text = "今日のミッション", Parent = dailyPanel })
	local missionRows: { MissionRow } = {}
	for i = 1, Config.MissionCount do
		local row = panel({ Position = UDim2.fromOffset(10, 100 + (i - 1) * 70), Size = UDim2.new(1, -20, 0, 62), BackgroundColor3 = WHITE, Parent = dailyPanel })
		local text = label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -90, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = row })
		local state = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.fromOffset(76, 26), TextXAlignment = Enum.TextXAlignment.Right, Text = "", Parent = row })
		local bar = Instance.new("Frame")
		bar.Position = UDim2.fromOffset(10, 38)
		bar.Size = UDim2.new(1, -20, 0, 14)
		bar.BackgroundColor3 = Color3.fromRGB(225, 225, 230)
		bar.BorderSizePixel = 0
		bar.Parent = row
		round(bar, 7)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.fromRGB(240, 170, 40)
		fill.BorderSizePixel = 0
		fill.Parent = bar
		round(fill, 7)
		missionRows[i] = { label = text, fill = fill, state = state }
	end
	label({ Position = UDim2.fromOffset(12, 318), Size = UDim2.new(1, -24, 0, 22), Text = "コードを入れる", Parent = dailyPanel })
	local codeBox = Instance.new("TextBox")
	codeBox.Position = UDim2.fromOffset(12, 346)
	codeBox.Size = UDim2.new(1, -120, 0, 44)
	codeBox.BackgroundColor3 = WHITE
	codeBox.Font = FONT
	codeBox.TextScaled = true
	codeBox.TextColor3 = INK
	codeBox.PlaceholderText = "ここに入力"
	codeBox.Text = ""
	codeBox.ClearTextOnFocus = false
	codeBox.Parent = dailyPanel
	round(codeBox, 10)
	local codeButton = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 346), Size = UDim2.fromOffset(96, 44), Text = "決定", BackgroundColor3 = Color3.fromRGB(240, 170, 40), Parent = dailyPanel })

	-- 図鑑：エリアごとに4種類（ふつう・レア・エピック・伝説）と、祭りの限定なかま
	local dexPanel = makePanel("dex", "なかま図鑑")
	local dexTitle = label({ Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 24), Text = "", TextColor3 = Color3.fromRGB(40, 150, 150), Parent = dexPanel })
	local dexScroll = Instance.new("ScrollingFrame")
	dexScroll.Position = UDim2.fromOffset(8, 72)
	dexScroll.Size = UDim2.new(1, -16, 1, -80)
	dexScroll.BackgroundTransparency = 1
	dexScroll.BorderSizePixel = 0
	dexScroll.ScrollBarThickness = 6
	dexScroll.CanvasSize = UDim2.fromOffset(0, (#Config.Areas + 1) * 62)
	dexScroll.Parent = dexPanel
	local dexCells: { [string]: TextLabel } = {}
	local function dexRow(rowIndex: number, title: string, keyPrefix: string)
		local y = (rowIndex - 1) * 62
		label({ Position = UDim2.fromOffset(4, y), Size = UDim2.new(1, -16, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 110, 130), Text = title, Parent = dexScroll })
		for rarity, info in Config.Rarities do
			local cell = label({ Position = UDim2.new((rarity - 1) / #Config.Rarities, 2, 0, y + 20), Size = UDim2.new(1 / #Config.Rarities, -8, 0, 36), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(235, 235, 240), TextColor3 = info.color, TextStrokeTransparency = 0.7, Text = "？？？", Parent = dexScroll })
			round(cell, 8)
			dexCells[keyPrefix .. rarity] = cell
		end
	end
	for i, area in Config.Areas do
		dexRow(i, string.format("%d. %s", i, area.name), i .. ":")
	end
	dexRow(#Config.Areas + 1, Config.Event.name .. "（限定）", "e:")

	-- 画面の上のほうの「次にやること」の案内（はじめての人向け）
	local hint = label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.fromOffset(560, 34), Text = "", TextColor3 = WHITE, TextStrokeTransparency = 0.1, Visible = false, Parent = gui })

	-- お知らせ（下から順に積む）
	local toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.BackgroundTransparency = 1
	toastHolder.AnchorPoint = Vector2.new(0.5, 1)
	toastHolder.Position = UDim2.new(0.5, 0, 1, -160)
	toastHolder.Size = UDim2.fromOffset(520, 200)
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
		areaName = areaName,
		crosshair = crosshair,
		shootButton = shootButton,
		meter = meter,
		meterFill = meterFill,
		meterStroke = meterStroke,
		justLabel = justLabel,
		combo = combo,
		status = status,
		musicToggle = musicToggle,
		tabs = tabs,
		panels = panels,
		rubberInfo = rubberInfo,
		rubberBuy = rubberBuy,
		frameInfo = frameInfo,
		frameBuy = frameBuy,
		ammoNow = ammoNow,
		ammoInfo = ammoInfo,
		ammoBuy = ammoBuy,
		areaRows = areaRows,
		nakamaTitle = nakamaTitle,
		nakamaList = nakamaList,
		baseButton = baseButton,
		streakLabel = streakLabel,
		missionRows = missionRows,
		codeBox = codeBox,
		codeButton = codeButton,
		dexTitle = dexTitle,
		dexCells = dexCells,
		hint = hint,
		toastHolder = toastHolder,
	}
end

local toastCount = 0

--[[
	画面の下に短いお知らせを出し、数秒で消す。
	@param refs Ui.build の戻り値
	@param text 表示する文字
	@param color 背景の色（省略すると赤）
]]
function Ui.toast(refs: Refs, text: string, color: Color3?)
	toastCount += 1
	local t = panel({ Name = "Toast", LayoutOrder = toastCount, Size = UDim2.fromOffset(500, 40), BackgroundColor3 = color or RED, Parent = refs.toastHolder })
	label({ Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Text = text, TextColor3 = WHITE, Parent = t })
	task.delay(3, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		t:Destroy()
	end)
end

--[[
	なかまの一覧を描き直す。
	@param refs Ui.build の戻り値
	@param list サーバーから届いたなかま（強い順）
]]
function Ui.renderNakama(refs: Refs, list: { any })
	for _, child in refs.nakamaList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, n in list do
		local rarity = Config.Rarities[n.rarity] or Config.Rarities[1]
		local row = panel({ LayoutOrder = i, Size = UDim2.new(1, -10, 0, 44), BackgroundColor3 = WHITE, Parent = refs.nakamaList })
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = rarity.color
		stroke.Parent = row
		label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(0.6, -10, 1, -8), Text = n.name, TextColor3 = if n.shiny then Color3.fromRGB(230, 170, 20) else INK, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.new(0.4, -10, 1, -8), Text = string.format("%s +%s/秒", rarity.name, Format.number(n.cps)), TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	end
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

return Ui
