--!nonstrict
-- The one button a lesson of GOOBER's asks for now, lit on its screen (UI/Spotlight) from his face: found once it is drawn,
-- louder when it is left waiting, and the only press that goes through.
local GuiService = game:GetService("GuiService")
local StarterPlayer = game:GetService("StarterPlayer")
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Stage = require(script.Parent.Stage)

local Tune = table.freeze({
	-- A button lit and not pressed is louder after this long; one nowhere on the screen this long is given up on.
	LOUDER = 4,
	LOST = 8,
	LOOK_EVERY = 0.1,
})

export type TAsk = {
	-- The press it waits for: the screen's action by its name, and what it is on.
	Press: string,
	On: any,
	-- The button's name on the screen.
	Name: string,
	Color: Color3,
	-- What is written by it (Spotlight's TCall), and how far the ring may reach out of it.
	Call: Spotlight.TCall?,
	Room: number?,
	-- Pressed on a pad by a key of the screen's from anywhere: the selection is left where it is.
	IsKey: boolean?,
}

export type TAsks = {
	Ask: (ask: TAsk) -> (),
	-- Whether a press is the one asked for, and lit.
	Allows: (press: string, on: any) -> boolean,
	-- The press asked for went through: nothing is asked for any more. Its light stays until Clear or the next ask.
	Take: () -> (),
	Clear: () -> (),
	-- One frame at `t`. False once what is asked for is given up on.
	Step: (t: number) -> boolean,
	Destroy: () -> (),
}

local Asks = {}

-- A call's PadKey (Spotlight's TCall) that is always `keyCode`.
function Asks.Key(keyCode: Enum.KeyCode): () -> Enum.KeyCode?
	return function(): Enum.KeyCode?
		return keyCode
	end
end

-- `face` is the speaker's, which the light runs from; `select` puts a pad's selection on a button.
function Asks.New(spec: {
	Clock: () -> number,
	Stage: Stage.TStage,
	Face: () -> GuiObject,
	Select: (button: GuiObject) -> (),
}): TAsks
	local light = Spotlight.New(Stage.SPOTLIGHT_ORDER)
	local wanted: TAsk? = nil
	local litAt: number? = nil
	local lit: GuiObject? = nil
	local askedAt, lookAt = 0, 0

	local asks = {}

	function asks.Ask(ask: TAsk)
		wanted = ask
		litAt = nil
		askedAt = spec.Clock()
		lookAt = 0
	end

	function asks.Allows(press: string, on: any): boolean
		local current = wanted
		return current ~= nil and litAt ~= nil and current.Press == press and current.On == on
	end

	function asks.Take()
		wanted = nil
		light.Press()
	end

	function asks.Clear()
		wanted = nil
		light.Clear()
	end

	function asks.Step(t: number): boolean
		local ask = wanted
		if not ask then return true end
		if litAt then
			if t - litAt >= Tune.LOUDER then light.SetUrgent(true) end
			-- A pad's selection stays on it: walked off, A was pressed on a card that does nothing now. One picked up
			-- half way is put on it too.
			if lit and lit.Parent and Pad.IsActive() and not ask.IsKey and GuiService.SelectedObject ~= lit then
				spec.Select(lit)
			end
			return true
		end
		if t >= lookAt then
			lookAt = t + Tune.LOOK_EVERY
			local button = spec.Stage.Find(ask.Name)
			if button then
				litAt = t
				lit = button
				light.SetUrgent(false)
				light.SetLineFrom(spec.Face())
				light.Focus(button, ask.Color, ask.Call, ask.Room)
				return true
			end
		end
		if t - askedAt < Tune.LOST then return true end

		warn(`[gooberLesson] {ask.Name} is nowhere: let go`)
		return false
	end

	function asks.Destroy()
		wanted = nil
		light.Destroy()
	end

	return asks :: any
end

return Asks
