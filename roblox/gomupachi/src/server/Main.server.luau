--!strict
-- サーバーの入口。各モジュールを決まった順番で起動する。

local World = require(script.Parent.World)
local PlayerData = require(script.Parent.PlayerData)
local TargetService = require(script.Parent.TargetService)
local ShotService = require(script.Parent.ShotService)
local Shop = require(script.Parent.Shop)
local Slingshot = require(script.Parent.Slingshot)
local Monetization = require(script.Parent.Monetization)
local Followers = require(script.Parent.Followers)
local Economy = require(script.Parent.Economy)
local Daily = require(script.Parent.Daily)
local Base = require(script.Parent.Base)
local Costume = require(script.Parent.Costume)

World.build()
TargetService.start() -- 町ができてから相手を並べる
ShotService.start()
Shop.start()
Slingshot.start()
Monetization.start()
Followers.start()
Economy.start()
Daily.start()
Base.start()
Costume.start()
PlayerData.start() -- 最後に読み込みを始める（ほかの準備ができてからプレイヤーを受け入れる）
