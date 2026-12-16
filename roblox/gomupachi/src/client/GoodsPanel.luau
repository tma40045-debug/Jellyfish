--!strict
-- 昭和グッズの画面。右上の「飾り」ボタンで開き、手に入れたグッズを付けたり外したりする。
-- 一覧はサーバーから GoodsUpdated で届く（手に入れたか・付けているか・条件の説明）。

local Players = game:GetService("Players")

local GoodsPanel = {}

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
	画面と、右上の「飾り」ボタンを作る。最初に1回だけ呼ぶ。
	@param onToggle グッズのボタンを押したときに呼ぶ関数（key を渡す）
	@return 一覧を描き直す関数（サーバーから一覧が届いたら呼ぶ）
]]
function GoodsPanel.init(onToggle: (string) -> ()): ({ any }) -> ()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "GoodsPanel"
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
	openButton.Text = "🎩 飾り"
	openButton.Parent = gui
	round(openButton, 10)

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -8, 0, 52)
	panel.Size = UDim2.fromOffset(330, 420)
	panel.BackgroundColor3 = Color3.fromRGB(255, 245, 225)
	panel.Visible = false
	panel.Parent = gui
	round(panel, 14)
	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = FONT
	title.TextScaled = true
	title.TextColor3 = INK
	title.Text = "昭和グッズ"
	title.Parent = panel
	local list = Instance.new("Frame")
	list.Position = UDim2.fromOffset(10, 46)
	list.Size = UDim2.new(1, -20, 1, -56)
	list.BackgroundTransparency = 1
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- 一覧を描き直す
	return function(items: { any })
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for i, item in items do
			local row = Instance.new("Frame")
			row.LayoutOrder = i
			row.Size = UDim2.new(1, 0, 0, 56)
			row.BackgroundColor3 = WHITE
			row.Parent = list
			round(row, 10)
			local name = Instance.new("TextLabel")
			name.Position = UDim2.fromOffset(10, 4)
			name.Size = UDim2.new(1, -110, 0, 26)
			name.BackgroundTransparency = 1
			name.Font = FONT
			name.TextScaled = true
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextColor3 = if item.unlocked then INK else Color3.fromRGB(150, 150, 160)
			name.Text = item.name
			name.Parent = row
			local note = Instance.new("TextLabel")
			note.Position = UDim2.fromOffset(10, 30)
			note.Size = UDim2.new(1, -110, 0, 20)
			note.BackgroundTransparency = 1
			note.Font = FONT
			note.TextScaled = true
			note.TextXAlignment = Enum.TextXAlignment.Left
			note.TextColor3 = Color3.fromRGB(120, 120, 140)
			note.Text = if item.unlocked then "手に入れた！" else "条件：" .. item.text
			note.Parent = row
			local button = Instance.new("TextButton")
			button.AnchorPoint = Vector2.new(1, 0.5)
			button.Position = UDim2.new(1, -8, 0.5, 0)
			button.Size = UDim2.fromOffset(90, 40)
			button.Font = FONT
			button.TextScaled = true
			button.TextColor3 = WHITE
			button.BackgroundColor3 = if not item.unlocked then Color3.fromRGB(170, 170, 175) elseif item.worn then Color3.fromRGB(120, 120, 140) else Color3.fromRGB(80, 190, 110)
			button.Text = if not item.unlocked then "🔒" elseif item.worn then "外す" else "付ける"
			button.Parent = row
			round(button, 10)
			button.Activated:Connect(function()
				onToggle(item.key)
			end)
		end
	end
end

return GoodsPanel
