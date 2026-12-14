--!nocheck
-- DataLock（セーブの使用中ロック）のテスト。
-- 実行: luaurun tests/DataLockSpec.luau （roblox/soda-rocket で実行する）

ROOT = ROOT or "."
local load = compile(readfile(ROOT .. "/tests/loader.luau"), "loader")()
local DataLock = load("DataLock")

local passed, failed = 0, 0

--[[
	1つのテストを実行して、結果を表示する。
	@param name テスト名
	@param fn テスト本体
]]
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok   " .. name)
	else
		failed += 1
		print("FAIL " .. name .. "\n     " .. tostring(err))
	end
end

--[[
	2つの値が同じかを確かめる。
	@param actual 実際の値
	@param expected 期待する値
]]
local function eq(actual, expected)
	if actual ~= expected then
		error(string.format("expected %s, got %s", tostring(expected), tostring(actual)), 2)
	end
end

test("初めてのプレイヤー: ロックが取れる", function()
	local record = DataLock.acquire(nil, "A", 100)
	eq(record.data, nil)
	eq(record.lock.server, "A")
	eq(record.lock.time, 100)
end)

test("ほかのサーバーが使用中: 取れない", function()
	local stored = { data = { coins = 5 }, lock = { server = "B", time = 100 } }
	eq(DataLock.acquire(stored, "A", 100 + 60), nil)
end)

test("ほかのサーバーのロックが古い: 奪える（データは残る）", function()
	local stored = { data = { coins = 5 }, lock = { server = "B", time = 100 } }
	local record = DataLock.acquire(stored, "A", 100 + DataLock.STALE_SECONDS + 1)
	eq(record.lock.server, "A")
	eq(record.data.coins, 5)
end)

test("同じサーバーに入り直した: 取れる", function()
	local stored = { data = { coins = 5 }, lock = { server = "A", time = 100 } }
	eq(DataLock.acquire(stored, "A", 120).data.coins, 5)
end)

test("ロックを入れる前の古いセーブも読める", function()
	local record = DataLock.acquire({ coins = 7, pets = {} }, "A", 1)
	eq(record.data.coins, 7)
end)

test("保存: 自分のロックなら書ける。退出時はロックを外す", function()
	local stored = { data = { coins = 1 }, lock = { server = "A", time = 100 } }
	local written = DataLock.write(stored, "A", { coins = 9 }, 200, false)
	eq(written.data.coins, 9)
	eq(written.lock.time, 200)
	local released = DataLock.write(stored, "A", { coins = 10 }, 300, true)
	eq(released.data.coins, 10)
	eq(released.lock, nil)
end)

test("保存: ロックを奪われていたら書かない", function()
	local stored = { data = { coins = 50 }, lock = { server = "B", time = 100 } }
	eq(DataLock.write(stored, "A", { coins = 1 }, 200, false), nil)
end)

test("保存: ロックが外れていたら書かない（ほかのサーバーが使い終わった後）", function()
	local stored = { data = { coins = 50 }, lock = nil }
	eq(DataLock.write(stored, "A", { coins = 1 }, 200, true), nil)
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
