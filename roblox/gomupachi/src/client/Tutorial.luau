--!strict
-- はじめての人を、最初の1分で迷わせないための案内（自分の画面だけ）。
--   1. まだ1体も壊していない：いちばん近い相手の上に、はずむ矢印「ここをねらえ！」
--   2. 1〜2体壊した：「なかまが出たよ！どんどん壊そう」
--   3. ゴムを強くできるコインがたまった：「強化」タブを光らせて案内
-- ゴムを1回強くしたら、案内はおしまい。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))

local Tutorial = {}

local player = Players.LocalPlayer

--[[
	いちばん近い、ふつうの相手の体を探す。
	@return 体のパーツ（見つからなければ nil）
]]
local function nearestTarget(): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Targets")
	if not root or not folder then
		return nil
	end
	local best: BasePart? = nil
	local bestDistance = 120
	for _, model in folder:GetChildren() do
		local body = model:FindFirstChild("Body")
		if body and body:IsA("BasePart") and model:GetAttribute("Boss") ~= true then
			local distance = (body.Position - root.Position).Magnitude
			if distance < bestDistance then
				best = body
				bestDistance = distance
			end
		end
	end
	return best
end

--[[
	案内を始める。最初に1回だけ呼ぶ。
	@param hint 画面上の案内の文字
	@param upgradeTab 「強化」タブ（光らせて案内する）
]]
function Tutorial.start(hint: TextLabel, upgradeTab: GuiObject)
	-- はずむ矢印（相手の上に出す）
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "TutorialArrow"
	arrow.Size = UDim2.fromOffset(200, 80)
	arrow.AlwaysOnTop = true
	arrow.Enabled = false
	arrow.Parent = player:WaitForChild("PlayerGui")
	local arrowText = Instance.new("TextLabel")
	arrowText.Size = UDim2.fromScale(1, 1)
	arrowText.BackgroundTransparency = 1
	arrowText.Font = Enum.Font.FredokaOne
	arrowText.TextScaled = true
	arrowText.TextColor3 = Color3.fromRGB(255, 220, 60)
	arrowText.TextStrokeTransparency = 0
	arrowText.Text = "ここをねらえ！\n▼"
	arrowText.Parent = arrow

	-- 強化タブを光らせる枠
	local glow = Instance.new("UIStroke")
	glow.Thickness = 4
	glow.Color = Color3.fromRGB(255, 230, 80)
	glow.Enabled = false
	glow.Parent = upgradeTab

	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		if player:GetAttribute("Breaks") == nil then
			return -- まだ読み込み中
		end
		local breaks = player:GetAttribute("Breaks") or 0
		local rubber = player:GetAttribute("Rubber") or 0
		local coins = player:GetAttribute("Coins") or 0
		local bounce = math.sin(os.clock() * 6)

		if rubber >= 1 and breaks >= Config.TutorialBreaks then
			-- 案内はおしまい
			hint.Visible = false
			arrow.Enabled = false
			glow.Enabled = false
			if connection then
				connection:Disconnect()
			end
			arrow:Destroy()
			glow:Destroy()
			return
		end

		if breaks == 0 then
			local target = nearestTarget()
			arrow.Adornee = target
			arrow.Enabled = target ~= nil
			arrow.StudsOffset = Vector3.new(0, 4 + bounce * 0.5, 0)
			hint.Text = "光る点をねらって、長押しで引いて、黄色いところで離そう！"
			hint.Visible = true
			glow.Enabled = false
		elseif rubber == 0 and coins >= Rules.rubberCost(0) then
			arrow.Enabled = false
			hint.Text = "コインがたまった！ 左の「強化」でゴムを強くしよう"
			hint.Visible = true
			glow.Enabled = true
			glow.Transparency = 0.3 + 0.3 * bounce
		elseif breaks < Config.TutorialBreaks then
			arrow.Enabled = false
			hint.Text = "なかまが出たよ！ どんどん壊そう"
			hint.Visible = true
			glow.Enabled = false
		else
			arrow.Enabled = false
			hint.Visible = false
			glow.Enabled = false
		end
	end)
end

return Tutorial
