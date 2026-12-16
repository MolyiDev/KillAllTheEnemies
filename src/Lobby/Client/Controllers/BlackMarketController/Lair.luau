-- The black market's lair as each client draws it, at LairCore's places: the Spider Queen on her dais, the six cocoons
-- (Cocoon), the customer she holds (Body) and the shows they share (the body caught, a cocoon picked, the sale she cuts
-- down, the restock she spins, the ways out). A plain module: BlackMarketController makes one lair, says what hangs in
-- it and steps it, only while the player is near; Visit hands it the body.
--
-- Every clip of hers with a body in it has the body's of the same name (Body), played at once and kept on her time, and
-- carries its torso on her rig's `Victim` bone: whatever blends her grip blends the body with it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local InertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local TData = require(ReplicatedStorage.Types.TData)
local Body = require(script.Parent.Body)
local Cocoon = require(script.Parent.Cocoon)
local Timing = require(script.Parent.Timing)

local Lair = {}

local Tune = table.freeze({
	BLEND = 0.3,
	-- A blade let go of a line comes down to the floor over this.
	LET_GO = 0.45,
	-- A cocoon is hers to hold out once it has been picked this long: a hand passing over six moves her once.
	OFFER_WAIT = 0.06,
	-- A cocoon sold to somebody else: how long she has it by the line.
	REACH = 1.1,
	-- How long a restock and a sale are hers, whatever the hand is on.
	SPIN_BUSY = 3.1,
	SELL_BUSY = Timing.SOLD,
	-- What knocks a cocoon (radians a second): a sale elsewhere, a blow on the one beside it, the hand picking its
	-- neighbour, which never brushes one still swinging.
	KNOCK = Vector2.new(0.5, 0.25),
	JOLT = Vector2.new(0.2, 0.125),
	BRUSH = Vector2.new(0, 0.16),
	BRUSH_STILL = 0.08,
	-- Her blade is heard this long before it lands.
	WHOOSH_BEFORE = 0.17,
	-- A rarer weapon's second burst out of its cut cocoon, this long after the first.
	BURST_AGAIN = 0.14,
})
-- Where a front blade's point is on its bone (TIP_AT in the match's spiderLegs).
local BLADE_TIP = table.freeze({ L = Vector3.new(-0.2611, -4.8664, 1.4072), R = Vector3.new(0.2611, -4.8664, 1.4072) })

type TQueen = {
	Model: Model,
	Tracks: { [string]: AnimationTrack },
	-- The clip played over her Hold.
	Shown: AnimationTrack?,
	-- The cocoon she has by its line (0: none).
	Offered: number,
	Blend: InertialBlend.TInertialBlend,
	Head: Vector3,
	-- The bones read off her: what carries the body, and her front blades.
	Victim: Bone?,
	Blades: { L: Bone?, R: Bone? },
}
-- A show of hers the shot follows (Lens): a sale of cocoon Index, or a restock, from At (os.clock()).
export type TShow = { Kind: "Sale" | "Spin", At: number, Index: number }
export type TLair = {
	Folder: Folder?,
	Queen: TQueen?,
	Cocoons: { Cocoon.TCocoon },
	-- The beats of a show still to come, at real time (os.clock()).
	Laters: { { At: number, Run: () -> () } },
	-- What hangs in each cocoon (nil: none), kept while the lair is not drawn, and the cocoon before the one the stock's
	-- first hangs in: a short stock hangs in the middle ones.
	Guns: { [number]: TData.TGun },
	Owned: { [number]: boolean },
	Gone: { [number]: boolean },
	Offset: number,
	Picked: number,
	-- A cocoon sold to somebody else, that she has by its line until then.
	Reached: number,
	ReachedUntil: number,
	-- The cocoon she would hold out, and since when; a show of hers runs until BusyUntil.
	Wanted: number,
	WantedAt: number,
	BusyUntil: number,
	Show: TShow?,
	-- The customer in her legs.
	Held: Body.TBody?,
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
		Offset = 0,
		Picked = 0,
		Reached = 0,
		ReachedUntil = 0,
		Wanted = 0,
		WantedAt = 0,
		BusyUntil = 0,
		Show = nil,
		Held = nil,
		IsSeen = false,
		SteppedAt = os.clock(),
	}
end

local function later(lair: TLair, at: number, run: () -> ())
	table.insert(lair.Laters, { At = at, Run = run })
end

-- A clip of hers over her Hold, in place of the one she was in, and the held body's with it. `seconds`: how long it is
-- blended in over.
local function play(lair: TLair, name: string, seconds: number?)
	local queen = lair.Queen
	local track = if queen then queen.Tracks[name] else nil
	if not queen or not track then return end

	-- Two clips of one priority would both pose her.
	local shown = queen.Shown
	if shown and shown ~= track then shown:Stop(0) end
	queen.Shown, queen.Offered = track, 0
	queen.Blend:PlayOneShot(track, seconds or Tune.BLEND)
	if lair.Held then Body.Play(lair.Held, name, seconds or Tune.BLEND) end
end

-- Out of her own mouth; nothing in a place without her.
local function say(lair: TLair, name: string, volume: number?)
	local queen = lair.Queen
	if queen then Cocoon.Sound(name, queen.Head, volume) end
end

-- A bone of hers by name.
local function boneOf(model: Model, name: string): Bone?
	for _, bone in model:GetDescendants() do
		if bone:IsA("Bone") and bone.Name == name then return bone end
	end

	return nil
end

-- Her match rig on her dais under the clips she holds a customer in (Animations.Enemies.SpiderMarketHeld: none of them
-- walks or turns her), or nil in a place without her. In one without her clips she stands still.
local function buildQueen(folder: Folder): TQueen?
	local enemies = ReplicatedStorage:FindFirstChild("Models") and ReplicatedStorage.Models:FindFirstChild("Enemies")
	-- Her own look for the market (Textures.md 4, "The same boss as another character"): the boss's rig under another
	-- mesh, so it plays the boss's clips. A place that does not hold it yet shows the boss.
	local template = if enemies
		then enemies:FindFirstChild("SpiderQueenMarket") or enemies:FindFirstChild("SpiderQueen")
		else nil
	local sets = ReplicatedStorage:FindFirstChild("Animations")
		and ReplicatedStorage.Animations:FindFirstChild("Enemies")
	local set = if sets then sets:FindFirstChild("SpiderMarketHeld") else nil
	if not template or not template:IsA("Model") then return nil end

	local model = template:Clone()
	local body = model.PrimaryPart
	local controller = model:FindFirstChildWhichIsA("AnimationController")
	local animator = if controller then controller:FindFirstChildWhichIsA("Animator") else nil
	if not body or not animator then
		model:Destroy()
		return nil
	end
	-- The rig faces its own +Z, and its clips are made about its Root, which none of them moves: that stands on the dais.
	-- (Her mesh's middle is 1.45 studs behind it: stood by that, she had the body that far off its mark.)
	local root = body:FindFirstChild("Root")
	local feet = LairCore.QUEEN * CFrame.Angles(0, math.pi, 0)
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CFrame = feet * (if root and root:IsA("Bone") then root.CFrame:Inverse() else CFrame.identity)
	model.Parent = folder

	-- Loaded once the rig is in the world: a track loaded on a rig outside it moved nothing on its first Play.
	local tracks = {}
	for _, clip in if set then set:GetChildren() else {} do
		if not clip:IsA("Animation") then continue end
		local isHold = clip.Name == "Hold"
		local track = (animator :: Animator):LoadAnimation(clip)
		track.Looped = isHold
		track.Priority = if isHold then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
		tracks[clip.Name] = track
	end
	if tracks.Hold then tracks.Hold:Play(0) end

	return {
		Model = model,
		Tracks = tracks,
		Offered = 0,
		Blend = InertialBlend.new(InertialBlend.JointsOf(model), true),
		Head = LairCore.At(0, 6, 9),
		Victim = boneOf(model, "Victim"),
		Blades = { L = boneOf(model, "Tarsus1_L"), R = boneOf(model, "Tarsus1_R") },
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
		lair.Folder, lair.Queen, lair.Show = nil, nil, nil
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
	lair.BusyUntil, lair.Reached = 0, 0
	for index = 1, #LairCore.COCOONS do
		local cocoon = Cocoon.New(folder, index)
		Cocoon.Fill(cocoon, lair.Guns[index], lair.Owned[index] == true, lair.Gone[index] == true)
		cocoon.IsPicked = lair.Picked == index
		lair.Cocoons[index] = cocoon
	end
end

-- She rears and flings her blades at the roof, and the old cocoons go up into the dark with them; pulls on threads up
-- there; and hauls down, the new ones dropping on their lines one after another as her blades pass over them.
local function spin(lair: TLair, now: number)
	play(lair, "Restock")
	lair.BusyUntil = now + Tune.SPIN_BUSY
	lair.Show = { Kind = "Spin", At = now, Index = 0 }
	later(lair, now + Timing.REEL_AT, function()
		say(lair, "Rear")
		say(lair, "Whoosh", 0.7)
	end)
	later(lair, now + Timing.DROP_AT - Tune.WHOOSH_BEFORE, function()
		say(lair, "Haul")
		say(lair, "Whoosh", 0.7)
	end)
	for index, cocoon in lair.Cocoons do
		local upAt = now + Timing.REEL_AT + (index - 1) * Timing.REEL_GAP
		local downAt = now + Timing.DROP_AT + (index - 1) * Timing.DROP_GAP
		-- Heard going up only if it was seen hanging (an empty one is up in the dark already; a cut one is a stub).
		local isHanging = cocoon.GunData ~= nil and not cocoon.IsGone and cocoon.Reel < 0.5
		Cocoon.Swap(cocoon, lair.Guns[index], lair.Owned[index] == true, upAt, downAt)
		if not isHanging then continue end
		later(lair, upAt, function()
			Cocoon.Sound("Reel", cocoon.Shell.Position, 0.5)
		end)
	end
end

-- The cocoon stock slot `index` hangs in (0: none).
local function cocoonOf(lair: TLair, index: number): number
	return if index == 0 then 0 else index + lair.Offset
end

-- What hangs in the cocoons: each stock slot's weapon and whether its player owns it, a stock shorter than six in the
-- cocoons nearest the middle. `isSpun`: she spins them new (a restock) from `now`; else they are simply there.
function Lair.SetStock(lair: TLair, stock: { TData.TGun }, stockOwned: { boolean }, isSpun: boolean, now: number)
	local held = lair.Guns
	local offset = (#LairCore.COCOONS - #stock) // 2
	local guns: { [number]: TData.TGun }, owned: { [number]: boolean } = {}, {}
	for index, gun in stock do
		guns[index + offset], owned[index + offset] = gun, stockOwned[index]
	end
	lair.Guns, lair.Owned, lair.Offset = guns, owned, offset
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
		local next = cocoon.Next
		if next then
			-- Mid-spin: what it takes as it comes down.
			next.Gun, next.IsOwned = guns[index], isOwned
		elseif isSame and (cocoon.HaulAt or cocoon.IsGone or cocoon.IsOwned == isOwned) then
			-- The same weapon, as it hangs or as its sale's show is cutting it down.
			cocoon.IsOwned = isOwned
		else
			Cocoon.Fill(cocoon, guns[index], isOwned, lair.Gone[index] == true)
			-- Left up in the roof empty by a spin, it hangs at once now it holds something.
			if guns[index] then
				cocoon.Reel, cocoon.ReelFrom, cocoon.ReelTo = 0, 0, 0
			end
		end
	end
end

-- The cocoon of stock slot `slot` the screen has picked (0: none): light runs down its line and it is pulled out toward
-- the player, burning in its rarity, while the others go dark and the ones beside it are brushed aside. Let go, it
-- swings back.
function Lair.Pick(lair: TLair, slot: number)
	local index = cocoonOf(lair, slot)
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

-- The show of hers running now, if any.
function Lair.Show(lair: TLair, now: number): TShow?
	local show = lair.Show
	if not show then return nil end
	local seconds = if show.Kind == "Sale" then Timing.SALE else Timing.SPIN
	return if now < show.At + seconds then show else nil
end

-- How hard a sale of cocoon `index` lands (Cocoon.Grade).
function Lair.GradeOf(lair: TLair, index: number): number
	local cocoon = lair.Cocoons[index]
	return if cocoon then Cocoon.Grade(cocoon) else 1
end

-- Where a sale's cocoon is now: hauled to her, or once cut, its weapon on its way to the hands; nil once put away.
function Lair.Subject(lair: TLair, index: number, now: number): Vector3?
	local cocoon = lair.Cocoons[index]
	if not cocoon then return nil end
	local handle, cutAt = cocoon.GunHandle, cocoon.CutAt
	if handle and cutAt and now >= cutAt then return handle.Position end
	return if cocoon.IsGone then nil else cocoon.Shell.Position
end

-- Where the cocoon the hand is on hangs, once she is free to hold it out; nil with none.
function Lair.PickedAt(lair: TLair, now: number): Vector3?
	local cocoon = lair.Cocoons[lair.Picked]
	if not cocoon or cocoon.IsGone or cocoon.HaulAt or now < lair.BusyUntil then return nil end
	return cocoon.Rest.Position
end

-- The point of one of her front blades ("L" or "R").
function Lair.Blade(lair: TLair, side: "L" | "R"): Vector3?
	local queen = lair.Queen
	local bone = if queen then queen.Blades[side] else nil
	return if bone then bone.TransformedWorldCFrame * BLADE_TIP[side] else nil
end

-- Where her bone has the body's torso now; nil in a place without her.
function Lair.Carried(lair: TLair): CFrame?
	local queen = lair.Queen
	local bone = if queen then queen.Victim else nil
	return if bone then bone.TransformedWorldCFrame else nil
end

-- She has `body` on her thread from `at` seconds into her Snatch (0: just gone into the mist; later: already flying in),
-- hauls it in, catches it and looks it over: on her bone from this frame, until Lair.LetGo.
function Lair.Catch(lair: TLair, body: Body.TBody, at: number, now: number)
	lair.Held = body
	Body.Play(body, "Hold", 0)
	-- Cut to it, never blended: from her Hold her bone would carry the body out toward the door and back. It is taken
	-- out of sight (behind the mist's sheet, or under the mist over the screen).
	play(lair, "Snatch", 0)
	local track = if lair.Queen then lair.Queen.Shown else nil
	if track then track.TimePosition = at end
	lair.BusyUntil = now + Timing.SNATCH - at - 0.3

	-- Each beat of hers still ahead of where the clip was taken up.
	local function beat(when: number, run: () -> ())
		if when >= at then later(lair, now + when - at, run) end
	end
	beat(0, function()
		say(lair, "Reel", 0.7)
	end)
	beat(Timing.PULL_AGAIN, function()
		say(lair, "Haul", 0.6)
		say(lair, "Whoosh", 0.6)
	end)
	beat(Timing.GRAB - Tune.WHOOSH_BEFORE, function()
		say(lair, "Whoosh", 0.5)
	end)
	beat(Timing.GRAB, function()
		say(lair, "Grip", 0.9)
		say(lair, "Taut", 0.6)
	end)
	beat(Timing.GRAB + 0.45, function()
		say(lair, "Look", 0.9)
	end)
end

-- Out with nothing (`hasBought` false: thrown out at the door) or down a line with what was bought, each from its
-- timing's From at its Speed (Timing.FLING, SLIDE).
function Lair.Send(lair: TLair, hasBought: boolean, now: number)
	local timing = if hasBought then Timing.SLIDE else Timing.FLING
	play(lair, if hasBought then "Slide" else "Fling", Timing.SEND_BLEND)
	local queen = lair.Queen
	local track = if queen then queen.Shown else nil
	if track then
		track.TimePosition = timing.From
		track:AdjustSpeed(timing.Speed)
	end
	local held = lair.Held
	if held and held.Shown then held.Shown:AdjustSpeed(timing.Speed) end
	lair.BusyUntil = now + (timing.Seconds - timing.From) / timing.Speed

	local function beat(when: number, run: () -> ())
		if when >= timing.From then later(lair, now + (when - timing.From) / timing.Speed, run) end
	end
	if hasBought then
		beat(Timing.SLIDE.Spit, function()
			say(lair, "Spit", 0.8)
		end)
	else
		beat(Timing.FLING.Go - 0.2, function()
			say(lair, "Haul")
		end)
	end
	beat(timing.Go, function()
		say(lair, "Whoosh")
	end)
end

-- The body is no longer hers to carry.
function Lair.LetGo(lair: TLair)
	lair.Held = nil
end

-- Whether a show of hers is running: nothing else is asked of her until it is over.
function Lair.IsBusy(lair: TLair, now: number): boolean
	return now < lair.BusyUntil
end

-- The sale of the cocoon of stock slot `slot` from `now`: she hauls it up beside her face by the line she has, cuts it
-- open with her other blade, and its weapon falls into the held body's hands.
function Lair.Sell(lair: TLair, slot: number, now: number)
	local index = cocoonOf(lair, slot)
	lair.Gone[index] = true
	local cocoon = lair.Cocoons[index]
	if not cocoon or cocoon.IsGone then return end

	Cocoon.Haul(cocoon, now, function(): CFrame?
		return if lair.Held then Body.Hands(lair.Held) else nil
	end)
	play(lair, `Sale{index}`)
	lair.BusyUntil = now + Tune.SELL_BUSY
	lair.Show = { Kind = "Sale", At = now, Index = index }
	say(lair, "Haul")
	later(lair, now + Timing.HAUL, function()
		say(lair, "Rear")
	end)
	later(lair, now + Timing.CUT_AT - Tune.WHOOSH_BEFORE, function()
		say(lair, "Whoosh")
	end)
	later(lair, now + Timing.CUT_AT, function()
		local at = cocoon.Shell.Position
		Cocoon.Cut(cocoon)
		-- A rarer weapon bursts out of it twice.
		if Cocoon.Grade(cocoon) > 1 then
			later(lair, now + Timing.CUT_AT + Tune.BURST_AGAIN, function()
				Cocoon.Burst(cocoon, 0.6)
			end)
		end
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

-- A sale to somebody else, of a weapon that hangs in this player's lair too (stock slot `slot`): she takes its cocoon
-- by the line, holds it out and lets it swing back, but it stays for whoever has not bought it. With her blades busy it
-- only swings.
function Lair.Stir(lair: TLair, slot: number, now: number)
	local index = cocoonOf(lair, slot)
	local cocoon = lair.Cocoons[index]
	if not cocoon or cocoon.IsGone or cocoon.HaulAt then return end
	if lair.Picked ~= 0 or now < lair.BusyUntil then
		Cocoon.Shove(cocoon, Tune.KNOCK)
		cocoon.Flash = 0.5
		return
	end
	lair.Reached, lair.ReachedUntil = index, now + Tune.REACH
	later(lair, now + Timing.TOUCH, function()
		cocoon.Flash = 0.5
	end)
end

-- Holds out the cocoon the hand is on (or one sold to somebody else), and lets go of it.
local function stepOffer(lair: TLair, queen: TQueen, now: number)
	if lair.Reached ~= 0 and (now >= lair.ReachedUntil or lair.Picked ~= 0) then
		local reached = lair.Cocoons[lair.Reached]
		if reached then reached.IsReached = false end
		lair.Reached = 0
	end

	local wanted = if lair.Picked ~= 0 then lair.Picked else lair.Reached
	local cocoon = lair.Cocoons[wanted]
	if now < lair.BusyUntil or not cocoon or cocoon.IsGone or cocoon.HaulAt then wanted = 0 end
	if wanted ~= lair.Wanted then
		lair.Wanted, lair.WantedAt = wanted, now
	end

	local offered = queen.Offered
	if offered == wanted then
		-- Held out, the clip goes round its own loop: its first pose and its last are one.
		local track = if offered ~= 0 then queen.Tracks[`Offer{offered}`] else nil
		if not track then return end
		if not track.IsPlaying then
			-- Run out in one long frame: taken up again.
			queen.Offered = 0
		elseif track.TimePosition >= Timing.HOLD_TO then
			track.TimePosition -= Timing.HOLD_TO - Timing.HOLD_FROM
		end
		return
	end
	if now - lair.WantedAt < Tune.OFFER_WAIT then return end

	if wanted == 0 then
		-- Any other clip of hers has already taken her from it (`play`), so it is the one on show.
		local shown = queen.Shown
		queen.Offered, queen.Shown = 0, nil
		queen.Blend:Start(Tune.LET_GO)
		if shown then shown:Stop(0) end
		queen.Blend:Run()
		if lair.Held then Body.Settle(lair.Held, Tune.LET_GO) end
		return
	end
	play(lair, `Offer{wanted}`)
	queen.Offered = wanted
	if cocoon and lair.Reached == wanted then cocoon.IsReached = true end
	later(lair, now + Timing.TOUCH, function()
		if queen.Offered == wanted then say(lair, "Taut", 0.3) end
	end)
end

-- The held body: its torso where her bone has it, its limbs on her clip's time.
local function stepHeld(lair: TLair, queen: TQueen, body: Body.TBody)
	local carried = Lair.Carried(lair)
	if carried then Body.Place(body, carried) end

	local hers, its = queen.Shown, body.Shown
	if hers and its and hers.IsPlaying and its.IsPlaying then Body.KeepTime(its, hers.TimePosition) end
	local herHold, itsHold = queen.Tracks.Hold, body.Tracks.Hold
	if herHold and itsHold and itsHold.IsPlaying then Body.KeepTime(itsHold, herHold.TimePosition) end
end

-- One frame of the lair, at real time `now` (os.clock()). Behind a shut mist (`isSeen` false) she stands still and
-- nothing is moved, once a show already playing is over.
function Lair.Step(lair: TLair, isSeen: boolean, now: number)
	if not lair.Folder then return end
	local dt = math.clamp(now - lair.SteppedAt, 0, 0.1)
	lair.SteppedAt = now
	if isSeen ~= lair.IsSeen then
		lair.IsSeen = isSeen
		local hold = if lair.Queen then lair.Queen.Tracks.Hold else nil
		if hold then hold:AdjustSpeed(if isSeen then 1 else 0) end
	end
	local laters = lair.Laters
	if not isSeen and #laters == 0 then return end

	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.At then continue end
		table.remove(laters, index)
		due.Run()
	end
	local queen = lair.Queen
	if queen then
		stepOffer(lair, queen, now)
		if lair.Held then stepHeld(lair, queen, lair.Held) end
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index, cocoon in lair.Cocoons do
		Cocoon.Step(cocoon, eye, lair.Picked ~= 0 and lair.Picked ~= index, dt, now)
	end
	-- Her silk's bursts are the match kit's, stepped here as nothing else steps it in the lobby.
	spiderFx.StepUnlessDriven(dt, now)
end

return Lair
