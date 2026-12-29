-- The rest's panel (RestController): the host's PAUSE under the HUD's wave plate (HudController's Wave: REST and its
-- countdown). Each choice's words (OPTIONS) are said by the tip beside its prompt at the player's own drop pod
-- (PodController), where it is made: never cards standing over the world. It reads `state` and calls `actions`; it
-- decides nothing. Laid out at 1080: the caller scales it (`scale`) by the HUD's scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local escapeWords = require(script.Parent.Parent.Parent.Utils.escapeWords)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local EChoices = RestCore.EChoices

-- Px at 1080, from the screen's top middle.
local Layout = table.freeze({
	-- PAUSE's top: under the wave plate's countdown square (HudController's Wave: its top 16, the countdown plate 56
	-- tall, the square 15 under it and 98 tall), the same 15 under the square as the square is under the plate, so the
	-- ring its last seconds send out stops 2 px short of each. Its mark and word side by side.
	PAUSE_TOP = 16 + 56 + 15 + 98 + 15,
	PAUSE = Vector2.new(210, 58),
	PAUSE_TEXT = 26,
	PAUSE_MARK = 30,
	PAUSE_PAD = 10,
})

-- Seconds, each gesture timed from what starts it.
local Timing = table.freeze({
	IN = 0.5,
	STAGGER = 0.07,
	OUT = 0.35,
	DROP = 40,
})

-- A choice: its look and words (the title as source words, the line in the player's language). `Line` gets the bosses
-- the run has beaten and the Gems of the run's mission this choice can cost (0: none): EXTRACT's while it is not done,
-- KEEP GOING's once it is; the stage staying brings after wave 20 (DeepCore; 0: none) and the Gems its boss pays.
type TOption = {
	Choice: number,
	Kind: string,
	Title: () -> string,
	Line: (bosses: number, missionGems: number, stage: number, bossGems: number) -> string,
}

local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

-- What staying brings by its stage, under its line with the warning sign.
local DANGERS = table.freeze({
	Translate.Mark("LAVA IS COMING"),
	Translate.Mark("MORE LAVA"),
	Translate.Mark("MORE LAVA"),
	Translate.Mark("MORE LAVA"),
	Translate.Mark("ENDLESS WAVES"),
})

-- What staying pays: with a stage coming, its waves' Gems and its giant's own too (the last has no boss after it).
local function stayLine(bosses: number, stage: number, bossGems: number): string
	local bonus = percent(RestCore.ExtractBonus(bosses + 1))
	if stage <= 0 then return Translate.F("Leave your pod. Next boss: +{bonus} Gems", { bonus = bonus }) end
	local times = DeepCore.GemsScale(stage * DeepCore.STAGE_WAVES + 1)
	if stage >= DeepCore.STAGES then
		return Translate.F("Leave your pod. Tougher every wave: x{times} Gems", { times = times })
	end
	return Translate.F(
		"Leave your pod. Tougher waves: x{times} Gems. Next boss: {gems} Gems, then home with +{bonus}",
		{ times = times, gems = Components.Commas(bossGems), bonus = bonus }
	)
end

local OPTIONS: { TOption } = {
	{
		Choice = EChoices.Continue,
		Kind = "Pink",
		Title = function()
			return Translate.Mark("KEEP GOING")
		end,
		Line = function(bosses: number, missionGems: number, stage: number, bossGems: number): string
			local stay = stayLine(bosses, stage, bossGems)
			if missionGems <= 0 then return stay end
			local risk = Translate.F("Die and you lose the mission's {gems} Gems", {
				gems = Components.Commas(missionGems),
			})
			return `{stay}. {risk}`
		end,
	},
	{
		Choice = EChoices.Extract,
		Kind = "Go",
		Title = escapeWords.Leave,
		Line = function(bosses: number, missionGems: number): string
			local bonus = RestCore.ExtractBonus(bosses)
			local home = if bonus <= 0
				then Translate.T("Sit in your pod: home with no bonus Gems")
				else Translate.F("Sit in your pod: home with +{bonus} Gems", { bonus = percent(bonus) })
			if missionGems <= 0 then return home end
			local left = Translate.F("The mission isn't done: its {gems} Gems stay behind", {
				gems = Components.Commas(missionGems),
			})
			return `{home}. {left}`
		end,
	},
}

export type TState = {
	Now: () -> number,
	-- PAUSE is up, and when it came in and went out.
	IsUp: () -> boolean,
	UpAt: () -> number,
	DownAt: () -> number,
	IsPaused: () -> boolean,
	-- This player hosts the party: only they pause.
	CanPause: () -> boolean,
}

export type TActions = {
	Pause: (shouldPause: boolean) -> (),
}

local Panel = {}

Panel.Timing = Timing
-- PAUSE's foot, px at 1080 from the screen's top: what stands under the HUD's top keeps clear of it.
Panel.BOTTOM = Layout.PAUSE_TOP + Layout.PAUSE.Y

-- The panel's root, full screen at 1080 under `scale` (a UIScale the caller sizes).
function Panel.Build(state: TState, actions: TActions, scale: UIScale): Frame
	local function label(props: { [any]: any }): TextLabel
		return create("TextLabel")({
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextColor3 = Palette.White,
			props,
		})
	end

	-- How far in a piece is (0 to 1), the `order`th from the top: dropping in one after another, lifting out together.
	local function presence(order: number): () -> number
		return function(): number
			local t = state.Now()
			if state.IsUp() then return Motion.OutBack(Progress(t, state.UpAt(), Timing.IN, order * Timing.STAGGER)) end
			return 1 - Motion.Out(Progress(t, state.DownAt(), Timing.OUT))
		end
	end

	-- PAUSE under the wave plate, in the middle; RESUME while it holds, lit in the go colour. Only the host has it.
	local function pauseButton(): TextButton
		local shown = presence(2)
		local hand = Hand.React("Operate")
		local centerY = Layout.PAUSE_TOP + Layout.PAUSE.Y / 2

		return create("TextButton")({
			Name = "Pause",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0, centerY - math.round(Timing.DROP * (1 - shown())))
			end,
			Size = UDim2.fromOffset(Layout.PAUSE.X, Layout.PAUSE.Y),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 2,
			Visible = state.CanPause,
			Activated = function()
				hand.Commit()
				actions.Pause(not state.IsPaused())
			end,
			hand.Events,
			Components.ButtonSounds,
			create("UIScale")({
				Scale = function()
					return shown() * hand.Scale()
				end,
			}),
			Components.Slab({
				Kind = function()
					return if state.IsPaused() then "Go" else "Steel"
				end,
				Brackets = hand.Rise,
			}, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				create("Frame")({
					Name = "Row",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.PAUSE_MARK),
					BackgroundTransparency = 1,
					ZIndex = 5,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, Layout.PAUSE_PAD),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Components.Picture(EIcons.Pause, {
						Name = "Bars",
						LayoutOrder = 1,
						Size = Components.PictureBox(Layout.PAUSE_MARK),
						Visible = function()
							return not state.IsPaused()
						end,
						ZIndex = 5,
					}),
					Components.Picture(EIcons.Arrow, {
						Name = "Play",
						LayoutOrder = 1,
						Size = Components.PictureBox(Layout.PAUSE_MARK),
						Visible = state.IsPaused,
						ZIndex = 5,
					}),
					label({
						Name = "Word",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.PAUSE_TEXT + 4),
						TextSize = Layout.PAUSE_TEXT,
						Text = function()
							return if state.IsPaused() then "RESUME" else "PAUSE"
						end,
						ZIndex = 5,
					}),
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		scale,
		pauseButton(),
	})
end

-- What choosing `choice` pays with `bosses` beaten and the run's mission's `missionGems` it can cost (0: none), for the
-- tip beside its prompt, `stage` the one staying brings after wave 20 (0: none) and `bossGems` what its boss pays: its
-- title, its look's accent, its line and its danger's source words (nil: none); nil for a choice with no words.
function Panel.Option(
	choice: number,
	bosses: number,
	missionGems: number,
	stage: number,
	bossGems: number
): (string?, Color3?, string?, string?)
	for _, option in OPTIONS do
		if option.Choice ~= choice then continue end
		return option.Title(),
			if option.Kind == "Go" then Palette.Green else Palette.Pink,
			option.Line(bosses, missionGems, stage, bossGems),
			if option.Choice == EChoices.Continue then DANGERS[stage] else nil
	end
	return nil, nil, nil, nil
end

return Panel
