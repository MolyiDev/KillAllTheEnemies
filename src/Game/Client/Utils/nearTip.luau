-- The tip beside whatever prompt in the world is up for this player with something to say (a stall's good, the Mythic
-- Chest, the rest's choices at the player's own pod): written by its owner (StallController, PodController), drawn by
-- the HUD (HudController/Relics.NearTip). One prompt shows at a time, so the last owner to set one is shown; another
-- owner clearing its own never takes it down.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

-- What it says: its name, its tag's word and colours, its line, a warning under it (source words, lettered beside the
-- warning sign; nil: none) and the line under that.
export type TInfo = {
	Title: string,
	Tag: string,
	Accent: Color3,
	IsInk: boolean,
	Line: string,
	Warning: string?,
	Foot: string,
}

-- Its words, and where it stands: over the point `Around` studs above `At`.
export type TNear = { Info: TInfo, At: Vector3, Around: number }

local nearTip = {}

-- The tip shown now (nil: none).
nearTip.Shown = vide.source(nil :: TNear?)

local byOwner: { [string]: TNear? } = {}
local latest: string? = nil

-- `owner`'s tip is `near` (nil: it has none now).
function nearTip.Set(owner: string, near: TNear?)
	byOwner[owner] = near
	if near then latest = owner end
	local shown = if latest then byOwner[latest] else nil
	if not shown then
		for _, other in byOwner do
			shown = other
			break
		end
	end
	nearTip.Shown(shown)
end

return nearTip
