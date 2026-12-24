--!nonstrict
-- The moment of an achievement finished since the last look: the room goes dark, its medal comes off the wall to the
-- middle of the screen still a blank, its colour rises to the rim while it shakes harder and harder, it draws in and is
-- struck. It bursts out lit, rays turn behind it, one ring and square chips fly off it; its name falls into place, what
-- it took and its prizes (which fly to the counters from here). One that gives a title has a second beat: the name goes
-- white, swells and is struck into the title as it is worn over a head. Then it goes home and lands on the wall lit. The
-- rarer it is, the more it throws, the harder the page shakes and the longer it stays; one of the hardest pulls light in
-- from all over the room before it is struck. A press anywhere sends it home at once (Play).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Twinkle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Twinkle)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Layout = Parts.Stage
local Beat = Parts.Beat
local LIST = AchievementsCore.LIST

local Look = table.freeze({
	-- How dark the room goes: the rest of the screen is there and no longer read.
	VEIL = 0.86,
	VEIL_INK = Color3.fromRGB(10, 6, 24),
	VEIL_IN = 0.36,
	-- The shake as it fills: its reach in px at the end, and how fast it goes side to side.
	TREMBLE = 5,
	TREMBLE_RATE = 46,
	-- It draws in to this before the strike.
	DRAWN = 0.86,
	-- The light gathering into it as it fills: a ring from GATHER px out, closing.
	GATHER = 120,
	RAYS = 0.42,
	RAYS_TURN = 9,
	GLOW = 0.5,
	-- A chip: its size, its speed out, the drag that stops it, its fall and its life.
	CHIP_MIN = 11,
	CHIP_MAX = 30,
	CHIP_SPEED = 2300,
	CHIP_DRAG = 4.2,
	CHIP_FALL = 190,
	CHIP_SPIN = 260,
	CHIP_LIFE = 1.25,
	-- The sparkles round its rim while it stays: when each comes after the strike, how long it lasts and its arm in px.
	SPARKLES = table.freeze({
		table.freeze({ 0.5, -0.82, -0.6, 58 }),
		table.freeze({ 0.85, 0.9, -0.42, 70 }),
		table.freeze({ 1.2, 0.62, 0.78, 50 }),
		table.freeze({ 1.5, -0.95, 0.32, 62 }),
	}),
	SPARKLE = 0.42,
	NAME_FROM = 1.8,
	-- The whole room is lit by the strike, this far toward its colour and gone this soon.
	ROOM_LIT = 0.42,
	ROOM_SECONDS = 0.3,
	-- The light pulled into one of the hardest as it fills: how many pieces, how far out they start, how long each takes
	-- and how much it bows aside on the way (a share of it). The room behind warms to its colour meanwhile by CHARGED.
	PULLED = 64,
	PULLED_FROM = 640,
	PULLED_SECONDS = 0.62,
	PULLED_BOW = 0.34,
	CHARGED = 0.16,
	-- Its tremble, harder than the others'.
	HARDEST_TREMBLE = 11,
	-- The name struck into its title: how far it swells first, what the title comes down from, the page's jolt in px, the
	-- bar of light's length and height, and the chips off the word.
	FORGE_SWELL = 0.1,
	FORGE_FROM = 1.5,
	FORGE_JOLT = 9,
	FORGE_BAR = Vector2.new(1700, 10),
	FORGE_CHIPS = 30,
	FORGE_CHIP_SPEED = 1150,
	-- A title comes out at least this wide, grown by up to FORGE_GROWN: a short one was smaller than the name it was
	-- struck out of. What stands over and under it makes room: the tag up, the title's own middle and the rest down.
	FORGE_WIDE = 660,
	FORGE_GROWN = 1.5,
	FORGE_UP = 14,
	FORGE_DOWN = 46,
	FORGE_REST = 76,
})

local Stage = {}

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 8,
		props,
	})
end

-- One square chip thrown off the rim as it is struck. `index` gives it its own way, speed and size.
local function chip(sinceStrike: () -> number?, count: () -> number, accent: () -> Color3, index: number): Frame
	-- Nil before it flies and once it is gone, so nothing of it follows the clock then.
	local jitter = ((index * 73) % 100) / 100
	local life = Look.CHIP_LIFE * (0.7 + 0.3 * jitter)
	local size = math.round(Look.CHIP_MIN + (Look.CHIP_MAX - Look.CHIP_MIN) * (((index * 37) % 100) / 100))
	local speed = Look.CHIP_SPEED * (0.55 + 0.45 * (((index * 59) % 100) / 100))
	local age = derive(function(): number?
		local t = sinceStrike()
		if not t or t >= life or index > count() then return nil end
		return t
	end)

	return create("Frame")({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = function()
			return accent():Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.3)
		end,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = function()
			return age() ~= nil
		end,
		Position = function()
			local t = age() or 0
			local angle = (index + 0.5 * jitter) / count() * math.pi * 2
			local out = Layout.SIZE * 0.53 + speed / Look.CHIP_DRAG * (1 - math.exp(-Look.CHIP_DRAG * t))
			return UDim2.fromOffset(
				math.round(Layout.MEDAL.X + math.cos(angle) * out),
				math.round(Layout.MEDAL.Y + math.sin(angle) * out + Look.CHIP_FALL * t * t)
			)
		end,
		Rotation = function()
			return (age() or 0) * Look.CHIP_SPIN * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			local t = (age() or 0) / life
			return math.clamp((t - 0.45) / 0.55, 0, 1) ^ 1.5
		end,
	})
end

-- One piece of light pulled into a hardest one's medal while its colour rises: from all round, on a bowed way, faster
-- and faster, the later the closer together. `charging` is how long it has been filling.
local function pulled(charging: () -> number, accent: () -> Color3, index: number): Frame
	local jitter = ((index * 61) % 100) / 100
	local startAt = (Beat.HARDEST_CHARGE - Look.PULLED_SECONDS) * (1 - (1 - (index - 1) / Look.PULLED) ^ 1.5)
	local size = math.round(Look.CHIP_MIN + (Look.CHIP_MAX - Look.CHIP_MIN) * 0.7 * jitter)
	-- The golden angle: no two that follow each other come from the same side.
	local angle = index * 2.39996
	local out = Vector2.new(math.cos(angle), math.sin(angle))
	local from = out * Look.PULLED_FROM * (0.75 + 0.5 * jitter)
	local aside = Vector2.new(-out.Y, out.X) * Look.PULLED_FROM * Look.PULLED_BOW * (if index % 5 < 2 then -1 else 1)
	local way = derive(function(): number
		return Progress(charging(), startAt, Look.PULLED_SECONDS)
	end)

	return create("Frame")({
		Name = "Pulled",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = function()
			local side = math.round(size * (1 - 0.5 * way()))
			return UDim2.fromOffset(side, side)
		end,
		BackgroundColor3 = function()
			return accent():Lerp(Palette.White, 0.25 + 0.6 * way())
		end,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = function()
			return way() > 0 and way() < 1
		end,
		Position = function()
			local t = way() ^ 2.2
			local at = from * (1 - t) + aside * (2 * t * (1 - t))
			return UDim2.fromOffset(math.round(Layout.MEDAL.X + at.X), math.round(Layout.MEDAL.Y + at.Y))
		end,
		Rotation = function()
			return 240 * way() * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			return 1 - math.clamp(way() / 0.25, 0, 1)
		end,
	})
end

-- One square chip thrown off the word as it is struck into the title, from its own place along it (`wide` px).
local function wordChip(forged: () -> number, wide: () -> number, color: Color3, index: number): Frame
	local jitter = ((index * 73) % 100) / 100
	local life = Look.CHIP_LIFE * (0.6 + 0.35 * jitter)
	local size = math.round(Look.CHIP_MIN + (Look.CHIP_MAX - Look.CHIP_MIN) * 0.8 * (((index * 37) % 100) / 100))
	local along = (index - 0.5) / Look.FORGE_CHIPS - 0.5
	local up = if index % 2 == 0 then -1 else 1
	local speed = Look.FORGE_CHIP_SPEED * (0.5 + 0.5 * (((index * 59) % 100) / 100))
	-- Out from the word's middle and off its top or foot.
	local way = Vector2.new(along * 2.2, up * (0.55 + 0.45 * jitter)).Unit
	-- Nil before it flies and once it is gone, as a rim's chip.
	local age = derive(function(): number?
		local t = forged()
		return if t >= 0 and t < life then t else nil
	end)

	return create("Frame")({
		Name = "WordChip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color:Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.2),
		BorderSizePixel = 0,
		ZIndex = 7,
		Visible = function()
			return age() ~= nil
		end,
		Position = function()
			local t = age() or 0
			local out = speed / Look.CHIP_DRAG * (1 - math.exp(-Look.CHIP_DRAG * t))
			return UDim2.fromOffset(
				math.round(Layout.MEDAL.X + along * wide() + way.X * out),
				math.round(Layout.NAME_Y + Look.FORGE_DOWN + up * 34 + way.Y * out + Look.CHIP_FALL * t * t)
			)
		end,
		Rotation = function()
			return (age() or 0) * Look.CHIP_SPIN * up
		end,
		BackgroundTransparency = function()
			return math.clamp(((age() or 0) / life - 0.45) / 0.55, 0, 1) ^ 1.5
		end,
	})
end

local function sprite(cell: { Offset: Vector2, Size: Vector2 }, props: { [any]: any }): ImageLabel
	return create("ImageLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
		BackgroundTransparency = 1,
		Image = Icons.SHOWCASE,
		ImageRectOffset = cell.Offset,
		ImageRectSize = cell.Size,
		props,
	})
end

-- Everything on the stage, laid over the whole page (his 1920 x 1080) while `state.Replay` has a staged finish to show.
function Stage.Build(state: Types.TAchievementsState, actions: Types.TAchievementsActions): { any }
	-- The staged ones' first and last moments.
	local span = derive(function(): { From: number, To: number }?
		local replay = state.Replay()
		if not replay then return nil end
		local from, to = math.huge, -math.huge
		for _, finish in replay.Finishes do
			if not finish.IsStaged then continue end
			from = math.min(from, finish.StartAt)
			to = math.max(to, finish.LandAt)
		end
		return if from < to then { From = from, To = to } else nil
	end)
	-- The tab left or the screen shut under it: it fades with the rest of the screen.
	local remaining = derive(function(): number
		if state.LeftAt() <= state.ShownAt() then return 1 end
		return 1 - Progress(state.Now(), state.LeftAt(), ScreenMotion.Timing.OUT)
	end)
	local isUp = derive(function(): boolean
		local its = span()
		if not its or remaining() <= 0 then return false end
		local now = state.Now()
		return now >= its.From and now < its.To
	end)

	local function build(): { Instance }
		-- The one on it now: between two, the last (its medal has just landed).
		local current = derive(function(): Types.TFinish?
			local replay = state.Replay()
			local now = state.Now()
			local found: Types.TFinish? = nil
			for _, finish in if replay then replay.Finishes else {} do
				if finish.IsStaged and (not found or now >= finish.StartAt) then found = finish end
			end
			return found
		end)
		local index = derive(function(): number
			local finish = current()
			return if finish then finish.Index else 1
		end)
		local entry = derive(function(): AchievementsCore.TAchievement
			return LIST[index()]
		end)
		local accent = derive(function(): Color3
			return Parts.AccentOf(index())
		end)
		-- Seconds since it was struck (under 0 before).
		local since = derive(function(): number
			local finish = current()
			return if finish then state.Now() - finish.StrikeAt else -1
		end)
		local isStruck = derive(function(): boolean
			return since() >= 0
		end)
		local function sinceStrike(): number?
			return if isStruck() then since() else nil
		end
		-- 0 to 1 on its way to the middle, and 0 to 1 on its way home.
		local coming = derive(function(): number
			local finish = current()
			return if finish then Progress(state.Now(), finish.StartAt, Beat.FLY) else 0
		end)
		local going = derive(function(): number
			local finish = current()
			return if finish then Progress(state.Now(), finish.LeaveAt, Beat.HOME) else 0
		end)
		local charged = derive(function(): number
			local finish = current()
			return if finish then Progress(state.Now(), finish.StartAt + Beat.FLY, Parts.ChargeOf(finish.Index)) else 0
		end)
		local isHardest = derive(function(): boolean
			return entry().IsHardest
		end)
		-- Seconds since its name was struck into its title (under 0 before), -inf for one that gives none, or that was
		-- sent home first.
		local forged = derive(function(): number
			local finish = current()
			local at = if finish then Parts.ForgeAt(finish) else nil
			return if at then state.Now() - at else -math.huge
		end)
		-- What stands round the medal goes before it does.
		local present = derive(function(): number
			local finish = current()
			return if finish then 1 - Progress(state.Now(), finish.LeaveAt, Beat.WORDS_OUT) else 0
		end)
		-- 0 to 1: a line of words landing `after` the strike over `seconds`.
		local function landed(after: number, seconds: number): () -> number
			return derive(function(): number
				return Progress(since(), after, seconds)
			end)
		end

		local veil = derive(function(): number
			local its = span()
			if not its then return 0 end
			local now = state.Now()
			return Motion.Out(Progress(now, its.From, Look.VEIL_IN))
				* (1 - Progress(now, its.To - Beat.HOME, Beat.HOME))
		end)
		local jolt = derive(function(): Vector2
			-- The strike's, then the second one's into the title.
			local t, most = since() / Beat.SHAKE, Parts.ShakeOf(index())
			if t >= 1 then
				t, most = forged() / Beat.FORGE_JOLT, Look.FORGE_JOLT
			end
			if t <= 0 or t >= 1 then return Vector2.zero end
			local reach = most * (1 - t) * (1 - t)
			return Vector2.new(math.round(reach * math.sin(t * 34)), math.round(reach * math.cos(t * 27)))
		end)

		-- The medal.
		local place = derive(function(): Vector2
			local home = state.Place().At
			if going() > 0 then return Parts.Bowed(Layout.MEDAL, home, Parts.FlyCurve(going())) end
			local at = Parts.Bowed(home, Layout.MEDAL, Motion.Decelerate(coming()))
			local tremble = if isHardest() then Look.HARDEST_TREMBLE else Look.TREMBLE
			local shaken = if isStruck() then 0 else tremble * charged() * charged()
			if shaken <= 0 then return at end
			local t = state.Now() * Look.TREMBLE_RATE
			return at + Vector2.new(math.sin(t), math.cos(t * 1.3)) * shaken
		end)
		local scale = derive(function(): number
			local home = state.Place().Size / Layout.SIZE
			if going() > 0 then return Motion.Lerp(1, home, Parts.FlyCurve(going())) end
			local t = since()
			if t >= 0 then return 1 + (Beat.BURST - 1) * (1 - Motion.Decelerate(math.clamp(t / Beat.SETTLE, 0, 1))) end
			local grown = Motion.Lerp(home, 1, Motion.Decelerate(coming()))
			local drawn = Motion.Out(math.clamp((t + Beat.WIND) / Beat.WIND, 0, 1))
			return grown * (1 - (1 - Look.DRAWN) * drawn)
		end)
		local medal = create("Frame")({
			Name = "MedalPlace",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local at = place()
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
			end,
			Size = UDim2.fromOffset(Layout.SIZE, Layout.SIZE),
			BackgroundTransparency = 1,
			ZIndex = 6,
			-- Gone once landed: the wall's own medal shows from then (Wall's isAway) and scrolls with the wall, which this
			-- copy, held where it landed until the next one starts, would not.
			Visible = function()
				local finish = current()
				return finish ~= nil and state.Now() < finish.LandAt
			end,
			create("UIScale")({ Scale = scale }),
			Medal.Build({
				Size = Layout.SIZE,
				Accent = accent,
				Picture = function(): string
					return entry().Picture
				end,
				Fill = function(): number
					if isStruck() then return 1 end
					local replay = state.Replay()
					local from = if replay then (replay.From[index()] or 0) / AchievementsCore.TargetOf(entry()) else 0
					-- A secret one gives nothing away as it fills.
					if entry().Hint then from = 0 end
					return Motion.Lerp(from, 0.97, charged() * charged())
				end,
				IsSecret = function(): boolean
					return entry().Hint ~= nil
				end,
				Flash = function(): number
					local t = since() / Beat.FLASH
					-- A hardest one is white hot by its strike.
					if t < 0 and isHardest() then return 0.55 * charged() ^ 4 end
					return if t >= 0 and t < 1 then (1 - t) * (1 - t) else 0
				end,
				Halo = function(): number
					return if isStruck() then 0.9 else (if isHardest() then 0.9 else 0.5) * charged()
				end,
			}, {
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		})

		-- Behind it: the glow, the rays (two fans turning against each other), the light gathering in and the ring thrown.
		local raysIn = landed(0, Beat.RAYS_IN)
		local function rays(turn: number, share: number): ImageLabel
			return sprite(Icons.ShowcaseCells.Rays, {
				Name = "Rays",
				ImageColor3 = function()
					return accent():Lerp(Palette.White, 0.25)
				end,
				ImageTransparency = function()
					return 1 - Look.RAYS * share * raysIn() * present()
				end,
				Rotation = function()
					return since() * turn
				end,
				Size = function()
					local side = math.round(Layout.RAYS * share * (0.45 + 0.55 * Motion.Decelerate(raysIn())))
					return UDim2.fromOffset(side, side)
				end,
				ZIndex = 3,
			})
		end
		local behind = create("Frame")({
			Name = "Behind",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return isStruck() and present() > 0
			end,
			ZIndex = 3,
			sprite(Icons.ShowcaseCells.Glow, {
				Name = "Glow",
				Size = UDim2.fromOffset(Layout.GLOW, Layout.GLOW),
				ImageColor3 = accent,
				ImageTransparency = function()
					return 1 - Look.GLOW * raysIn() * present()
				end,
				ZIndex = 2,
			}),
			rays(Look.RAYS_TURN, 1),
			rays(-Look.RAYS_TURN * 0.7, 0.82),
		})
		local function thrown(name: string, reach: () -> number, shown: () -> number, line: number): Frame
			return Medal.Ring({
				Side = function()
					return Layout.SIZE + 2 * reach()
				end,
				Line = line,
				Color = function()
					return accent():Lerp(Palette.White, 0.45)
				end,
				Transparency = function()
					return 1 - shown()
				end,
			}, {
				Name = name,
				Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
				ZIndex = 5,
			})
		end
		local ring = landed(0, Beat.RING)
		local chipCount = derive(function(): number
			return Parts.ChipsOf(index())
		end)
		local chips = table.create(Parts.HARDEST_CHIPS)
		for order = 1, Parts.HARDEST_CHIPS do
			chips[order] = chip(sinceStrike, chipCount, accent, order)
		end
		-- The light pulled in, there only while one of the hardest fills.
		local isPulling = derive(function(): boolean
			return isHardest() and not isStruck()
		end)
		local function pieces(): { Frame }
			local charging = derive(function(): number
				local finish = current()
				return if finish then state.Now() - finish.StartAt - Beat.FLY else 0
			end)
			local built = table.create(Look.PULLED)
			for order = 1, Look.PULLED do
				built[order] = pulled(charging, accent, order)
			end
			return built
		end
		local sparkles = {}
		for order, its in Look.SPARKLES do
			sparkles[order] = Twinkle.Build(
				function(): number
					return Motion.Bump(Progress(since(), its[1], Look.SPARKLE)) * present()
				end,
				its[4],
				7,
				{
					Position = UDim2.fromOffset(
						Layout.MEDAL.X + its[2] * Layout.SIZE * 0.5,
						Layout.MEDAL.Y + its[3] * Layout.SIZE * 0.5
					),
					ZIndex = 9,
				}
			)
		end

		-- The words under it.
		local nameFall = landed(Beat.NAME, Beat.NAME_FALL)
		local nameLit = landed(Beat.NAME + Beat.NAME_FALL, Beat.NAME_LIT)
		local goalIn = landed(Beat.GOAL, Beat.PIECE)
		local prizesIn = landed(Beat.PRIZES - Beat.PIECE * 0.6, Beat.PIECE)
		local isForged = derive(function(): boolean
			return forged() >= 0
		end)
		-- The name going white and swelling just before it is struck into the title.
		local winding = derive(function(): number
			return Motion.Accelerate(math.clamp(1 + forged() / Beat.FORGE_WIND, 0, 1))
		end)
		local titleTag = derive(function(): number
			return Progress(forged(), Beat.FORGE_TAG, Beat.PIECE)
		end)
		-- 0 to 1: the lines making room for the title.
		local spread = derive(function(): number
			return Motion.Decelerate(Progress(forged(), 0, Beat.FORGE_SETTLE))
		end)
		local function lineAt(y: number, shown: () -> number): () -> UDim2
			return function()
				local fallen = 16 * (1 - Motion.Decelerate(shown()))
				return UDim2.fromOffset(Layout.MEDAL.X, y - math.round(fallen - Look.FORGE_REST * spread()))
			end
		end
		local words = derive(function(): number
			return if isStruck() then present() else 0
		end)

		local kickers = {}
		for rarity, look in Theme.Rarities do
			kickers[rarity] = function()
				return Components.TagPair({
					Accent = look.Accent,
					Text = function(): string
						return Translate.T(look.Text)
					end,
					-- How few have it is what makes a rare one feel it; until that is known, what it is.
					Kind = function(): string
						local share = state.Shares()[index()]
						return if share
							then Translate.F("{share} OF PLAYERS HAVE IT", { share = Parts.ShareWords(share) })
							else Translate.T("ACHIEVEMENT")
					end,
					AutoLocalize = false,
					IsInk = look.IsInk,
					Height = 40,
					TextSize = Layout.KICKER_TEXT,
				})
			end
		end
		-- The title as it is worn, in the name's place, built for each one that gives one.
		local titles = {}
		for _, each in LIST do
			local title = if each.GivesTitle then TitlesCore.ByName[each.GivesTitle] else nil
			if not title then continue end
			titles[title.Name] = function()
				local colors = title.Look.Colors
				local drawn = TitleText.Width(title, Layout.TITLE_TEXT, true)
				local grown = derive(function(): number
					return math.clamp(Look.FORGE_WIDE / math.max(drawn(), 1), 1, Look.FORGE_GROWN)
				end)
				local function wide(): number
					return drawn() * grown()
				end
				local wordChips = table.create(Look.FORGE_CHIPS)
				for order = 1, Look.FORGE_CHIPS do
					wordChips[order] = wordChip(forged, wide, colors[order % #colors + 1], order)
				end

				return create("Frame")({
					Name = "Forged",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Visible = isForged,
					ZIndex = 8,
					-- The bar of light out along it.
					create("Frame")({
						Name = "Bar",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.NAME_Y + Look.FORGE_DOWN),
						Size = function()
							local out = Motion.Decelerate(Progress(forged(), 0, Beat.FORGE_BAR))
							local thin = Look.FORGE_BAR.Y * (1 - out)
							return UDim2.fromOffset(math.round(Look.FORGE_BAR.X * out), math.max(math.round(thin), 1))
						end,
						BackgroundColor3 = title.Look.Glow or colors[1],
						BackgroundTransparency = function()
							return Progress(forged(), 0, Beat.FORGE_BAR) ^ 2
						end,
						BorderSizePixel = 0,
						ZIndex = 6,
						create("UIGradient")({
							Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1),
								NumberSequenceKeypoint.new(0.5, 0),
								NumberSequenceKeypoint.new(1, 1),
							}),
						}),
					}),
					wordChips,
					create("Frame")({
						Name = "Worn",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.NAME_Y + Look.FORGE_DOWN),
						Size = function()
							return UDim2.fromOffset(drawn(), Layout.TITLE_TEXT)
						end,
						BackgroundTransparency = 1,
						ZIndex = 8,
						create("UIScale")({
							Scale = function()
								local settled = Motion.Decelerate(Progress(forged(), 0, Beat.FORGE_SETTLE))
								return grown() * (Look.FORGE_FROM - (Look.FORGE_FROM - 1) * settled)
							end,
						}),
						TitleText.Build({
							Title = title,
							TextSize = Layout.TITLE_TEXT,
							Clock = state.Now,
							Flash = function(): number
								return Parts.Punch(forged(), 0, Beat.FORGE_LIT)
							end,
							-- The medal stands over it.
							IsBare = true,
						}, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ZIndex = 8,
						}),
					}),
					create("Frame")({
						Name = "NewTitle",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.TITLE_Y + Look.FORGE_REST),
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.TITLE_TAG),
						BackgroundTransparency = 1,
						ZIndex = 8,
						create("UIScale")({
							Scale = function()
								return math.max(Motion.OutBack(titleTag()), 0.001)
							end,
						}),
						Components.TagPair({
							Accent = Palette.Gold,
							Text = "NEW TITLE",
							Kind = "WEAR IT OVER YOUR NAME",
							IsInk = true,
							Height = Layout.TITLE_TAG,
							TextSize = Layout.KICKER_TEXT,
						}),
					}),
				})
			end
		end

		return Components.FadeGroup("Stage", remaining, {
			Size = UDim2.fromScale(1, 1),
			Position = function()
				local by = jolt()
				return UDim2.fromOffset(by.X, by.Y)
			end,
			ZIndex = 30,
		}, {
			-- It takes every press on the page while it is up: the moment hurries along, and nothing under it answers.
			create("TextButton")({
				Name = "Veil",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(4, 4),
				BackgroundColor3 = function()
					local lit = Look.ROOM_LIT * Parts.Punch(since(), 0, Look.ROOM_SECONDS)
					if isPulling() then lit = Look.CHARGED * charged() * charged() end
					return Look.VEIL_INK:Lerp(accent(), lit)
				end,
				BackgroundTransparency = function()
					return 1 - Look.VEIL * veil()
				end,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Selectable = false,
				Text = "",
				ZIndex = 1,
				Activated = actions.Skip,
			}),
			behind,
			thrown("Gather", function(): number
				return Look.GATHER * (1 - charged())
			end, function(): number
				return if isStruck() then 0 else 0.55 * Motion.Bump(charged())
			end, 4),
			thrown("Ring", function(): number
				return Beat.RING_REACH * Motion.Out(ring())
			end, function(): number
				local t = ring()
				return if t > 0 and t < 1 then 0.95 * (1 - t) else 0
			end, 8),
			vide.show(isPulling, pieces),
			chips,
			medal,
			sparkles,
			Components.FadeGroup("Words", words, { Size = UDim2.fromScale(1, 1), ZIndex = 8 }, {
				create("Frame")({
					Name = "Kicker",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.fromOffset(Layout.MEDAL.X, Layout.KICKER_Y - math.round(Look.FORGE_UP * spread()))
					end,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 40),
					BackgroundTransparency = 1,
					-- Over the title, whose flames and snow drift up behind it.
					ZIndex = 10,
					create("UIScale")({
						Scale = function()
							return math.max(Motion.Decelerate(goalIn()), 0.001)
						end,
					}),
					-- Built again with each one, as its colour is the rarity's own.
					vide.switch(function(): string
						return entry().Rarity
					end)(kickers),
				}),
				create("Frame")({
					Name = "Name",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.NAME_Y),
					Size = UDim2.fromOffset(1500, Layout.NAME_TEXT),
					BackgroundTransparency = 1,
					ZIndex = 8,
					Visible = function()
						return not isForged()
					end,
					-- Its own fall and swell carry it: landing white, cooling to its colour as it is lit, going white
					-- again as it winds into the title.
					Lettered.Words({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Layout.NAME_TEXT,
						ZIndex = 8,
						Color = function(): Color3
							return accent():Lerp(Palette.White, math.max(1 - nameLit(), winding()))
						end,
						Text = function()
							return entry().Title
						end,
						TextTransparency = function()
							return 1 - math.clamp(nameFall() * 2.5, 0, 1)
						end,
					}),
					create("UIScale")({
						Scale = function()
							return Look.NAME_FROM
								- (Look.NAME_FROM - 1) * Motion.Accelerate(nameFall())
								+ Look.FORGE_SWELL * winding()
						end,
					}),
				}),
				label({
					Name = "Goal",
					Position = lineAt(Layout.GOAL_Y, goalIn),
					Size = UDim2.fromOffset(1400, Layout.GOAL_TEXT),
					FontFace = Font.Bold,
					TextSize = Layout.GOAL_TEXT,
					TextColor3 = Sentence.Color,
					Text = function()
						return entry().Description
					end,
					TextTransparency = function()
						return 1 - goalIn()
					end,
				}),
				create("Frame")({
					Name = "Prizes",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.fromOffset(
							Layout.MEDAL.X,
							Layout.PRIZES_Y + math.round(Look.FORGE_REST * spread())
						)
					end,
					Size = UDim2.fromOffset(Layout.PRIZES_SIZE.X, Layout.PRIZES_SIZE.Y),
					BackgroundColor3 = OrderLook.PLAQUE_FACE,
					BackgroundTransparency = 0.2,
					BorderSizePixel = 0,
					ZIndex = 8,
					create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
					create("UIGradient")({
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1),
							NumberSequenceKeypoint.new(0.3, 0),
							NumberSequenceKeypoint.new(0.7, 0),
							NumberSequenceKeypoint.new(1, 1),
						}),
					}),
					create("UIScale")({
						Scale = function()
							return math.max(Motion.Decelerate(prizesIn()), 0.001)
						end,
					}),
					PrizeParts.Row({
						Prizes = function()
							return entry().Prizes
						end,
						Size = Layout.PRIZE,
						Flash = function(order: number): number
							local finish = current()
							return if finish
								then Parts.Punch(state.Now(), Parts.PrizeAt(finish, order), Beat.PRIZE_FLASH)
								else 0
						end,
						Mark = function(order: number, picture: GuiObject)
							actions.MarkPrize("Stage", order, picture)
						end,
						ZIndex = 9,
					}, {
						Size = UDim2.fromScale(1, 1),
					}),
				}),
				-- The title it gives, struck out of its name and moving as it does over a head.
				vide.switch(function(): string
					return entry().GivesTitle or ""
				end)(titles),
			}),
		})
	end

	-- Nothing of it stands while there is no moment to show.
	return { vide.show(isUp, build) }
end

return Stage
