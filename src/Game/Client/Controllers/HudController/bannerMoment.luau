-- The moment of a banner told by State.Announce, for one of the cards that share it: each stands only for the kinds that
-- are its own, and is over all the while another's is up. The HUD's clock also runs for other pieces, so each value holds
-- still once the banner is gone and nothing drawn off it is worked out again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local BossBar = require(script.Parent.BossBar)
local Types = require(script.Parent.Types)

local derive = vide.derive

export type TMoment = {
	IsMine: () -> boolean,
	-- When it came, the clock, and the seconds between: at BANNER_SECONDS once it is over.
	At: () -> number,
	Clock: () -> number,
	Elapsed: () -> number,
	IsStanding: () -> boolean,
}

return function(state: Types.THudState, isOwn: (kind: string) -> boolean): TMoment
	local announce = state.Announce
	local seconds = BossBar.BANNER_SECONDS
	local isMine = derive(function(): boolean
		return isOwn(announce.Kind())
	end)
	local at = derive(function(): number
		return if isMine() then announce.At() else 0
	end)
	local clock = derive(function(): number
		local over = at() + seconds
		return if isMine() then math.min(state.Now(), over) else over
	end)
	-- Held at `seconds` itself, never `clock() - at()`: (at + seconds) - at rounds to a hair under it for most times,
	-- and a card long faded then stands for good, holding down whatever goes under it.
	local elapsed = derive(function(): number
		return if isMine() then math.min(state.Now() - at(), seconds) else seconds
	end)

	return {
		IsMine = isMine,
		At = at,
		Clock = clock,
		Elapsed = elapsed,
		IsStanding = derive(function(): boolean
			local t = elapsed()
			return t >= 0 and t < seconds
		end),
	}
end
