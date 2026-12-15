--!nocheck
-- テスト用のモジュール読み込み係。
-- Roblox の外（ふつうの Luau）で src/shared のモジュールを動かすため、
-- script・require・Color3 を最低限の偽物に置き換えてから読み込む。
-- 実行には readfile と compile を持つ Luau ランナーが必要（README の「テスト」を参照）。

local ROOT = ROOT or "."

local modules = {}

-- Color3 の偽物（値を覚えるだけ）
Color3 = {
	fromRGB = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
	new = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
}

--[[
	src/shared のモジュールを1つ読み込む。中の require(script.Parent.X) は、
	すでに読み込んだモジュール X を返すようにしておく。
	@param name モジュール名（"Config" など）
	@return モジュールの戻り値
]]
local function load(name)
	if modules[name] then
		return modules[name]
	end
	local path = ROOT .. "/src/shared/" .. name .. ".luau"
	local chunk = compile(readfile(path), path)
	script = setmetatable({}, {
		__index = function(_, key)
			if key == "Parent" then
				-- script.Parent.Config も script.Parent:WaitForChild("Config") も、モジュール名を返す
				return setmetatable({
					WaitForChild = function(_, child)
						return child
					end,
				}, {
					__index = function(_, child)
						return child
					end,
				})
			end
			return nil
		end,
	})
	require = function(childName)
		return load(childName)
	end
	modules[name] = chunk()
	return modules[name]
end

return load
