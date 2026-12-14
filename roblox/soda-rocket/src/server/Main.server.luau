--!strict
-- サーバーの入口。各モジュールを決まった順番で起動する。

local PlayerData = require(script.Parent.PlayerData)
local LaunchService = require(script.Parent.LaunchService)
local Economy = require(script.Parent.Economy)
local Shop = require(script.Parent.Shop)
local FizzTime = require(script.Parent.FizzTime)
local World = require(script.Parent.World)

World.build()
LaunchService.start()
Shop.start()
Economy.start()
FizzTime.start()
PlayerData.start() -- 最後に読み込みを始める（ほかの準備ができてからプレイヤーを受け入れる）
