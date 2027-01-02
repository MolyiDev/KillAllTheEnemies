-- Nothing loose comes by the lens of a giant's scene as a black slab: a brick, a stone or a slab of floor that would fill much of the picture is see-through
-- while it is there. The kits' own answer (GlobalClient's nearView) is for a player's camera, and a scene's is none. Never his own body.
local Workspace = game:GetService("Workspace")

local giantNear = {}

-- The pools of what is thrown and torn up in these scenes (thrownPieces', brokenFloor's), by their folders' names.
local POOLS = table.freeze({
	"TRexPieces",
	"TRexSlabs",
	"CoreGiantPieces",
	"CoreGiantCrust",
	"DeepPieces",
	"CoreLava",
	"NukePieces",
})
local Tune = table.freeze({
	-- Its size to how far off it is: whole up to FROM, gone at TO; asked of what is this near alone.
	FROM = 0.14,
	TO = 0.24,
	REACH = 22,
	-- Nothing this big is loose. (The tide's widest brick is 8.9 and the light under it 9.3: they go together, or the light is left as a bare tile.)
	MOST = 9.6,
	STEPS = 6,
	-- One is asked every frame from this much further off than it could fill so much of the picture from (a small one is right by the lens by then); all the rest,
	-- most of it parked in its pool, a share of it a frame (a read of a place is an engine's call, and with all of them in every frame this was 6 to 10 of
	-- a phone's ms). On a cut, all of it at once.
	SOON = 8,
	SHARES = 3,
	CUT = 12,
	-- A pool made since is looked for every so many seconds.
	ASKS = 0.2,
})

type TFaded = { Was: number, Pictures: { [Instance]: number }, Step: number }
type TPool = { Folder: Instance, Signals: { RBXScriptConnection } }
export type TNear = {
	-- All there is, where each stands in it, and those near enough to be asked every frame.
	Parts: { BasePart },
	Places: { [Instance]: number },
	-- (With their sizes, as last read.)
	Close: { [BasePart]: number },
	Pools: { [string]: TPool },
	Next: number,
	Eye: Vector3,
	AskAt: number,
	Faded: { [BasePart]: TFaded },
}

function giantNear.New(): TNear
	return {
		Parts = {},
		Places = {},
		Close = {},
		Pools = {},
		Next = 0,
		Eye = Vector3.new(math.huge, 0, 0),
		AskAt = 0,
		Faded = {},
	}
end

-- The lava's own parts keep the size they are made in, and most are too big to be asked of at all.
local LAVA = "CoreLava"
local function add(near: TNear, thing: Instance, isLava: boolean)
	if near.Places[thing] or not thing:IsA("BasePart") then return end
	if isLava and thing.Size.Magnitude >= Tune.MOST then return end
	table.insert(near.Parts, thing)
	near.Places[thing] = #near.Parts
end

local function drop(near: TNear, thing: Instance)
	local place = near.Places[thing]
	if not place then return end
	local parts = near.Parts
	local last = parts[#parts]
	parts[place] = last
	near.Places[last] = place
	parts[#parts] = nil
	near.Places[thing] = nil
	near.Close[thing :: BasePart] = nil
end

local function leave(near: TNear, name: string)
	local pool = near.Pools[name]
	if not pool then return end
	near.Pools[name] = nil
	for _, signal in pool.Signals do
		signal:Disconnect()
	end
	for _, thing in pool.Folder:GetDescendants() do
		drop(near, thing)
	end
end

-- The pools there are now: one is read whole once, and told of what comes into it and goes out of it from then on.
local function watch(near: TNear)
	for _, name in POOLS do
		local folder = Workspace:FindFirstChild(name)
		local known = near.Pools[name]
		if (known and known.Folder) == folder then continue end
		leave(near, name)
		if not folder then continue end
		local isLava = name == LAVA
		near.Pools[name] = {
			Folder = folder,
			Signals = {
				folder.DescendantAdded:Connect(function(thing: Instance)
					add(near, thing, isLava)
				end),
				folder.DescendantRemoving:Connect(function(thing: Instance)
					drop(near, thing)
				end),
			},
		}
		for _, thing in folder:GetDescendants() do
			add(near, thing, isLava)
		end
	end
end

local function write(part: BasePart, kept: TFaded, share: number)
	part.Transparency = kept.Was + (1 - kept.Was) * share
	for picture, was in kept.Pictures do
		(picture :: any).Transparency = was + (1 - was) * share
	end
end

-- As see-through as it has to be now, seen from `away` studs.
local function fade(near: TNear, part: BasePart, away: number, size: number)
	local kept = near.Faded[part]
	if not kept and (away > Tune.REACH or size >= Tune.MOST or size < away * Tune.FROM) then return end
	local share = math.clamp((size / math.max(away, 0.1) - Tune.FROM) / (Tune.TO - Tune.FROM), 0, 1)
	local step = math.round(share * Tune.STEPS)
	if not kept then
		-- (One that lies unseen in its pool is left alone.)
		if step == 0 or part.Transparency >= 1 then return end
		kept = { Was = part.Transparency, Pictures = {}, Step = 0 }
		for _, child in part:GetChildren() do
			if child:IsA("Decal") then kept.Pictures[child] = child.Transparency end
		end
		near.Faded[part] = kept
	end
	if step == kept.Step then return end
	kept.Step = step
	write(part, kept, step / Tune.STEPS)
	if step == 0 then near.Faded[part] = nil end
end

-- How near one of `size` is worth asking every frame.
local function soonAt(size: number): number
	return math.min(size / Tune.FROM, Tune.REACH) + Tune.SOON
end

function giantNear.Step(near: TNear, eye: Vector3)
	local now = os.clock()
	if now >= near.AskAt then
		near.AskAt = now + Tune.ASKS
		watch(near)
	end
	local isCut = not ((eye - near.Eye).Magnitude < Tune.CUT)
	near.Eye = eye

	local close, faded = near.Close, near.Faded
	for part, size in close do
		local away = (part.Position - eye).Magnitude
		if away > soonAt(size) and not faded[part] then
			close[part] = nil
			continue
		end
		fade(near, part, away, size)
	end
	local parts = near.Parts
	local at, most = near.Next, Tune.REACH + Tune.SOON
	for _ = 1, if isCut then #parts else math.ceil(#parts / Tune.SHARES) do
		at = at % #parts + 1
		local part = parts[at]
		local away = (part.Position - eye).Magnitude
		if away > most and not faded[part] then continue end
		local size = part.Size.Magnitude
		if (size >= Tune.MOST or away > soonAt(size)) and not faded[part] then continue end
		local isNew = close[part] == nil
		close[part] = size
		if isNew then fade(near, part, away, size) end
	end
	near.Next = at
end

function giantNear.Release(near: TNear)
	for name in near.Pools do
		leave(near, name)
	end
	for part, kept in near.Faded do
		write(part, kept, 0)
	end
	table.clear(near.Faded)
	table.clear(near.Parts)
	table.clear(near.Places)
	table.clear(near.Close)
end

return giantNear
