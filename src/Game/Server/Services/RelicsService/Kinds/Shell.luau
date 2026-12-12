-- Turtle Shell: a blow landing while the shell is ready is taken whole, and the shell is ready again its relic's
-- number of seconds later (fewer with more copies).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The game clock each holder's shell is ready again at (absent: ready). Kept while they hold none: a shell dropped and
-- picked up again is never ready sooner.
local readyAt: { [Player]: number } = {}

local Shell: Types.TKind = {
	-- First: a blow it eats never reaches the thorns or a candle.
	GuardOrder = 1,

	Guard = function(player: Player, relic: TData.TRelic, copies: number, _: jecs.Entity<any>, amount: number): number
		local now = Shared.Clock()
		if now < (readyAt[player] or 0) then return amount end
		readyAt[player] = now + RelicsCore.Number(relic, copies)
		local _, root = Shared.Standing(player)
		if root then
			local at = root.Position
			Shared.Tell(player, relic.Id, vector.create(at.X, at.Y, at.Z), RelicsCore.Number(relic, copies), true)
		end

		return 0
	end,

	Clear = function()
		table.clear(readyAt)
	end,
}

return Shell
