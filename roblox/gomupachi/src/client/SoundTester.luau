--!strict
-- 音テスト用のパネル。Roblox Studio で遊んでいるときだけ出る（公開したゲームでは出ない）。
-- 遊んで条件を満たさないと鳴らない音（ボス撃破・なかまなど）も、ボタン1つで確認できるようにするためのもの。

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Sounds = require(script.Parent:WaitForChild("Sounds"))

local SoundTester = {}

-- ボタンの並び：表示名と、鳴らし方
local ENTRIES: { { label: string, sfx: string?, mood: string? } } = {
	{ label = "引く", sfx = "pull" },
	{ label = "撃つ", sfx = "shoot" },
	{ label = "ジャスト", sfx = "just" },
	{ label = "ゴムが切れる", sfx = "snap" },
	{ label = "当たる", sfx = "hit" },
	{ label = "弱点", sfx = "weak" },
	{ label = "カキン", sfx = "kakin" },
	{ label = "壊れる", sfx = "break" },
	{ label = "なかま", sfx = "nakama" },
	{ label = "エリア", sfx = "area" },
	{ label = "ボス撃破", sfx = "boss" },
	{ label = "買い物", sfx = "buy" },
	{ label = "BGM ふだん", mood = "lobby" },
	{ label = "BGM ボス", mood = "boss" },
}

--[[
	音テストのボタンとパネルを作る。Studio 以外では何もしない。
]]
function SoundTester.init()
	if not RunService:IsStudio() then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoundTester"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20

	-- 右上（「着がえ」の下）の「音テスト」ボタン（押すとパネルが開く）
	local toggle = Instance.new("TextButton")
	toggle.Name = "Toggle"
	toggle.AnchorPoint = Vector2.new(1, 0)
	toggle.Position = UDim2.new(1, -8, 0, 52)
	toggle.Size = UDim2.fromOffset(110, 36)
	toggle.Text = "🔊 音テスト"
	toggle.TextScaled = true
	toggle.Font = Enum.Font.GothamBold
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
	toggle.Parent = gui
	Instance.new("UICorner").Parent = toggle

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -8, 0, 94)
	panel.Size = UDim2.fromOffset(170, 34 * #ENTRIES + 8)
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.Parent = panel

	for i, entry in ENTRIES do
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(160, 30)
		b.Text = entry.label
		b.TextScaled = true
		b.Font = Enum.Font.GothamBold
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = if entry.mood then Color3.fromRGB(60, 160, 230) else Color3.fromRGB(255, 150, 60)
		b.Parent = panel
		Instance.new("UICorner").Parent = b
		b.Activated:Connect(function()
			if entry.sfx then
				Sounds.play(entry.sfx)
			elseif entry.mood then
				Sounds.setMood(entry.mood)
			end
		end)
	end

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SoundTester
