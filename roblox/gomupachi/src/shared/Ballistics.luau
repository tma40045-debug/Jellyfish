--!strict
-- 弾の飛び方（放物線）の計算。サーバーの当たり判定と、手元の見た目・ねらいの点線の両方で同じ式を使う。
-- 同じ式を使うことで「見えた通りに当たる」ようにしている。

local Config = require(script.Parent:WaitForChild("Config"))

local Ballistics = {}

local GRAVITY = Vector3.new(0, -Config.ShotGravity, 0)

--[[
	撃ち出す点からねらう点へ向けた、最初の速さと向き（速度ベクトル）を決める。
	まっすぐの向きに少しだけ上向きを足して、遠くをねらうと山なりに飛ぶようにする。
	@param origin 撃ち出す点
	@param aim ねらう点
	@param speedFactor ゲージで決まる速さの割合（0〜1）
	@return 速度ベクトル
]]
function Ballistics.launchVelocity(origin: Vector3, aim: Vector3, speedFactor: number): Vector3
	local offset = aim - origin
	local direction = if offset.Magnitude > 0.01 then offset.Unit else Vector3.new(0, 0, -1)
	local speed = Config.ShotSpeed * speedFactor
	-- ねらう点までの距離に合わせて、重力で落ちるぶんを上に補う（近くはほぼまっすぐ）。
	-- ただし上向きは「速さの7割」まで。弱く引いたまま遠くをねらうと、届かずに手前に落ちる
	local flightTime = offset.Magnitude / speed
	local lift = math.min(0.5 * Config.ShotGravity * flightTime, speed * 0.7)
	return direction * speed + Vector3.new(0, lift, 0)
end

--[[
	撃ってから t 秒後の弾の位置。
	@param origin 撃ち出す点
	@param velocity 最初の速度ベクトル
	@param t 経過秒数
	@return 位置
]]
function Ballistics.positionAt(origin: Vector3, velocity: Vector3, t: number): Vector3
	return origin + velocity * t + GRAVITY * (0.5 * t * t)
end

--[[
	撃ち出す点（右手の少し前）。キャラクターの体の向きから決める。
	@param root キャラクターの HumanoidRootPart
	@param aim ねらう点
	@return 撃ち出す点
]]
function Ballistics.muzzle(root: BasePart, aim: Vector3): Vector3
	local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
	return root.Position + Vector3.new(0, 1.6, 0) + forward * 2
end

return Ballistics
