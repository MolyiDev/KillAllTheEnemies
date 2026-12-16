--!nonstrict
-- The moment of an achievement finished since the last look: the room goes dark, its medal comes off the wall to the
-- middle of the screen still a blank, its colour rises to the rim while it shakes harder and harder, it draws in and is
-- struck. It bursts out lit, rays turn behind it, one ring and square chips fly off it; its name falls into place, what
-- it took, its prizes (which fly to the counters from here) and the title it gives. Then it goes home and lands on the
-- wall lit. The rarer it is, the more it throws, the harder the page shakes and the longer it stays. A press anywhere
-- sends it home at once (Play).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Medal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Medal)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local QuestLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.QuestLook)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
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
	local jitter = ((index * 73) % 100) / 100
	local life = Look.CHIP_LIFE * (0.7 + 0.3 * jitter)
	local size = math.round(Look.CHIP_MIN + (Look.CHIP_MAX - Look.CHIP_MIN) * (((index * 37) % 100) / 100))
	local speed = Look.CHIP_SPEED * (0.55 + 0.45 * (((index * 59) % 100) / 100))
	local function age(): number?
		local t = sinceStrike()
		if not t or t < 0 or t >= life or index > count() then return nil end
		return t
	end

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
			return if finish then Progress(state.Now(), finish.StartAt + Beat.FLY, Beat.CHARGE) else 0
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
			local t = since() / Beat.SHAKE
			if t <= 0 or t >= 1 then return Vector2.zero end
			local reach = Parts.SHAKES[entry().Rarity] * (1 - t) * (1 - t)
			return Vector2.new(math.round(reach * math.sin(t * 34)), math.round(reach * math.cos(t * 27)))
		end)

		-- The medal.
		local place = derive(function(): Vector2
			local home = state.Place().At
			if going() > 0 then return Parts.Bowed(Layout.MEDAL, home, Parts.FlyCurve(going())) end
			local at = Parts.Bowed(home, Layout.MEDAL, Motion.Decelerate(coming()))
			local shaken = if isStruck() then 0 else Look.TREMBLE * charged() * charged()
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
					return if t >= 0 and t < 1 then (1 - t) * (1 - t) else 0
				end,
				Halo = function(): number
					return if isStruck() then 0.9 else 0.5 * charged()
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
		local function circle(name: string, reach: () -> number, shown: () -> number, line: number): Frame
			return create("Frame")({
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.MEDAL.Y),
				Size = function()
					local side = Layout.SIZE + 2 * math.round(reach())
					return UDim2.fromOffset(side, side)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return shown() > 0
				end,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				create("UIStroke")({
					Color = function()
						return accent():Lerp(Palette.White, 0.45)
					end,
					Thickness = line,
					Transparency = function()
						return 1 - shown()
					end,
				}),
			})
		end
		local ring = landed(0, Beat.RING)
		local chips = {}
		for order = 1, Parts.CHIPS.Mythic do
			chips[order] = chip(sinceStrike, function(): number
				return Parts.CHIPS[entry().Rarity]
			end, accent, order)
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
		local titleIn = landed(Beat.TITLE, Beat.PIECE)
		local function lineAt(y: number, shown: () -> number): () -> UDim2
			return function()
				return UDim2.fromOffset(Layout.MEDAL.X, y - math.round(16 * (1 - Motion.Decelerate(shown()))))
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
					Text = look.Text,
					-- How few have it is what makes a rare one feel it; until that is known, what it is.
					Kind = function(): string
						local share = state.Shares()[index()]
						return if share then `{Parts.ShareWords(share)} OF PLAYERS HAVE IT` else "ACHIEVEMENT"
					end,
					IsInk = look.IsInk,
					Height = 40,
					TextSize = Layout.KICKER_TEXT,
				})
			end
		end
		local titles = {}
		for _, each in LIST do
			local title = if each.GivesTitle then TitlesCore.ByName[each.GivesTitle] else nil
			if not title then continue end
			titles[title.Name] = function()
				return create("Frame")({
					Name = "Title",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = lineAt(Layout.TITLE_Y, titleIn),
					Size = UDim2.fromOffset(900, Layout.TITLE_TEXT),
					BackgroundTransparency = 1,
					ZIndex = 8,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 22),
					}),
					create("TextLabel")({
						Name = "Caption",
						LayoutOrder = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 26),
						BackgroundTransparency = 1,
						FontFace = Font.Display,
						TextSize = 24,
						TextColor3 = Palette.Gold,
						TextTransparency = function()
							return 1 - titleIn()
						end,
						Text = "NEW TITLE",
						ZIndex = 8,
					}),
					create("Frame")({
						Name = "Worn",
						LayoutOrder = 2,
						Size = function()
							return UDim2.fromOffset(TitleText.Width(title, Layout.TITLE_TEXT)(), Layout.TITLE_TEXT)
						end,
						BackgroundTransparency = 1,
						ZIndex = 8,
						TitleText.Build({
							Title = title,
							TextSize = Layout.TITLE_TEXT,
							Clock = state.Now,
							Transparency = function(): number
								return 1 - titleIn()
							end,
							Flash = function(): number
								local t = titleIn()
								return if t < 1 then 1 else Parts.Punch(since(), Beat.TITLE + Beat.PIECE, 0.6)
							end,
						}, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = UDim2.fromScale(1, 1),
							ZIndex = 8,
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
					return Look.VEIL_INK:Lerp(accent(), Look.ROOM_LIT * Parts.Punch(since(), 0, Look.ROOM_SECONDS))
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
			circle("Gather", function(): number
				return Look.GATHER * (1 - charged())
			end, function(): number
				return if isStruck() then 0 else 0.55 * Motion.Bump(charged())
			end, 4),
			circle("Ring", function(): number
				return Beat.RING_REACH * Motion.Out(ring())
			end, function(): number
				local t = ring()
				return if t > 0 and t < 1 then 0.95 * (1 - t) else 0
			end, 8),
			chips,
			medal,
			sparkles,
			Components.FadeGroup("Words", words, { Size = UDim2.fromScale(1, 1), ZIndex = 8 }, {
				create("Frame")({
					Name = "Kicker",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.KICKER_Y),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 40),
					BackgroundTransparency = 1,
					ZIndex = 8,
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
				label({
					Name = "Name",
					Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.NAME_Y),
					Size = UDim2.fromOffset(1500, Layout.NAME_TEXT),
					TextSize = Layout.NAME_TEXT,
					Text = function()
						return entry().Title
					end,
					TextTransparency = function()
						return 1 - math.clamp(nameFall() * 2.5, 0, 1)
					end,
					create("UIStroke")({
						Thickness = 5,
						Color = function()
							return accent():Lerp(Look.VEIL_INK, 0.62 * nameLit())
						end,
						Transparency = function()
							return 1 - math.clamp(nameFall() * 2.5, 0, 1)
						end,
					}),
					create("UIScale")({
						Scale = function()
							return Look.NAME_FROM - (Look.NAME_FROM - 1) * Motion.Accelerate(nameFall())
						end,
					}),
				}),
				label({
					Name = "Goal",
					Position = lineAt(Layout.GOAL_Y, goalIn),
					Size = UDim2.fromOffset(1400, Layout.GOAL_TEXT),
					FontFace = Font.Bold,
					TextSize = Layout.GOAL_TEXT,
					TextColor3 = Palette.Lavender:Lerp(Palette.White, 0.35),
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
					Position = UDim2.fromOffset(Layout.MEDAL.X, Layout.PRIZES_Y),
					Size = UDim2.fromOffset(Layout.PRIZES_SIZE.X, Layout.PRIZES_SIZE.Y),
					BackgroundColor3 = QuestLook.PLAQUE_FACE,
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
				-- The title it gives, moving as it does over a head.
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
