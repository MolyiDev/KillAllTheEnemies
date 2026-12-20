-- What everybody in the room sees as a donation is granted: the Money Aura's own money (ReplicatedStorage.Effects.
-- LeaderboardFx's Donations templates, so it is the look the #1 donor wears) raining down over TOP DONATORS, flung out
-- of its middle in a flash, and fountaining off the #1 donor's plinth with a ring across the floor, all of it more the
-- more was given (the tier's step on DonationsCore's ladder). Seen only where the room is near (fxBudget thins it with
-- distance besides).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local gargoyleFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gargoyleFx)

local Show = {}

-- What each box throws at the smallest donation, by its template's layers; a step up the ladder adds GROWTH of it.
local COUNTS = table.freeze({
	Rain = { DonationsRain = { Notes = 14, Coins = 8 } },
	Flash = { DonationsFlare = { Core = 1, Notes = 12, Coins = 12, Glints = 8 } },
	Fountain = { DonationsFountain = { Fountain = 14 } },
})
local GROWTH = 0.6
-- The plinth's ring, wider for a bigger gift.
local RING = 4
local RING_STEP = 0.6
-- The rain falls from this far in front of the board's face, from over its title.
local RAIN_OUT = 2
local RAIN_UP = 1.5

type TBox = { Part: Part, Emitters: { [string]: { [string]: ParticleEmitter } } }

export type TShow = {
	Rain: TBox?,
	Flash: TBox?,
	Fountain: TBox?,
	-- Where the plinth's ring spreads: its foot.
	Floor: Vector3?,
}

local function template(name: string): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = effects and effects:FindFirstChild("LeaderboardFx")
	return kit and kit:FindFirstChild(name)
end

-- A box `size` big at `at`, carrying copies of `names`' emitters (each template's layers by name).
local function box(name: string, at: CFrame, size: Vector3, names: { string }, folder: Instance): TBox?
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = at
	local emitters: { [string]: { [string]: ParticleEmitter } } = {}
	local isAny = false
	for _, kitName in names do
		local found = template(kitName)
		if not found then continue end
		local layers = {}
		for _, child in found:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			local copy = child:Clone()
			copy.Enabled = false
			copy.Parent = part
			layers[copy.Name] = copy
			isAny = true
		end
		emitters[kitName] = layers
	end
	if not isAny then
		part:Destroy()
		return nil
	end
	part.Parent = folder

	return { Part = part, Emitters = emitters }
end

-- The boxes over `screen` (TOP DONATORS' Screen part) and on `stand` (the #1 donor's plinth's Stand). Nil pieces are
-- skipped: the kit not in the place draws nothing.
function Show.New(screen: BasePart, stand: BasePart?): TShow
	local folder = Instance.new("Folder")
	folder.Name = "DonationShow"
	folder.Parent = Workspace

	-- The Screen's front is its -Z face: out into the room.
	local face = screen.CFrame * CFrame.new(0, 0, -screen.Size.Z / 2)
	local width = screen.Size.X
	local made: TShow = {
		Rain = box(
			"Rain",
			face * CFrame.new(0, screen.Size.Y / 2 + RAIN_UP, -RAIN_OUT),
			Vector3.new(width, 0.2, 2),
			{ "DonationsRain" },
			folder
		),
		Flash = box("Flash", face * CFrame.new(0, 0, -1), Vector3.one, { "DonationsFlare" }, folder),
		Fountain = nil,
		Floor = nil,
	}
	if stand then
		local foot = stand.CFrame * CFrame.new(0, stand.Size.Y / 2, 0)
		made.Fountain = box("Fountain", foot, Vector3.new(3.4, 0.2, 3.4), { "DonationsFountain" }, folder)
		made.Floor = foot.Position
	end

	return made
end

local function throw(made: TBox?, counts: { [string]: { [string]: number } }, scale: number)
	if not made then return end
	local at = made.Part.Position
	for kitName, layers in counts do
		local emitters = made.Emitters[kitName]
		if not emitters then continue end
		for layer, count in layers do
			local emitter = emitters[layer]
			if emitter then fxBudget.Emit(emitter, math.max(1, math.round(count * scale)), at) end
		end
	end
end

-- A donation of `robux`, for everybody near.
function Show.Play(show: TShow, robux: number)
	local _, step = DonationsCore.TierOf(robux)
	local scale = 1 + GROWTH * (step - 1)
	throw(show.Rain, COUNTS.Rain, scale)
	throw(show.Flash, COUNTS.Flash, 1)
	throw(show.Fountain, COUNTS.Fountain, scale)
	local floor = show.Floor
	if floor then gargoyleFx.Shock(floor, RING + RING_STEP * (step - 1)) end
end

return Show
