-- The map round a story scene, changed for as long as it plays and given back at its end: rock and posts out of the lens's
-- way, the map's own crystals out of the picture or dimmed, its lamps turned down and up, the floor's moss bared, and the
-- squares of floor cut out for blocks of the scene's own.
local Workspace = game:GetService("Workspace")
local mapCrystalsShow = require(script.Parent.Parent.mapCrystalsShow)
local rockCut = require(script.Parent.Parent.rockCut)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Rock = {}

local Tune = table.freeze({
	-- What is out of the way is thinner than this one way or the other (studs): a vine, a needle, a post.
	THIN = 8,
	-- A lamp's brightness is written in steps of this share of its own.
	LAMP_STEP = 0.005,
	-- The map is gone through this many things at a time.
	SLICE = 400,
	-- A cut's strips are made this many boxes at a time.
	CUT_BOXES = 6,
	-- Moss lies in plates thinner than this.
	MOSS_THICK = 1,
	-- A colour this near the moss's is it.
	MOSS_NEAR = 0.02,
})
local MOSS = Color3.fromRGB(76, 132, 41)

type TLamp = { Light: Light, Rest: number }
type TBared = { Part: BasePart, Color: Color3 }
type TCut = { Data: Types.TCut, Cut: rockCut.TCut }
export type TRock = {
	Data: Types.TScene,
	Stage: CFrame?,
	Lanterns: Track.TTrack?,
	Crystals: Track.TTrack?,
	Lamps: { TLamp },
	LampShare: number,
	Posts: { BasePart },
	-- The lamps that hang on them.
	Out: { Light },
	Moss: { BasePart },
	Hidden: { [BasePart]: number },
	Bared: { TBared },
	Cuts: { TCut },
	IsOn: boolean,
}

local function isNear(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < Tune.MOSS_NEAR
end

local function isInTheWay(posts: { { X: number, Z: number, Reach: number, Over: number } }, part: BasePart, at: Vector3)
	if math.min(part.Size.X, part.Size.Z) >= Tune.THIN then return false end
	for _, post in posts do
		if at.Y > post.Over and (at.X - post.X) ^ 2 + (at.Z - post.Z) ^ 2 < post.Reach ^ 2 then return true end
	end
	return false
end

-- Looked through ahead, on the stage the scene is known to play on (`stage` nil: where that is not known, Begin does it).
local function find(rock: TRock, stage: CFrame, pace: () -> ())
	rock.Stage = stage
	table.clear(rock.Lamps)
	table.clear(rock.Posts)
	table.clear(rock.Out)
	table.clear(rock.Moss)
	for _, cut in rock.Cuts do
		rockCut.Shut(cut.Cut)
	end
	table.clear(rock.Cuts)
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end

	local hides = rock.Data.HidesRock
	local posts, bare = if hides then hides.Posts else nil, if hides then hides.Bare else nil
	local silk = arena:FindFirstChild("Silk")
	for i, item in arena:GetDescendants() do
		if i % Tune.SLICE == 0 then pace() end
		if item:IsA("Light") then
			local held = item.Parent
			local isAway = posts
				and held
				and held:IsA("BasePart")
				and isInTheWay(posts, held, stage:PointToObjectSpace(held.Position))
			if isAway and item.Enabled then
				table.insert(rock.Out, item)
				continue
			end
			if rock.Lanterns then table.insert(rock.Lamps, { Light = item, Rest = item.Brightness }) end
			continue
		end
		if not item:IsA("BasePart") or item.Parent == silk then continue end
		if not posts and not bare then continue end
		local at = stage:PointToObjectSpace(item.Position)
		if posts and item.Transparency < 1 and isInTheWay(posts, item, at) then
			table.insert(rock.Posts, item)
		elseif
			bare
			and item.Size.Y < Tune.MOSS_THICK
			and at.X > bare.X0
			and at.X < bare.X1
			and at.Z > bare.Z0
			and at.Z < bare.Z1
			and isNear(item.Color, MOSS)
		then
			table.insert(rock.Moss, item)
		end
	end

	for _, data in rock.Data.Cuts or {} do
		local cut = rockCut.Plan(rockCut.GroundsOf(arena), stage * data.Place, data.Half, data.Deep, false)
		if not cut then
			warn(`[storyScene] no floor to cut at {stage * data.Place}`)
			continue
		end
		while not rockCut.Prepare(cut, Tune.CUT_BOXES) do
			pace()
		end
		table.insert(rock.Cuts, { Data = data, Cut = cut })
	end
end

local function read(raw: Track.TRaw?): Track.TTrack?
	return if raw then Track.Read(raw) else nil
end

function Rock.New(data: Types.TScene, stage: CFrame?, pace: () -> ()): TRock
	local rock: TRock = {
		Data = data,
		Stage = nil,
		Lanterns = read(data.Lanterns),
		Crystals = read(data.Crystals),
		Lamps = {},
		LampShare = 1,
		Posts = {},
		Out = {},
		Moss = {},
		Hidden = {},
		Bared = {},
		Cuts = {},
		IsOn = false,
	}
	if stage and (data.Lanterns or data.HidesRock or data.Cuts) then find(rock, stage, pace) end
	return rock
end

-- The moss in the colour of the floor under the stage, `dark` of it.
local function bareMoss(rock: TRock, stage: CFrame, dark: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace:FindFirstChild("Arena") :: Instance }
	local hit = Workspace:Raycast(stage * Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), params)
	if not hit then return end
	local ground = (hit.Instance :: BasePart).Color
	local color = Color3.new(ground.R * dark, ground.G * dark, ground.B * dark)

	for _, part in rock.Moss do
		table.insert(rock.Bared, { Part = part, Color = part.Color })
		part.Color = color
		-- What stands in for it round a cut was made of it before.
		for _, cut in rock.Cuts do
			local ready = cut.Cut.Ready[part]
			for _, piece in if ready then ready.Pieces else {} do
				piece.Color = color
			end
		end
	end
end

function Rock.Begin(rock: TRock, stage: CFrame)
	local data = rock.Data
	if not data.Lanterns and not data.HidesRock and not data.Cuts then return end
	rock.IsOn = true
	local found = rock.Stage
	if not found or (found.Position - stage.Position).Magnitude > 0.1 then find(rock, stage, function() end) end
	for _, part in rock.Posts do
		rock.Hidden[part] = part.LocalTransparencyModifier
		part.LocalTransparencyModifier = 1
	end
	for _, light in rock.Out do
		light.Enabled = false
	end

	local hides = data.HidesRock
	if not hides then return end
	if hides.Bare and #rock.Moss > 0 then bareMoss(rock, stage, hides.Bare.Dark) end
	local clear = hides.Crystals
	if hides.HasCrystals == false or clear then
		mapCrystalsShow.Hide(function(middle: Vector3): boolean
			if hides.HasCrystals == false then return true end
			local at = stage:PointToObjectSpace(middle)
			for _, one in clear or {} do
				if (at.X - one.X) ^ 2 + (at.Z - one.Z) ^ 2 < one.Reach ^ 2 then return true end
			end
			return false
		end)
	end
end

function Rock.Step(rock: TRock, t: number)
	if not rock.IsOn then return end
	local lanterns, crystals = rock.Lanterns, rock.Crystals
	if lanterns then
		local share = math.round(Track.At(lanterns, t) / Tune.LAMP_STEP) * Tune.LAMP_STEP
		if share ~= rock.LampShare then
			rock.LampShare = share
			for _, lamp in rock.Lamps do
				lamp.Light.Brightness = lamp.Rest * share
			end
		end
	end
	if crystals then mapCrystalsShow.Dim(Track.At(crystals, t)) end
	for _, one in rock.Cuts do
		local till = one.Data.Till
		local isOpen = t >= one.Data.At and not (till and t >= till)
		if isOpen == one.Cut.IsOpen then continue end
		if isOpen then
			rockCut.Open(one.Cut)
		else
			rockCut.Shut(one.Cut)
		end
	end
end

-- All of it as it was. Also for one made and never played.
function Rock.End(rock: TRock)
	for _, one in rock.Cuts do
		rockCut.Shut(one.Cut)
	end
	table.clear(rock.Cuts)
	if not rock.IsOn then return end
	rock.IsOn = false
	for _, lamp in rock.Lamps do
		lamp.Light.Brightness = lamp.Rest
	end
	for _, light in rock.Out do
		light.Enabled = true
	end
	for part, was in rock.Hidden do
		part.LocalTransparencyModifier = was
	end
	table.clear(rock.Hidden)
	for _, one in rock.Bared do
		one.Part.Color = one.Color
	end
	table.clear(rock.Bared)
	mapCrystalsShow.Hide(nil)
	mapCrystalsShow.Dim(1)
end

return Rock
