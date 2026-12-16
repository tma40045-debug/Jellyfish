--!strict
-- セーブデータの「使用中ロック」のルール。
-- 同じアカウントで2つのサーバーに同時に入ったとき、古いデータで新しいデータを上書きしないようにする。
-- DataStore の UpdateAsync の中で使う純粋な関数だけを置き、Roblox の外でもテストできるようにしている。
--
-- 保存する形: { data = プレイヤーデータ, lock = { server = サーバーID, time = 最後に書いた時刻 } | nil }

local DataLock = {}

-- これより長く更新されていないロックは「落ちたサーバーの置き忘れ」とみなして奪ってよい（秒）。
-- 自動保存（5分ごと）でロックの時刻を更新するので、その2回ぶんより長くしておく。
DataLock.STALE_SECONDS = 15 * 60

export type Lock = { server: string, time: number }
export type Record = { data: any, lock: Lock? }

--[[
	DataStore から読んだ値を、決まった形（Record）にそろえる。
	ロックの仕組みを入れる前の古いセーブ（データそのもの）もそのまま読めるようにする。
	@param stored DataStore の値（nil もありうる）
	@return Record
]]
function DataLock.toRecord(stored: any): Record
	if type(stored) ~= "table" then
		return { data = nil, lock = nil }
	end
	if stored.data ~= nil or stored.lock ~= nil then
		local lock = stored.lock
		if type(lock) == "table" and type(lock.server) == "string" and type(lock.time) == "number" then
			return { data = stored.data, lock = { server = lock.server, time = lock.time } }
		end
		return { data = stored.data, lock = nil }
	end
	-- 古い形式：テーブル全体がプレイヤーデータ
	return { data = stored, lock = nil }
end

--[[
	ロックを取ろうとする（参加したとき）。
	@param stored DataStore の今の値
	@param server 自分のサーバーID（game.JobId）
	@param now 今の時刻（os.time）
	@return 取れたら書き込む Record、取れなければ nil
]]
function DataLock.acquire(stored: any, server: string, now: number): Record?
	local record = DataLock.toRecord(stored)
	local lock = record.lock
	if lock and lock.server ~= server and now - lock.time < DataLock.STALE_SECONDS then
		return nil -- ほかのサーバーが使用中
	end
	return { data = record.data, lock = { server = server, time = now } }
end

--[[
	データを書き込む（自動保存・購入直後・退出時）。
	自分のロックでなければ書かない（ほかのサーバーに奪われた後の古いデータで上書きしないため）。
	ロックが無い場合も書かない（ほかのサーバーが奪って、使い終わって外した後かもしれないため）。
	@param stored DataStore の今の値
	@param server 自分のサーバーID
	@param data 書き込むプレイヤーデータ
	@param now 今の時刻（os.time）
	@param release true ならロックを外す（退出時）
	@return 書き込む Record。書いてはいけなければ nil
]]
function DataLock.write(stored: any, server: string, data: any, now: number, release: boolean): Record?
	local record = DataLock.toRecord(stored)
	local lock = record.lock
	if not lock or lock.server ~= server then
		return nil
	end
	if release then
		return { data = data, lock = nil }
	end
	return { data = data, lock = { server = server, time = now } }
end

return DataLock
