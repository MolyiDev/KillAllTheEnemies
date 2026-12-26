-- A boss's shield: a ball round it with its boss's own pattern painted whole over it (Assets/effects/dome/bosses, VFX.md
-- 89), so the honeycomb stays the word for a dome that keeps players safe (domeFx). The T-Rex's is a rib cage, the Spider
-- Queen's a web, the Red Queen's a web whose every thread ends in a blade. BossController places it, and says how far up
-- it is and how hard it was just hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ghostPictures = require(script.Parent.Parent.Parent.GlobalClient.Utils.ghostPictures)

local bossShield = {}

export type TShield = {
	-- The side that looks out and the far side seen through it, a part of its own so that it can be fainter.
	Near: BasePart,
	Far: BasePart,
	NearLook: SurfaceAppearance,
	FarLook: SurfaceAppearance,
	Kind: string,
	-- What was last written, each in steps too small to see: a few writes a second at rest.
	LastSize: number,
	LastClear: number,
	LastGlow: number,
}

-- Its glow at rest and how much a beat adds, the beat (0 to 1) at `now`, and how much of itself its far side is drawn at.
type TKind = { Glow: number, Swell: number, Far: number, Beat: (now: number) -> number }

-- What a blow adds to the glow.
local HIT_GLOW = 1.8

local function breath(now: number): number
	return 0.5 + 0.5 * math.sin(now * 1.7)
end

-- A shiver of light now and then.
local function shiver(now: number): number
	return math.max(math.sin(now * 2.1), 0) ^ 4 * (0.7 + 0.3 * math.sin(now * 23))
end

local KINDS: { [string]: TKind } = table.freeze({
	Ribs = { Glow = 1.3, Swell = 0.6, Far = 0.3, Beat = breath },
	Web = { Glow = 0.8, Swell = 0.55, Far = 1, Beat = shiver },
	Blades = { Glow = 1.1, Swell = 0.5, Far = 0.3, Beat = shiver },
})

local function side(name: string, kind: string): (BasePart, SurfaceAppearance)
	local kit = (ReplicatedStorage :: any).Models.BossShields
	local part = kit[name]:Clone() :: BasePart
	part.Name = "BossShield"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	local look = kit[kind]:Clone() :: SurfaceAppearance
	look.Parent = part
	return part, look
end

-- `kind`'s goes up within `seconds`, or may: its picture streams in, unseen, until then (ghostPictures).
function bossShield.Ready(kind: string, seconds: number)
	if not ghostPictures.IsKept(kind) then ghostPictures.Keep(kind, (side("Near", kind))) end
	ghostPictures.Draw(kind, seconds)
end

-- One not up yet, out of sight until its first Step.
function bossShield.New(kind: string): TShield
	local near, nearLook = side("Near", kind)
	local far, farLook = side("Far", kind)
	near.Transparency, far.Transparency = 1, 1
	near.Parent, far.Parent = Workspace, Workspace
	return {
		Near = near,
		Far = far,
		NearLook = nearLook,
		FarLook = farLook,
		Kind = kind,
		LastSize = -1,
		LastClear = -1,
		LastGlow = -1,
	}
end

-- One frame: `size` studs across at `at` (turned as its boss is), `up` how much of it is seen (0 to 1), `flash` how hard
-- it lights up over its rest (1 on a blow).
function bossShield.Step(shield: TShield, now: number, size: number, at: CFrame, up: number, flash: number)
	local kind = KINDS[shield.Kind]
	local clear = math.round((1 - 0.98 * up) * 50) / 50
	if clear ~= shield.LastClear then
		shield.LastClear = clear
		shield.Near.Transparency = clear
		shield.Far.Transparency = 1 - (1 - clear) * kind.Far
	end
	-- Not seen (its boss under the floor).
	if clear == 1 then return end

	shield.Near.CFrame, shield.Far.CFrame = at, at
	local across = math.round(size * 10) / 10
	if across ~= shield.LastSize then
		shield.LastSize = across
		local ball = Vector3.one * across
		shield.Near.Size, shield.Far.Size = ball, ball
	end

	local glow = math.round((kind.Glow + kind.Swell * kind.Beat(now) + flash * HIT_GLOW) * 20) / 20
	if glow == shield.LastGlow then return end
	shield.LastGlow = glow
	shield.NearLook.EmissiveStrength = glow
	shield.FarLook.EmissiveStrength = glow * kind.Far
end

function bossShield.Drop(shield: TShield)
	shield.Near:Destroy()
	shield.Far:Destroy()
end

return bossShield
