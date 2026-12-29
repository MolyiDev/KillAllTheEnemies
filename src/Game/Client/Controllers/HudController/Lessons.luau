--!nonstrict
-- What a player's first run does with the HUD that no other does (the user's, 2026-12-28): GOOBER says one thing, that the
-- next gun can be bought, to who has had the Gold for it a while and has not. Every other button is there from the start
-- with nothing said: he used to point at what a new player could not pay for or use yet, and what is ready has its own tag
-- (ReadyTag). What sells Gold for Robux waits a few waves. Which run is the first is the server's word (Squad.FirstRun).
local StarterPlayer = game:GetService("StarterPlayer")
local DialogueController = require(script.Parent.Parent.DialogueController)
local MatchController = require(script.Parent.Parent.MatchController)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local tutorialPrompt = require(script.Parent.Parent.Parent.Utils.tutorialPrompt)
local Types = require(script.Parent.Types)

-- Seconds on UiClock, but where said.
local Tune = table.freeze({
	-- The Gold has covered the gun this long: its tag has been and gone, and they have seen it and let it be.
	WAIT = 10,
	-- Still not bought, he says it again this long after, so many times a gun.
	AGAIN = 40,
	TIMES = 2,
	-- The line and the arrow are up this long together: the longest voice and a moment to read.
	UP = 3.3,
	-- Longer than that, so the line never leaves before the arrow.
	HOLD = 30,
	-- How long nothing else must have been told of before he speaks.
	SETTLE = 1.5,
	-- Cut short before this it does not count: nobody has read it.
	READ = 1.8,
	-- Over the HUD, under the squad and settings screens.
	ORDER = 1,
	-- The wave the Gold packs come in at, or at a buy refused.
	PACKS_ROUND = 6,
})

local LINE = Translate.Mark("You can buy a <font color='#FFC13B'>better weapon</font> now!")

-- All the HUD's buttons but the Gold packs'.
local KEPT: { hudLocks.TName } =
	{ "Health", "Weapon", "Items", "ChargeNow", "Ability1", "Ability2", "Ultimate", "Skip", "AutoSkip" }

type TRun = {
	StartedAt: number,
	-- The gun the Gold covers, 0 for none.
	Gun: number,
	-- He speaks of it no sooner than this.
	SayAt: number,
	-- The gun he last spoke of, and how many times.
	ToldGun: number,
	Told: number,
	-- He says nothing before this.
	QuietUntil: number,
	Up: TUp?,
}

type TUp = {
	At: number,
	-- The line's place among those said.
	LineId: number,
}

-- What init tells of the rest of the HUD.
type TWatch = {
	-- Something else is told of, or a fight wants every eye: he waits.
	IsBusy: (now: number) -> boolean,
	-- The HUD is out of sight, or a screen is over it: what is up goes at once.
	IsHidden: () -> boolean,
	-- The next gun of the ladder while the Gold covers it, 0 for none.
	GunToBuy: () -> number,
}

export type TLessons = {
	Begin: (now: number) -> (),
	-- One HUD step: whether his line is up.
	Step: (now: number) -> boolean,
	End: () -> (),
}

local Lessons = {}

function Lessons.New(state: Types.THudState, watch: TWatch): TLessons
	local run: TRun? = nil
	local light: Spotlight.TSpotlight? = nil

	-- The line goes: the gun was bought ("Taken"), its time is over ("Read"), or something came over it ("Cut": said again
	-- if it was not read). Another's line in its place is left alone.
	local function drop(current: TRun, now: number, how: "Taken" | "Read" | "Cut")
		local up = current.Up
		if not up then return end
		current.Up = nil
		if how == "Cut" and now < up.At + Tune.READ then
			current.Told -= 1
			current.SayAt = now
		end
		if light then
			if how == "Taken" then
				light.Clear()
			else
				light.Leave()
			end
		end
		if DialogueController.LineId == up.LineId then DialogueController.End() end
	end

	local function say(current: TRun, now: number)
		local card = tutorialPrompt.HudCard("Weapon")
		if not card then return end

		DialogueController.Begin(function(): number
			return 0
		end, true)
		DialogueController.Goober(LINE, "Glad", Tune.HOLD)
		uiSounds.Play("Radio")
		if current.ToldGun ~= current.Gun then
			current.ToldGun = current.Gun
			current.Told = 0
		end
		current.Told += 1
		current.SayAt = now + Tune.AGAIN
		current.Up = { At = now, LineId = DialogueController.LineId }
		local spotlight = light or Spotlight.New(Tune.ORDER)
		light = spotlight
		spotlight.Point(card, Theme.Palette.Gold, "Right")
		spotlight.SetLineFrom(DialogueController.GooberFrame())
	end

	local function stop()
		local current = run
		if not current then return end
		run = nil
		drop(current, 0, "Read")
		if light then light.Destroy() end
		light = nil
		hudLocks.Release()
	end

	return {
		Begin = function(now: number)
			stop()
			hudLocks.LockAll(KEPT)
			run = {
				StartedAt = now,
				Gun = 0,
				SayAt = math.huge,
				ToldGun = 0,
				Told = 0,
				QuietUntil = now + Tune.SETTLE,
				Up = nil,
			}
		end,
		Step = function(now: number): boolean
			local current = run
			if not current then return false end

			if
				not hudLocks.Shown("GoldPacks")
				and (MatchController.Round >= Tune.PACKS_ROUND or state.GoldDeniedAt() > current.StartedAt)
			then
				hudLocks.Open("GoldPacks", now)
			end

			-- Bought, or the Gold gone on something else: he has nothing to say until the next one is covered.
			local gun = watch.GunToBuy()
			if gun ~= current.Gun then
				drop(current, now, "Taken")
				current.Gun = gun
				current.SayAt = now + Tune.WAIT
			end

			local up = current.Up
			if up then
				if watch.IsHidden() or DialogueController.LineId ~= up.LineId then
					drop(current, now, "Cut")
				elseif now >= up.At + Tune.UP then
					drop(current, now, "Read")
				end
			elseif watch.IsHidden() or watch.IsBusy(now) or DialogueController.IsSpeaking() then
				current.QuietUntil = now + Tune.SETTLE
			elseif
				gun ~= 0
				and (gun ~= current.ToldGun or current.Told < Tune.TIMES)
				and now >= math.max(current.SayAt, current.QuietUntil)
			then
				say(current, now)
			end

			return current.Up ~= nil
		end,
		End = stop,
	}
end

return Lessons
