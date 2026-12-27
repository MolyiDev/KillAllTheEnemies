-- Whoever comes back with their first piece from a boss is led to it: once the lobby is clear, GOOBER points at CHARACTER, the only
-- press that works then (lobbyGuide), and his lesson goes on over the classes screen (EquipmentController/Guide). It can be
-- skipped for good from here too. Never in the AFK world, where whoever farms has nobody looking.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local EquipmentController = require(script.Parent.EquipmentController)
local LessonSkipController = require(script.Parent.LessonSkipController)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local Shield = require(script.Parent.LobbyTutorialController.Shield)
local RangeController = require(script.Parent.RangeController)
local ShopController = require(script.Parent.ShopController)
local Asks = require(script.Parent.Parent.Utils.gooberLesson.Asks)
local Goober = require(script.Parent.Parent.Utils.gooberLesson.Goober)
local Plate = require(script.Parent.Parent.Utils.gooberLesson.Plate)
local Stage = require(script.Parent.Parent.Utils.gooberLesson.Stage)
local Timeline = require(script.Parent.Parent.Utils.gooberLesson.Timeline)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)

local Palette = Theme.Palette
local state = LobbyController.State
local PRESS = "OpenClasses"
local HUD = "Lobby"
local SLAB = "CHARACTER"

local Tune = table.freeze({
	-- How long the lobby has been clear before he comes, and how often it is looked at until then.
	CLEAR = 0.9,
	LOOK_EVERY = 0.25,
	FALL = 0.1,
	POWER = 0.33,
	FIRST = 0.75,
	SECOND = 1.9,
	LIT = 0.15,
	PLATE_IN = 0.25,
	-- On his way out: he drops off the screen.
	LEAVE = 0.3,
	SHIFT = 0.15,
	-- Under his own guis (Stage), over the lobby's.
	SHIELD_ORDER = 49,
})
-- His place in the 1080 page. Between his bubble and the slab he points at stands its call, drawn on the screen's scale.
local Place = table.freeze({
	X = 560,
	SIZE = Vector2.new(144, 108),
	BUBBLE_X = 1010,
	ROOM = Vector2.new(720, 124),
	CALL = 176,
	SKIP = Vector2.new(680, -110),
	LINE = 34,
	LINE_Y = 25,
	-- The slab's own beat moves it less than this.
	SHIFTED = 12,
})
local GOLD = '<font color="#FFC13B">'
-- For a piece still to be put on, and for whoever has it on and only comes for his gift.
type TSays = { First: string, Second: string, Call: string }
local SAYS: { Piece: TSays, Gift: TSays } = table.freeze({
	Piece = table.freeze({
		First = Translate.Mark("That boss dropped something for you!"),
		Second = Translate.Mark(`{GOLD}Equip it</font> before you go back.`),
		Call = Translate.Mark("PUT IT ON"),
	}),
	Gift = table.freeze({
		First = Translate.Mark("I saved you a gift!"),
		Second = Translate.Mark(`{GOLD}Come and get it!</font>`),
		Call = Translate.Mark("OPEN IT"),
	}),
})

type TLead = { Step: () -> boolean, Leave: () -> (), Destroy: () -> () }

local GearLeadController = {}

local lead: TLead? = nil
local stepping: RBXScriptConnection? = nil
local clearSince = math.huge
local lookAt = 0

-- Nothing is over the lobby, or about to be, and the player is free in it.
local function isLobbyClear(): boolean
	return LoadingGate.IsLifted
		and UiClock.Now() >= state.EnteredAt()
		and not LobbyController.IsCovered()
		and not lobbyGuide.IsTalking()
		and not GamepadController.IsMenuOpen()
		and not LobbyEnteringController.IsOpen()
		and not ShopController.HasReceipt()
		and not ShopController.IsPopupUp()
		and not RangeController.IsInside()
		and state.CurrentPad() == 0
end

local function newLead(gui: ScreenGui): TLead?
	local start = UiClock.Now()
	local since = vide.source(0)
	local goober: Goober.TGoober
	local stage = Stage.New(gui, "GearLead", state.PageScale, since)
	local slab = stage.Find(SLAB)
	if not slab then
		stage.Destroy()
		return nil
	end

	-- Wherever the slab is: a phone's stands higher, and the HUD is laid out again as the screen or what is held changes.
	local function heightNow(): number
		local scale = state.PageScale()
		local slabTop = (slab.AbsolutePosition.Y - stage.Under.AbsolutePosition.Y) / scale
		local call = Place.CALL * Workspace.CurrentCamera.ViewportSize.Y / 1080 / scale
		return math.round(slabTop - call - Place.ROOM.Y / 2)
	end
	local height = vide.source(heightNow())
	local function placeAt(y: number): Goober.TPlace
		return {
			At = Vector2.new(Place.X, y),
			Size = Place.SIZE,
			Bubble = Vector2.new(Place.BUBBLE_X, y),
			Room = Place.ROOM,
		}
	end
	local says = if EquipmentController.IsPieceOff() then SAYS.Piece else SAYS.Gift
	local shield = Shield.New(Tune.SHIELD_ORDER)
	local asks = Asks.New({
		Clock = since,
		Stage = stage,
		Face = function(): GuiObject
			return goober.Head
		end,
		Select = GamepadController.SetFocus,
	})
	local leftAt = vide.source(math.huge)
	local timeline = Timeline.New(LessonSkipController.IsOpen)

	local function askSkip()
		if leftAt() < math.huge then return end
		EquipmentController.AskSkipLesson(function()
			if lead then lead.Leave() end
		end)
	end

	local release = vide.root(function()
		goober = Goober.New({
			Since = since,
			Place = placeAt(height()),
			FallAt = Tune.FALL,
			PowerAt = Tune.POWER,
		})
		goober.Root.Parent = stage.Over
		Plate.Build({
			Name = "Skip",
			Word = Plate.SKIP,
			At = function(): Vector2
				return Vector2.new(Place.X, height()) + Place.SKIP
			end,
			Shown = vide.derive(function(): number
				local t = since()
				return Motion.Progress(t, Tune.FIRST, Tune.PLATE_IN) * (1 - Motion.Progress(t, leftAt(), Tune.PLATE_IN))
			end),
			Press = askSkip,
		}).Parent =
			stage.Over
	end)
	local releaseBack = GamepadController.PushBack(askSkip)

	timeline.On(Tune.FALL + 0.2, function()
		SoundsCore.PlayUINamed("UI.Welcome", "Arrive")
	end)
	timeline.On(Tune.FIRST, function()
		goober.Say({ Text = says.First, Mood = "Glad", Sign = "Star", Size = Place.LINE, Y = -Place.LINE_Y })
	end)
	timeline.On(Tune.FIRST + Tune.SECOND, function()
		goober.Say({ Text = says.Second, Mood = "Glad", Size = Place.LINE, Y = Place.LINE_Y, IsAdded = true })
	end)
	timeline.On(Tune.FIRST + Tune.SECOND + Tune.LIT, function()
		lobbyGuide.Allow(PRESS)
		shield.SetHole(slab)
		asks.Ask({
			Press = PRESS,
			On = nil,
			Name = SLAB,
			Color = Palette.Green,
			Call = { Word = says.Call, IsAbove = true, PadKey = Asks.Key(Enum.KeyCode.ButtonR1) },
			IsKey = true,
		})
	end)

	local current = {}

	function current.Leave()
		if leftAt() < math.huge then return end
		local t = UiClock.Now() - start
		leftAt(t)
		asks.Clear()
		goober.Hush()
		goober.MoveTo(placeAt(1080 + 2 * Place.SIZE.Y), Tune.LEAVE)
	end

	function current.Step(): boolean
		local t = UiClock.Now() - start
		since(t)
		goober.Step(t)
		stage.Step(t)
		shield.Step()
		if leftAt() < math.huge then return t < leftAt() + Tune.LEAVE end
		local y = heightNow()
		if math.abs(y - height()) >= Place.SHIFTED then
			height(y)
			goober.MoveTo(placeAt(y), Tune.SHIFT)
		end
		if not timeline.Step(t) then return true end
		if not asks.Step(t) then
			-- Its slab is nowhere: never a player shut in their own lobby.
			EquipmentController.LetGoLesson()
			return false
		end
		-- Something over the lobby all the same (a party joined): he comes again once it is clear.
		return state.CurrentPad() == 0 and not state.IsCovered()
	end

	function current.Destroy()
		speak.Hush()
		releaseBack()
		asks.Destroy()
		release()
		shield.Destroy()
		stage.Destroy()
	end

	return current
end

local function drop()
	local current = lead
	lead = nil
	clearSince = math.huge
	if not current then return end
	current.Destroy()
	LessonSkipController.Close()
	lobbyGuide.SetLeading(false)
end

local function update()
	if lead and not lead.Step() then drop() end
	local now = UiClock.Now()
	if now < lookAt then return end
	lookAt = now + Tune.LOOK_EVERY

	if not vide.untrack(EquipmentController.IsLessonOwed) then
		-- Nothing left to lead to: he goes, and is looked for no more.
		if lead then
			lead.Leave()
		elseif stepping then
			stepping:Disconnect()
			stepping = nil
		end
		return
	end
	if lead then return end
	if not vide.untrack(isLobbyClear) then
		clearSince = math.huge
		return
	end
	clearSince = math.min(clearSince, now)
	if now - clearSince < Tune.CLEAR then return end
	local gui = Players.LocalPlayer.PlayerGui:FindFirstChild(HUD)
	if not gui or not gui:IsA("ScreenGui") then return end
	-- Held first: what waits on the lobby (the daily screen) must not come in the same frame.
	lobbyGuide.SetLeading(true)
	lead = newLead(gui)
	if not lead then drop() end
end

-- The press went through: his lesson goes on over the classes screen.
lobbyGuide.OnPressed:Connect(function(press: string)
	if lead and press == PRESS then drop() end
end)

GearLeadController.OnStart = function()
	if AfkCore.IsAfkWorld() then return end
	local label = frameLabel("GearLeadController", update)
	vide.root(function()
		-- Looked for only while it is owed: nobody else pays for it.
		vide.effect(function()
			if not EquipmentController.IsLessonOwed() or stepping then return end
			stepping = RunService.PreRender:Connect(label)
		end)
	end)
end

return Ignis.Register(GearLeadController)
