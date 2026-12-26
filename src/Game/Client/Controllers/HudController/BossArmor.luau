--!nonstrict
-- The boss bar's segments for a boss in armor (TEnemyBoss.Armor, the Crystal T-Rex): each is named for the piece it is, the
-- last one his heart, and a piece still on him is a plate of his crystal. Whole, it is the bar's own flat fill over dark
-- glass. Cracked (an ambush cracked it, or it is down to half, as on his body: crystalRex's stepArmor), the plate is
-- fractured from the point it was hit at: the cracks run out white hot and cool, then heat up again as the piece nears its
-- end and flare at each blow. Its light goes with his health; the plate itself stands, dark, until the piece breaks. Then the
-- cracks blaze for a beat and it flies apart into the pieces it was cracked into.
--
-- The plates, their cracks and their pieces are one picture (Assets/ui/boss_armor/build.py, BossArmorArt), so what flies off
-- is what stood there. Nothing here is built for a boss with no armor, and nothing reads a clock at rest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local BossArmorArt = require(script.Parent.BossArmorArt)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local untrack = vide.untrack

-- What each segment is to him, left to right.
local NAMES = table.freeze({ "HEART", "HEAD", "BACK", "TAIL" })
local SEGMENTS = #NAMES

local Look = table.freeze({
	-- A whole piece's fill, and one cracked, under its plate.
	WHOLE = Color3.fromRGB(52, 201, 98),
	CRACKED = Color3.fromRGB(40, 166, 84),
	-- What of a standing piece his health has left: dark glass, and what the plate over it is multiplied by.
	GLASS = Color3.fromRGB(20, 52, 48),
	SPENT = Color3.fromRGB(66, 96, 104),
	-- The cracks' light: hot, and cooled.
	HOT = Color3.fromRGB(255, 255, 255),
	COOL = Color3.fromRGB(150, 255, 190),
	GLOW = Color3.fromRGB(70, 255, 140),
	-- A piece is cracked with this much of it left (half way to its line).
	CRACKS_AT = 0.5,
	-- How much hotter than its fade a fresh crack starts (held at white until it is back under 1), and its glow.
	FRESH = 1.6,
	CRACK_GLOW = 0.7,
	-- How far a breaking piece's glow swells, px.
	BLOOM_REACH = 26,
	-- The white a piece is struck as it breaks, and how hard a crack and a break punch the strip (a share of its size).
	STRIKE = 0.9,
	CRACK_PUNCH = 0.018,
	BREAK_PUNCH = 0.03,
	-- How lit the cracks of the piece being shot are as it is about to go, and what a blow adds.
	NEAR_END = 0.75,
	BLOW = 0.5,
	-- The next piece's cracks catching as one goes.
	KINDLE = 0.8,
	-- The run of the cracks: how soft its front is, a share of the segment.
	FRONT = 0.1,
})

local Timing = table.freeze({
	-- After the arrival's fill lights a piece that came cracked.
	ARRIVAL = 0.06,
	RUN = 0.32,
	HEAT = 0.8,
	GLOW = 0.45,
	-- The blaze before a piece flies apart.
	HOLD = 0.09,
	KINDLE_DELAY = 0.3,
	KINDLE = 0.7,
	STRIKE = 0.2,
	PUNCH = 0.35,
	BLOOM = 0.55,
	-- The longest a flying piece lives.
	FLIGHT = 1.15,
})

-- How the pieces fly (px and seconds at 1080): thrown hard off the point it was hit at and up, caught by the drag so they
-- hang, then falling. Small ones go fastest; every NEAR_EVERY-th comes at the eye. The strip hangs 60 px under the wave plate: UP
-- keeps them under it (the fastest rises about 45).
local DRAG = 3.5
local Flight = table.freeze({
	OUT = 130,
	OUT_FAR = 3.4,
	SCATTER = 90,
	UP_MIN = 120,
	UP_MAX = 480,
	-- The speed it settles to falling: a gravity of 1500 px/s2 over the drag.
	FALL = 1500 / DRAG,
	SPIN = 260,
	-- How much one coming at the eye grows on the way, and any other shrinks.
	NEAR_EVERY = 4,
	NEAR = 0.7,
	AWAY = -0.15,
	BIG_AREA = 300,
	FADE_FROM = 0.55,
})

local BossArmor = {}

-- How long the HUD's clock must run for a crack, and for a break.
BossArmor.CRACK_SECONDS = Timing.RUN + Timing.HEAT
BossArmor.BREAK_SECONDS = Timing.HOLD + Timing.FLIGHT
BossArmor.NAMES = NAMES

export type TSegmentLook = {
	-- 0 to 1: how far the strip has grown into the boss's bar, how much of the segment is full, and a blow's light.
	Shown: () -> number,
	Part: () -> number,
	Flare: () -> number,
}

-- Whether segment `index` is a piece of armor of the boss up (his heart is none, nor is any segment of another boss).
function BossArmor.IsPiece(boss: Types.TBossBar, index: number): boolean
	return boss.Armor() ~= nil and BossArmorArt.Plates[index] ~= nil
end

-- What `build` makes while a boss in armor is up, `otherwise`'s for any other.
function BossArmor.While(boss: Types.TBossBar, build: () -> any, otherwise: (() -> any)?): any
	return vide.show(function(): boolean
		return boss.Armor() ~= nil
	end, build, otherwise)
end

-- 1 at `at` falling to 0 over `seconds`; before it and after it 0, reading no clock once it is over.
local function fading(state: Types.THudState, at: number, seconds: number): number
	if at == math.huge or untrack(state.Now) - at >= seconds then return 0 end
	local now = state.Now()
	return if now < at then 0 else Motion.Fade(now, at, seconds)
end

-- ============================== What the bar's step writes ==============================

-- A boss came on: which of its pieces stand, and when each one that came cracked is seen to crack, as the arrival's fill
-- passes it (`tickAt`). Any other boss has none.
function BossArmor.Arrive(boss: Types.TBossBar, cracked: number?, share: number, tickAt: (index: number) -> number)
	local standing = math.ceil(share * SEGMENTS - 1e-6)
	boss.Armor(cracked)
	boss.Standing(standing)
	for index, crackedAt in boss.CrackedAt do
		local part = share * SEGMENTS - (index - 1)
		local isCracked = cracked ~= nil
			and BossArmor.IsPiece(boss, index)
			and index <= standing
			and (SEGMENTS - index < cracked or part <= Look.CRACKS_AT)
		crackedAt(if isCracked then tickAt(index) + Timing.ARRIVAL else math.huge)
	end
end

-- One frame: cracks the piece being shot once half of it is gone. Returns whether it did.
function BossArmor.Step(boss: Types.TBossBar, share: number, now: number): boolean
	local index = boss.Standing()
	if not BossArmor.IsPiece(boss, index) or boss.CrackedAt[index]() ~= math.huge then return false end
	if share * SEGMENTS - (index - 1) > Look.CRACKS_AT then return false end
	boss.CrackedAt[index](now)
	return true
end

-- Segment `index` emptied, `standing` left. Returns whether a piece of armor broke with it.
function BossArmor.Break(boss: Types.TBossBar, index: number, standing: number, now: number): boolean
	boss.Standing(standing)
	if not BossArmor.IsPiece(boss, index) then return false end
	-- One blow took it from whole: its cracks are out for the blaze all the same.
	local crackedAt = boss.CrackedAt[index]
	crackedAt(math.min(crackedAt(), now - Timing.RUN))
	return true
end

-- The white a broken piece is struck, 0 to 1: it whitens through the blaze and is let go as its pieces fly, briefly, so they
-- are seen to.
function BossArmor.Strike(boss: Types.TBossBar, now: number): number
	local since = now - boss.BrokeAt()
	if since < Timing.HOLD then return Look.STRIKE * (math.max(since, 0) / Timing.HOLD) ^ 2 end
	return Look.STRIKE * (1 - math.min((since - Timing.HOLD) / Timing.STRIKE, 1)) ^ 2
end

-- What the armor adds to the strip's punch: a little as a piece cracks, more as one breaks.
function BossArmor.Punch(state: Types.THudState): number
	local boss = state.Boss
	if not boss.Armor() then return 0 end
	local crack = 0
	for _, crackedAt in boss.CrackedAt do
		crack = math.max(crack, fading(state, crackedAt(), Timing.PUNCH))
	end
	local broke = fading(state, boss.BrokeAt(), Timing.PUNCH)
	return Look.CRACK_PUNCH * crack * crack + Look.BREAK_PUNCH * broke * broke
end

-- The colour a segment is filled with, nil for one with no piece of armor in it.
function BossArmor.Accent(boss: Types.TBossBar, index: number): Color3?
	if not BossArmor.IsPiece(boss, index) then return nil end
	return if boss.CrackedAt[index]() < math.huge then Look.CRACKED else Look.WHOLE
end

-- ============================== A segment ==============================

-- How much of a picture shows as its cracks have run `run` (0 to 1) out from `hit`, both shares of the segment, for a
-- picture `width` of the segment wide from its left.
local function reveal(run: number, hit: number, width: number): NumberSequence
	local reach = run * (math.max(hit, 1 - hit) + Look.FRONT)
	local inner = reach - Look.FRONT
	local function clear(x: number): number
		return math.clamp((math.abs(x * width - hit) - inner) / Look.FRONT, 0, 1)
	end
	local keys = { NumberSequenceKeypoint.new(0, clear(0)) }
	local last = 0
	for _, x in { hit - reach, hit - inner, hit + inner, hit + reach } do
		local at = x / width
		if at <= last + 1e-3 or at >= 1 - 1e-3 then continue end
		table.insert(keys, NumberSequenceKeypoint.new(at, clear(at)))
		last = at
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, clear(1)))
	return NumberSequence.new(keys)
end

-- What a boss in armor has on segment `index`: what goes on the segment, under its ghost and fill and over them, and what
-- goes on the fill itself, under a blow's flash.
function BossArmor.Segment(state: Types.THudState, look: TSegmentLook, index: number): (any, any)
	local boss = state.Boss
	local plate = BossArmorArt.Plates[index]
	if not plate then return nil, nil end

	local hit = plate.Hit.X / BossArmorArt.SEGMENT.X
	local crackedAt = boss.CrackedAt[index]

	-- On him still, the beat it blazes for included.
	local isStanding = derive(function(): boolean
		if look.Shown() <= 0 then return false end
		if index <= boss.Standing() then return true end
		if boss.Broken() ~= index then return false end
		return fading(state, boss.BrokeAt(), Timing.HOLD) > 0
	end)
	-- How far its cracks have run: 0 whole, 1 all the way.
	local run = derive(function(): number
		local at = crackedAt()
		if at == math.huge then return 0 end
		if untrack(state.Now) - at >= Timing.RUN then return 1 end
		return Motion.Out(Motion.Progress(state.Now(), at, Timing.RUN))
	end)
	local isCracked = derive(function(): boolean
		return run() > 0 and isStanding()
	end)
	local isRunning = derive(function(): boolean
		return run() > 0 and run() < 1
	end)

	local heat = derive(function(): number
		if not isCracked() then return 0 end
		if index > boss.Standing() then return 1 end
		local fresh = fading(state, crackedAt(), Timing.RUN + Timing.HEAT)
		local lit = math.min(Look.FRESH * fresh, 1)
		if index ~= boss.Standing() then return lit end
		local spent = 1 - look.Part() / Look.CRACKS_AT
		local kindled = 0
		if boss.Broken() == index + 1 then
			kindled = Look.KINDLE * fading(state, boss.BrokeAt() + Timing.KINDLE_DELAY, Timing.KINDLE)
		end
		return math.min(math.max(lit, kindled, Look.NEAR_END * math.max(spent, 0)) + Look.BLOW * look.Flare(), 1)
	end)
	local isHot = derive(function(): boolean
		return heat() > 0
	end)
	-- The light it throws round itself: as it cracks, and as it goes.
	local glow = derive(function(): number
		local crack = Look.CRACK_GLOW * fading(state, crackedAt(), Timing.GLOW)
		if boss.Broken() ~= index then return crack end
		return math.max(crack, fading(state, boss.BrokeAt(), Timing.BLOOM))
	end)

	local function running(width: () -> number): UIGradient
		return create("UIGradient")({
			Enabled = isRunning,
			Transparency = function()
				return if isRunning() then reveal(run(), hit, width()) else NumberSequence.new(0)
			end,
		})
	end
	local function whole(): number
		return 1
	end
	local function corner(): UICorner
		return create("UICorner")({ CornerRadius = UDim.new(0, 2) })
	end

	local onSegment = BossArmor.While(boss, function()
		return {
			-- Always in the renderer, so the one picture all of this is cut from is loaded before the first crack.
			create("ImageLabel")({
				Name = "Bloom",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					local room = BossArmorArt.GLOW_ROOM
					local grow = if boss.Broken() == index
						then math.round(Look.BLOOM_REACH * Motion.Out(1 - glow()))
						else 0
					return UDim2.new(1, 2 * room + 2 * grow, 1, 2 * room + grow)
				end,
				BackgroundTransparency = 1,
				Image = BossArmorArt.IMAGE,
				ImageRectOffset = BossArmorArt.GLOW,
				ImageRectSize = (BossArmorArt.SEGMENT + 2 * Vector2.one * BossArmorArt.GLOW_ROOM) * BossArmorArt.SCALE,
				ImageColor3 = Look.GLOW,
				ImageTransparency = function()
					return 1 - glow() * look.Shown()
				end,
				ZIndex = -1,
			}),
			create("Frame")({
				Name = "Glass",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Look.GLASS,
				BorderSizePixel = 0,
				ZIndex = 0,
				BackgroundTransparency = function()
					return if isStanding() then 1 - look.Shown() else 1
				end,
				corner(),
			}),
			create("ImageLabel")({
				Name = "Spent",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = BossArmorArt.IMAGE,
				ImageRectOffset = plate.Plate,
				ImageRectSize = BossArmorArt.RECT,
				ImageColor3 = Look.SPENT,
				ZIndex = 0,
				Visible = isCracked,
				ImageTransparency = function()
					return 1 - look.Shown()
				end,
				corner(),
				running(whole),
			}),
			create("ImageLabel")({
				Name = "Cracks",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = BossArmorArt.IMAGE,
				ImageRectOffset = plate.Cracks,
				ImageRectSize = BossArmorArt.RECT,
				ImageColor3 = function()
					return Look.COOL:Lerp(Look.HOT, heat())
				end,
				Visible = isHot,
				ImageTransparency = function()
					return 1 - heat() * look.Shown()
				end,
				ZIndex = 4,
				running(whole),
			}),
		}
	end)
	local onFill = BossArmor.While(boss, function()
		return create("ImageLabel")({
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = BossArmorArt.IMAGE,
			ImageRectOffset = plate.Plate,
			-- As much of the plate as the fill is long, so it stands still as the fill leaves it.
			ImageRectSize = function()
				return Vector2.new(math.max(BossArmorArt.RECT.X * look.Part(), 1), BossArmorArt.RECT.Y)
			end,
			ZIndex = 2,
			Visible = isCracked,
			ImageTransparency = function()
				return if look.Part() > 0 then 1 - look.Shown() else 1
			end,
			corner(),
			running(function(): number
				return math.max(look.Part(), 0.01)
			end),
		})
	end)
	return onSegment, onFill
end

-- ============================== The pieces flying off ==============================

type TThrow = {
	Piece: BossArmorArt.TPiece,
	-- Its middle on the bar as it stood, px at 1080, its launch in px a second, its turn in degrees a second, how much it
	-- grows on the way (at the eye) and its life in seconds.
	From: Vector2,
	Launch: Vector2,
	Spin: number,
	Grow: number,
	Life: number,
}

local function between(random: Random, low: number, high: number): number
	return low + (high - low) * random:NextNumber()
end

local function isNear(order: number): boolean
	return order % Flight.NEAR_EVERY == 0
end

-- How piece `order` of segment `index` flies, the segments `step` px apart: worked out once a break.
local function throwOf(index: number, order: number, brokeAt: number, step: number): TThrow?
	local plate = BossArmorArt.Plates[index]
	local piece = if plate then plate.Pieces[order] else nil
	if not piece then return nil end
	local random = Random.new(math.floor(brokeAt * 1000) % 100000 + order * 7919)
	-- 0 the biggest, 1 the smallest.
	local light = 1 - math.min(piece.Area / Flight.BIG_AREA, 1)
	local off = piece.At - plate.Hit
	local up = between(random, Flight.UP_MIN, Flight.UP_MAX) * (0.7 + 0.3 * light)
	local out = (if off.X < 0 then -Flight.OUT else Flight.OUT) + off.X * Flight.OUT_FAR
	return {
		Piece = piece,
		From = Vector2.new((index - 1) * step, 0) + piece.At,
		Launch = Vector2.new(out + between(random, -1, 1) * Flight.SCATTER, -up),
		Spin = between(random, -1, 1) * Flight.SPIN * (0.6 + 1.4 * light),
		Grow = if isNear(order) then Flight.NEAR else Flight.AWAY,
		Life = Timing.FLIGHT * between(random, 0.7, 1),
	}
end

-- The pieces a plate flies apart into, over the bar (a Frame its size). They come up as the plate goes, from exactly where
-- they stood in it: the bar's segments are `step` px apart, corner to corner.
function BossArmor.Pieces(state: Types.THudState, step: number): any
	local boss = state.Boss
	local most = 0
	for _, plate in BossArmorArt.Plates do
		most = math.max(most, #plate.Pieces)
	end

	-- Out of the renderer and the layout but for a break: up from the blaze, so they are in place before they show.
	local isFlying = derive(function(): boolean
		return BossArmor.IsPiece(boss, boss.Broken()) and fading(state, boss.BrokeAt(), BossArmor.BREAK_SECONDS) > 0
	end)

	return BossArmor.While(boss, function()
		local pieces = table.create(most)
		for order = 1, most do
			local thrown = derive(function(): TThrow?
				return throwOf(boss.Broken(), order, boss.BrokeAt(), step)
			end)
			-- Seconds it has flown: nil at rest, 0 through the blaze (it is put in its place then, still clear, so it never
			-- shows a frame where the last one ended).
			local age = derive(function(): number?
				local current = thrown()
				if not current then return nil end
				local at = boss.BrokeAt() + Timing.HOLD
				if untrack(state.Now) - at >= current.Life then return nil end
				local t = state.Now() - at
				return if t < current.Life then math.max(t, 0) else nil
			end)

			pieces[order] = create("ImageLabel")({
				Name = "Piece",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = BossArmorArt.IMAGE,
				ImageRectOffset = function()
					local current = thrown()
					return if current then current.Piece.Offset else Vector2.zero
				end,
				ImageRectSize = function()
					local current = thrown()
					return if current then current.Piece.Rect else Vector2.one
				end,
				ZIndex = if isNear(order) then 10 else 9,
				ImageTransparency = function()
					local current, t = thrown(), age()
					if not current or not t or t == 0 then return 1 end
					local fade = math.clamp((t / current.Life - Flight.FADE_FROM) / (1 - Flight.FADE_FROM), 0, 1)
					return fade * fade
				end,
				Size = function()
					local current, t = thrown(), age()
					if not current then return UDim2.new() end
					local scale = 1 + current.Grow * Motion.Out((t or 0) / current.Life)
					local size = current.Piece.Rect / BossArmorArt.SCALE * scale
					return UDim2.fromOffset(math.round(size.X), math.round(size.Y))
				end,
				Rotation = function()
					local current, t = thrown(), age()
					return if current and t then current.Spin * t else 0
				end,
				-- Under linear drag: the launch carried out and spent, and gravity's fall.
				Position = function()
					local current = thrown()
					if not current then return UDim2.new() end
					local t = age() or 0
					local carry = (1 - math.exp(-DRAG * t)) / DRAG
					local x = current.From.X + current.Launch.X * carry
					local y = current.From.Y + Flight.FALL * t + (current.Launch.Y - Flight.FALL) * carry
					return UDim2.fromOffset(math.round(x), math.round(y))
				end,
			})
		end

		return create("Frame")({
			Name = "ArmorPieces",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 9,
			Visible = isFlying,
			pieces,
		})
	end)
end

-- What the bar's chips are while such a boss is up: bits of crystal in the colour of what was hit (BarJuice.Chips).
BossArmor.CHIPS = table.freeze({ Image = BossArmorArt.IMAGE, Cells = BossArmorArt.Splinters })

return BossArmor
