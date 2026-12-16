--!strict
-- 画面と空間の「派手な演出」をまとめたモジュール。
-- テロップ・フラッシュ・画面の揺れ・紙吹雪・スピード線・光の柱を担当する。
-- どれも見た目だけで、ゲームの結果には一切かかわらない（クライアントだけで動く）。

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Effects = {}

local FONT = Enum.Font.FredokaOne
local BASE_FOV = 70

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local overlay: ScreenGui? = nil
local speedLinesOn = false
local shakeUntil = 0
local shakeStart = 0
local shakePower = 0
local fovTween: Tween? = nil

-- 紙吹雪の色（駄菓子屋っぽいカラフルな色）
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 90, 140),
	Color3.fromRGB(255, 205, 60),
	Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(130, 230, 120),
	Color3.fromRGB(190, 120, 255),
	Color3.fromRGB(255, 255, 255),
}

--[[
	演出用の画面（いちばん手前に重ねる ScreenGui）を用意する。最初に1回だけ呼ぶ。
]]
function Effects.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Fx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	overlay = gui

	-- 画面の揺れ：キャラクターのカメラをずらして揺らす（Scriptable カメラのときは何もしない）
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and camera.CameraType ~= Enum.CameraType.Scriptable then
			humanoid.CameraOffset = Effects.shakeOffset()
		end
	end)
end

--[[
	演出用の画面を返す（まだ無ければ作る）。
	@return ScreenGui
]]
local function layer(): ScreenGui
	if not overlay then
		Effects.init()
	end
	return overlay :: ScreenGui
end

--[[
	画面の真ん中に、ポンッと弾むでっかいテロップを出す。
	@param text 表示する文字
	@param color 文字の色
	@param slot 表示する高さ（"main" は上のほう、"sub" はその下）
	@param duration 表示する秒数
]]
function Effects.banner(text: string, color: Color3, slot: string?, duration: number?)
	local y = if slot == "sub" then 0.46 else 0.32
	local height = if slot == "sub" then 0.08 else 0.13
	local label = Instance.new("TextLabel")
	label.Name = "Banner"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.86, height)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.Rotation = math.random(-6, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(30, 30, 60)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = label
	label.Parent = layer()

	-- 0 → 大きめ → ちょうどいい大きさ、と弾ませる
	local grow = TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.25 })
	grow:Play()
	grow.Completed:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		TweenService:Create(label, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { Rotation = -label.Rotation * 0.5 }):Play()
	end)
	task.delay(duration or 1.2, function()
		local fade = TweenInfo.new(0.3)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		TweenService:Create(scale, fade, { Scale = 1.4 }):Play()
		task.delay(0.35, function()
			label:Destroy()
		end)
	end)
end

--[[
	画面全体を一瞬だけ光らせる。
	@param color 光の色
	@param strength 濃さ（0〜1、大きいほど濃い）
]]
function Effects.flash(color: Color3, strength: number?)
	local frame = Instance.new("Frame")
	frame.Name = "Flash"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1 - (strength or 0.5)
	frame.Parent = layer()
	local fade = TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
	fade:Play()
	fade.Completed:Connect(function()
		frame:Destroy()
	end)
end

--[[
	画面を揺らす。強い揺れが来たら、弱い揺れより優先する。
	@param power 揺れの強さ（スタッド。0.3〜1.5くらい）
	@param duration 揺れる秒数
]]
function Effects.shake(power: number, duration: number)
	local now = os.clock()
	if now < shakeUntil and power < shakePower then
		return
	end
	shakePower = power
	shakeStart = now
	shakeUntil = now + duration
end

--[[
	今の揺れのずれ（だんだん弱くなる）。
	@return カメラのずれ
]]
function Effects.shakeOffset(): Vector3
	local now = os.clock()
	if now >= shakeUntil then
		return Vector3.zero
	end
	local left = (shakeUntil - now) / math.max(shakeUntil - shakeStart, 0.01)
	local p = shakePower * left
	return Vector3.new((math.random() - 0.5) * 2 * p, (math.random() - 0.5) * 2 * p, (math.random() - 0.5) * 2 * p)
end

--[[
	視野を一瞬広げて、勢いを感じさせる（ズームアウト → 戻る）。
	@param amount 広げる角度
]]
function Effects.fovKick(amount: number)
	if fovTween then
		fovTween:Cancel()
	end
	camera.FieldOfView = BASE_FOV + amount
	local back = TweenService:Create(camera, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = BASE_FOV })
	fovTween = back
	back:Play()
end

--[[
	画面の上から紙吹雪を降らせる。
	@param count 紙の枚数
	@param colors 使う色（省略するとカラフル）
]]
function Effects.confetti(count: number, colors: { Color3 }?)
	local palette = colors or CONFETTI_COLORS
	for _ = 1, count do
		local piece = Instance.new("Frame")
		piece.Name = "Confetti"
		piece.BorderSizePixel = 0
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20))
		piece.BackgroundColor3 = palette[math.random(1, #palette)]
		local startX = math.random()
		piece.Position = UDim2.fromScale(startX, -0.05 - math.random() * 0.2)
		piece.Rotation = math.random(0, 360)
		piece.Parent = layer()
		local time = 1.4 + math.random() * 1.2
		local tween = TweenService:Create(piece, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(startX + (math.random() - 0.5) * 0.3, 1.1),
			Rotation = piece.Rotation + math.random(-540, 540),
		})
		tween:Play()
		tween.Completed:Connect(function()
			piece:Destroy()
		end)
	end
end

--[[
	飛んでいる間、画面に流れる白い線（スピード線）を出したり止めたりする。
	@param on 出すなら true
]]
function Effects.speedLines(on: boolean)
	if on == speedLinesOn then
		return
	end
	speedLinesOn = on
	if not on then
		return
	end
	task.spawn(function()
		while speedLinesOn do
			local line = Instance.new("Frame")
			line.Name = "SpeedLine"
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.new(1, 1, 1)
			line.BackgroundTransparency = 0.35
			line.Size = UDim2.new(0, math.random(2, 4), 0.12 + math.random() * 0.15, 0)
			local x = math.random()
			line.Position = UDim2.fromScale(x, -0.3)
			line.Parent = layer()
			local tween = TweenService:Create(line, TweenInfo.new(0.28, Enum.EasingStyle.Linear), {
				Position = UDim2.fromScale(x, 1.2),
				BackgroundTransparency = 0.8,
			})
			tween:Play()
			tween.Completed:Connect(function()
				line:Destroy()
			end)
			task.wait(0.03)
		end
	end)
end

--[[
	画面の部品の近くから、文字をふわっと浮かび上がらせて消す（「+16」など）。
	@param text 表示する文字
	@param color 文字の色
	@param anchor 近くに出したい画面の部品
]]
function Effects.floatText(text: string, color: Color3, anchor: GuiObject)
	local label = Instance.new("TextLabel")
	label.Name = "FloatText"
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(140, 30)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(30, 30, 60)
	stroke.Parent = label
	-- 画面上の位置（IgnoreGuiInset の演出画面に合わせて、上のすき間ぶんをずらす）
	local inset = game:GetService("GuiService"):GetGuiInset()
	local pos = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 + inset
	label.Position = UDim2.fromOffset(pos.X + math.random(-30, 30), pos.Y + anchor.AbsoluteSize.Y * 0.6)
	label.Parent = layer()
	local tween = TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = label.Position - UDim2.fromOffset(0, 50),
		TextTransparency = 1,
	})
	TweenService:Create(stroke, TweenInfo.new(0.9), { Transparency = 1 }):Play()
	tween:Play()
	tween.Completed:Connect(function()
		label:Destroy()
	end)
end

--[[
	空間の一点から、色つきの粒をバーンと飛び散らせる（命中・破壊・なかま出現など）。
	@param position 場所
	@param color 粒の色
	@param amount 粒の数
]]
function Effects.burstAt(position: Vector3, color: Color3, amount: number?)
	local holder = Instance.new("Part")
	holder.Name = "Burst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(0.6, 1.3)
	emitter.Speed = NumberRange.new(18, 40)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.LightEmission = 0.6
	emitter.Rate = 0
	emitter.Parent = holder
	holder.Parent = workspace
	emitter:Emit(amount or 60)
	task.delay(2, function()
		holder:Destroy()
	end)
end

--[[
	空まで届く光の柱を立てて、ゆっくり消す（レアななかまが出たとき）。
	@param position 足もとの場所
	@param color 光の色
]]
function Effects.beam(position: Vector3, color: Color3)
	local pillar = Instance.new("Part")
	pillar.Name = "RarityBeam"
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Material = Enum.Material.Neon
	pillar.Color = color
	pillar.Transparency = 0.3
	pillar.Size = Vector3.new(120, 7, 7)
	-- 円柱は横向きなので、立てるために Z 軸で90度回す
	pillar.CFrame = CFrame.new(position + Vector3.new(0, 58, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 30
	light.Brightness = 4
	light.Parent = pillar
	pillar.Parent = workspace
	local fade = TweenService:Create(pillar, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Size = Vector3.new(120, 1, 1),
	})
	fade:Play()
	fade.Completed:Connect(function()
		pillar:Destroy()
	end)
end

--[[
	画面の部品を、息をするように大きくなったり小さくなったりさせ続ける（押してほしいボタンを目立たせる）。
	@param target 動かす部品
	@param amount 大きくなる割合（0.06 なら 6%）
]]
function Effects.pulse(target: GuiObject, amount: number)
	local scale = target:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = target
	TweenService:Create(scale, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Scale = 1 + amount,
	}):Play()
end

--[[
	相手が壊れたとき、その形のまま細かい破片に割って、はじけ飛ばす（自分の画面だけで動く）。
	破片は数秒で薄くなって消えるので、たくさん壊しても重くならない。
	@param cframe 壊れた相手の位置と向き
	@param size 壊れた相手の大きさ
	@param color 色
	@param material 質感の名前
	@param pieces 1辺あたりの分け数（2〜3。ボスは多め）
]]
function Effects.debris(cframe: CFrame, size: Vector3, color: Color3, material: string, pieces: number)
	local folder = workspace:FindFirstChild("Debris") or Instance.new("Folder")
	folder.Name = "Debris"
	folder.Parent = workspace
	local mat = (Enum.Material :: any)[material] or Enum.Material.SmoothPlastic
	local n = math.clamp(math.floor(pieces), 1, 4)
	local chunk = size / n
	local center = cframe.Position
	for ix = 1, n do
		for iy = 1, n do
			for iz = 1, math.max(1, n - 1) do
				local local3 = Vector3.new((ix - 0.5) / n - 0.5, (iy - 0.5) / n - 0.5, (iz - 0.5) / math.max(1, n - 1) - 0.5) * size
				local p = Instance.new("Part")
				p.Name = "Chip"
				p.Size = chunk * (0.7 + math.random() * 0.25)
				p.Color = color
				p.Material = mat
				p.CanQuery = false
				p.CanTouch = false
				p.CFrame = cframe * CFrame.new(local3) * CFrame.Angles(math.random() * 0.6, math.random() * 0.6, math.random() * 0.6)
				p.Parent = folder
				local outward = (p.Position - center)
				local dir = if outward.Magnitude > 0.01 then outward.Unit else Vector3.new(0, 1, 0)
				p.AssemblyLinearVelocity = dir * (18 + math.random() * 22) + Vector3.new(0, 22 + math.random() * 18, 0)
				p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
				task.delay(2.2, function()
					TweenService:Create(p, TweenInfo.new(0.8), { Transparency = 1, Size = p.Size * 0.3 }):Play()
				end)
				task.delay(3.1, function()
					p:Destroy()
				end)
			end
		end
	end
end

--[[
	空間の一点に、ふわっと浮かんで消える文字（ダメージの数字・「カキン！」など）を出す。
	@param position 場所
	@param text 文字
	@param color 文字の色
	@param big 大きく出すなら true（弱点・とどめなど）
]]
function Effects.worldText(position: Vector3, text: string, color: Color3, big: boolean?)
	local holder = Instance.new("Part")
	holder.Name = "WorldText"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Position = position
	local gui = Instance.new("BillboardGui")
	gui.Size = if big then UDim2.fromOffset(220, 70) else UDim2.fromOffset(150, 46)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Rotation = math.random(-8, 8)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(30, 30, 60)
	stroke.Parent = label
	holder.Parent = workspace
	TweenService:Create(holder, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = position + Vector3.new(0, 4, 0) }):Play()
	task.delay(0.6, function()
		TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
	end)
	task.delay(1, function()
		holder:Destroy()
	end)
end

return Effects
