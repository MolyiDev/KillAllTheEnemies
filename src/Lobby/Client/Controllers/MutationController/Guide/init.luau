--!nonstrict
-- GOOBER's first brew (PotionsCore.FIRST): the first time a player who has never brewed opens the lab he hands over the
-- shards one potion takes, has them press the real cards and buttons one at a time (the only ones that answer), brew it
-- and equip it, and goes into the ?, where he is found again. It can be skipped from the first press on. init.luau owns
-- the lab: it tells this what was pressed and answered, and does what it asks for (THost).
--
-- `At` holds every moment in seconds since it began; one that waits on a press or an answer is math.huge until then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local Brew = require(script.Parent.Brew)
local Mutate = require(script.Parent.Mutate)
local Parts = require(script.Parent.Parts)
local Picks = require(script.Parent.Picks)
local Potions = require(script.Parent.Potions)
local Screen = require(script.Parent.Screen)
local Trail = require(script.Parent.Trail)
local Types = require(script.Parent.Types)
local Gift = require(script.Gift)
local Goober = require(script.Goober)
local Stage = require(script.Stage)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local CYAN = Color3.fromRGB(92, 222, 255)
local NIGHT = Color3.fromRGB(8, 5, 20)

local RECIPE = DataCore.Potions.ById[PotionsCore.FIRST.Recipe]
local RARITY = PotionsCore.RARITY_NAMES[PotionsCore.FIRST.Rarity]
local ACCENT = Parts.Rarity(PotionsCore.FIRST.Rarity).Accent
local WHITE_TWIN = (EIcons :: any)[`{RECIPE.Icon}Silhouette`]

local Tune = table.freeze({
	-- The gift, from the opening: he falls in, his screen comes on, his two lines, the breath he takes and the throw.
	FALL = 0.75,
	POWER = 0.98,
	HELLO = 1.2,
	ON_ME = 2.35,
	SWELL = 3.4,
	SPIT = 3.85,
	SEAT = 6.15,
	MOVE = 0.42,
	-- From his seat to the first ask; with no gift to give (his shards had already), from the opening.
	ASK_FIRST = 0.45,
	ASK_BACK = 1.5,
	-- From a press to the next ask, and from an ask to the button lit.
	ASK_NEXT = 0.45,
	LIT = 0.12,
	-- From BREW landing to the potion leaving its card, and from it home to EQUIP and to the ask.
	LEAVE = 0.16,
	EQUIP_UP = 0.02,
	ASK_EQUIP = 0.45,
	-- From EQUIP pressed to the potion in the air, and there.
	THROW = 0.12,
	FLIGHT = 0.62,
	-- After it: his two last lines (the last is 2.8 s of voice: he stays until it is said, and half a second more), and
	-- his way into the ?.
	PERFECT = 0.25,
	MORE = 1.75,
	TO_HELP = 3.6,
	HUSH = 0.2,
	OVER = 1.3,
	-- A button lit and not pressed is louder after this long; one nowhere on the screen, or a brew never answered, this
	-- long, and the player is let go.
	LOUDER = 4,
	LOST = 8,
	UNANSWERED = 10,
	LOOK_EVERY = 0.1,
	-- A burst's pieces are let go after this.
	BURST_SECONDS = 1.4,
	-- The climb's knocks: each step's place is Brew's.
	STEP_SECONDS = 0.3,
})

local BIG: Goober.TPlace = table.freeze({
	At = Vector2.new(560, 400),
	Size = Vector2.new(448, 336),
	Bubble = Vector2.new(1190, 392),
	Room = Vector2.new(730, 176),
})
-- Where EXIT stands, which is away while he teaches.
local SEAT: Goober.TPlace = table.freeze({
	At = Vector2.new(452, 1002),
	Size = Vector2.new(128, 96),
	Bubble = Vector2.new(1010, 1002),
	Room = Vector2.new(930, 92),
})
local SKIP_AT = Vector2.new(1560, 1002)
local MOUTH = Vector2.new(0, 55)
local UNLIT = table.freeze({ Color = Palette.White, Alpha = 0 })

-- What the lab does for it.
export type THost = {
	State: Types.TLabState,
	-- The lab's own.
	Gui: ScreenGui,
	-- Puts a pad's selection on `button`.
	Select: (button: GuiObject) -> (),
	Stir: (seconds: number) -> (),
	-- The server is asked for the gift, and told it is over.
	Take: () -> (),
	Done: () -> (),
	TurnTab: (tab: number) -> (),
	-- The potion brewed is drawn in its slot (the server has been asked).
	Slot: (potionId: number) -> (),
}

export type TGuide = {
	-- Whether a press of the lab's (an action's name, and what it was on) is the one asked for now.
	Allows: (press: string, on: any) -> boolean,
	-- The press asked for went through.
	Pressed: (press: string, on: any) -> (),
	-- The brew's answer: the potion made and its beats; nil when it was refused.
	Answered: (potion: Types.TPotion?, times: Brew.TTimes?) -> (),
	-- Takes the gift's shards still in the air out of what the server says is held (`energy`) and met (`known`), so each
	-- card opens as its first one lands; `isGiven`: whether the gift is in there.
	Hold: (energy: { [number]: number }, known: { [number]: boolean }, isGiven: boolean) -> (),
	-- Whether the potion is still on its way to its slot, whatever the server says is in it.
	IsHoldingSlot: () -> boolean,
	-- False once he is on his way out: a brew answered then lands as any other.
	IsTeaching: () -> boolean,
	Skip: () -> (),
	-- One frame. False once it is over, for its owner to destroy it.
	Step: () -> boolean,
	Destroy: () -> (),
}

local Guide = {}

-- Fetched before he comes: the white twin his reveal strikes, drawn nowhere else.
function Guide.Warm()
	Reveal.Warm({ RECIPE.Icon, WHITE_TWIN })
end

-- 1 at `at`, falling to 0 over `seconds`; 0 before it.
local function struck(t: number, at: number, seconds: number): number
	return if t < at then 0 else 1 - math.clamp((t - at) / seconds, 0, 1)
end

local GOLD = '<font color="#FFC13B">'
local SAYS = table.freeze({
	Hello = Translate.Mark("First potion, Commander?"),
	OnMe = Translate.Mark(`The shards are {GOLD}on me</font>!`),
	PickOne = Translate.Mark(`Pick a {GOLD}shard</font>. Each has its own power!`),
	PickTwo = Translate.Mark(`Now {GOLD}another</font>. Two make a potion!`),
	Brew = Translate.Mark(`Ooh, I like that mix. {GOLD}Brew it</font>!`),
	Back = Translate.Mark("Stand back!"),
	Equip = Translate.Mark(`It does nothing in the bag. {GOLD}Equip it</font>!`),
	Next = Translate.Mark(`It kicks in {GOLD}next match</font>!`),
	More = Translate.Mark(`{GOLD}Monsters</font> drop more shards. Go get them!`),
})

-- `hasGift`: whether he has the shards still to give.
function Guide.New(host: THost, hasGift: boolean): TGuide
	local state = host.State
	local start = UiClock.Now()
	local function since(): number
		return state.Now() - start
	end
	local function clock(): number
		return UiClock.Now() - start
	end

	local stage = Stage.New(host.Gui, state.Scale)
	local gifts = if hasGift then Gift.Plan(RECIPE.Shards, Tune.SPIT) else {}
	local first, second = RECIPE.Shards[1], RECIPE.Shards[2]
	if Parts.Shard(first).Cost < Parts.Shard(second).Cost then
		first, second = second, first
	end
	-- The panel's raised layer on the frames these are drawn in.
	local function raised(point: Vector2): Vector2
		return point - Vector2.new(0, Parts.Lift())
	end

	-- As sources only where the drawing waits on them.
	local At = {
		BrewAt = vide.source(math.huge),
		Land = vide.source(math.huge),
		Slotted = vide.source(math.huge),
		ToHelp = vide.source(math.huge),
		SkipFrom = vide.source(math.huge),
		SkipTo = vide.source(math.huge),
	}
	-- When each pick lands in its slot.
	local pickLandsAt = { math.huge, math.huge }
	local seatAt = if hasGift then Tune.SEAT else math.huge

	-- ---------- What is still to come ----------

	local events: { { At: number, Run: () -> () } } = {}
	local function on(at: number, run: () -> ())
		local index = #events + 1
		while index > 1 and events[index - 1].At > at do
			index -= 1
		end
		table.insert(events, index, { At = at, Run = run })
	end
	local function play(cue: string)
		SoundsCore.PlayUINamed("UI.Welcome", cue)
	end

	-- ---------- What is drawn for a moment ----------

	local passing: { { Until: number, Drop: () -> () } } = {}
	-- What `build` makes, on `parent` until `untilAt`: gone the moment it is over, or its clocks would run to the end.
	local function show(parent: Frame, untilAt: number, build: () -> { Instance })
		local pieces: { Instance } = {}
		local release = vide.root(function()
			pieces = build()
		end)
		for _, piece in pieces do
			piece.Parent = parent
		end
		table.insert(passing, {
			Until = untilAt,
			Drop = function()
				release()
				for _, piece in pieces do
					piece:Destroy()
				end
			end,
		})
	end

	type TBurst = { Center: Vector2, Size: number, Color: Color3, Chips: number, Glow: number, ZIndex: number }
	local function burst(parent: Frame, spec: TBurst)
		local t = clock()
		show(parent, t + Tune.BURST_SECONDS, function()
			return {
				create("Frame")({
					Name = "Burst",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = spec.ZIndex,
					burstPieces.Burst({
						Since = since,
						At = t,
						Center = spec.Center,
						Size = spec.Size,
						Color = spec.Color,
						Chips = spec.Chips,
						HasRing = false,
						Glow = spec.Glow,
						ZIndex = 1,
						Seed = math.floor(spec.Size) + spec.Chips,
					}),
				}),
			}
		end)
	end

	-- ---------- What he hands over ----------

	local wasKnown = state.Discovered()
	local landed: { [number]: number } = { [first] = 0, [second] = 0 }
	local toLand: { [number]: number } = { [first] = 0, [second] = 0 }
	for _, gift in gifts do
		toLand[gift.Id] += 1
	end

	local function land(gift: Gift.TGift, index: number)
		local id = gift.Id
		local now = UiClock.Now()
		local before = state.Energy()[id] or 0
		local cost = Parts.Shard(id).Cost
		landed[id] += 1
		local energy = table.clone(state.Energy())
		energy[id] = before + 1
		local was = state.Stock()[id]
		local isFull = landed[id] == toLand[id]
		local stock = table.clone(state.Stock())
		stock[id] = {
			At = if was then was.At elseif before == 0 then now else nil,
			LastAt = now,
			FullAt = if isFull and before + 1 >= cost then now else nil,
		}
		vide.batch(function()
			state.Energy(energy)
			state.Stock(stock)
		end)
		SoundsCore.PlayUIClimb("UI.Mutation", "Soul", 1 + 0.035 * index)
		if not was then uiSounds.Unlock(if id == first then 0 else 1) end
		if isFull then uiSounds.Play("CountLand", 4) end
	end

	-- ---------- GOOBER ----------

	local swell = function(): number
		if not hasGift then return 0 end
		local t = since()
		if t < Tune.SPIT then
			local grown = 0.17 * Motion.Accelerate(Progress(t, Tune.SWELL, Tune.SPIT - Tune.SWELL))
			return grown + (if grown > 0.02 then 0.012 * math.sin(t * 70) else 0)
		end
		-- Out of breath: squashed by the throw, then himself again.
		local back = Progress(t, Tune.SPIT, 0.42)
		if back < 1 then return -0.13 * math.cos(back * math.pi * 2.5) * (1 - back) ^ 2 end
		return 0.1 * Motion.Bump(Progress(t, seatAt + Tune.MOVE - 0.02, 0.22))
	end
	local turn = function(): number
		local t = since()
		local shaking = if hasGift then Progress(t, Tune.SWELL, Tune.SPIT - Tune.SWELL) else 0
		if shaking > 0 and shaking < 1 then return 5 * shaking * math.sin(t * 62) end
		return -26 * Motion.Bump(Progress(t, At.ToHelp(), Tune.MOVE))
	end

	-- ---------- The buttons he asks for ----------

	local light = Spotlight.New(Stage.SPOTLIGHT_ORDER)
	type TWanted = { Press: string, On: any, Name: string, Color: Color3, Word: string?, Room: number? }
	local wanted: TWanted? = nil
	local litAt: number? = nil
	local askedAt, lookAt = 0, 0
	local isOver = false
	local goober: Goober.TGoober

	local function ask(target: TWanted)
		wanted = target
		litAt = nil
		askedAt = clock()
		lookAt = 0
	end

	local function askShard(shardId: number, word: string)
		ask({
			Press = "PickEnergy",
			On = shardId,
			Name = `Energy{shardId}`,
			Color = Parts.Shard(shardId).Color:Lerp(Palette.White, 0.15),
			Word = word,
		})
	end

	local function look(t: number)
		local target = wanted
		if not target then return end
		if litAt then
			if t - litAt >= Tune.LOUDER then light.SetUrgent(true) end
			return
		end
		if t < lookAt then return end
		lookAt = t + Tune.LOOK_EVERY
		local button = stage.Find(target.Name)
		if not button then return end
		litAt = t
		light.SetUrgent(false)
		light.SetLineFrom(goober.Head)
		light.Focus(
			button,
			target.Color,
			if target.Word then { Word = target.Word, IsAbove = true } else nil,
			target.Room
		)
		if Pad.IsActive() then host.Select(button) end
	end

	-- ---------- Its end ----------

	local overAt = math.huge
	local isLeaving = false
	-- Into the ?, from wherever he is.
	local function goHome(at: number)
		isLeaving = true
		table.clear(events)
		At.SkipTo(math.min(at, At.SkipTo()))
		on(at, function()
			goober.Hush()
		end)
		on(at + Tune.HUSH, function()
			local t = clock()
			At.ToHelp(t)
			local help = raised(Screen.HelpAt(Screen.PadShift()))
			goober.MoveTo({ At = help, Size = Vector2.new(32, 24), Bubble = SEAT.Bubble, Room = SEAT.Room }, Tune.MOVE)
			play("Hop")
			state.HelpAt(start + t + Tune.MOVE - 0.02)
			on(t + Tune.MOVE, function()
				goober.Leave()
				burst(
					stage.Over,
					{ Center = help, Size = 130, Color = Palette.Green, Chips = 20, Glow = 0.8, ZIndex = 61 }
				)
				uiSounds.Unlock()
			end)
			overAt = t + Tune.MOVE + Tune.OVER
		end)
	end

	local function letGo()
		wanted = nil
		light.Clear()
		goHome(clock())
	end

	-- ---------- The drawing ----------

	local release = vide.root(function()
		goober = Goober.New({
			Since = since,
			Place = if hasGift then BIG else SEAT,
			FallAt = Tune.FALL,
			PowerAt = Tune.POWER,
			Swell = swell,
			Turn = turn,
		})
		goober.Root.Parent = stage.Over

		-- The room goes down for him, and round the slots and the bottle while it brews.
		local dark = derive(function(): number
			if not hasGift then return 0 end
			local t = since()
			local down = Motion.Out(Progress(t, Tune.FALL, 0.3))
			local thrown = Motion.Out(Progress(t, Tune.SPIT + 0.3, 0.4))
			return 0.62 * down * (1 - 0.75 * thrown) * (1 - Progress(t, seatAt, 0.3))
		end)
		local hush = derive(function(): number
			local t = since()
			local down = Motion.Out(Progress(t, At.BrewAt() + 0.05, 0.45))
			-- Up again as the potion lands, or as he leaves with no answer.
			return 0.66 * down * (1 - Progress(t, At.Land(), 0.12)) * (1 - Progress(t, At.ToHelp(), 0.3))
		end)
		-- Each step of the climb lights it in its rarity, and the landing in the potion's.
		local wash = derive(function()
			local color, alpha = Palette.White, 0
			local now = state.Now()
			local times = Brew.Times(state)
			if times and now >= times.RevealAt and now < times.LandAt then
				local step = Brew.StepAt(times, now)
				color = Parts.Rarity(step).Accent
				alpha = (0.045 + 0.045 * step) * struck(now, Brew.StepMoment(times, step), Tune.STEP_SECONDS)
			end
			local t = since()
			if t >= At.Land() then
				color = Palette.White:Lerp(ACCENT, math.clamp((t - At.Land()) / 0.18, 0, 1))
				alpha = 0.62 * struck(t, At.Land(), 0.5) ^ 2
			end
			if t >= At.Slotted() then
				color = ACCENT
				alpha = 0.16 * struck(t, At.Slotted(), 0.35) ^ 2
			end
			return if alpha > 0 then { Color = color, Alpha = alpha } else UNLIT
		end)
		local function cover(name: string, z: number, color: any, alpha: () -> number): Frame
			return create("Frame")({
				Name = name,
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(4, 4),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return 1 - alpha()
				end,
				Visible = function()
					return alpha() > 0
				end,
				ZIndex = z,
			})
		end
		cover("Dark", 1, NIGHT, dark).Parent = stage.Under
		create("Frame")({
			Name = "Hush",
			Position = function()
				local row = Mutate.TopRow()
				return UDim2.fromOffset(row.Min.X - 16, row.Min.Y - 20 - Parts.Lift())
			end,
			Size = function()
				local row = Mutate.TopRow()
				return UDim2.fromOffset(row.Width + 32, row.Height + 40)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return hush() > 0.01
			end,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({
				Color = NIGHT,
				Thickness = 2400,
				LineJoinMode = Enum.LineJoinMode.Miter,
				Transparency = function()
					return 1 - hush()
				end,
			}),
		}).Parent =
			stage.Under
		cover("Wash", 20, function()
			return wash().Color
		end, function()
			return wash().Alpha
		end).Parent =
			stage.Under

		local hand = Hand.React("Operate")
		local skipUp = derive(function(): number
			local t = since()
			return Progress(t, At.SkipFrom(), 0.25) * (1 - Progress(t, At.SkipTo(), 0.2))
		end)
		Components.Button({
			Name = "Skip",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(SKIP_AT.X, SKIP_AT.Y),
			Size = UDim2.fromOffset(130, 60),
			BackgroundTransparency = 1,
			ZIndex = 60,
			Visible = derive(function(): boolean
				return skipUp() > 0
			end),
			Activated = function()
				if skipUp() < 1 or isOver then return end
				hand.Commit()
				host.Done()
				letGo()
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return skipUp() * hand.Scale()
				end,
			}),
			Components.DarkPlate({ Brackets = hand.Rise }, {
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				Lettered.Words({
					AnchorPoint = CENTRE,
					Position = UDim2.fromScale(0.5, 0.5),
					Text = "SKIP",
					Size = 26,
					MaxWidth = 110,
					Color = Palette.Lavender,
					ZIndex = 4,
				}),
			}),
			-- B does it on a pad.
			Components.PadGlyph(function(): Enum.KeyCode?
				return if Pad.IsActive() then Enum.KeyCode.ButtonB else nil
			end, 36, { AnchorPoint = CENTRE, Position = UDim2.fromScale(1, 0), ZIndex = 8 }),
		}).Parent =
			stage.Over
	end)

	local function showGift(gift: Gift.TGift)
		show(stage.Under, gift.LandAt + Trail.TAIL_SECONDS, function()
			return Gift.Build(gift, since, BIG.At + MOUTH, function(): Vector2
				return raised(Mutate.CardAt(gift.Id))
			end)
		end)
	end

	-- The potion out of its card, named in the middle of the screen, and back.
	local function showReveal(leaveAt: number, endAt: number)
		local lines = {}
		for index, text in Parts.EffectLines(RECIPE, PotionsCore.FIRST.Rarity) do
			lines[index] = { Text = string.upper(text), Color = Palette.White }
		end
		local flask = function(): Vector2
			return raised(Mutate.FlaskAt())
		end
		show(stage.Over, endAt, function()
			return {
				create("Frame")({
					Name = "Prize",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 65,
					Reveal.Build({
						Clock = since,
						OpenedAt = start,
						LeaveAt = leaveAt,
						Rarity = RARITY,
						Picture = RECIPE.Icon,
						White = WHITE_TWIN,
						Caption = Translate.Mark("YOUR FIRST POTION"),
						Name = Translate.T(string.upper(RECIPE.Name)),
						Lines = lines,
						From = flask,
						To = flask,
						FromScale = 0.42,
						ToScale = 0.42,
						Middle = function(): Vector2
							return Vector2.new(960, 440)
						end,
						Size = 470,
						CaptionY = -292,
						CaptionSize = 46,
						NameY = 290,
						NameSize = 92,
						LineY = 384,
						LineSize = 42,
						LineGap = 56,
						MaxWidth = 1300,
						Dark = "Room",
						DarkAlpha = 0.92,
					}),
				}),
			}
		end)
	end

	-- The potion from its card into its slot on the POTIONS page.
	local function showThrow(thrownAt: number)
		local from, to = raised(Mutate.FlaskAt()), raised(Potions.SlotAt(1))
		local function share(t: number): number
			return math.clamp((t - thrownAt) / Tune.FLIGHT, 0, 1)
		end
		show(stage.Under, thrownAt + Tune.FLIGHT + Trail.TAIL_SECONDS, function()
			return Trail.Build({
				Since = since,
				Picture = RECIPE.Icon,
				Color = ACCENT,
				At = function(t: number): Vector2?
					if t < thrownAt or t >= thrownAt + Tune.FLIGHT then return nil end
					local over = to + Vector2.new(150, -260)
					return Motion.Curve(from, from + Vector2.new(60, -300), over, to, share(t) ^ 1.7)
				end,
				Size = function(t: number): number
					local k = share(t)
					return 171 + 60 * math.sin(math.pi * k) - 87 * k
				end,
				Turn = function(t: number): number
					return -360 * Motion.Out(share(t))
				end,
				ZIndex = 10,
			})
		end)
	end

	-- The lab trembles harder as the bottle fills, kicks at each step, and jumps as things land.
	local function jolt(t: number): Vector2
		local strength = 7 * struck(t, Tune.SPIT, 0.3)
		if not hasGift then strength = 0 end
		strength += 5 * struck(t, pickLandsAt[1], 0.2) + 5 * struck(t, pickLandsAt[2], 0.2)
		strength += 17 * struck(t, At.Land(), 0.42) + 6 * struck(t, At.Slotted(), 0.25)
		local now = start + t
		local times = Brew.Times(state)
		if times and now < times.LandAt then
			if now < times.RevealAt then
				strength += 5 * Motion.Accelerate(Progress(now, times.BrewAt + 0.3, Brew.WINDUP - 0.3))
			else
				local step = Brew.StepAt(times, now)
				strength += (2 + 1.6 * step) * struck(now, Brew.StepMoment(times, step), 0.18)
			end
		end
		if strength < 0.3 then return Vector2.zero end
		return Vector2.new(math.round(math.sin(t * 91) * strength), math.round(math.cos(t * 77) * strength))
	end

	-- ---------- The first part, on its own time ----------

	local function askFirst(at: number)
		At.SkipFrom(at - 0.15)
		on(at, function()
			goober.Say({ Text = SAYS.PickOne, Mood = "Glad" })
		end)
		on(at + Tune.LIT, function()
			askShard(first, Translate.Mark("PICK THIS SHARD"))
		end)
	end

	vide.batch(function()
		state.Picks({})
		state.Stock({})
		state.ExitAway(1)
		state.HelpAt(math.huge)
		state.EquipAt(math.huge)
	end)
	on(Tune.FALL + 0.2, function()
		play("Arrive")
	end)
	on(Tune.POWER + 0.1, function()
		goober.Feel("Surprised", "Bang")
	end)
	if hasGift then
		host.Take()
		on(Tune.HELLO, function()
			goober.Say({ Text = SAYS.Hello, Mood = "Glad", Size = 46, Y = -32 })
		end)
		on(Tune.ON_ME, function()
			goober.Say({ Text = SAYS.OnMe, Mood = "Wink", Size = 46, Y = 32, IsAdded = true })
		end)
		for index, gift in gifts do
			on(Tune.HELLO + 0.1 + 0.07 * index, function()
				showGift(gift)
			end)
			on(gift.LandAt, function()
				land(gift, index)
			end)
		end
		on(Tune.SPIT, function()
			goober.Feel("Wow")
			play("SpitOut1")
			play("SpitOut3")
			uiSounds.Play("Throw")
			burst(
				stage.Under,
				{ Center = BIG.At + MOUTH, Size = 420, Color = CYAN, Chips = 30, Glow = 0.7, ZIndex = 12 }
			)
		end)
		on(Tune.SPIT + 1.1, function()
			goober.Feel("Glad", "Star")
		end)
		on(Tune.SEAT - 0.1, function()
			goober.Hush()
		end)
		on(Tune.SEAT, function()
			play("Hop")
			goober.MoveTo(SEAT, Tune.MOVE)
		end)
		askFirst(Tune.SEAT + Tune.ASK_FIRST)
	else
		askFirst(Tune.ASK_BACK)
	end

	-- ---------- What it answers ----------

	local guide = {}

	function guide.Allows(press: string, target: any): boolean
		local current = wanted
		return current ~= nil and litAt ~= nil and current.Press == press and current.On == target
	end

	-- Pick `order` lands in its slot a flight after its press at `t`.
	local function landPick(order: number, shardId: number, t: number)
		pickLandsAt[order] = t + Picks.FLIGHT
		on(pickLandsAt[order], function()
			local color = Parts.Shard(shardId).Color
			burst(stage.Under, {
				Center = raised(Mutate.SlotAt(order)),
				Size = 190,
				Color = color,
				Chips = 18,
				Glow = 0.75,
				ZIndex = 8,
			})
		end)
	end

	function guide.Pressed(press: string, target: any)
		if not guide.Allows(press, target) then return end
		local t = clock()
		wanted = nil
		light.Press()
		if press == "PickEnergy" and target == first then
			landPick(1, first, t)
			on(t + Tune.ASK_NEXT, function()
				goober.Say({ Text = SAYS.PickTwo, Mood = "Determined" })
			end)
			on(t + Tune.ASK_NEXT + Tune.LIT, function()
				askShard(second, Translate.Mark("NOW THIS ONE"))
			end)
		elseif press == "PickEnergy" then
			landPick(2, second, t)
			on(t + Tune.ASK_NEXT, function()
				goober.Say({ Text = SAYS.Brew, Mood = "Wow", Sign = "Star" })
			end)
			on(t + Tune.ASK_NEXT + Tune.LIT, function()
				ask({ Press = "Brew", Name = "Brew", Color = Palette.Green })
			end)
		elseif press == "Brew" then
			At.BrewAt(t)
			At.SkipTo(t)
			light.Clear()
			on(t + 0.2, function()
				goober.Say({ Text = SAYS.Back, Mood = "Surprised", Sign = "Bang", Size = 50 })
			end)
			on(t + Tune.UNANSWERED, letGo)
		else
			local thrownAt = t + Tune.THROW
			local slottedAt = thrownAt + Tune.FLIGHT
			light.Clear()
			goober.Hush()
			At.Slotted(slottedAt)
			showThrow(thrownAt)
			on(thrownAt, function()
				state.IsOut(true)
				host.TurnTab(2)
				uiSounds.Play("Throw")
			end)
			on(slottedAt, function()
				local shown = state.Shown()
				if shown then host.Slot(shown.Id) end
				uiSounds.Play("PotionIn", 2)
				uiSounds.Play("Stamp")
				uiSounds.Play("Bought", -5)
				burst(stage.Under, {
					Center = raised(Potions.SlotAt(1)),
					Size = 260,
					Color = ACCENT,
					Chips = 30,
					Glow = 0.95,
					ZIndex = 12,
				})
				burst(stage.Under, {
					Center = raised(Potions.SlotAt(1)) + Vector2.new(137, 0),
					Size = 330,
					Color = Palette.Green,
					Chips = 18,
					Glow = 0.4,
					ZIndex = 9,
				})
				host.Done()
			end)
			on(slottedAt + Tune.PERFECT, function()
				state.IsOut(false)
				goober.Say({ Text = SAYS.Next, Mood = "Glad", Sign = "Check" })
				-- What is left is his goodbye.
				At.SkipTo(math.huge)
				At.SkipFrom(clock())
			end)
			on(slottedAt + Tune.PERFECT + Tune.MORE, function()
				goober.Say({ Text = SAYS.More, Mood = "Wink" })
			end)
			on(slottedAt + Tune.PERFECT + Tune.MORE + Tune.TO_HELP - Tune.HUSH, function()
				goHome(clock())
			end)
		end
	end

	function guide.Answered(potion: Types.TPotion?, times: Brew.TTimes?)
		if At.BrewAt() == math.huge or isLeaving or isOver then return end
		-- The wait for an answer is over.
		for index = #events, 1, -1 do
			if events[index].Run == letGo then table.remove(events, index) end
		end
		if not potion or not times then
			letGo()
			return
		end

		local landAt = times.LandAt - start
		local leaveAt = landAt + Tune.LEAVE
		local reveal = Reveal.Times(leaveAt, RARITY)
		At.Land(landAt)
		showReveal(leaveAt, reveal.EndAt)
		-- Each step of the climb throws more off the bottle than the one before.
		for step = 1, times.Rarity - 1 do
			on(Brew.StepMoment(times, step) - start, function()
				local color = Parts.Rarity(step).Accent
				local at = raised(Mutate.FlaskAt())
				burst(stage.Under, {
					Center = at,
					Size = 75 + 55 * step,
					Color = color,
					Chips = 3 + 5 * step,
					Glow = 0.2 + 0.15 * step,
					ZIndex = 8,
				})
			end)
		end
		on(landAt, function()
			goober.Hush()
			burst(
				stage.Under,
				{ Center = raised(Mutate.FlaskAt()), Size = 330, Color = ACCENT, Chips = 34, Glow = 0.95, ZIndex = 8 }
			)
			uiSounds.Reveal(RARITY)
		end)
		on(leaveAt, function()
			state.IsOut(true)
			uiSounds.Play("Throw")
		end)
		-- Spent: the slots are let go behind the reveal, or the lab says NOT ENOUGH at the best moment.
		on(leaveAt + 0.06, function()
			state.Picks({})
		end)
		on(reveal.ArriveAt, function()
			uiSounds.Reward(RARITY)
			goober.Feel("Wow", "Star")
		end)
		on(reveal.EndAt, function()
			state.IsOut(false)
			uiSounds.Play("PotionIn")
			burst(
				stage.Under,
				{ Center = raised(Mutate.FlaskAt()), Size = 200, Color = ACCENT, Chips = 14, Glow = 0.6, ZIndex = 8 }
			)
		end)
		local upAt = reveal.EndAt + Tune.EQUIP_UP
		on(upAt, function()
			state.EquipAt(start + upAt)
		end)
		on(upAt + 0.15, function()
			uiSounds.Play("Stamp")
		end)
		on(upAt + Tune.ASK_EQUIP - 0.25, function()
			goober.Say({ Text = SAYS.Equip, Mood = "Determined" })
		end)
		on(upAt + Tune.ASK_EQUIP, function()
			-- How long the potion lasts is written 11 px over it.
			ask({ Press = "EquipShown", Name = "Equip", Color = Palette.Green, Room = 9 })
		end)
	end

	function guide.Hold(energy: { [number]: number }, known: { [number]: boolean }, isGiven: boolean)
		for shardId, count in toLand do
			if count == 0 then continue end
			local left = count - landed[shardId]
			local shown = (energy[shardId] or 0) + (if isGiven then -left else landed[shardId])
			energy[shardId] = if shown > 0 then shown else nil
			if landed[shardId] == 0 then known[shardId] = wasKnown[shardId] end
		end
	end

	function guide.IsHoldingSlot(): boolean
		return At.Slotted() < math.huge and clock() < At.Slotted()
	end

	function guide.IsTeaching(): boolean
		return not isLeaving
	end

	function guide.Skip()
		if isOver or clock() < At.SkipFrom() or clock() >= At.SkipTo() then return end
		host.Done()
		letGo()
	end

	function guide.Step(): boolean
		if isOver then return false end
		host.Stir(0.5)
		local t = clock()
		-- Taken first: what it runs may ask for more, or drop the rest.
		while events[1] and events[1].At <= t do
			table.remove(events, 1).Run()
		end
		look(t)
		if wanted and not litAt and t - askedAt >= Tune.LOST then
			warn(`[MutationController.Guide] {(wanted :: TWanted).Name} is nowhere: let go`)
			letGo()
		end
		goober.Step(t)
		for index = #passing, 1, -1 do
			if t < passing[index].Until then continue end
			table.remove(passing, index).Drop()
		end
		local shift = jolt(t)
		if state.Jolt() ~= shift then state.Jolt(shift) end
		local toHelp = At.ToHelp()
		local away = math.clamp(1 - Motion.OutBack(Progress(t, toHelp + Tune.MOVE + 0.12, 0.34)), -0.2, 1)
		if state.ExitAway() ~= away then state.ExitAway(away) end
		if t < overAt then return true end

		state.ExitAway(0)
		return false
	end

	function guide.Destroy()
		if isOver then return end
		isOver = true
		wanted = nil
		speak.Hush()
		light.Destroy()
		for _, shown in passing do
			shown.Drop()
		end
		table.clear(passing)
		release()
		stage.Destroy()
		vide.batch(function()
			state.Stock({})
			state.IsOut(false)
			state.Jolt(Vector2.zero)
		end)
	end

	return guide :: any
end

return Guide
