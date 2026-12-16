--!strict
-- ゴムを引いている間の「動き」を見せるモジュール（自分の画面だけ）。
--   ・両腕を前に出して構え、引くほど右腕を後ろへ引き、ひじを曲げる
--   ・玉の入った受け皿が、ゴムといっしょに後ろへ伸びる
--   ・カメラが少しだけ寄って、ねらう感じを出す
-- 腕の角度は、毎フレーム「アニメーションが動いた直後」に関節の Transform を上書きして作る。
-- こうすると歩くアニメーションに負けず、アニメーションの素材を用意しなくても動く。
-- 関節は古い仕組み（Motor6D）と新しい仕組み（AnimationConstraint）のどちらでも動く。
-- 角度の向きが合わないときは、下の POSE の数字だけを直せばよい。

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PullPose = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- 構えの角度（度）。X は前へ上げる回転、Y は体の内側へ寄せる回転
local POSE = {
	leftRaise = 90, -- 左腕（スリングショットを持つ腕）を前へ
	rightRaise = 85, -- 右腕も最初は前へ
	rightPullBack = -30, -- いっぱいまで引くと、右腕をこれだけ下げて後ろへ
	rightInward = 25, -- 右腕を体の中心へ寄せる
	elbowBend = 110, -- いっぱいまで引いたときの、右ひじの曲がり
}
local PULL_DISTANCE = 2.6 -- 受け皿が後ろへ伸びる最大の長さ（スタッド）
local ZOOM_FOV = 58 -- いっぱいまで引いたときの視野（ふだんは 70）

local joints: { [string]: Instance } = {} -- 関節（Motor6D か AnimationConstraint。どちらも Transform を持つ）
local pouch: Part? = nil
local active = false
local blend = 0 -- 構えの強さ（0 = ふだん、1 = 構えた）
local currentRatio = 0

--[[
	キャラクターが出るたびに、腕の関節を名前で探し直す（R15 のキャラクターだけ構えを付ける）。
	@param character キャラクター
	@param waitForArms 腕が読み込まれるまで待つなら true（出てきた直後だけ）
]]
local function bind(character: Model, waitForArms: boolean?)
	joints = {}
	if waitForArms then
		character:WaitForChild("RightUpperArm", 5)
	end
	for key, name in { leftShoulder = "LeftShoulder", rightShoulder = "RightShoulder", rightElbow = "RightElbow" } do
		for _, item in character:GetDescendants() do
			if item.Name == name and (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) then
				joints[key] = item
				break
			end
		end
	end
	if waitForArms and (not joints.leftShoulder or not joints.rightShoulder) then
		warn("[PullPose] 腕の関節が見つからないので、構えの動きは出ません（R6 のキャラクターかもしれません）")
	end
end

--[[
	スリングショットの2本の先（ゴムの付け根）を探す。
	@return 左の先、右の先（なければ nil）
]]
local function tips(): (Attachment?, Attachment?)
	local character = player.Character
	local model = character and character:FindFirstChild("Gomupachi")
	if not model then
		return nil, nil
	end
	local left = model:FindFirstChild("ProngL")
	local right = model:FindFirstChild("ProngR")
	return left and left:FindFirstChild("Tip") :: Attachment?, right and right:FindFirstChild("Tip") :: Attachment?
end

--[[
	構えの強さ blend と引き具合 ratio から、関節の角度を決めて当てはめる。
	@param ratio 引き具合（0〜1）
]]
local function applyPose(ratio: number)
	local r = math.clamp(ratio, 0, 1)
	local left: any = joints.leftShoulder
	if left then
		left.Transform = CFrame.Angles(math.rad(POSE.leftRaise * blend), 0, 0)
	end
	local right: any = joints.rightShoulder
	if right then
		local raise = (POSE.rightRaise + POSE.rightPullBack * r) * blend
		right.Transform = CFrame.Angles(math.rad(raise), math.rad(POSE.rightInward * blend), 0)
	end
	local elbow: any = joints.rightElbow
	if elbow then
		elbow.Transform = CFrame.Angles(math.rad(POSE.elbowBend * r * blend), 0, 0)
	end
end

--[[
	受け皿とゴム（自分の画面だけの見た目）を作る。
	@param color 弾の色
	@param size 弾の大きさ
]]
local function makePouch(color: Color3, size: number)
	local left, right = tips()
	if not left or not right then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Pouch"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(size, size, size)
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = workspace
	local center = Instance.new("Attachment")
	center.Parent = p
	for _, tip in { left, right } do
		local beam = Instance.new("Beam")
		beam.Attachment0 = tip
		beam.Attachment1 = center
		beam.Width0 = 0.14
		beam.Width1 = 0.2
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(Color3.fromRGB(230, 80, 80))
		beam.Parent = p
	end
	pouch = p
	-- 引いている間は、もとの「まっすぐなゴム」を隠す
	local band = left.Parent and left.Parent:FindFirstChild("Band") :: Beam?
	if band then
		band.Enabled = false
	end
end

--[[
	受け皿を片付けて、もとのゴムを出す。
]]
local function removePouch()
	if pouch then
		pouch:Destroy()
		pouch = nil
	end
	local left = tips()
	local band = left and left.Parent and left.Parent:FindFirstChild("Band") :: Beam?
	if band then
		band.Enabled = true
	end
end

--[[
	構え始める（ゴムを引き始めたとき）。
	@param ammoColor 弾の色
	@param ammoSize 弾の大きさ
]]
function PullPose.begin(ammoColor: Color3, ammoSize: number)
	-- 着がえで体の部位が入れ替わっていることがあるので、関節を探し直す
	if player.Character then
		bind(player.Character)
	end
	active = true
	blend = 0
	removePouch()
	makePouch(ammoColor, ammoSize)
end

--[[
	引いている間、毎フレーム呼ぶ。構えを強め、受け皿を後ろへ伸ばし、カメラを寄せる。
	@param ratio 引き具合（0〜。1でいっぱい）
	@param dt 前のフレームからの秒数
]]
function PullPose.update(ratio: number, dt: number)
	if not active then
		return
	end
	blend = math.min(blend + dt * 6, 1) -- 0.17秒ほどで構えきる
	currentRatio = ratio
	local left, right = tips()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if pouch and left and right and root then
		local mid = (left.WorldPosition + right.WorldPosition) / 2
		local back = -root.CFrame.LookVector
		-- 引きすぎると少しぶるぶる震える（切れそうな感じ）
		local shake = if ratio > 1 then (math.random() - 0.5) * 0.15 else 0
		pouch.Position = mid + back * (0.3 + PULL_DISTANCE * math.clamp(ratio, 0, 1.15)) + Vector3.new(shake, shake, 0)
	end
	camera.FieldOfView = 70 - (70 - ZOOM_FOV) * math.clamp(ratio, 0, 1) * blend
end

--[[
	離したとき（撃った・切れた）。受け皿をパチンと前へ戻し、腕をゆっくり下ろす。
]]
function PullPose.finish()
	if not active then
		return
	end
	active = false
	local left, right = tips()
	local old = pouch
	pouch = nil
	if old and left and right then
		local mid = (left.WorldPosition + right.WorldPosition) / 2
		local snap = TweenService:Create(old, TweenInfo.new(0.06), { Position = mid, Transparency = 1 })
		snap:Play()
		snap.Completed:Once(function()
			old:Destroy()
			if not active then
				removePouch() -- もとのゴムを出す
			end
		end)
	else
		if old then
			old:Destroy()
		end
		removePouch()
	end
	-- 腕を0.25秒かけてふだんの姿勢へ戻す（戻しきったら、歩くアニメーションに任せる）
	currentRatio = 0
	task.spawn(function()
		while blend > 0 and not active do
			blend = math.max(blend - 1 / 15, 0)
			task.wait()
		end
	end)
end

--[[
	キャラクターの出現を見張る。最初に1回だけ呼ぶ。
]]
function PullPose.init()
	-- アニメーションが関節を動かした直後（物理の計算の前）に、構えの角度で上書きする
	RunService.Stepped:Connect(function()
		if blend > 0 then
			applyPose(currentRatio)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		active = false
		blend = 0
		removePouch()
		bind(character, true)
	end)
	if player.Character then
		task.spawn(bind, player.Character, true)
	end
end

return PullPose
