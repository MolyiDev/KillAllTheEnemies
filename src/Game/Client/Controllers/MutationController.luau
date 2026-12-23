--!nonstrict
-- The Mutation Lab's part of a match on this player's screen: the shards a kill dropped for them (Mutation.EnergyDropped),
-- each its type's model popping out of the body, hanging and pulled into the player as a coin is (shardDrops), a chip
-- beside the Gold counter counting it as it lands; and the potions they drank as the run started (Mutation.Drunk), on a
-- banner over the counter. Both are placed from the counter (HudController/Gold) and drawn at the HUD's scale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local hudLine = require(script.Parent.Parent.Utils.hudLine)
local shardDrops = require(script.Parent.Parent.Utils.shardDrops)
local Gold = require(script.Parent.HudController.Gold)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
-- By the StarterPlayer path: the copy SettingsController writes.
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local ServerNetworkMutation = NetworkMeta.Server.Mutation
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080, under the HUD's scale.
local Layout = table.freeze({
	-- The chip's left middle stands this far off the Gold counter's right middle, so the two share one line and the chip
	-- punches out from the counter's side, never over it.
	CHIP_GAP = 24,
	-- The chip at its narrowest; a longer word (a boss's, a big count) widens it to the right. Its words start at
	-- CHIP_TEXT_X and stand CHIP_TEXT_END clear of its right edge, measured on a label CHIP_TEXT_ROOM wide.
	CHIP_SIZE = Vector2.new(312, 54),
	CHIP_TEXT_X = 60,
	CHIP_TEXT_END = 20,
	CHIP_TEXT_ROOM = 600,
	BOLT = 32,
	-- The picture's middle in from the chip's left: where a shard lands.
	CHIP_PICTURE_X = 32,
	CHIP_TEXT = 22,
	-- How far over the screen's bottom the banner ends: over the Gold counter, as a line said over the HUD does.
	BANNER_BOTTOM = Gold.HEIGHT + hudLine.OVER_GOLD,
	ROW = 64,
	-- Effects go two to a line; a potion of a boss's shards (three or four) takes this much more for its second line.
	EFFECT_LINE = 24,
	EFFECT_TEXT = 20,
	NAME_TEXT = 22,
	TITLE_TEXT = 24,
	BANNER_WIDTH = 720,
	BOTTLE = 48,
	-- Room round a panel inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
})

local Timing = table.freeze({
	-- A chip stays this long after its last drop, then fades; another drop of the same kind within it counts up.
	CHIP = 2.6,
	CHIP_IN = 0.2,
	CHIP_OUT = 0.3,
	PUNCH = 0.25,
	-- The banner: in, held, out; its rows land one after another.
	BANNER = 5,
	BANNER_IN = 0.3,
	BANNER_OUT = 0.35,
	ROW_STAGGER = 0.18,
})

-- The banner over what was drunk as the run started.
local MATCH_TITLE = Translate.Mark("POTIONS ACTIVE THIS MATCH")

local MutationController = {}

local scale = source(1)
-- Seconds on screen: it stands still while the chip and the banner are hidden (isUp), so a drop or a potion landing
-- under the upgrade cards waits for them to go instead of running out unseen.
local clock = 0
local now = source(clock)
local motionUntil = -math.huge
-- Sounds of drops and potions that landed while hidden, by name, played as the chip and the banner come back (voice).
local heldSounds: { [string]: boolean } = {}
-- The chip: the kind on it, how many in a row, the last drop's stamp and the first's.
local chipKind = source(0)
local chipCount = source(0)
local chipAt = source(-math.huge)
local chipStartedAt = source(-math.huge)
-- The banner: what was drunk ({ Recipe, Rarity }) and when.
local drunk = source({} :: { { Recipe: number, Rarity: number } })
local drunkAt = source(-math.huge)
local drunkTitle = source(MATCH_TITLE)

-- The player's body, which the shards fly into.
local selfRoot: BasePart? = nil
-- Drops told this frame, thrown together at the next step grouped by kind, so a blast's shards land a kind at a time
-- and the chip counts each kind up instead of turning to another on every landing.
local dropped: { shardDrops.TDrop } = {}

local function stir(seconds: number)
	motionUntil = math.max(motionUntil, clock + seconds)
end

-- Drawn when the HUD is: the settings screen hides it as it hides the HUD, and so does a boss's intro (UiFade).
local function isUp(): boolean
	return not SettingsController.IsOpen() and UiFade.IsUp()
end

-- `name`'s sound now, or as the chip and the banner come back if hidden: a sound is heard with what it voices, once
-- however many drops landed meanwhile.
local function voice(name: string)
	if isUp() then
		SoundsCore.PlayUINamed("UI.Mutation", name)
	else
		heldSounds[name] = true
	end
end

local function rarityOf(rarity: number)
	for name, value in ERarities do
		if value == rarity then return Theme.Rarities[name] end
	end
	return Theme.Rarities.Common
end

-- A panel fading as a whole, body and all: the group stands MARGIN out round its holder, so the panel's glow and
-- brackets are not clipped. It is the panel's group for its whole life, never switched on for the way out (a group
-- made mid screen draws nothing for its first frames).
local function fading(shown: () -> number, panel: Frame): CanvasGroup
	return create("CanvasGroup")({
		Name = "Fade",
		Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
		Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		panel,
	})
end

local function chip(): Frame
	local shown = derive(function(): number
		local since = now() - chipAt()
		local first = now() - chipStartedAt()
		if since < 0 or since > Timing.CHIP then return 0 end
		return math.min(
			Motion.Decelerate(math.clamp(first / Timing.CHIP_IN, 0, 1)),
			(Timing.CHIP - since) / Timing.CHIP_OUT,
			1
		)
	end)
	local punch = derive(function(): number
		return 1 + 0.18 * (1 - Motion.Decelerate(Progress(now(), chipAt(), Timing.PUNCH)))
	end)
	local color = derive(function(): Color3
		local kind = DataCore.Shards.ById[chipKind()]
		return if kind then kind.Color else Palette.White
	end)
	-- The words' drawn width in design px: TextBounds is screen px under every UIScale above the label (the root's, the
	-- chip's punch), so it is read as a share of the label's own drawn width.
	local wordsWidth = source(0)
	local function measure(label: TextLabel)
		local drawn = label.AbsoluteSize.X
		if drawn <= 0 or label.TextBounds.X <= 0 then return end
		wordsWidth(math.ceil(label.TextBounds.X * Layout.CHIP_TEXT_ROOM / drawn))
	end

	return create("Frame")({
		Name = "EnergyChip",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return Gold.RIGHT + UDim2.fromOffset(Layout.CHIP_GAP - math.round(24 * (1 - shown())), 0)
		end,
		Size = function()
			local width = Layout.CHIP_TEXT_X + wordsWidth() + Layout.CHIP_TEXT_END
			return UDim2.fromOffset(math.max(Layout.CHIP_SIZE.X, width), Layout.CHIP_SIZE.Y)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return (0.85 + 0.15 * shown()) * punch()
			end,
		}),
		fading(
			shown,
			Components.Panel({ Glow = color, GlowTransparency = 0.6, HasInsetLine = false }, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(function(): string
					local kind = DataCore.Shards.ById[chipKind()]
					return if kind then kind.Icon else EIcons.Shard
				end, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CHIP_PICTURE_X, Layout.CHIP_SIZE.Y / 2),
					Size = Components.PictureBox(Layout.BOLT),
					ZIndex = 3,
				}),
				create("TextLabel")({
					Position = UDim2.fromOffset(Layout.CHIP_TEXT_X, (Layout.CHIP_SIZE.Y - Layout.CHIP_TEXT) / 2),
					Size = UDim2.fromOffset(Layout.CHIP_TEXT_ROOM, Layout.CHIP_TEXT),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.CHIP_TEXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = color,
					AutoLocalize = false,
					Text = function()
						local kind = DataCore.Shards.ById[chipKind()]
						if not kind then return "" end
						local word = Translate.T(PotionsCore.ShardWord(kind))
						local count = chipCount()
						if count == 1 then return Translate.F("+1 {kind} SHARD", { kind = word }) end
						return Translate.F("+{count} {kind} SHARDS", { count = count, kind = word })
					end,
					vide.action(function(instance: Instance)
						local label = instance :: TextLabel
						label:GetPropertyChangedSignal("TextBounds"):Connect(function()
							measure(label)
						end)
						label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
							measure(label)
						end)
					end),
					ZIndex = 3,
				}),
			})
		),
	})
end

-- A potion's effects as the banner words them, two to a line.
local function effectLines(entry: { Recipe: number, Rarity: number }): { string }
	local recipe = DataCore.Potions.ById[entry.Recipe]
	if not recipe then return {} end
	local effects = PotionsCore.Effects(recipe, entry.Rarity)
	local described = table.create(#effects)
	for index, effect in effects do
		described[index] = PotionsCore.Describe(effect, Translate.T)
	end

	return PotionsCore.TwoToALine(described)
end

-- A row's height for `lineCount` lines of effects: one in ROW, each further one EFFECT_LINE more.
local function rowHeight(lineCount: number): number
	return Layout.ROW + Layout.EFFECT_LINE * math.max(lineCount - 1, 0)
end

local function banner(): Frame
	local elapsed = derive(function(): number
		return math.min(now() - drunkAt(), Timing.BANNER)
	end)
	local shown = derive(function(): number
		local at = elapsed()
		if at >= Timing.BANNER then return 0 end
		local coming = Motion.Decelerate(math.clamp(at / Timing.BANNER_IN, 0, 1))
		local going = 1 - Motion.Accelerate(Progress(at, Timing.BANNER - Timing.BANNER_OUT, Timing.BANNER_OUT))
		return math.min(coming, going)
	end)
	-- Each row's effect lines, each row's top in the panel, and the panel's height under the last.
	local rowLines = derive(function(): { { string } }
		local list = {}
		for index, entry in drunk() do
			list[index] = effectLines(entry)
		end
		return list
	end)
	local tops = derive(function(): { number }
		local list = {}
		local at = 44
		for index, lines in rowLines() do
			list[index] = at
			at += rowHeight(#lines)
		end
		list[#list + 1] = at
		return list
	end)
	local height = derive(function(): number
		local list = tops()
		return list[#list] + 2
	end)

	return create("Frame")({
		Name = "Drunk",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.new(0.5, 0, 1, math.round(20 * (1 - shown())) - Layout.BANNER_BOTTOM)
		end,
		Size = function()
			return UDim2.fromOffset(Layout.BANNER_WIDTH, height())
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return 0.9 + 0.1 * shown()
			end,
		}),
		fading(
			shown,
			Components.Panel({ Brackets = true, HasInsetLine = false }, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				create("TextLabel")({
					Position = UDim2.fromOffset(20, 14),
					Size = UDim2.new(1, -40, 0, Layout.TITLE_TEXT),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.TITLE_TEXT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = Palette.Gold,
					Text = drunkTitle,
					ZIndex = 3,
				}),
				vide.indexes(drunk, function(entry: () -> { Recipe: number, Rarity: number }, index: number)
					local landed = derive(function(): number
						return Motion.Decelerate(
							Progress(elapsed(), Timing.BANNER_IN + Timing.ROW_STAGGER * (index - 1), 0.3)
						)
					end)
					local look = derive(function()
						return rarityOf(entry().Rarity)
					end)
					local alpha = function(): number
						return 1 - landed()
					end
					local lines = derive(function(): { string }
						return rowLines()[index] or {}
					end)
					return create("Frame")({
						Name = `Row{index}`,
						Position = function()
							return UDim2.fromOffset(20 + math.round(30 * (1 - landed())), tops()[index] or 44)
						end,
						Size = function()
							return UDim2.new(1, -40, 0, rowHeight(#lines()) - 6)
						end,
						BackgroundTransparency = 1,
						ZIndex = 3,
						Components.Picture(function()
							return PotionsCore.Picture(entry().Recipe)
						end, {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromOffset(Layout.BOTTLE / 2, (Layout.ROW - 6) / 2),
							Size = Components.PictureBox(Layout.BOTTLE),
							ImageTransparency = alpha,
						}),
						create("TextLabel")({
							Position = UDim2.fromOffset(Layout.BOTTLE + 14, 4),
							Size = UDim2.new(1, -Layout.BOTTLE - 14, 0, Layout.NAME_TEXT),
							BackgroundTransparency = 1,
							FontFace = Font.Display,
							TextSize = Layout.NAME_TEXT,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextColor3 = function()
								return look().Accent
							end,
							TextTransparency = alpha,
							AutoLocalize = false,
							Text = function()
								local recipe = DataCore.Potions.ById[entry().Recipe]
								if not recipe then return "" end
								return `{Translate.T(string.upper(recipe.Name))}  ·  {Translate.T(look().Text)}`
							end,
						}),
						create("TextLabel")({
							Position = UDim2.fromOffset(Layout.BOTTLE + 14, 30),
							Size = function()
								return UDim2.new(1, -Layout.BOTTLE - 14, 0, rowHeight(#lines()) - 36)
							end,
							BackgroundTransparency = 1,
							FontFace = Font.DisplayBold,
							TextSize = Layout.EFFECT_TEXT,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextColor3 = Palette.White,
							TextTransparency = alpha,
							TextYAlignment = Enum.TextYAlignment.Top,
							LineHeight = Layout.EFFECT_LINE / Layout.EFFECT_TEXT,
							AutoLocalize = false,
							Text = function()
								return table.concat(lines(), "\n")
							end,
						}),
					})
				end),
			})
		),
	})
end

-- A shard of `shardId` arrives: the chip counts it, punched, and sounds. A chip up on another kind turns to this one in
-- place; only a chip that had gone comes in again.
local function land(shardId: number)
	local at = clock
	local isChipUp = at - chipAt() < Timing.CHIP
	local isStacking = isChipUp and chipKind() == shardId
	vide.batch(function()
		if not isStacking then
			chipKind(shardId)
			chipCount(0)
		end
		if not isChipUp then chipStartedAt(at) end
		chipCount(chipCount() + 1)
		chipAt(at)
	end)
	stir(Timing.CHIP + 0.1)
	voice("Soul")
end

-- Throws what dropped since the last step, the chip's own kind first (it carries on counting), then a kind at a time.
-- With REWARD FLIGHTS off, nobody to fly into or past the cap, shardDrops lands it at once.
local function throwDropped()
	local showing = chipKind()
	table.sort(dropped, function(a, b)
		if a.Type == b.Type then return false end
		if a.Type == showing then return true end
		if b.Type == showing then return false end
		return a.Type < b.Type
	end)
	shardDrops.Throw(dropped, if rewardFlights.IsShown then selfRoot else nil, land)
	table.clear(dropped)
end

MutationController.OnStart = function()
	vide.mount(function()
		return create("ScreenGui")({
			Name = "Mutation",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 2,
			Enabled = isUp,
			UiFade.Group({
				create("Frame")({
					Name = "Root",
					-- The HUD's own root (HudController's hudRoot): 1 / scale, so under its UIScale it fills the screen.
					Size = function()
						return UDim2.fromScale(1 / scale(), 1 / scale())
					end,
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = scale }),
					chip(),
					banner(),
				}),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- The chip's and the banner's clock runs only while one is up, and on screen.
	RunService.PreRender:Connect(frameLabel("MutationController", function(dt: number)
		-- The shards are in the world: they fly whatever the HUD is doing, at the match's speed.
		if #dropped > 0 then throwDropped() end
		shardDrops.Step(dt * TimeCore.TimeScale, if rewardFlights.IsShown then selfRoot else nil, land)
		if not isUp() then return end
		if next(heldSounds) then
			for name in heldSounds do
				SoundsCore.PlayUINamed("UI.Mutation", name)
			end
			table.clear(heldSounds)
		end
		if clock >= motionUntil then return end

		-- Read while something is up, as the HUD reads its own: it follows the device in hand too, not the screen alone.
		scale(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
		local step = math.min(dt, UiClock.MAX_STEP)
		clock += step
		now(clock)
	end))
end

MutationController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end

MutationController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end

ServerNetworkMutation.EnergyDropped.On(function(shardId: number, at: Vector3)
	-- Hidden (the settings, a boss's intro): it lands at once, and the chip waits for the HUD.
	if not isUp() then
		land(shardId)
		return
	end
	dropped[#dropped + 1] = { Type = shardId, At = at }
end)

local function showBanner(list: { { Recipe: number, Rarity: number } }, title: string)
	vide.batch(function()
		drunkTitle(title)
		drunk(list)
		drunkAt(clock)
	end)
	stir(Timing.BANNER + 0.1)
	voice("Potions")
end

-- One potion drunk during the run (the trader's, StallController), under `title` (source words).
function MutationController.ShowDrunk(recipeId: number, rarity: number, title: string)
	showBanner({ { Recipe = recipeId, Rarity = rarity } }, title)
end

ServerNetworkMutation.Drunk.On(function(recipeIds: { number }, rarities: { number })
	local list = table.create(#recipeIds)
	for index, recipeId in recipeIds do
		list[index] = { Recipe = recipeId, Rarity = rarities[index] }
	end
	showBanner(list, MATCH_TITLE)
end)

return Ignis.Register(MutationController)
