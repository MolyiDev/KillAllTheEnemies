-- The black market's lair as each client draws it, at LairCore's places: the Spider Queen on her dais, the six cocoons
-- (Cocoon) and the shows they share (the restock she spins, the sale she cuts down, a cocoon picked). A plain module:
-- BlackMarketController makes one lair, says what hangs in it and steps it, only while the player is near.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local TData = require(ReplicatedStorage.Types.TData)
local Cocoon = require(script.Parent.Cocoon)
local Timing = require(script.Parent.Timing)

local Lair = {}

local Tune = table.freeze({
	BLEND = 0.3,
	-- What knocks a cocoon (radians a second): a sale elsewhere, a blow on the one beside it, the hand picking its
	-- neighbour, which never brushes one still swinging.
	KNOCK = Vector2.new(0.5, 0.25),
	JOLT = Vector2.new(0.2, 0.125),
	BRUSH = Vector2.new(0, 0.16),
	BRUSH_STILL = 0.08,
	-- Her blades are heard this long before they land.
	WHOOSH_BEFORE = 0.17,
})
type TQueen = {
	Model: Model,
	Tracks: { [string]: AnimationTrack },
	Blend: InertialBlend.TInertialBlend,
	Head: Vector3,
}
export type TLair = {
	Folder: Folder?,
	Queen: TQueen?,
	Cocoons: { Cocoon.TCocoon },
	-- The beats of a show still to come, at real time (os.clock()).
	Laters: { { At: number, Run: () -> () } },
	-- What hangs in each cocoon, kept while the lair is not drawn.
	Guns: { TData.TGun },
	Owned: { boolean },
	Gone: { boolean },
	Picked: number,
	-- Whether anybody can see it: the mist in the door hides it from the plaza.
	IsSeen: boolean,
	SteppedAt: number,
}

function Lair.New(): TLair
	return {
		Cocoons = {},
		Laters = {},
		Guns = {},
		Owned = {},
		Gone = {},
		Picked = 0,
		IsSeen = false,
		SteppedAt = os.clock(),
	}
end

local function later(lair: TLair, at: number, run: () -> ())
	table.insert(lair.Laters, { At = at, Run = run })
end

local function play(lair: TLair, name: string)
	local queen = lair.Queen
	local track = if queen then queen.Tracks[name] else nil
	if queen and track then queen.Blend:PlayOneShot(track, Tune.BLEND) end
end

-- Out of her own mouth; nothing in a place without her.
local function say(lair: TLair, name: string, volume: number?)
	local queen = lair.Queen
	if queen then Cocoon.Sound(name, queen.Head, volume) end
end

-- Her match rig on her dais, or nil in a place without it. Her clips are her match set's, standing in until her lobby set
-- is made (PlanBlackMarket.md section 5): none of them walks or turns her.
local function buildQueen(folder: Folder): TQueen?
	local enemies = ReplicatedStorage:FindFirstChild("Models") and ReplicatedStorage.Models:FindFirstChild("Enemies")
	-- Her own look for the market (Textures.md 4, "The same boss as another character"): the boss's rig under another
	-- mesh, so it plays the boss's clips. A place that does not hold it yet shows the boss.
	local template = if enemies
		then enemies:FindFirstChild("SpiderQueenMarket") or enemies:FindFirstChild("SpiderQueen")
		else nil
	local sets = ReplicatedStorage:FindFirstChild("Animations")
		and ReplicatedStorage.Animations:FindFirstChild("Enemies")
	local set = if sets then sets:FindFirstChild("Spider") else nil
	if not template or not template:IsA("Model") or not set then return nil end

	local model = template:Clone()
	local body = model.PrimaryPart
	local controller = model:FindFirstChildWhichIsA("AnimationController")
	local animator = if controller then controller:FindFirstChildWhichIsA("Animator") else nil
	if not body or not animator then
		model:Destroy()
		return nil
	end
	-- The rig faces its own +Z and deforms about its mesh's middle, half a body over its feet: the mesh is stood there
	-- and her Root left where her clips key it (at rest), so nothing writes it each frame.
	local feet = LairCore.QUEEN * CFrame.Angles(0, math.pi, 0)
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CFrame = feet * CFrame.new(0, model:GetExtentsSize().Y / 2, 0)
	model.Parent = folder

	-- Loaded once the rig is in the world: a track loaded on a rig outside it moved nothing on its first Play.
	local tracks = {}
	for key, name in
		{ Idle = "Idle", Greet = "ExecuteStalk", Haul = "ExecuteReel", Cut = "ScytheCross", Spin = "ExecuteWeb" }
	do
		local clip = set:FindFirstChild(name)
		if not clip or not clip:IsA("Animation") then continue end
		local track = (animator :: Animator):LoadAnimation(clip)
		track.Looped = key == "Idle"
		track.Priority = if key == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
		tracks[key] = track
	end
	if tracks.Idle then tracks.Idle:Play(0) end

	return {
		Model = model,
		Tracks = tracks,
		Blend = InertialBlend.new(InertialBlend.JointsOf(model), true),
		Head = (LairCore.QUEEN * CFrame.new(0, 6, -9)).Position,
	}
end

-- Whether the lair is drawn, and whether anybody can see it: a show nobody sees is not played.
function Lair.IsDrawn(lair: TLair): boolean
	return lair.Folder ~= nil
end

function Lair.IsSeen(lair: TLair): boolean
	return lair.IsSeen and lair.Folder ~= nil
end

-- Draws the lair (the player came near) or takes it out of the world. Drawn, the cocoons hang as last told.
function Lair.SetDrawn(lair: TLair, isDrawn: boolean)
	if isDrawn == Lair.IsDrawn(lair) then return end
	if not isDrawn then
		if lair.Queen then lair.Queen.Blend:Cancel() end
		if lair.Folder then lair.Folder:Destroy() end
		lair.Folder, lair.Queen = nil, nil
		table.clear(lair.Cocoons)
		table.clear(lair.Laters)
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "BlackMarketLair"
	folder.Parent = Workspace
	lair.Folder = folder
	lair.Queen = buildQueen(folder)
	-- She starts out moving: the next step stills her if nobody can see her.
	lair.IsSeen = true
	lair.SteppedAt = os.clock()
	for index = 1, #LairCore.COCOONS do
		local cocoon = Cocoon.New(folder, index)
		Cocoon.Fill(cocoon, lair.Guns[index], lair.Owned[index] == true, lair.Gone[index] == true)
		cocoon.IsPicked = lair.Picked == index
		lair.Cocoons[index] = cocoon
	end
end

-- She swells a ball of silk over her back while the old cocoons are reeled up into the dark, and as she spits it the
-- new ones drop on their lines, one after another, and swing.
local function spin(lair: TLair, now: number)
	play(lair, "Spin")
	say(lair, "Wind")
	later(lair, now + Timing.DROP_AT - 0.1, function()
		say(lair, "Spit")
	end)
	for index, cocoon in lair.Cocoons do
		local upAt = now + (index - 1) * Timing.REEL_GAP
		local downAt = now + Timing.DROP_AT + (index - 1) * Timing.DROP_GAP
		Cocoon.Swap(cocoon, lair.Guns[index], lair.Owned[index] == true, upAt, downAt)
		later(lair, upAt, function()
			Cocoon.Sound("Reel", cocoon.Shell.Position, 0.5)
		end)
	end
end

-- What hangs in the six cocoons: each one's weapon and whether its player owns it. `isSpun`: she spins them new (a
-- restock) from `now`; else they are simply there.
function Lair.SetStock(lair: TLair, guns: { TData.TGun }, owned: { boolean }, isSpun: boolean, now: number)
	local held = lair.Guns
	lair.Guns, lair.Owned = table.clone(guns), table.clone(owned)
	for index = 1, #LairCore.COCOONS do
		-- A cocoon cut down stays so while it holds the same weapon.
		if isSpun or held[index] ~= guns[index] then lair.Gone[index] = nil end
	end
	if isSpun and lair.Folder then
		spin(lair, now)
		return
	end

	for index, cocoon in lair.Cocoons do
		local isOwned = owned[index] == true
		local isSame = cocoon.GunData == guns[index]
		-- The same weapon, as it hangs or as its sale's show is cutting it down.
		if isSame and (cocoon.HaulAt or cocoon.IsGone or cocoon.IsOwned == isOwned) then
			cocoon.IsOwned = isOwned
		else
			Cocoon.Fill(cocoon, guns[index], isOwned, lair.Gone[index] == true)
		end
	end
end

-- The cocoon the screen has picked (0: none): light runs down its line and it is pulled out toward the player, burning
-- in its rarity, while the others go dark and the ones beside it are brushed aside. Let go, it swings back.
function Lair.Pick(lair: TLair, index: number)
	if lair.Picked == index then return end
	lair.Picked = index
	for at, cocoon in lair.Cocoons do
		cocoon.IsPicked = at == index
		local isBeside = index ~= 0 and math.abs(at - index) == 1
		if isBeside and cocoon.SwingSpeed.Magnitude < Tune.BRUSH_STILL then Cocoon.Shove(cocoon, Tune.BRUSH) end
	end

	local picked = lair.Cocoons[index]
	if picked and not picked.IsGone and not picked.HaulAt then Cocoon.Pulse(picked, os.clock()) end
end

-- She looks a body that just came in over.
function Lair.Greet(lair: TLair)
	play(lair, "Greet")
	say(lair, "Look")
end

-- The sale of cocoon `index` from `now`: she hauls it in hand over hand, crosses her blades through it, and the weapon
-- hangs in its light before it flies to `flyTo`, its buyer.
function Lair.Sell(lair: TLair, index: number, now: number, flyTo: () -> Vector3)
	lair.Gone[index] = true
	local cocoon = lair.Cocoons[index]
	if not cocoon or cocoon.IsGone then return end

	Cocoon.Haul(cocoon, now, flyTo)
	play(lair, "Haul")
	say(lair, "Haul")
	later(lair, now + Timing.HAUL, function()
		play(lair, "Cut")
		say(lair, "Rear")
	end)
	later(lair, now + Timing.CUT_AT - Tune.WHOOSH_BEFORE, function()
		say(lair, "Whoosh")
	end)
	later(lair, now + Timing.CUT_AT, function()
		local at = cocoon.Shell.Position
		Cocoon.Cut(cocoon)
		spiderFx.Snap(at)
		spiderFx.Snap(at + Vector3.new(0, 1.6, 0))
		Cocoon.Sound("Tear", at)
		Cocoon.Sound("BladeHit", at)
		for _, other in lair.Cocoons do
			if other == cocoon then continue end
			local side = if other.Index % 2 == 0 then -1 else 1
			Cocoon.Shove(other, Tune.JOLT * Vector2.new(1, side))
		end
	end)
end

-- A sale to somebody else, of a weapon that hangs in this player's lair too: she strikes, and its cocoon is knocked
-- swinging, but it stays for whoever has not bought it.
function Lair.Stir(lair: TLair, index: number, now: number)
	local cocoon = lair.Cocoons[index]
	if not cocoon or cocoon.IsGone or cocoon.HaulAt then return end
	play(lair, "Cut")
	later(lair, now + Timing.CUT_AFTER, function()
		Cocoon.Shove(cocoon, Tune.KNOCK)
		cocoon.Flash = 0.5
		say(lair, "BladeHit", 0.7)
	end)
end

-- One frame of the lair, at real time `now` (os.clock()). Behind a shut mist (`isSeen` false) she stands still and
-- nothing is moved, once a show already playing is over.
function Lair.Step(lair: TLair, isSeen: boolean, now: number)
	if not lair.Folder then return end
	local dt = math.clamp(now - lair.SteppedAt, 0, 0.1)
	lair.SteppedAt = now
	if isSeen ~= lair.IsSeen then
		lair.IsSeen = isSeen
		local idle = if lair.Queen then lair.Queen.Tracks.Idle else nil
		if idle then idle:AdjustSpeed(if isSeen then 1 else 0) end
	end
	local laters = lair.Laters
	if not isSeen and #laters == 0 then return end

	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.At then continue end
		table.remove(laters, index)
		due.Run()
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index, cocoon in lair.Cocoons do
		Cocoon.Step(cocoon, eye, lair.Picked ~= 0 and lair.Picked ~= index, dt, now)
	end
	-- Her silk's bursts are the match kit's, stepped here as nothing else steps it in the lobby.
	spiderFx.StepUnlessDriven(dt, now)
end

return Lair
