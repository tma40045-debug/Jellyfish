--!strict
-- 画面と空間の「派手な演出」をまとめたモジュール。
-- テロップ・フラッシュ・画面の揺れ・紙吹雪・スピード線・光の柱・通り過ぎる空の景色を担当する。
-- どれも見た目だけで、ゲームの結果には一切かかわらない（クライアントだけで動く）。

local Lighting = game:GetService("Lighting")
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

-- 紙吹雪の色（ソーダっぽいカラフルな色）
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
	gui.Name = "SodaFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	overlay = gui

	-- 画面の揺れ：飛行中（Scriptable カメラ）以外はキャラクターのカメラをずらして揺らす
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
	空間の一点から、色つきの粒をバーンと飛び散らせる（暴発・着地・レア出現など）。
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
	空まで届く光の柱を立てて、ゆっくり消す（レアなアワっこが出たとき）。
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

-- 空のエリアごとに、目の前を通り過ぎていく景色の作り方
-- shape: 形、colors: 色、material: 質感、size: 大きさ（最小と最大）、count: 数
local SKY_PROPS: { [number]: { shape: Enum.PartType, colors: { Color3 }, material: Enum.Material, size: { number }, count: number, transparency: number } } = {
	[2] = { shape = Enum.PartType.Block, colors = { Color3.fromRGB(170, 180, 200), Color3.fromRGB(200, 205, 220) }, material = Enum.Material.Concrete, size = { 8, 18 }, count = 6, transparency = 0 },
	[3] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(235, 245, 255) }, material = Enum.Material.SmoothPlastic, size = { 14, 30 }, count = 10, transparency = 0.1 },
	[4] = { shape = Enum.PartType.Block, colors = { Color3.fromRGB(255, 240, 90) }, material = Enum.Material.Neon, size = { 1, 26 }, count = 8, transparency = 0 },
	[5] = { shape = Enum.PartType.Block, colors = { Color3.fromRGB(110, 255, 190), Color3.fromRGB(120, 200, 255), Color3.fromRGB(200, 140, 255) }, material = Enum.Material.Neon, size = { 3, 40 }, count = 8, transparency = 0.45 },
	[6] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(230, 230, 220) }, material = Enum.Material.Slate, size = { 40, 60 }, count = 1, transparency = 0 },
	[7] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(255, 120, 180), Color3.fromRGB(255, 220, 90), Color3.fromRGB(140, 220, 255), Color3.fromRGB(170, 255, 140) }, material = Enum.Material.SmoothPlastic, size = { 4, 10 }, count = 14, transparency = 0 },
	[8] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 240, 180) }, material = Enum.Material.Neon, size = { 1, 3 }, count = 26, transparency = 0 },
	[9] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(20, 10, 40), Color3.fromRGB(150, 80, 255) }, material = Enum.Material.Neon, size = { 6, 30 }, count = 5, transparency = 0.2 },
	[10] = { shape = Enum.PartType.Ball, colors = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 220, 120), Color3.fromRGB(80, 160, 255), Color3.fromRGB(200, 100, 255) }, material = Enum.Material.Neon, size = { 3, 9 }, count = 20, transparency = 0 },
}

--[[
	新しいエリアに入ったとき、そのエリアらしい景色（雲・カミナリ・オーロラ・月など）を
	ボトルの上に出して、上から下へ一気に通り過ぎさせる。飛んでいる感じを強くするための演出。
	@param areaIndex エリア番号
	@param around ボトルの今の場所
]]
function Effects.skyProps(areaIndex: number, around: Vector3)
	local spec = SKY_PROPS[areaIndex]
	if not spec then
		return
	end
	if areaIndex == 4 then
		-- カミナリ雲：空ごとピカッと光る
		local original = Lighting.Brightness
		Lighting.Brightness = original + 3
		task.delay(0.12, function()
			Lighting.Brightness = original
		end)
	end
	for i = 1, spec.count do
		local prop = Instance.new("Part")
		prop.Name = "SkyProp"
		prop.Anchored = true
		prop.CanCollide = false
		prop.CanQuery = false
		prop.CanTouch = false
		prop.CastShadow = false
		prop.Shape = spec.shape
		prop.Material = spec.material
		prop.Color = spec.colors[(i - 1) % #spec.colors + 1]
		prop.Transparency = spec.transparency
		local s = spec.size[1] + math.random() * (spec.size[2] - spec.size[1])
		if spec.shape == Enum.PartType.Ball then
			prop.Size = Vector3.new(s, s, s)
		elseif areaIndex == 4 or areaIndex == 5 then
			-- カミナリとオーロラは細長くする
			prop.Size = Vector3.new(math.max(s * 0.08, 0.6), s, math.max(s * 0.08, 0.6))
		else
			prop.Size = Vector3.new(s, s * 1.6, s)
		end
		local spread = if spec.count == 1 then 0 else 55
		local offset = Vector3.new((math.random() - 0.5) * 2 * spread, 90 + math.random() * 80, (math.random() - 0.5) * 2 * spread)
		if spec.count == 1 then
			offset = Vector3.new(45, 120, -35) -- 月は1つだけ、横に大きく見せる
		end
		prop.CFrame = CFrame.new(around + offset) * CFrame.Angles(0, math.random() * math.pi, (math.random() - 0.5) * 0.6)
		prop.Parent = workspace
		local fall = TweenService:Create(prop, TweenInfo.new(1.1 + math.random() * 0.5, Enum.EasingStyle.Linear), {
			CFrame = prop.CFrame - Vector3.new(0, 260, 0),
		})
		fall:Play()
		fall.Completed:Connect(function()
			prop:Destroy()
		end)
	end
end

return Effects
