--!nonstrict
-- A picked shard flying out of its card into the ingredient slot it goes in, so what a press on a card does is seen. The
-- slot takes it as it lands (Mutate, state.PickedAt).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Mutate = require(script.Parent.Mutate)
local Parts = require(script.Parent.Parts)
local Trail = require(script.Parent.Trail)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local derive = vide.derive

local Picks = {}

-- From the press to the shard in its slot.
Picks.FLIGHT = 0.34
-- Two slots: never more in the air.
Picks.POOL = 2

-- Laid in the panel's raised layer, picture `index` drawing `state.PickFlights()[index]`.
function Picks.Build(state: Types.TLabState): { any }
	local list = table.create(Picks.POOL)
	for index = 1, Picks.POOL do
		-- Nil once it and its tail are home, and then nothing drawn here reads the clock.
		local flight = derive(function(): Types.TPickFlight?
			local current = state.PickFlights()[index]
			if not current or state.Now() >= current.At + Picks.FLIGHT + Trail.TAIL_SECONDS then return nil end
			return current
		end)
		local since = derive(function(): number
			return if flight() then state.Now() else -math.huge
		end)
		list[index] = Trail.Build({
			Since = since,
			Picture = function(): string
				local current = flight()
				return if current then Parts.Shard(current.ShardId).Icon else EIcons.Shard
			end,
			Color = function(): Color3
				local current = flight()
				return if current then Parts.Shard(current.ShardId).Color else Parts.LOCKED
			end,
			At = function(now: number): Vector2?
				local current = flight()
				if not current then return nil end
				local t = (now - current.At) / Picks.FLIGHT
				if t < 0 or t >= 1 then return nil end
				local from, to = Mutate.CardAt(current.ShardId), Mutate.SlotAt(current.Slot)
				-- Thrown up off its card to the slot's side, dropped into it from over its middle.
				local out = Vector2.new(if to.X < from.X then 90 else -110, -150)
				return Motion.Curve(from, from + out, to + Vector2.new(0, -90), to, t ^ 1.25)
			end,
			Size = function(now: number): number
				local current = flight()
				if not current then return 0 end
				local t = math.clamp((now - current.At) / Picks.FLIGHT, 0, 1)
				return 92 + 60 * math.sin(math.pi * 0.72 * t)
			end,
			ZIndex = 18,
		})
	end
	return list
end

return Picks
