-- The cases both places have, worked out from the game's own lists, so whatever is added to them is measured with no
-- line here: the screens (every GamepadController.Screen with a Bench), the guns, the classes' abilities, the looks
-- and the worn pieces' tricks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local Kit = require(script.Parent.Kit)
local Types = require(script.Parent.Types)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)

type TCase = Types.TCase
type TPhase = Types.TPhase

local Common = {}

local Tune = table.freeze({
	OPEN_SECONDS = 1.2,
	SCREEN_SECONDS = 2.5,
	SHUT_SECONDS = 0.8,
	FIRE_SECONDS = 3,
	CAST_SECONDS = 1.2,
	MIN_OUT = 1.5,
	MAX_OUT = 9,
	LOOK_SECONDS = 3,
	TRICK_SECONDS = 3,
})

-- How a trick's word in the console differs from its name; a trick with none plays of itself while its piece is worn.
local TRICK_WORDS: { [string]: string } = table.freeze({
	Roar = "roar",
	BoneShield = "shield",
	Stomp = "stomp",
	Impale = "impale",
	SoulJar = "jar",
	Trophies = "trophy",
})

local function wait(seconds: number)
	task.wait(seconds)
end

-- Every screen: opened twice (the first builds it), its lists run, shut; then each other tab of it, and each press its
-- Bench names. `covered`: the ScreenGuis the place measures some other way, or cannot; any other with no Bench is
-- told, so a new screen is never left out in silence.
function Common.Screens(cases: { TCase }, covered: { [string]: true })
	for _, spec in GamepadController.Screens do
		local bench = spec.Bench
		local name = if bench and bench.Name then bench.Name else spec.Gui or spec.ExitGui or "unnamed"
		if not bench then
			if not covered[name] then warn(`[bench] no Bench on a screen: {name}`) end
			continue
		end
		local gui = spec.Gui or name
		local function shut()
			if spec.IsOpen() and spec.Close then spec.Close() end
			wait(Tune.SHUT_SECONDS)
		end
		local function openAt(page: number)
			bench.Open()
			wait(Tune.OPEN_SECONDS)
			for _ = 2, page do
				if spec.Next then spec.Next() end
				wait(0.4)
			end
		end

		table.insert(cases, {
			Name = `screen/{name}`,
			Times = 2,
			Phases = {
				{ Name = "open", Seconds = Tune.OPEN_SECONDS, Run = bench.Open },
				{ Name = "rest", Seconds = 1.5 },
				{ Name = "scroll", Seconds = Tune.SCREEN_SECONDS, Each = Kit.Scroll(gui) },
				{
					Name = "shut",
					Seconds = Tune.SHUT_SECONDS,
					Run = function()
						if spec.Close then spec.Close() end
					end,
				},
			},
			After = shut,
		})

		local tabs = spec.Tabs
		local pages = if bench.Pages
			then bench.Pages
			else tonumber(string.match(if tabs then tabs.Last else "", "%d+$")) or 1
		for page = 2, if spec.Next then pages else 1 do
			table.insert(cases, {
				Name = `screen/{name}/tab{page}`,
				Before = function()
					openAt(page - 1)
					return nil
				end,
				Phases = {
					{ Name = "turn", Seconds = Tune.OPEN_SECONDS, Run = spec.Next },
					{ Name = "scroll", Seconds = Tune.SCREEN_SECONDS, Each = Kit.Scroll(gui) },
				},
				After = shut,
			})
		end
		for _, press in bench.Presses or {} do
			table.insert(cases, {
				Name = `screen/{name}/{press.Name}`,
				Before = function()
					openAt(press.Page or 1)
					return nil
				end,
				Phases = {
					{ Name = "press", Seconds = Tune.OPEN_SECONDS, Run = press.Press },
					{ Name = "scroll", Seconds = Tune.SCREEN_SECONDS, Each = Kit.Scroll(gui) },
				},
				After = shut,
			})
		end
	end
end

-- Every gun, fired: `ready` puts the place in order (a crowd, the range), `hold` puts a gun in hand.
function Common.Guns(cases: { TCase }, ready: () -> string?, hold: (word: string, id: number) -> ())
	for key, id in EWeaponsIds :: { [string]: number } do
		local gun = DataCore.Weapons.ById[id]
		if not gun or not gun.Enabled then continue end
		table.insert(cases, {
			Name = `gun/{key}`,
			Before = function()
				local why = ready()
				if why then return why end
				hold(string.lower(key), id)
				wait(1.2)
				return nil
			end,
			Phases = {
				{
					Name = "fire",
					Seconds = Tune.FIRE_SECONDS,
					Run = function()
						Kit.Trigger(true)
					end,
				},
			},
			After = function()
				Kit.Trigger(false)
				wait(0.4)
			end,
		})
	end
end

-- Whether `slot` can be cast by its clock.
local function isReady(slot: number): boolean
	local state = AbilityController.Slots[slot]
	return state ~= nil and TimeCore.GameClock >= state.ReadyAt
end

-- Every class's abilities, cast twice over what `ready` puts in front of the body.
function Common.Abilities(cases: { TCase }, ready: () -> string?, charge: () -> ())
	for _, class in DataCore.Classes.All do
		for slot = 1, AbilitiesCore.UltimateSlot(class) do
			local ability = AbilitiesCore.AbilityAt(class, slot)
			if not ability then continue end
			local isUltimate = slot == AbilitiesCore.UltimateSlot(class)
			table.insert(cases, {
				Name = `ability/{class.Name}/{ability.Name}`,
				Times = 2,
				Before = function()
					if AbilityController.Class.Id ~= class.Id then Kit.PlayClass(class.Name) end
					local why = ready()
					if why then return why end
					if isUltimate then charge() end
					-- Its last cast's wait, at most.
					local from = os.clock()
					while ability.Cooldown and os.clock() - from < ability.Cooldown do
						if isReady(slot) then break end
						wait(0.2)
					end
					wait(0.3)
					return nil
				end,
				Phases = {
					{
						Name = "cast",
						Seconds = Tune.CAST_SECONDS,
						Run = function()
							AbilityController.Cast(slot)
						end,
					},
					{ Name = "out", Seconds = math.clamp(ability.Duration, Tune.MIN_OUT, Tune.MAX_OUT) },
				},
			})
		end
	end
end

-- Every look worn and walked in (a movement is how the walk goes), and each worn piece's trick set off.
function Common.Looks(cases: { TCase }, ready: () -> string?)
	for _, look in EquipmentCore.Looks do
		table.insert(cases, {
			Name = `look/{look.Place}/{look.Name}`,
			Before = function()
				local why = ready()
				if why then return why end
				Kit.Wear(look.Name)
				return nil
			end,
			Phases = {
				{ Name = "stand", Seconds = 1.2 },
				{
					Name = "walk",
					Seconds = Tune.LOOK_SECONDS,
					Run = function()
						Kit.Walk(true)
					end,
				},
			},
			After = function()
				Kit.Walk(false)
			end,
		})
		local trick = if look.Piece then look.Piece.Trick else nil
		local word = if trick then TRICK_WORDS[trick] else nil
		if not trick then continue end
		table.insert(cases, {
			Name = `trick/{trick}`,
			Times = 2,
			Before = function()
				local why = ready()
				if why then return why end
				Kit.Wear(look.Name)
				wait(0.5)
				return nil
			end,
			Phases = {
				{
					Name = "trick",
					Seconds = Tune.TRICK_SECONDS,
					Run = function()
						if word then
							task.spawn(Kit.Command, `trick {word}`)
						else
							Kit.Walk(true)
						end
					end,
				},
			},
			After = function()
				Kit.Walk(false)
			end,
		})
	end
end

return Common
