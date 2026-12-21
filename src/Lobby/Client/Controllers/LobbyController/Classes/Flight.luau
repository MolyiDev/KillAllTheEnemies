-- The Gems a level is paid with, flying out of the HUD's Gems counter into the star it lights (GemFlight), one layer a
-- star so levels bought one after another fly at once. This page is laid on the whole screen, whose width follows the
-- viewport, so both ends are read off the counter's glyph and the star themselves as the Gems set off. Each landing
-- ticks, and the last sounds the level. A last level's shards fly beside its Gems, out of the cost block (ShardFlight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local ShardFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ShardFlight)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local Types = require(script.Parent.Parent.Types)
local lobbyGuide = require(script.Parent.Parent.Parent.Parent.Utils.lobbyGuide)

local create = vide.create
local derive = vide.derive

export type TEnds = {
	-- Where the Gems set off from and land, in screen px (AbsolutePosition), nil when it is not on screen.
	From: () -> Vector2?,
	To: () -> Vector2?,
	-- The moment they set off.
	PaidAt: () -> number,
	-- What the level asks for in shards, nil for one Gems alone buy; where type `index`'s set off, in the panel's px.
	Shards: { ShardsCore.TCost }?,
	ShardFrom: (index: number) -> Vector2,
	-- Whether it is the top level.
	IsTop: boolean,
}

local Flight = {}

-- How long from the Gems setting off to the last landing: the moment the level is shown.
Flight.SECONDS = GemFlight.SECONDS

-- A layer over the whole panel it is put in, holding the Gems.
function Flight.Build(state: Types.TLobbyState, ends: TEnds): Frame
	local layer: Frame? = nil
	local isFlying = derive(function(): boolean
		local now = state.Now()
		local paidAt = ends.PaidAt()
		return now >= paidAt and now < paidAt + Flight.SECONDS
	end)
	-- Both ends in the layer's px, taken once as the Gems set off: the counter and the star stand still meanwhile.
	local trip = derive(function(): { From: Vector2, To: Vector2 }
		isFlying()
		return vide.untrack(function()
			local from, to = ends.From(), ends.To()
			if not layer or not from or not to then return { From = Vector2.zero, To = Vector2.zero } end
			local origin = layer.AbsolutePosition
			local scale = state.PageScale()
			return { From = (from - origin) / scale, To = (to - origin) / scale }
		end)
	end)

	local shards = ends.Shards
	local to = function(): Vector2
		return trip().To
	end

	layer = create("Frame")({
		Name = "Flight",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 20,
		GemFlight.Build({
			Now = state.Now,
			PaidAt = ends.PaidAt,
			From = function(): Vector2
				return trip().From
			end,
			To = to,
			ThrowAngle = lobbyGuide.GemThrow,
			Grow = lobbyGuide.GemSize,
			OnLanded = function(isLast: boolean, landed: number)
				LevelStars.PlayLanding(isLast, landed, shards ~= nil, ends.IsTop)
			end,
		}),
		if shards
			then ShardFlight.Build({
				Now = state.Now,
				PaidAt = ends.PaidAt,
				Costs = function(): { ShardsCore.TCost }
					return shards
				end,
				From = ends.ShardFrom,
				To = to,
			})
			else nil,
	})
	return layer :: Frame
end

return Flight
