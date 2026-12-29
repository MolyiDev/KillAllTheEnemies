--!nonstrict
-- The tutorial's two pieces of screen (PlanTutorial.md sections 3 and 4): the goal, one line under the top bar that
-- changes as the story does (CLEAR THE WAVE, SHOOT THE CRYSTAL, HOLD THEM OFF), a bar filling under it, stamped done
-- before the next comes in; and the results over the escape's black, framed as what the trip won (no Gems: the tutorial
-- pays nothing to keep), then what comes next. A plain module: TutorialController shows them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local KeyWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.KeyWords)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local extractedPanel = require(script.Parent.Parent.Parent.Utils.extractedPanel)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette

local Screens = {}

local Look = table.freeze({
	GOAL_TOP = 0.13,
	-- With the waves counted, its middle this far under the screen's top instead, px at 1080: clear of the wave plate and
	-- its ring (HudController/Wave).
	GOAL_UNDER_PLATE = 162,
	GOAL_WORD = 34,
	GOAL_TAG = 20,
	GOAL_NOTE = 24,
	-- How much lower a note with a key in it stands: the key is taller than its words, and touched the bar.
	GOAL_NOTE_KEY = 10,
	-- What fills under the words (the wave's kills, the Cannon's charge: UI/SegmentBar), and the gaps round it.
	GOAL_BAR = 340,
	GOAL_GAP = 10,
	-- The tick by a goal done, and how much the words swell as they count on, and the note on its last seconds.
	GOAL_CHECK = 36,
	GOAL_COUNTED = 0.12,
	GOAL_HOT = 0.35,
	-- How long the goal's words take to land and cool (Lettered's slam).
	GOAL_SLAM = 0.4,
	-- The results' ScreenGui, over the escape's black.
	RESULTS_ORDER = 70,
})

export type TGoal = {
	-- The goal changes: its words slammed in; `isCounted`, the same goal counted on: written with a swell and no slam.
	Set: (words: string?, isCounted: boolean?) -> (),
	-- How far along it is, `count` of `of` (nil: no bar). A part of the bar is struck as it fills.
	Fill: (count: number?, of: number?) -> (),
	-- Done: its words (or `words`) go green with a tick and the bar runs full, held `seconds`; whatever is set meanwhile
	-- comes in after, so a success is never written over the frame it is won. `isSilent`: its cue is another's.
	Done: (words: string?, seconds: number, isSilent: boolean?) -> (),
	-- A quiet line under them (a countdown: written each second with no slam), nil for none; `isHot`: its last seconds,
	-- struck. A {key} in them is drawn as the goal's key (UI/KeyWords).
	Note: (words: string?, isHot: boolean?) -> (),
	Destroy: () -> (),
}

-- What waits for a goal done to have been seen.
type TNext = { Words: string?, Count: number?, Of: number?, Note: string? }

-- The goal's line: `Set` changes it (lettered, slammed in), nil takes it away. `key` and `padKey` are what a note's
-- {key} is drawn as (sources).
function Screens.Goal(key: () -> Enum.KeyCode?, padKey: () -> Enum.KeyCode?): TGoal
	local words, slam, slamAt, stir, note, isDone, isHot, noteBump, count, of, struck, fullAt, now
	local gui: ScreenGui
	-- When each part of the bar filled, by its place in it.
	local partAt: { [number]: number } = {}
	local unmount = vide.root(function()
		words = source("")
		note = source("")
		slam = source(0)
		isDone = source(false)
		isHot = source(false)
		noteBump = source(0)
		count, of = source(0), source(0)
		struck = source(0)
		fullAt = source(nil :: number?)
		local scale = Hand.Spring(slam, 0.18, 0.5)
		local noteScale = Hand.Spring(noteBump, 0.22, 0.5)
		local filled = Hand.Spring(count, 0.24, 1)
		now = source(UiClock.Now())
		stir = UiClock.Motion(now)
		slamAt = source(-math.huge)
		local color = function(): Color3
			return if isDone() then Palette.Green else Palette.Gold
		end
		local hasBar = function(): boolean
			return of() > 0
		end
		local noteRow = KeyWords.Row({
			Text = note,
			Key = key,
			PadKey = padKey,
			Draw = KeyWords.Labels({
				Size = Look.GOAL_NOTE,
				Color = function(): Color3
					return if isHot() then Palette.Gold else Palette.White
				end,
				Ink = Color3.new(0, 0, 0),
				Thickness = 2,
				Transparency = 0.25,
			}),
			Row = {
				Name = "Note",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local under = if hasBar() then SegmentBar.HEIGHT + Look.GOAL_GAP else 0
					local lower = if string.find(note(), "{key}", 1, true) then Look.GOAL_NOTE_KEY else 0
					return UDim2.new(0.5, 0, 1, 8 + Look.GOAL_NOTE / 2 + under + lower)
				end,
				Size = UDim2.fromOffset(520, Look.GOAL_NOTE),
				Visible = function()
					return note() ~= ""
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Look.GOAL_HOT * noteScale()
					end,
				}),
			},
		})
		gui = create("ScreenGui")({
			Name = "TutorialGoal",
			ResetOnSpawn = false,
			DisplayOrder = 12,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			-- Away with the HUD under a scene (UiFade).
			UiFade.Group({
				create("Frame")({
					Name = "Goal",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						if not TutorialCore.COUNTS_WAVES then return UDim2.fromScale(0.5, Look.GOAL_TOP) end
						return UDim2.new(0.5, 0, 0, math.round(Look.GOAL_UNDER_PLATE * HudScreen.Scale()))
					end,
					Size = UDim2.fromOffset(520, 64),
					BackgroundTransparency = 1,
					Visible = function()
						return words() ~= ""
					end,
					create("UIScale")({ Scale = HudScreen.Scale }),
					Lettered.Tracked({
						Text = "GOAL",
						Size = Look.GOAL_TAG,
						Tracking = 3,
						Color = color,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0),
						create("UIScale")({
							Scale = function()
								return 1 + scale() * 0.25
							end,
						}),
						ZIndex = 4,
					}),
					-- The words slam in on their own (Lettered), in the goal's gold, or green once it is done.
					create("Frame")({
						Name = "Words",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.fromScale(0.5, 1),
						-- No width of its own: sized to them, it took the tick off their side in and stood them off centre.
						Size = UDim2.fromOffset(0, Look.GOAL_WORD),
						BackgroundTransparency = 1,
						create("UIScale")({
							Scale = function()
								return 1 + scale() * Look.GOAL_COUNTED
							end,
						}),
						Lettered.Words({
							Name = "Line",
							Text = words,
							Size = Look.GOAL_WORD,
							Color = color,
							Clock = now,
							SlamAt = slamAt,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Lettered.Picture({
								Name = "Tick",
								Picture = EIcons.CheckWhite,
								Longest = Look.GOAL_CHECK,
								LetterSize = Look.GOAL_WORD,
								Color = Palette.Green,
								IsLetter = true,
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.new(0, -Look.GOAL_GAP, 0.5, 0),
								Visible = isDone,
							}),
						}),
					}),
					create("Frame")({
						Name = "Bar",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 1, Look.GOAL_GAP),
						Size = UDim2.fromOffset(Look.GOAL_BAR, SegmentBar.HEIGHT),
						BackgroundTransparency = 1,
						Visible = hasBar,
						SegmentBar.Build({
							Width = Look.GOAL_BAR,
							Now = now,
							Of = function()
								return math.max(of(), 1)
							end,
							Count = filled,
							Goal = count,
							TimeOf = function(at: number): number?
								struck()
								return partAt[math.round(at / math.max(of(), 1) * SegmentBar.PartsOf(of()))]
							end,
							FullAt = fullAt,
						}),
					}),
					noteRow,
				}),
			}),
		})
		gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end)
	-- A goal done is held until then (UiClock; nil with none), and what comes in after it.
	local heldUntil: number? = nil
	local waiting: TNext = {}
	local isGone = false

	local function bump(what: any)
		what(1)
		task.delay(0.12, function()
			if not isGone then what(0) end
		end)
	end
	local function land()
		local at = UiClock.Now()
		slamAt(at)
		stir(at + Look.GOAL_SLAM)
		bump(slam)
	end
	local function set(text: string?, isCounted: boolean?)
		if (text or "") == words() then return end
		words(text or "")
		if not text then return end
		if isCounted then
			bump(slam)
			return
		end
		land()
		uiSounds.Play("Stamp")
	end
	local function fill(value: number?, whole: number?)
		if not value or not whole then
			of(0)
			count(0)
			return
		end
		local at = UiClock.Now()
		if whole ~= of() or value < count() then
			table.clear(partAt)
			fullAt(nil)
			of(whole)
		end
		local parts = SegmentBar.PartsOf(whole)
		local isStruck = false
		for part = math.floor(count() / whole * parts + 1e-6) + 1, math.floor(value / whole * parts + 1e-6) do
			partAt[part] = at
			isStruck = true
		end
		count(value)
		if not isStruck then return end
		struck(struck() + 1)
		stir(at + SegmentBar.Timing.CHIP_LIFE)
	end
	local function release(at: number): boolean
		local untilAt = heldUntil
		if isGone or not untilAt then return false end
		if at < untilAt then return true end
		heldUntil = nil
		isDone(false)
		fill(waiting.Count, waiting.Of)
		set(waiting.Words)
		note(waiting.Note or "")
		waiting = {}
		return false
	end

	return {
		Set = function(text: string?, isCounted: boolean?)
			if heldUntil then
				-- Another goal: its bar is its own.
				if not isCounted then waiting = {} end
				waiting.Words = text
				return
			end
			if not isCounted then fill(nil) end
			set(text, isCounted)
		end,
		Fill = function(value: number?, whole: number?)
			if heldUntil then
				waiting.Count, waiting.Of = value, whole
				return
			end
			fill(value, whole)
		end,
		Done = function(text: string?, seconds: number, isSilent: boolean?)
			if words() == "" and not text then return end
			local at = UiClock.Now()
			local wasHeld = heldUntil ~= nil
			heldUntil = at + seconds
			isDone(true)
			if of() > 0 then
				fill(of(), of())
				fullAt(at)
				stir(at + SegmentBar.Timing.RUN + SegmentBar.Timing.RUN_STEP * SegmentBar.PartsOf(of()))
			end
			if text then words(text) end
			land()
			if not isSilent then SoundsCore.PlayFlatNamed("Station.Field", "GoalDone") end
			if not wasHeld then
				waiting = {}
				UiClock.Wake(release)
			end
		end,
		Note = function(text: string?, isHotNow: boolean?)
			if heldUntil then
				waiting.Note = text
				if text then return end
			end
			if (text or "") == note() then return end
			note(text or "")
			isHot(isHotNow == true)
			if isHotNow then bump(noteBump) end
		end,
		Destroy = function()
			isGone = true
			gui:Destroy()
			unmount()
		end,
	}
end

-- The results over the escape's black (Utils/extractedPanel, the run's EXTRACTED panel's look), up until the escape
-- ends and the squad goes to the lobby.
function Screens.Results(): () -> ()
	return extractedPanel.Tutorial(
		TutorialCore.BRAVO,
		DataCore.Missions.ById[TutorialCore.NEXT_MISSION],
		Look.RESULTS_ORDER,
		TutorialCore.ESCAPE_RESULTS_SECONDS
	)
end

return Screens
