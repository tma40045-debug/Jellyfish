--!strict
-- 着がえの画面。はじめて遊ぶ人には最初に自動で開き、あとは右上の「着がえ」ボタンでいつでも開ける。
-- 選べるのは Config.Costumes（ゴム太・パチ子）と「自分のアバター」。決めたらサーバーに頼んで着せてもらう。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CostumePicker = {}

local FONT = Enum.Font.FredokaOne
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(40, 40, 70)

--[[
	角丸を付ける。
	@param target 付ける先
	@param radius 丸さ
]]
local function round(target: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = target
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
	l.TextScaled = true
	l.TextColor3 = INK
	for key, value in props do
		(l :: any)[key] = value
	end
	return l
end

--[[
	着がえの1枚のカード（色の見本・名前・説明・選ぶボタン）を作る。
	@param parent 入れ物
	@param x 左からの位置
	@param title 名前
	@param desc 説明
	@param swatches 見本の色（帽子・服・ズボンなど）
	@return 選ぶボタン
]]
local function card(parent: Frame, x: number, title: string, desc: string, swatches: { Color3 }): TextButton
	local c = Instance.new("Frame")
	c.Position = UDim2.fromOffset(x, 60)
	c.Size = UDim2.fromOffset(200, 260)
	c.BackgroundColor3 = WHITE
	c.Parent = parent
	round(c, 14)
	-- 色の見本を縦に重ねて、小さな人形のように見せる（頭・服・下・足）
	for i, color in swatches do
		local block = Instance.new("Frame")
		block.AnchorPoint = Vector2.new(0.5, 0)
		block.Position = UDim2.new(0.5, 0, 0, 10 + (i - 1) * 24)
		block.Size = UDim2.fromOffset(if i == 1 then 56 else 46, 22)
		block.BackgroundColor3 = color
		block.BorderSizePixel = 0
		block.Parent = c
		round(block, 6)
	end
	label({ Position = UDim2.fromOffset(10, 120), Size = UDim2.new(1, -20, 0, 34), Text = title, Parent = c })
	label({ Position = UDim2.fromOffset(10, 156), Size = UDim2.new(1, -20, 0, 50), TextScaled = false, TextSize = 14, TextWrapped = true, Text = desc, TextColor3 = Color3.fromRGB(110, 110, 130), Parent = c })
	local choose = Instance.new("TextButton")
	choose.AnchorPoint = Vector2.new(0.5, 1)
	choose.Position = UDim2.new(0.5, 0, 1, -10)
	choose.Size = UDim2.new(1, -24, 0, 42)
	choose.BackgroundColor3 = Color3.fromRGB(235, 80, 80)
	choose.Font = FONT
	choose.TextScaled = true
	choose.TextColor3 = WHITE
	choose.Text = "これにする"
	choose.Parent = c
	round(choose, 10)
	return choose
end

--[[
	着がえの画面と、右上の「着がえ」ボタンを作る。最初に1回だけ呼ぶ。
	@param onChoose 選んだときに呼ぶ関数（key を渡す。サーバーへの依頼と、お知らせは呼んだ側が行う）
]]
function CostumePicker.init(onChoose: (string) -> ())
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CostumePicker"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local camera = workspace.CurrentCamera
	local function rescale()
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.4, 1.2)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	local openButton = Instance.new("TextButton")
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(1, -8, 0, 8)
	openButton.Size = UDim2.fromOffset(110, 38)
	openButton.BackgroundColor3 = Color3.fromRGB(235, 80, 80)
	openButton.Font = FONT
	openButton.TextScaled = true
	openButton.TextColor3 = WHITE
	openButton.Text = "👕 着がえ"
	openButton.Parent = gui
	round(openButton, 10)

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(680, 340)
	panel.BackgroundColor3 = Color3.fromRGB(255, 245, 225)
	panel.Visible = false
	panel.Parent = gui
	round(panel, 18)
	label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -80, 0, 40), Text = "だれで遊ぶ？", Parent = panel })
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 10)
	close.Size = UDim2.fromOffset(40, 40)
	close.BackgroundColor3 = Color3.fromRGB(160, 160, 170)
	close.Font = FONT
	close.TextScaled = true
	close.TextColor3 = WHITE
	close.Text = "×"
	close.Parent = panel
	round(close, 10)

	local skin = Color3.fromRGB(245, 205, 170)
	local x = 20
	for _, costume in Config.Costumes do
		-- いちばん上は帽子・髪の色（どちらも黒）
		local button = card(panel, x, costume.name, costume.desc, { Color3.fromRGB(30, 30, 38), costume.shirt, costume.shorts, costume.shins or skin, costume.feet })
		button.Activated:Connect(function()
			panel.Visible = false
			onChoose(costume.key)
		end)
		x += 220
	end
	local own = card(panel, x, "自分のアバター", "いつもの自分の姿で遊ぶ", { skin, Color3.fromRGB(120, 170, 230), Color3.fromRGB(90, 90, 110) })
	own.Activated:Connect(function()
		panel.Visible = false
		onChoose(Config.OwnCostume)
	end)

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- はじめての人（まだ選んでいない人）には、読み込みが終わったら自動で開く
	task.spawn(function()
		while player:GetAttribute("Costume") == nil do
			task.wait(0.5)
		end
		if player:GetAttribute("Costume") == "" then
			panel.Visible = true
		end
	end)
end

return CostumePicker
