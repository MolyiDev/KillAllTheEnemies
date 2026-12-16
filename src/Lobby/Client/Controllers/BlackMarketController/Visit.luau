-- A player's visit to the market, from the plaza and back (PlanBlackMarket.md section 12): taken by her thread as their
-- body walks into the mist (or called in from the weapons screen), held while they choose, and thrown out or sent down a
-- line. The server parks the real body behind the mist (Grab, Let); this draws a copy of it (Body) and hides the real
-- one. A plain module: BlackMarketController keeps each visit and steps it.
--
-- This player's own visit is drawn whole, its camera with it (Visit.View): through the mist after the body, and back
-- out ahead of it, so the copy taking the real body's place is never seen. Anybody else's is drawn on the plaza alone:
-- gone into the mist, and out of it again (HeldPaths has that way, as no rig of hers is theirs).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local TData = require(ReplicatedStorage.Types.TData)
local Body = require(script.Parent.Body)
local Cocoon = require(script.Parent.Cocoon)
local HeldPaths = require(script.Parent.HeldPaths)
local Lair = require(script.Parent.Lair)
local Timing = require(script.Parent.Timing)

local Visit = {}

local Tune = table.freeze({
	-- The way in: from the player's own view through the door's middle onto the shop's shot, away at once and gentle
	-- onto it (from just inside the mist when called in); its look turns onto her over this share of it, from a point
	-- this far ahead of the view it started from.
	DIVE = 1.15,
	DIVE_CALLED = 0.75,
	DIVE_TURN = 0.5,
	LOOK_AHEAD = 16,
	-- The lens opens this much (degrees) as the camera goes, holds it through the door and closes onto the shot
	-- (CLOSE seconds from HOLD); her grab knocks the view in (studs) and the lens shut a little (degrees).
	WIDEN = 14,
	WIDE_HOLD = 0.35,
	WIDE_CLOSE = 0.7,
	KICK = 0.7,
	KICK_FOV = 3,
	-- Walked in, the mist is blown open a moment after the copy took the body's place behind it.
	MIST_AFTER = 0.05,
	-- Back to the player's own view at the end.
	VIEW_BACK = 0.55,
	-- The shop's shot breathes this much (studs), this fast (radians a second).
	DRIFT = Vector3.new(0.35, 0.18, 0),
	DRIFT_RATE = 0.5,
	-- The thread.
	THREAD = 0.12,
	SILK = Color3.fromRGB(206, 210, 220),
	-- Where her mist's sheet stands ahead of her: past it nobody on the plaza sees a body. The mist closes again once
	-- the camera backing out is this far ahead of her.
	SHEET = 52,
	MIST_OUT = 57,
	-- Her line out: from her raised blade to a pin on the plaza's floor past where the body lands; it is spat out of her
	-- mouth over the first two times (pinned with a burst of silk), runs through the body's hands while it rides (taken
	-- up over GRIP before the ride, let go over LET after the landing), and is cut and falls to its pin over the last two.
	-- The pin is far enough out that the line runs nearly straight through the hands all the way down (nearer, it bent
	-- up over them); the plaza is clear to it (cast in the Lobby, 2026-12-15).
	LINE_FROM = Vector3.new(1.2, 13.2, 12.6),
	LINE_TO = Vector3.new(1.2, 0.05, 82),
	LINE_GROWS = { 0.34, 0.58 },
	LINE_GOES = { 2.62, 3 },
	LINE_GRIP = { 0.85, 1.15 },
	LINE_LET = 0.25,
	MOUTH = Vector3.new(0.3, 9.8, 11),
	-- Thrown out, it gets up off the floor over a little arc, leaning this far forward onto its feet (radians); the
	-- real body is waited for this long at most.
	RISE_ARC = 0.7,
	RISE_LEAN = math.rad(22),
	LAND_WAIT = 2.5,
	NEAR_LANDING = 12,
})
local PATH_RATE = 30
-- Her line's places in the world: the blade it hangs from, the mouth it is spat from, the pin on the plaza.
local LINE_TOP = LairCore.At(Tune.LINE_FROM.X, Tune.LINE_FROM.Y, Tune.LINE_FROM.Z)
local LINE_MOUTH = LairCore.At(Tune.MOUTH.X, Tune.MOUTH.Y, Tune.MOUTH.Z)
local LINE_PIN = LairCore.At(Tune.LINE_TO.X, Tune.LINE_TO.Y - LairCore.PLAZA_DOWN, Tune.LINE_TO.Z)
-- What the body is played inside, loaded as it is taken.
local INSIDE = { "Hold", "Snatch", "Restock", "Fling", "Slide" }
for index = 1, #LairCore.COCOONS do
	table.insert(INSIDE, `Offer{index}`)
	table.insert(INSIDE, `Sale{index}`)
end

-- How the body came to her: walked into the mist, or called in from the weapons screen (its body taken from wherever
-- it stood).
export type TWay = "Walk" | "Called"
export type TStage = "Inside" | "Held" | "Out" | "Rise" | "Done"
export type TVisit = {
	Player: Player,
	Character: Model,
	IsSelf: boolean,
	-- Nil while nothing of it is drawn: somebody else's while they are inside, or a body that could not be copied.
	Body: Body.TBody?,
	Way: TWay,
	Stage: TStage,
	StageAt: number,
	-- Where her Snatch was taken up (seconds into it).
	SnatchFrom: number,
	-- The copy's torso as it began to rise.
	From: CFrame,
	HasBought: boolean,
	Gun: TData.TGun?,
	-- Whether it was let go (by the server's word, or this player's own leaving, told the server at once).
	IsLet: boolean,
	-- Whether the server has said it took them: this player's own walk into the mist is begun before it does.
	IsConfirmed: boolean,
	-- What has already happened in this stage.
	Done: { [string]: boolean },
	-- It has just gone through the mist, for the controller to puff it.
	HasCrossed: boolean,
	IsLanded: boolean,
	-- The thread on it, or the line it leaves by (its second stretch, from the hands to its pin).
	Thread: BasePart?,
	Line: BasePart?,
	-- The camera as the visit began, and as it was last drawn.
	ViewFrom: CFrame,
	FovFrom: number,
	Shown: CFrame,
	BackFrom: CFrame?,
	BackAt: number,
}

-- ============================== What it reads ==============================

local function ease(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

local function smoother(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- A path's row (`width` numbers) at `seconds` into it, between two of its samples: the numbers before and after, and
-- how far between.
local function rowAt(path: { number }, width: number, seconds: number): (number, number, number)
	local last = #path / width - 1
	local at = math.clamp(seconds * PATH_RATE, 0, last)
	local low = math.min(math.floor(at), last)
	local high = math.min(low + 1, last)
	return low * width, high * width, at - low
end

local function frameAt(path: { number }, seconds: number): CFrame
	local a, b, share = rowAt(path, 7, seconds)
	local from = CFrame.new(path[a + 1], path[a + 2], path[a + 3], path[a + 4], path[a + 5], path[a + 6], path[a + 7])
	local to = CFrame.new(path[b + 1], path[b + 2], path[b + 3], path[b + 4], path[b + 5], path[b + 6], path[b + 7])
	return from:Lerp(to, share)
end

-- How far ahead of her a point is, in the show's own terms.
local function ahead(at: Vector3): number
	return -LairCore.QUEEN:PointToObjectSpace(at).Z
end

-- `at` let down onto the plaza's floor as it comes out to it: her clips have one floor for both.
local function downToPlaza(at: CFrame): CFrame
	return at - Vector3.new(0, LairCore.PLAZA_DOWN * ease((ahead(at.Position) - 42) / 12), 0)
end

local function chestOf(body: Body.TBody): Vector3
	return body.Torso.CFrame * Vector3.new(0, 0.3, 0.5)
end

-- How far into its way out a visit is, on her clip's clock.
local function outAt(visit: TVisit, now: number): number
	local timing = if visit.HasBought then Timing.SLIDE else Timing.FLING
	return timing.From + (now - visit.StageAt) * timing.Speed
end

-- Whether a beat of the stage is due and has not happened yet.
local function once(visit: TVisit, name: string, isDue: boolean): boolean
	if not isDue or visit.Done[name] then return false end
	visit.Done[name] = true
	return true
end

local function enter(visit: TVisit, stage: TStage, now: number)
	visit.Stage, visit.StageAt = stage, now
	table.clear(visit.Done)
end

-- ============================== Its props ==============================

-- A stretch of silk from `from` to `to` on `part` (made when nil), or put away (nil ends): what is drawn now.
local function silk(part: BasePart?, from: Vector3?, to: Vector3?): BasePart?
	if not from or not to or (to - from).Magnitude < 0.05 then
		if part then part:Destroy() end
		return nil
	end
	local drawn = part
	if not drawn then
		local made = Instance.new("Part")
		made.Name = "MarketThread"
		made.Color = Tune.SILK
		made.Material = Enum.Material.SmoothPlastic
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.CastShadow = false
		made.Parent = Workspace
		drawn = made
	end
	local line = drawn :: BasePart
	line.Size = Vector3.new(Tune.THREAD, Tune.THREAD, (to - from).Magnitude)
	line.CFrame = CFrame.lookAt((from + to) / 2, to)
	return line
end

-- The thread drawn from `from` to `to`, or put away (nil).
local function drawThread(visit: TVisit, from: Vector3?, to: Vector3?)
	visit.Thread = silk(visit.Thread, from, to)
end

-- Her line from `from` to `to`, bent through `through` when given, or put away (nil).
local function drawLine(visit: TVisit, from: Vector3?, to: Vector3?, through: Vector3?)
	visit.Thread = silk(visit.Thread, from, through or to)
	visit.Line = silk(visit.Line, if from and through then through else nil, to)
end

local function dropBody(visit: TVisit)
	if visit.Body then Body.Destroy(visit.Body) end
	visit.Body = nil
	drawLine(visit, nil, nil, nil)
end

-- ============================== Its stages ==============================

-- In on her thread, hand over hand, into her legs.
local function stepInside(visit: TVisit, lair: Lair.TLair, now: number)
	local t = visit.SnatchFrom + now - visit.StageAt
	local body = visit.Body
	if body and t < Timing.GRAB then
		drawThread(visit, Lair.Blade(lair, if t < Timing.PULL_AGAIN - 0.04 then "R" else "L"), chestOf(body))
	else
		drawThread(visit, nil, nil)
	end
	if t < Timing.SNATCH then return end

	-- Still wound in her silk while she holds it: it is torn off on the way out (stepOut).
	enter(visit, "Held", now)
end

-- Out again: this player's on her bone, off down the plaza as her clip throws it; anybody else's from where it comes
-- out of the mist.
local function stepOut(visit: TVisit, lair: Lair.TLair, isWatched: boolean, now: number)
	local clip = if visit.HasBought then "Slide" else "Fling"
	local timing = if visit.HasBought then Timing.SLIDE else Timing.FLING
	local t = outAt(visit, now)
	local body = visit.Body
	if visit.IsSelf then
		local carried = Lair.Carried(lair)
		if body and carried then Body.Place(body, downToPlaza(carried)) end
		-- Her silk torn off it as she throws it, or as its hands reach for her line.
		local tearAt = if visit.HasBought then Tune.LINE_GRIP[1] else timing.Go - 0.05
		if body and once(visit, "Torn", t >= tearAt) then
			local chest = chestOf(body)
			Body.Shed(body, now)
			spiderFx.Snap(chest)
			Cocoon.Sound("Tear", chest, 0.7)
		end
		if body and once(visit, "Crossed", ahead(body.Torso.Position) > Tune.SHEET) then visit.HasCrossed = true end
	else
		local path = if visit.HasBought then HeldPaths.SlideBody else HeldPaths.FlingBody
		local at = downToPlaza(LairCore.QUEEN * frameAt(path, t - timing.Go))
		if not body and isWatched and t > timing.Go and t < timing.Land and ahead(at.Position) > Tune.SHEET then
			body = Body.New(visit.Character, at)
			visit.Body = body
			visit.HasCrossed = true
			if body then
				Body.Play(body, clip, 0, true)
				if body.Shown then body.Shown:AdjustSpeed(timing.Speed) end
				if visit.HasBought then Body.Carry(body, visit.Gun) end
			end
		end
		if body then
			Body.Place(body, at)
			if body.Shown then Body.KeepTime(body.Shown, t) end
		end
	end

	if visit.HasBought then
		local grows, goes, pin = Tune.LINE_GROWS, Tune.LINE_GOES, LINE_PIN
		if t < grows[1] or t > goes[2] or not (visit.IsSelf or body or isWatched) then
			drawLine(visit, nil, nil, nil)
		else
			local start = LINE_MOUTH:Lerp(LINE_TOP, ease((t - grows[1]) / (grows[2] - grows[1])))
			local gone = ease((t - goes[1]) / (goes[2] - goes[1]))
			local grown = 1 - (1 - math.clamp((t - grows[1]) / (grows[2] - grows[1]), 0, 1)) ^ 2
			local top, tip = start:Lerp(pin, gone), start:Lerp(pin, grown)
			-- Its hands on it while it rides: the line bends through them, from where they would meet it straight.
			local hands = if body then Body.Hands(body) else nil
			local grip = ease((t - Tune.LINE_GRIP[1]) / (Tune.LINE_GRIP[2] - Tune.LINE_GRIP[1]))
				* (1 - ease((t - timing.Land) / Tune.LINE_LET))
			local through: Vector3? = nil
			if hands and grip > 0 and grown >= 1 then
				local along = pin - top
				local onLine = top + along * math.clamp((hands.Position - top):Dot(along) / along:Dot(along), 0, 1)
				through = onLine:Lerp(hands.Position, grip)
			end
			drawLine(visit, top, tip, through)
		end
		if once(visit, "Pinned", t >= grows[2]) and (visit.IsSelf or isWatched) then
			spiderFx.Snap(pin)
			Cocoon.Sound("Bind", pin, 0.7)
		end
		if body and visit.IsSelf and once(visit, "Taut", t >= grows[2]) then
			Cocoon.Sound("Taut", body.Torso.Position, 0.7)
			Body.Carry(body, visit.Gun)
		end
		if body and once(visit, "Ride", t >= timing.Go) then Cocoon.Sound("Reel", body.Torso.Position, 0.7) end
	end
	if body and once(visit, "Land", t >= timing.Land) then
		Cocoon.Sound(if visit.HasBought then "FeetLand" else "Flop", body.Torso.Position, 0.9)
	end
	if t < timing.Done then return end

	if visit.IsSelf then Lair.LetGo(lair) end
	drawLine(visit, nil, nil, nil)
	enter(visit, "Rise", now)
	if body then
		visit.From = body.Torso.CFrame
		Body.Stand(body)
	end
end

-- Up onto its feet where the real body is, which then takes its place: thrown out, off the floor leaning forward onto
-- its feet; down the line, out of its landing, its weapon put away into it as it straightens.
local function stepRise(visit: TVisit, now: number)
	local t = now - visit.StageAt
	local timing = if visit.HasBought then Timing.SLIDE else Timing.FLING
	local root = visit.Character:FindFirstChild("HumanoidRootPart")
	local landing = if visit.HasBought then LairCore.SLID else LairCore.FLUNG
	local isFree = false
	if root and root:IsA("BasePart") and (root.Position - landing.Position).Magnitude < Tune.NEAR_LANDING then
		visit.IsLanded = true
		isFree = not root.Anchored
		landing = root.CFrame
	end
	local share = math.clamp(t / timing.Rise, 0, 1)
	local body = visit.Body
	if body then
		local at = visit.From:Lerp(landing, smoother(share))
		if not visit.HasBought then
			local up = math.sin(math.pi * share)
			at = at * CFrame.Angles(-Tune.RISE_LEAN * up, 0, 0) + Vector3.new(0, Tune.RISE_ARC * up, 0)
		end
		Body.Place(body, at)
		Body.Rise(body, share)
		-- Put away with the sound of a thing of its rarity put on, as every screen has it.
		local gun = visit.Gun
		if Body.Stow(body, t / Timing.STOW) and visit.IsSelf and gun then
			SoundsCore.PlayUINamed("UI.UpgradePick", (Theme.Rarities :: any)[gun.Rarity].Pick)
		end
	end
	if share < 1 or (body and body.Gun) or (not isFree and t < Tune.LAND_WAIT) then return end

	enter(visit, "Done", now)
	dropBody(visit)
	Body.Hide(visit.Character, false)
end

-- ============================== Its camera ==============================

local function sway(now: number, share: number): Vector3
	local rate = Tune.DRIFT_RATE
	local drift = Tune.DRIFT * Vector3.new(math.sin(now * rate), math.sin(now * rate * 1.3), 0) * share
	return LairCore.QUEEN:VectorToWorldSpace(drift)
end

-- The way in: away from where the camera stood at once, through the door's middle after the body she reels in (or on
-- from just inside the mist), onto the shop's shot as her legs shut on it. The lens opens as it goes and closes onto
-- the shot, and her grab knocks it.
local function dive(visit: TVisit, now: number): (CFrame, number)
	local t = now - visit.StageAt
	local seconds = if visit.Way == "Walk" then Tune.DIVE else Tune.DIVE_CALLED
	local u = 1 - (1 - math.clamp(t / seconds, 0, 1)) ^ 3
	local from, to = visit.ViewFrom.Position, LairCore.EYE
	local eye = from:Lerp(to, u)
	if visit.Way == "Walk" then
		-- Through the door at the curve's middle: its middle point is put so. Kept up off the floor when the view came
		-- from high over the plaza.
		local door = LairCore.DIVE_DOOR
		local middle = door * 2 - (from + to) / 2
		middle = Vector3.new(middle.X, math.max(middle.Y, door.Y - 3), middle.Z)
		eye = from * ((1 - u) * (1 - u)) + middle * (2 * u * (1 - u)) + to * (u * u)
	end
	eye += sway(now, u)
	local look = (from + visit.ViewFrom.LookVector * Tune.LOOK_AHEAD):Lerp(
		LairCore.LOOK,
		smoother(t / (seconds * Tune.DIVE_TURN))
	)

	local wide = ease(t / 0.12) * (1 - smoother((t - Tune.WIDE_HOLD) / Tune.WIDE_CLOSE))
	local fov = visit.FovFrom + (LairCore.FOV - visit.FovFrom) * u + Tune.WIDEN * wide
	local since = visit.SnatchFrom + t - Timing.GRAB
	if since > 0 then
		local knock = math.exp(-since * 10)
		eye += (look - eye).Unit * (Tune.KICK * knock * math.sin(since * 34))
		fov -= Tune.KICK_FOV * knock
	end

	return CFrame.lookAt(eye, look), fov
end

-- Along the way between the door's shot (share 0, its eye at `doorEye`) and the shop's (1), looking `up` higher.
local function along(doorEye: Vector3, share: number, up: number, now: number): CFrame
	local eye = doorEye:Lerp(LairCore.EYE, share) + sway(now, share)
	local look = LairCore.DOOR_LOOK:Lerp(LairCore.LOOK, share) + Vector3.new(0, up, 0)
	return CFrame.lookAt(eye, look)
end

-- ============================== What the controller calls ==============================

-- A visit of `player`'s from `now` with nothing of it drawn yet: its body hidden.
local function newVisit(player: Player, character: Model, way: TWay, isSelf: boolean, now: number): TVisit
	local camera = Workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart")
	Body.Hide(character, true)
	return {
		Player = player,
		Character = character,
		IsSelf = isSelf,
		Body = nil,
		Way = way,
		Stage = "Inside",
		StageAt = now,
		SnatchFrom = if way == "Walk" then 0 else Timing.CALLED_FROM,
		From = if root and root:IsA("BasePart") then root.CFrame else LairCore.PARK,
		HasBought = false,
		Gun = nil,
		IsLet = false,
		IsConfirmed = not isSelf,
		Done = {},
		HasCrossed = false,
		IsLanded = false,
		Thread = nil,
		Line = nil,
		ViewFrom = if way == "Walk" then camera.CFrame else LairCore.CALLED_EYE,
		FovFrom = camera.FieldOfView,
		Shown = camera.CFrame,
		BackFrom = nil,
		BackAt = 0,
	}
end

-- `player`'s visit from now, the way they came (`way`). This player's own body is caught on her thread at once;
-- anybody else's is seen go: into the mist (a puff of it, a thread snapping tight in there), or snatched off the plaza
-- by silk out of nowhere.
function Visit.Take(player: Player, character: Model, way: TWay, isSelf: boolean, lair: Lair.TLair, now: number): TVisit
	local visit = newVisit(player, character, way, isSelf, now)
	local at = visit.From.Position
	if not isSelf then
		if way == "Walk" then
			visit.HasCrossed = true
			Cocoon.Sound("Taut", LairCore.DOOR.Position, 0.6)
		elseif character:FindFirstChild("HumanoidRootPart") then
			spiderFx.Snap(at)
			Cocoon.Sound("Taut", at, 0.7)
			Cocoon.Sound("Whoosh", at, 0.7)
		end
		return visit
	end

	local body = Body.New(character, visit.From)
	visit.Body = body
	if body then
		Body.Warm(body, INSIDE)
		Body.Wrap(body)
		Lair.Catch(lair, body, visit.SnatchFrom, now)
		Cocoon.Sound("Bind", chestOf(body), 0.8)
	end
	return visit
end

-- Somebody already inside when this player joined: hidden, and known from here on, with no show.
function Visit.Inside(player: Player, character: Model, now: number): TVisit
	local visit = newVisit(player, character, "Called", false, now)
	visit.Stage = "Held"
	return visit
end

-- She lets them go: out by a throw, or down a line with `gun`.
function Visit.Let(visit: TVisit, lair: Lair.TLair, hasBought: boolean, gun: TData.TGun?, now: number)
	visit.IsLet = true
	visit.HasBought, visit.Gun = hasBought, gun
	enter(visit, "Out", now)
	if visit.IsSelf then Lair.Send(lair, hasBought, now) end
end

-- Over at once, with nothing more drawn: the body is gone or was taken elsewhere.
function Visit.Drop(visit: TVisit, lair: Lair.TLair)
	if visit.IsSelf then Lair.LetGo(lair) end
	dropBody(visit)
	Body.Hide(visit.Character, false)
	visit.Stage = "Done"
end

function Visit.Step(visit: TVisit, lair: Lair.TLair, isWatched: boolean, now: number)
	if visit.Stage == "Done" then return end
	Body.Hide(visit.Character, true)
	if visit.Body then Body.StepShed(visit.Body, now) end
	if visit.Stage == "Inside" then
		if visit.IsSelf then
			stepInside(visit, lair, now)
		elseif now - visit.StageAt > Timing.SNATCH then
			enter(visit, "Held", now)
		end
	elseif visit.Stage == "Out" then
		stepOut(visit, lair, isWatched, now)
	elseif visit.Stage == "Rise" then
		stepRise(visit, now)
	end
end

-- Whether the mist is blown open for this player's own visit: from just after the body went into it until the camera is
-- back out of the door ahead of it, so the body comes out through it.
function Visit.IsMistOpen(visit: TVisit, now: number): boolean
	if visit.Stage == "Inside" then
		return visit.Way == "Called" or now - visit.StageAt >= Tune.MIST_AFTER
	elseif visit.Stage == "Out" then
		return ahead(visit.Shown.Position) < Tune.MIST_OUT
	end

	return visit.Stage == "Held"
end

-- This player's camera now: one shot with no cut, in through the mist with the body to the shop's shot, and back out
-- ahead of it. `back`: the view it is handed back to, once the body is on its feet.
function Visit.View(visit: TVisit, now: number, back: CFrame?, backFov: number): (CFrame, number, boolean)
	local view, fov = along(LairCore.DOOR_EYE, 1, 0, now), LairCore.FOV
	if visit.Stage == "Inside" then
		view, fov = dive(visit, now)
	elseif visit.Stage == "Out" or visit.Stage == "Rise" or visit.Stage == "Done" then
		local path = if visit.HasBought then HeldPaths.CameraSlide else HeldPaths.CameraFling
		local a, b, between = rowAt(path, 2, if visit.Stage == "Out" then outAt(visit, now) else math.huge)
		local share = path[a + 1] * (1 - between) + path[b + 1] * between
		local up = path[a + 2] * (1 - between) + path[b + 2] * between
		view = along(if visit.HasBought then LairCore.DOOR_EYE_LINE else LairCore.DOOR_EYE, share, up, now)
	end

	-- Back to the player's own camera.
	local isBack = false
	if (visit.Stage == "Done" or (visit.Stage == "Rise" and visit.IsLanded)) and back then
		if not visit.BackFrom then
			visit.BackFrom, visit.BackAt = visit.Shown, now
		end
		local off = smoother((now - visit.BackAt) / Tune.VIEW_BACK)
		view = (visit.BackFrom :: CFrame):Lerp(back, off)
		fov = LairCore.FOV + (backFov - LairCore.FOV) * off
		isBack = off >= 1 and visit.Stage == "Done"
	end
	visit.Shown = view
	return view, fov, isBack
end

return Visit
