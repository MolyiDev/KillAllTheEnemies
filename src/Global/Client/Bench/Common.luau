-- The cases both places have, worked out from the game's own lists, so whatever is added to them is measured with no
-- line here: the screens (every GamepadController.Screen with a Bench), the guns, the classes' abilities, the looks
-- and the worn pieces' tricks.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local lookPaint = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lookPaint)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local Kit = require(script.Parent.Kit)
local Types = require(script.Parent.Types)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local frameCosts = require(ReplicatedStorage.GlobalShared.Utils.frameCosts)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)

type TCase = Types.TCase
type TPhase = Types.TPhase

local Common = {}

local Tune = table.freeze({
	OPEN_SECONDS = 1.2,
	-- By quick turns: a half's length, how much of its start is not counted, the least frames that make one, and the whole.
	QUICK_SECONDS = 0.7,
	QUICK_SETTLE = 0.12,
	QUICK_LEAST = 3,
	QUICK_WHOLE = 42,
	SCREEN_SECONDS = 2.5,
	SHUT_SECONDS = 0.8,
	FIRE_SECONDS = 3,
	CAST_SECONDS = 1.2,
	MIN_OUT = 1.5,
	MAX_OUT = 9,
	LOOK_SECONDS = 3,
	TRICK_SECONDS = 3,
	-- One whose show goes on past that: the spiderlings live their LIFE and burst.
	TRICK_SECONDS_OF = table.freeze({
		Hatch = TricksCore.TRICKS.Hatch.LIFE + 3,
		WarCall = TricksCore.TRICKS.WarCall.SECONDS + 3,
		-- Its coins out, down and cold.
		Hoard = 6,
	}) :: { [string]: number },
	-- The emote wheel stood open, and its way out.
	WHEEL_SECONDS = 2.5,
	WHEEL_SHUT_SECONDS = 1,
	-- What an emote is given past its own length: the server's answer, and its last pose let go.
	EMOTE_ROOM = 1,
	-- A dance goes on until its dancer moves: so long of it, a whole round of the longest and into its second.
	DANCE_SECONDS = 15,
	-- Several at it at once, and how long the copies' coming is let settle first.
	TOGETHER_SECONDS = 7,
	COPIES_SECONDS = 1,
	-- A whole pair, its run at each other included.
	PAIR_SECONDS = 6,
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

-- Each trick's word in the console (`trick`).
local TRICK_WORDS: { [string]: string } = table.freeze({
	Roar = "roar",
	BoneShield = "shield",
	Stomp = "stomp",
	Impale = "impale",
	SoulJar = "jar",
	Trophies = "trophy",
	Service = "goober",
	CrystalPull = "crystals",
	Hatch = "hatch",
	WarCall = "horn",
	Hoard = "hoard",
})
-- Those that play of themselves while their piece is worn.
local WORN_TRICKS: { [string]: true } = table.freeze({ Bite = true, SilkTrail = true })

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
				-- As a run's ladder has it ready before it is drawn (WeaponRunController).
				warmAssets.Gun(id, 0)
				local why = ready()
				if why then return why end
				hold(string.lower(key), id)
				wait(2)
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
				warmAssets.ForgetGun(id, 0)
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
		-- A new one is never measured as a walk in silence.
		if not word and not WORN_TRICKS[trick] then warn(`[bench] no word for the trick {trick} (TRICK_WORDS)`) end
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
					Seconds = Tune.TRICK_SECONDS_OF[trick] or Tune.TRICK_SECONDS,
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

-- A pair's emote whole, with a copy of the player's own body as the other one (EmotesController.ShowPair).
local function pairCase(name: string, id: number, luck: number, ready: () -> string?): TCase
	local isShown = false
	return {
		Name = name,
		Times = 2,
		Before = function()
			isShown = false
			return ready()
		end,
		Phases = {
			{
				Name = "both",
				Seconds = Tune.PAIR_SECONDS,
				Run = function()
					isShown = EmotesController.ShowPair(id, luck)
				end,
			},
		},
		IsUp = function(): boolean
			return isShown
		end,
	}
end

-- Every emote owned and told of already, so the lobby's toasts of them come over no other case.
function Common.GiveEmotes()
	Kit.Command("emote give all")
	wait(1)
	for id in EmotesController.Untold() do
		EmotesController.MarkTold(id)
	end
end

-- The local player at emote `id` with `count` more round them (EmotesController.ShowDancers), once they are there.
local function togetherCase(name: string, id: number, count: number, ready: () -> string?): TCase
	local isShown = false
	return {
		Name = name,
		Before = function()
			isShown = false
			return ready()
		end,
		Phases = {
			{
				Name = "they come",
				Seconds = Tune.COPIES_SECONDS,
				Run = function()
					isShown = EmotesController.ShowDancers(id, count)
				end,
			},
			{ Name = "together", Seconds = Tune.TOGETHER_SECONDS },
		},
		IsUp = function(): boolean
			return isShown
		end,
		After = EmotesController.DropDancers,
	}
end

-- The wheel opened and shut, then every emote played, all of them given for it (BenchService puts the save back): one of a
-- pair's is its hand held out for as long as nobody answers, then the whole of it, a dap at each luck.
-- `others`: how many more than the player may dance here at once.
function Common.Emotes(cases: { TCase }, ready: () -> string?, others: number)
	local wasOpen = false
	table.insert(cases, {
		Name = "emote/wheel",
		Times = 2,
		Before = function()
			wasOpen = false
			local why = ready()
			if why then return why end
			Common.GiveEmotes()
			return nil
		end,
		Phases = {
			{
				Name = "open",
				Seconds = Tune.WHEEL_SECONDS,
				Run = function()
					EmotesController.Wheel.Open()
				end,
				Each = function()
					-- What it does to the view while it is up, and nothing else in the bench.
					if UiFade.Middle() < 0.5 then wasOpen = true end
				end,
			},
			{
				Name = "shut",
				Seconds = Tune.WHEEL_SHUT_SECONDS,
				Run = function()
					EmotesController.Wheel.Shut()
				end,
			},
		},
		IsUp = function(): boolean
			return wasOpen
		end,
	})
	for _, emote in DataCore.Emotes.All do
		local isPair = emote.Kind == "Pair"
		local hasPlayed = false
		table.insert(cases, {
			Name = `emote/{emote.Name}`,
			Times = 2,
			Before = function()
				hasPlayed = false
				local why = ready()
				if why then return why end
				Common.GiveEmotes()
				return nil
			end,
			Phases = {
				{
					Name = if isPair then "hand out" else "play",
					Seconds = (
						if isPair then EmotesCore.OFFER_SECONDS else math.min(emote.Seconds, Tune.DANCE_SECONDS)
					) + Tune.EMOTE_ROOM,
					Run = function()
						EmotesController.Play(emote.Id)
					end,
					Each = function()
						if EmotesController.Of(Players.LocalPlayer) then hasPlayed = true end
					end,
				},
			},
			IsUp = function(): boolean
				return hasPlayed
			end,
			After = EmotesController.Stop,
		})
		if not isPair then continue end
		for name, luck in if emote.Id == EEmotesIds.Dap then EDapLuck else { Plain = EDapLuck.Plain } do
			table.insert(cases, pairCase(`emote/{emote.Name}/{name}`, emote.Id, luck, ready))
		end
	end
	table.insert(cases, togetherCase("emote/together/joined", EEmotesIds.CopyMe, others, ready))
	table.insert(cases, togetherCase("emote/together/dancing", EEmotesIds.Floss, others, ready))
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

-- ============================== By quick turns ==============================

-- One thing of the picture, or of what we run: `Off` takes it out and returns what puts it back; `Start` before its turns,
-- and what it returns after them.
export type TPart = { Name: string, Off: () -> () -> (), Start: (() -> () -> ())? }

-- What costs a few ms, turned off and on every QUICK_SECONDS: some thirty pairs in one stretch, each half by its middle
-- frame, so a freeze or a busy second falls on one pair alone. The answer is in the case's note, read by
-- tools/bench/turns.py: what the thing costs (a plus) by the pairs' mean, and its error. `lead` is what is played first.
-- Never the first case after a join: it reads 4 ms that are not there.
function Common.Quick(name: string, part: TPart, before: (() -> string?)?, lead: { TPhase }, after: (() -> ())?): TCase
	local undo: (() -> ())? = nil
	local finish: (() -> ())? = nil
	-- The middle frame of each half with it and without, in the order they came.
	local withIt: { number }, without: { number } = {}, {}
	local frames: { number } = {}
	local half, startedAt, lastAt = 0, 0, 0

	local function put(isWith: boolean)
		if isWith == (undo == nil) then return end
		if undo then
			undo()
			undo = nil
		else
			undo = part.Off()
		end
	end
	local function endHalf()
		if half == 0 or #frames < Tune.QUICK_LEAST then return end
		table.sort(frames)
		table.insert(if undo then without else withIt, frames[math.ceil(#frames / 2)])
	end
	local function step()
		local now = os.clock()
		local ms = (now - lastAt) * 1000
		lastAt = now
		if half > 0 and now - startedAt < Tune.QUICK_SECONDS then
			-- The switch itself is in the first frames.
			if now - startedAt > Tune.QUICK_SETTLE then table.insert(frames, ms) end
			return
		end
		endHalf()
		table.clear(frames)
		half += 1
		startedAt = now
		-- With, without, without, with: a crowd that thins falls on both alike.
		put(half % 4 < 2)
	end

	local phases = table.clone(lead)
	table.insert(phases, {
		Name = "by turns",
		Seconds = Tune.QUICK_WHOLE,
		Run = function()
			if part.Start then finish = part.Start() end
			half, lastAt = 0, os.clock()
			table.clear(withIt)
			table.clear(without)
		end,
		Each = step,
	})
	return {
		Name = name,
		Before = before,
		Phases = phases,
		After = function()
			put(true)
			if finish then finish() end
			finish = nil
			if after then after() end
		end,
		Note = function()
			local count = math.min(#withIt, #without)
			if count < 2 then return { Pairs = count } end
			local sum, sumWith = 0, 0
			for index = 1, count do
				sum += withIt[index] - without[index]
				sumWith += withIt[index]
			end
			local mean, off = sum / count, 0
			for index = 1, count do
				off += (withIt[index] - without[index] - mean) ^ 2
			end
			return {
				Pairs = count,
				With = sumWith / count,
				Costs = mean,
				Error = math.sqrt(off / (count - 1) / count),
			}
		end,
	}
end

-- The per-frame hooks of these labels (frameLabel) held still, several in a row as one thing: what our code costs, the
-- engine's share of it too.
function Common.Held(labels: { string }): TPart
	return {
		Name = `hook {labels[1]}`,
		Off = function()
			for _, label in labels do
				frameCosts.Held[label] = true
			end
			return function()
				for _, label in labels do
					frameCosts.Held[label] = nil
				end
			end
		end,
	}
end

return Common
