-- The Phylactery drawn: the soul of every body dying near its wearer pulled up out of it and streaking into the jar,
-- which takes it with a cold pop (its fire surging, the skull nodding, the lid hopping) and fills, its fire growing
-- from embers to its full height and its glow with it; near full it rattles, trembles and leaks motes. Full, it is
-- thrown open in a column of soul fire, the skull rising in it, and its rays fly from the skull's eyes, the skull
-- turning to each body they strike; then the lid is slammed shut in a puff of the iron's dark. Out of play (the lobby
-- past the range) it floats full and calm. Souls, fire and rays are in the colour its soul fire is painted
-- (Local.GlowOf), the soul's blue for its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local soulJarFx = require(script.Parent.Parent.Parent.Parent.Utils.soulJarFx)
local Local = require(script.Parent.Parent.Local)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local JAR = TricksCore.TRICKS.SoulJar
local FIRED = TricksCore.FIRED
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Where its sounds live (Sounds.Equipment.Lich: Assets/sounds/Review/Phylactery).
	SOUNDS = "Equipment.Lich",
	-- A body's chest over its feet: where its soul leaves it and a ray strikes it.
	CHEST = 2.6,
	-- The glow (its mask's strength): its level from empty to full, pulsing up to PULSE either side full; open, held
	-- at OPEN pulsing OPEN_PULSE; a flare on each soul, each ray and the opening.
	EMPTY = 0.4,
	FULL = 2.6,
	PULSE = 0.5,
	OPEN = 5,
	OPEN_PULSE = 1.5,
	CAUGHT_FLARE = 2.5,
	CAUGHT_SECONDS = 0.3,
	RAY_FLARE = 3,
	RAY_SECONDS = 0.2,
	RELEASE_FLARE = 9,
	RELEASE_SECONDS = 0.7,
	-- Motes leak from this full on, all of them open.
	LEAK_FROM = 0.7,
	-- Felt as { magnitude, seconds }: the opening, the lid slammed, each ray (the wearer's own only).
	RELEASE_SHAKE = { 1.4, 0.4 },
	SHUT_SHAKE = { 0.5, 0.18 },
	RAY_SHAKE = { 0.25, 0.08 },
	-- The lid's middle over the jar's: where it is slammed.
	LID = 0.7,
})

-- A body's jar as it is drawn: the fill told (-1: out of play) and the souls caught since, whether it is open.
type TJar = { Told: number, Caught: number, IsOpen: boolean }

local SoulJar = {}

local jars: { [Model]: TJar } = {}

local function jarOf(character: Model): TJar
	local jar = jars[character]
	if not jar then
		jar = { Told = -1, Caught = 0, IsOpen = false }
		jars[character] = jar
	end
	return jar
end

-- How full `jar` is drawn: full and calm out of play.
local function fillOf(jar: TJar): number
	if jar.Told < 0 then return 1 end
	return math.min(jar.Told + jar.Caught / JAR.FULL, 1)
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(Tune.SOUNDS, name, at)
end

-- The glow held for how full and open the jar is.
local function hold(character: Model, jar: TJar)
	if jar.IsOpen then
		Local.Hold(character, "SoulJar", Tune.OPEN, Tune.OPEN_PULSE)
		return
	end
	if jar.Told < 0 then
		Local.Hold(character, "SoulJar", nil)
		return
	end
	local fill = fillOf(jar)
	Local.Hold(character, "SoulJar", Tune.EMPTY + (Tune.FULL - Tune.EMPTY) * fill, Tune.PULSE * fill * fill)
end

local function show(character: Model, jar: TJar)
	EquipmentWearController.JarFill(character, if jar.IsOpen then 1 else fillOf(jar), jar.Told >= 0)
	hold(character, jar)
end

local function middleOf(character: Model): Vector3?
	if not character.Parent then return nil end
	local middle = EquipmentWearController.JarPoints(character)
	return middle
end

-- A soul pulled out of the body whose feet are at `at`, flown into `character`'s jar.
local function soul(character: Model, at: Vector3, isSelf: boolean)
	local jar = jarOf(character)
	soulJarFx.Soul(at + UP * Tune.CHEST, function(): Vector3?
		return middleOf(character)
	end, function()
		if jar.IsOpen then return end
		jar.Caught += 1
		show(character, jar)
		EquipmentWearController.JarCaught(character)
		Local.Flare(character, "SoulJar", Tune.CAUGHT_FLARE, Tune.CAUGHT_SECONDS, os.clock())
		local middle = middleOf(character)
		if middle then play("Catch", middle) end
	end, isSelf and Local.IsFirstPerson(character))
	play("Lift", at + UP * Tune.CHEST)
end

local function release(character: Model, isSelf: boolean)
	local jar = jarOf(character)
	jar.IsOpen = true
	jar.Told = 0
	jar.Caught = 0
	show(character, jar)
	EquipmentWearController.JarOpen(character, true)
	Local.Flare(character, "SoulJar", Tune.RELEASE_FLARE, Tune.RELEASE_SECONDS, os.clock())
	local middle = middleOf(character)
	if not middle then return end
	soulJarFx.Release(middle, isSelf and Local.IsFirstPerson(character))
	Local.Shake(middle, Tune.RELEASE_SHAKE, if isSelf then 1 else 0.4)
	play("Release", middle)
end

local function shut(character: Model, isSelf: boolean)
	local jar = jarOf(character)
	jar.IsOpen = false
	EquipmentWearController.JarOpen(character, false)
	local middle = middleOf(character)
	if not middle then return end
	-- The lid comes down over the next frames: its puff where it lands.
	local lid = middle + UP * Tune.LID
	soulJarFx.Shut(lid, isSelf and Local.IsFirstPerson(character))
	if isSelf then Local.Shake(lid, Tune.SHUT_SHAKE) end
	play("Shut", lid)
end

local function ray(character: Model, at: Vector3, isSelf: boolean)
	local target = at + UP * Tune.CHEST
	EquipmentWearController.JarRay(character, target)
	Local.Flare(character, "SoulJar", Tune.RAY_FLARE, Tune.RAY_SECONDS, os.clock())
	local function eyesOf(): CFrame?
		if not character.Parent then return nil end
		local _, eyes = EquipmentWearController.JarPoints(character)
		return eyes
	end
	soulJarFx.Ray(eyesOf, target, isSelf and Local.IsFirstPerson(character))
	play("Strike", target)
	local eyes = eyesOf()
	if not eyes then return end
	if isSelf then Local.Shake(eyes.Position, Tune.RAY_SHAKE) end
	play("Ray", eyes.Position)
end

local function fired(what: number, character: Model, at: Vector3, isSelf: boolean)
	if what == FIRED.Soul then
		soul(character, at, isSelf)
	elseif what == FIRED.SoulTwice then
		soul(character, at, isSelf)
		soul(character, at + Vector3.new(0.4, 0.3, 0.4), isSelf)
	elseif what == FIRED.Release then
		release(character, isSelf)
	elseif what == FIRED.SoulRay then
		ray(character, at, isSelf)
	elseif what == FIRED.SoulFill then
		local jar = jarOf(character)
		if jar.IsOpen then shut(character, isSelf) end
		jar.Told = at.X
		jar.Caught = 0
		show(character, jar)
	end
end

function SoulJar.Fired(what: number, character: Model, _root: BasePart, at: Vector3, isSelf: boolean)
	soulJarFx.Painted(Local.GlowOf(character, "SoulJar"), function()
		fired(what, character, at, isSelf)
	end)
end

function SoulJar.Step(_dt: number, _now: number)
	for character, jar in jars do
		if not character.Parent then
			jars[character] = nil
			soulJarFx.Drop(character)
			continue
		end
		local fill = fillOf(jar)
		local share = if jar.IsOpen
			then 1
			elseif jar.Told < 0 then 0
			else math.clamp((fill - Tune.LEAK_FROM) / (1 - Tune.LEAK_FROM), 0, 1)
		soulJarFx.Leak(
			character,
			if share > 0 and not Local.IsFirstPerson(character) then middleOf(character) else nil,
			share,
			Local.GlowOf(character, "SoulJar")
		)
	end
	soulJarFx.Step()
end

return SoulJar
