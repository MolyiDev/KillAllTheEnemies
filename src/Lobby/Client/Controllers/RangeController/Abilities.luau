--!nonstrict
-- The class's abilities on the range's screen: the match's ABILITIES column (the shared AbilityColumn), sliding in from
-- the right with the strip of guns, its cards written from AbilityController each frame as the match's HUD writes its
-- own, less what only a match has (Gold, CHARGE NOW). A cast is free here, and a slot comes back
-- RangeCore.ABILITY_QUICK_SECONDS after its cast is done: until the server says so its card stays under its full shade.
-- Admins and developers alone cast here (RangeAbilitiesService): nobody else has the column.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local AbilityLocal = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Local)
local ConsoleController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ConsoleController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local Types = require(script.Parent.Types)

local create = vide.create
local source = vide.source
local derive = vide.derive

local Tune = table.freeze({
	-- How long Now keeps ticking after a card's gesture starts: the longest one is shorter (the match HUD's).
	MOTION_SECONDS = 1.6,
	-- Design px of air between the folded player board (its brackets included) and the column's title.
	BOARD_GAP = 12,
	-- The column slides in from past the screen's right edge over ARRIVE as the strip rises, and out over LEAVE.
	SLIDE = 300,
	ARRIVE = 0.42,
	LEAVE = 0.24,
})

local Abilities = {}

AbilityLocal.IsWithin = RangeCore.IsInside

-- Whether this player casts here. Their role may come after the screen is built.
Abilities.IsAllowed = source(ConsoleController.IsDeveloper == true)
ConsoleController.OnAccess:Connect(function()
	Abilities.IsAllowed(ConsoleController.IsDeveloper == true)
end)

local function keysOf(action: string): (AbilityColumn.TKey, AbilityColumn.TKey)
	return KeybindsController.Key(action, EKeybindsPlatform.PC),
		KeybindsController.Key(action, EKeybindsPlatform.Gamepad)
end

-- The column's sources, on the range's own UI clock, for the class AbilityController is on now (Update follows it to
-- another).
function Abilities.New(range: Types.TRangeState): AbilityColumn.TState
	local class = AbilityController.Class
	local cards = table.create(#class.Abilities)
	for slot, ability in class.Abilities do
		local key, padKey = keysOf(AbilityController.ACTIONS[slot])
		cards[slot] = {
			Slot = slot,
			Name = ability.Name,
			Kind = ability.Kind,
			Icon = ability.Icon,
			Key = key,
			PadKey = padKey,
			Accent = AbilityColumn.AccentOf(ability.Kind),
			Cost = source(0),
			Cooling = source(0),
			Seconds = source(0),
			UsedAt = source(-math.huge),
			DeniedAt = source(-math.huge),
			ReadyAt = source(-math.huge),
		}
	end

	local key, padKey = keysOf(AbilityController.ULTIMATE_ACTION)
	return {
		Now = range.Now,
		Breath = source(UiClock.Now()),
		ClassId = source(class.Id),
		-- Nothing is paid for here: every card reads FREE.
		Gold = source(0),
		Abilities = cards,
		Ultimate = {
			Slot = #cards + 1,
			Name = class.Ultimate.Name,
			Kind = class.Ultimate.Kind,
			Icon = class.Ultimate.Icon,
			Key = key,
			PadKey = padKey,
			Charge = source(0),
			IsReady = source(false),
			Burning = source(0),
			ChargedAt = source(-math.huge),
			UsedAt = source(-math.huge),
			DeniedAt = source(-math.huge),
			CanBuy = false,
			BoughtAt = source(-math.huge),
			LandedAt = source(-math.huge),
		},
	}
end

-- Writes one of AbilityController's os.clock stamps into `at` as UI time, keeping Now ticking (`stir`) for the gesture
-- it starts.
local function mirrorStamp(at: vide.Source<number>, value: number, now: number, stir: (number) -> ())
	local stamped = UiClock.FromOs(value)
	if at() == stamped then return end
	at(stamped)
	stir(now + Tune.MOTION_SECONDS)
end

-- One frame: the cards follow AbilityController (the class it is on, each slot's cooldown, the ultimate's meter and
-- time out), on the game clock `gameNow`; `now` is UI time, and `stir(until)` keeps Now ticking until then.
function Abilities.Update(column: AbilityColumn.TState, now: number, gameNow: number, stir: (number) -> ())
	AbilityColumn.FollowClass(column, AbilityController.Class)

	local slots = AbilityController.Slots
	for _, card in column.Abilities do
		local slot = slots[card.Slot]
		if not slot then continue end
		-- Out (the server has not said when it comes back): its full shade and no seconds.
		local left = math.max(slot.ReadyAt - gameNow, 0)
		local isOut = left == math.huge
		local cooling = if isOut then 1 else AbilityColumn.Cooling(left, RangeCore.ABILITY_QUICK_SECONDS)
		if cooling == 0 and card.Cooling() > 0 then
			card.ReadyAt(now)
			stir(now + Tune.MOTION_SECONDS)
		end
		card.Cooling(cooling)
		card.Seconds(if isOut then 0 else math.ceil(left))
		mirrorStamp(card.UsedAt, slot.UsedAt, now, stir)
		mirrorStamp(card.DeniedAt, slot.DeniedAt, now, stir)
	end

	local ultimate = column.Ultimate
	local slot = slots[ultimate.Slot]
	if not slot then return end
	local needed = if slot.Ability.ChargeKills then AbilityController.ChargeKillsOf(slot.Ability) else 1
	local share = math.clamp(AbilityController.Charge / needed, 0, 1)
	local beamLeft = AbilityController.BeamUntil - gameNow
	ultimate.Charge(AbilityColumn.Charge(share))
	ultimate.IsReady(share >= 1)
	ultimate.Burning(AbilityColumn.Burning(beamLeft, AbilityController.BeamSeconds))
	mirrorStamp(ultimate.ChargedAt, AbilityController.ChargedAt, now, stir)
	mirrorStamp(ultimate.UsedAt, slot.UsedAt, now, stir)
	mirrorStamp(ultimate.DeniedAt, slot.DeniedAt, now, stir)
	-- A full meter breathes for as long as it waits.
	if ultimate.IsReady() then column.Breath(now) end
end

-- The column, in the range's design frame, sliding in from the right as the strip rises and out as it drops, and moved
-- down as far as the folded player board needs (the match's place for it is where the board's header is).
function Abilities.Build(column: AbilityColumn.TState, range: Types.TRangeState): Frame
	local away = derive(function(): number
		local at = range.UpAt()
		local now = range.Now()
		if range.IsUp() then return 1 - Motion.Decelerate(Motion.Progress(now, at, Tune.ARRIVE)) end
		return Motion.Accelerate(Motion.Progress(now, at, Tune.LEAVE))
	end)
	local drop = derive(function(): number
		local top = range.BoardBottom() / math.max(range.Scale(), 0.01) + Tune.BOARD_GAP
		return math.max(math.ceil(top - AbilityColumn.Card.TITLE_TOP), 0)
	end)
	local cards, ultimate = AbilityColumn.Build(column, { CastAbility = AbilityController.Cast })

	return create("Frame")({
		Name = "Abilities",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return Abilities.IsAllowed() and away() < 1
		end,
		Position = function()
			return UDim2.fromOffset(math.round(Tune.SLIDE * away()), drop())
		end,
		cards,
		ultimate,
	})
end

return Abilities
