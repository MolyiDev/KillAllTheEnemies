-- The cases both places have, worked out from the game's own lists, so whatever is added to them is measured with no
-- line here: the screens (every GamepadController.Screen with a Bench), the guns, the classes' abilities, the looks
-- and the worn pieces' tricks.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local lookPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lookPaint)
local Kit = require(script.Parent.Kit)
local Types = require(script.Parent.Types)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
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
	PAINT_SECONDS = 2.5,
	-- The painted model the paint is timed on: 256 x 80 and it glows, about a gun's texture (most are 128 x 128).
	PAINT_MODEL = "SpiderLegs",
	PAINT_MODELS = { "SpiderLegs", "WitchHat", "RexSkull", "SilkBoots" },
	PAINT_CROWD = 12,
	CROWD_SECONDS = 4,
	-- The memory is filled with images this many px a side, so many a frame, then with small ones to the last of it, and
	-- given up on past MAX_MIB.
	FILL_SIDES = { 256, 64 },
	FILL_A_FRAME = 8,
	MAX_MIB = 256,
})

local MIB = 1024 * 1024

-- How a trick's word in the console differs from its name; a trick with none plays of itself while its piece is worn.
local TRICK_WORDS: { [string]: string } = table.freeze({
	Roar = "roar",
	BoneShield = "shield",
	Stomp = "stomp",
	Impale = "impale",
	SoulJar = "jar",
	Trophies = "trophy",
	Service = "goober",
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
		local close = Kit.CloseOf(spec)
		local function shut()
			if spec.IsOpen() and close then close() end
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
				{ Name = "rest", Seconds = bench.RestSeconds or 1.5 },
				{ Name = "scroll", Seconds = Tune.SCREEN_SECONDS, Each = Kit.Scroll(gui) },
				{
					Name = "shut",
					Seconds = Tune.SHUT_SECONDS,
					Run = function()
						if close then close() end
					end,
				},
			},
			IsUp = spec.IsOpen,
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
					return if spec.IsOpen() then nil else "the screen did not open"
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
					return if spec.IsOpen() then nil else "the screen did not open"
				end,
				Phases = {
					{ Name = "press", Seconds = press.Seconds or Tune.OPEN_SECONDS, Run = press.Press },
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

-- Editable images (lookPaint's paintings): how much memory this device lets a client have in them, found by filling it
-- until one is refused, and how long painting one look holds a frame. How far it got is printed as it goes: a phone
-- that closes the game before it refuses leaves its last line in the log.
function Common.Paint(cases: { TCase })
	local fills: { EditableImage } = {}
	local found: { [string]: any } = {}
	local function empty()
		for _, image in fills do
			image:Destroy()
		end
		table.clear(fills)
	end
	-- One more image of `side` px, false once the client refuses it.
	local function fill(side: number, pixels: buffer): boolean
		local size = Vector2.new(side, side)
		local isOk, image = pcall(function()
			return AssetService:CreateEditableImage({ Size = size })
		end)
		if not isOk or not image then
			found.Refusal = if isOk then "nil" else tostring(image)
			return false
		end
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		table.insert(fills, image)
		return true
	end

	table.insert(cases, {
		Name = "paint/budget",
		Phases = {
			{
				Name = "fill",
				Seconds = 0.5,
				Run = function()
					table.clear(found)
					local filled, told = 0, 0
					for _, side in Tune.FILL_SIDES do
						local bytes = side * side * 4
						local pixels = buffer.create(bytes)
						buffer.fill(pixels, 0, 255)
						while filled + bytes <= Tune.MAX_MIB * MIB and fill(side, pixels) do
							filled += bytes
							if #fills % Tune.FILL_A_FRAME ~= 0 then continue end
							if filled - told >= 8 * MIB then
								told = filled
								print(`[bench-paint] {filled / MIB} MiB`)
							end
							RunService.RenderStepped:Wait()
						end
					end
					found.LeftMiB = filled / MIB
					found.HeldMiB = lookPaint.HeldBytes() / MIB
				end,
			},
			{ Name = "full", Seconds = 2 },
			{ Name = "emptied", Seconds = 2, Run = empty },
		},
		Note = function()
			return table.clone(found)
		end,
		After = empty,
	})

	-- A part to paint, before the camera.
	local function stand(): MeshPart
		local part = Instance.new("MeshPart")
		part.Name = "BenchPaint"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CFrame = (Workspace.CurrentCamera :: Camera).CFrame * CFrame.new(0, 0, -6)
		part.Parent = Workspace
		return part
	end
	local function slotsFrom(swatch: number): { ColorsCore.TPaint }
		local slots = {}
		for slot = 1, 4 do
			slots[slot] = ColorsCore.FromSwatch(swatch + slot)
		end
		return slots
	end

	local handle: MeshPart? = nil
	local times: { [string]: any } = {}
	local reading: (() -> ())? = nil
	local function read()
		if reading then reading() end
	end
	local function paint(scale: number, swatch: number): () -> ()
		return function()
			if not handle then return end
			lookPaint.LastBuildMs = 0
			lookPaint.Paint({ handle }, Tune.PAINT_MODEL, slotsFrom(swatch), scale)
			-- Built over the frames to come: read once it is done.
			reading = function()
				if lookPaint.LastBuildMs > 0 then times[`At{scale}xMs`] = lookPaint.LastBuildMs end
			end
		end
	end
	-- Twice: the first also reads the model's paint map and loads its glow.
	table.insert(cases, {
		Name = "paint/look",
		Times = 2,
		Before = function()
			table.clear(times)
			handle = stand()
			return nil
		end,
		Phases = {
			{ Name = "near", Seconds = Tune.PAINT_SECONDS, Run = paint(lookPaint.NEAR_SCALE, 1), Each = read },
			{ Name = "far", Seconds = Tune.PAINT_SECONDS, Run = paint(lookPaint.FAR_SCALE, 6), Each = read },
		},
		Note = function()
			return table.clone(times)
		end,
		After = function()
			if handle then handle:Destroy() end
			handle, reading = nil, nil
		end,
	})

	-- A lobby repainting: as many looks at once, each its own painting.
	local crowd: { MeshPart } = {}
	local allOn: number? = nil
	-- The longest frame while they are painted, and the longest after, in ms, with when it came: only the first is
	-- theirs.
	local painting, later = { Ms = 0, At = 0 }, { Ms = 0, At = 0 }
	local lastAt = 0
	table.insert(cases, {
		Name = "paint/crowd",
		Times = 3,
		Before = function()
			allOn = nil
			painting, later = { Ms = 0, At = 0 }, { Ms = 0, At = 0 }
			lastAt = 0
			for index = 1, Tune.PAINT_CROWD do
				crowd[index] = stand()
			end
			return nil
		end,
		Phases = {
			{ Name = "rest", Seconds = 2 },
			{
				Name = "paint",
				Seconds = Tune.CROWD_SECONDS,
				Run = function()
					for index, part in crowd do
						local model = Tune.PAINT_MODELS[index % #Tune.PAINT_MODELS + 1]
						lookPaint.Paint({ part }, model, slotsFrom(index), lookPaint.NEAR_SCALE)
					end
				end,
				Each = function(elapsed: number)
					local ms = (elapsed - lastAt) * 1000
					lastAt = elapsed
					local longest = if allOn then later else painting
					if ms > longest.Ms then
						longest.Ms, longest.At = ms, elapsed
					end
					if allOn then return end
					for _, part in crowd do
						if not part:FindFirstChildOfClass("SurfaceAppearance") then return end
					end
					allOn = elapsed
				end,
			},
		},
		Note = function()
			return { AllOnSeconds = allOn or "never", Painting = painting, After = later }
		end,
		After = function()
			for _, part in crowd do
				part:Destroy()
			end
			table.clear(crowd)
		end,
	})
end

return Common
