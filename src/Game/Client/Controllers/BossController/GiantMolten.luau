-- The Molten Giant's own moves (a kind of BossController's Giant): the prisms he throws and that stand in the floor, his light through
-- them (the Ray, the Lighthouse, the Overload) and the Meltdown's rings. All his light is told by the server as it comes, apart from the
-- clip it goes with, so none of it starts by a clip here. Utils/moltenShow draws him.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local coreGiantFx = require(script.Parent.Parent.Parent.Utils.coreGiantFx)
local coreGiantShow = require(script.Parent.Parent.Parent.Utils.coreGiantShow)
local creatureFx = require(script.Parent.Parent.Parent.Utils.creatureFx)
local deepPrism = require(script.Parent.Parent.Parent.Utils.deepPrism)
local giantSounds = require(script.Parent.Parent.Parent.Utils.giantSounds)
local moltenShow = require(script.Parent.Parent.Parent.Utils.moltenShow)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local GiantTypes = require(script.Parent.GiantTypes)
local Types = require(script.Parent.Types)

type TGiant = GiantTypes.TGiant
type TBoss = Types.TBoss
type TApi = Types.TApi

local MOLTEN = GiantCore.Molten
local PRISM = MOLTEN.Prism

local Tune = table.freeze({
	-- A blade that landed is the body that stands this near where it was thrown to.
	SAME = 2,
	-- What is left of a prism's health, as its cracks tell it.
	CRACKED = 0.6,
	BREAKING = 0.3,
	-- A blade that landed and got no body by then breaks: nobody could be behind it.
	BODY_WAITS = 1,
	-- He is dead: those that still stand break one after the other, this far apart.
	BREAKS_EVERY = 0.14,
	-- The last of his charge before the light leaves him (deepRay.RUN before Fire, and a little).
	PUSHES = 0.24,
})

type TLeg = { From: Vector3, To: Vector3 }
-- `Off`: how far round from his turning light it was last, degrees in the way it goes.
type TStanding = { State: number, At: Vector3, Off: number? }

-- The prisms standing, by instance id; and the blades on their way, by the name they fly under.
local standing: { [number]: TStanding } = {}
local flying: { { Id: string, At: Vector3, Until: number } } = {}
local thrown = 0
-- The legs told of this frame, lit together as they are all in.
local legs: { TLeg } = {}
-- What was to be heard of the first of three rings, to be taken back if they never come.
local firstRing: any = nil
local litIn, lasts = 0, 0
-- His light is out, or on its way: broken off now, it goes off in his own chest.
local isLit = false
-- How his own light takes him, broken off this Ray: his hands are where that one had them.
local backfire = "Backfire"
local pushesTill, isWhole = 0, false
-- The Lighthouse turns him: from this enemy clock (its clip's own start), this way round.
local spin: { At: number, Way: number, Yaw: number }? = nil
-- The one an Overload is to be broken off by.
local weak: number? = nil

local GiantMolten = {
	Name = "Molten",
	Rise = MOLTEN.Rise.Length,
	Death = MOLTEN.Death.Length,
	Looks = table.freeze({ Body = { "Bone", "Melt" }, Heart = { "Heart", "Lens" }, Eyes = { "Eyes" } }),
	Glass = table.freeze({ Lens = 0.25 }),
	Play = coreGiantShow.Play,
	Stand = coreGiantShow.Stand,
}

-- The throw being told: how many of his crystals it is is known a frame after its clip began. Every one of its clips is the same till they tear loose.
local HURLS = { "Prisms1", "Prisms2", "Prisms", "Prisms4", "Prisms5" }
local hurls: any = nil
local function countThrows(boss: TBoss)
	local order = hurls
	if not order then return end
	hurls = nil
	local many = 0
	for _ in order.Throws do
		many += 1
	end
	local clip = HURLS[math.min(many, #HURLS)]
	if clip == order.Clip then return end
	local id = boss.InstanceId
	local was = EnemiesController.GetTrack(id, order.Clip)
	if not was then return end
	local at = was.TimePosition
	local track = EnemiesController.PlayClip(id, clip, { Fade = 0, Speed = 1 / order.Tempo })
	-- Not in his set: he throws with the one he has.
	if not track then return end
	track.TimePosition = at
	EnemiesController.StopClip(id, order.Clip, 0)
	order.Clip = clip
end

local isMade = false
local function make()
	if isMade then return end
	isMade = true
	deepPrism.Make((ReplicatedStorage.Models :: any).CoreGiant)
end

function GiantMolten.Warm(): boolean
	make()
	return coreGiantFx.Warm() and moltenShow.Warm()
end

local function forget()
	table.clear(standing)
	table.clear(flying)
	table.clear(legs)
	hurls = nil
	isLit = false
	spin = nil
	weak = nil
end

-- Where his hammer's head lands, and the violet crystal: what no bone of his is.
function GiantMolten.Where(giant: TGiant, name: string): (Vector3 | false)?
	if name == "Cross" then return giant.Order.Cross or false end
	if name ~= "Weak" then return nil end
	local one = if weak then standing[weak] else nil
	return if one then one.At else false
end

-- His Ray's crystal broken: his light has its way home to go, and he pushes on till it is there.
function GiantMolten.Struck(): GiantTypes.TStruck?
	local seconds = if isLit then moltenShow.HomeIn() else nil
	return if seconds then { In = seconds, Clip = backfire, Till = pushesTill, IsWhole = isWhole } else nil
end

function GiantMolten.Host(host: coreGiantShow.THost, pool: any)
	make()
	forget()
	moltenShow.Wake()
	coreGiantShow.SetHost(host, pool)
end

function GiantMolten.Step(dt: number)
	coreGiantShow.Step(dt)
	-- His crystals are stepped with his light.
	moltenShow.Step(dt)
end

function GiantMolten.Clear()
	forget()
	moltenShow.Clear()
	coreGiantShow.Clear()
end

-- His crystals go with him: nobody follows their bodies from here on.
function GiantMolten.Gone()
	local after = 0
	local function breaks(id: any, at: Vector3?)
		if at then giantSounds.At("PrismBreaks", at, after) end
		creatureFx.Later(after, function()
			deepPrism.Burst(id)
		end)
		after += Tune.BREAKS_EVERY
	end
	for id, one in standing do
		breaks(id, one.At)
	end
	for _, blade in flying do
		breaks(blade.Id)
	end
	forget()
end

function GiantMolten.Attack(
	_: TApi,
	_: TBoss,
	_: TGiant,
	clip: string,
	_: Vector3,
	_: Vector3,
	_: number,
	tempo: number,
	order: any
)
	order.Clip, order.Tempo = clip, tempo
	order.Throws = {}
	order.Drips = {}
	order.Lines = {}
	if clip == "Stagger" or clip == "Release" then isLit = false end
	if string.sub(clip, 1, 3) == "Ray" then
		backfire, pushesTill, isWhole = "Backfire" .. string.sub(clip, 4), MOLTEN.Ray.Fire - Tune.PUSHES, true
	elseif clip == "Overload" then
		-- He is another way in this than that begins.
		backfire, pushesTill, isWhole = "Backfire", MOLTEN.Overload.Seconds, false
	end
	spin = nil
end

function GiantMolten.Move(
	api: TApi,
	boss: TBoss,
	giant: TGiant,
	move: number,
	index: number,
	from: Vector3,
	to: Vector3,
	value: number,
	tempo: number
)
	if move == EBossMoves.GiantWell then
		api.Schedule(boss, TimeCore.EnemyClock + value, function()
			coreGiantShow.Burst({ { At = to, Radius = tempo } })
			giantSounds.At("Well", to, 0)
		end)
	elseif move == EBossMoves.GiantThrow then
		local order = giant.Order
		if string.sub(order.Clip or "", 1, 6) == "Hammer" then
			order.Drips[index] = { At = to, Radius = tempo }
			giantSounds.At("DripLands", to, value, true)
			return
		end
		thrown += 1
		local blade = { Id = `Blade{thrown}`, At = to, Until = TimeCore.EnemyClock + value + Tune.BODY_WAITS }
		table.insert(flying, blade)
		if order.Throws then
			order.Throws[index] = blade
			-- As many blades leave his back as are thrown: told now, before the first is loose.
			if string.sub(order.Clip or "", 1, 6) == "Prisms" then hurls = order end
		end
	elseif move == EBossMoves.LightLeg then
		table.insert(legs, { From = from, To = to })
		litIn, lasts = value, tempo
	elseif move == EBossMoves.LightTurns then
		-- 1 to his left, 2 to his right.
		local way = if index == 1 then 1 else -1
		isLit = true
		spin = { At = TimeCore.EnemyClock + tempo - MOLTEN.Lighthouse.Light, Way = way, Yaw = value }
		moltenShow.Turns(value, way, tempo)
	elseif move == EBossMoves.LavaRing then
		-- Not every blow has one: none comes where nobody would have a way through it.
		if tempo > 0 then
			-- The first is told before the clip it comes in begins, and the clip would take it for one of the last one's.
			local call = giantSounds.At("RingRuns", giant.Root, tempo, index > 1)
			if index == 1 then firstRing = call end
		end
		moltenShow.Ring(index, value, math.atan2(to.X - from.X, to.Z - from.Z), tempo)
	elseif move == EBossMoves.HammerLine then
		local order = giant.Order
		if index == 0 then
			order.Cross = to
		elseif order.Lines then
			order.Lines[index] = { From = from, To = to }
		end
	elseif move == EBossMoves.BreakOff then
		giantSounds.Drop(firstRing)
		table.clear(legs)
		spin = nil
		moltenShow.Break(isLit)
	end
end

-- How far the light has taken him round, on top of where he looked as it began.
function GiantMolten.Turned(now: number): number
	local turning = spin
	if not turning then return 0 end
	return math.rad(GiantCore.LightTurn(now - turning.At)) * turning.Way
end

local function light(id: number, was: number, state: number)
	local lit, before = bit32.band(state, 3), bit32.band(was, 3)
	if lit ~= before then
		if before == PRISM.Blazing then deepPrism.Blaze(id, 0) end
		if before == PRISM.Violet then deepPrism.Weak(id, false) end
		if lit == PRISM.Blazing then deepPrism.Blaze(id, MOLTEN.Ray.Fire - MOLTEN.Ray.Shown) end
		if lit == PRISM.Violet then
			deepPrism.Weak(id, true)
			weak = id
		end
	end

	local cracks = bit32.band(state, 12)
	if cracks == bit32.band(was, 12) then return end
	deepPrism.Hurt(id, if cracks == 0 then 1 elseif cracks == PRISM.Cracked then Tune.CRACKED else Tune.BREAKING)
end

local function arrives(id: number, at: Vector3)
	for index, blade in flying do
		if (blade.At - at).Magnitude > Tune.SAME then continue end
		table.remove(flying, index)
		deepPrism.Name(blade.Id, id)
		return
	end

	deepPrism.Stand(id, at)
end

-- His turning light goes over a crystal.
local function meets(root: Vector3)
	local turning = spin
	if not turning then return end
	local now = TimeCore.EnemyClock
	local isOut = now - turning.At > MOLTEN.Lighthouse.Light
	local yaw = turning.Yaw + GiantMolten.Turned(now)
	for _, one in standing do
		local away = one.At - root
		local turn = (math.atan2(away.X, away.Z) - yaw) * turning.Way
		local off = math.deg(math.atan2(math.sin(turn), math.cos(turn)))
		local was = one.Off
		one.Off = off
		if isOut and was and was > 0 and off <= 0 and was - off < 45 then
			giantSounds.At("LightOnPrism", one.At, 0, true)
		end
	end
end

function GiantMolten.StepBody(_: TApi, boss: TBoss, giant: TGiant)
	countThrows(boss)
	meets(giant.Root)
	if #legs > 0 then
		isLit = true
		moltenShow.Light(table.clone(legs), litIn, lasts)
		-- Each but the first comes out of a crystal.
		for index = 2, #legs do
			giantSounds.At("LightOnPrism", legs[index].From, litIn, true)
		end
		table.clear(legs)
	end

	for id, dataId in EnemiesController.GiantParts do
		if dataId ~= EEnemiesIds.GiantPrism then continue end
		local known = standing[id]
		if not known then
			local at = EnemiesController.GetPosition(id)
			if not at then continue end
			known = { State = 0, At = at, Off = nil }
			standing[id] = known
			giantSounds.At("PrismLands", at, 0)
			arrives(id, at)
		end
		local state = EnemiesController.BossStates[id] or 0
		if state == known.State then continue end
		light(id, known.State, state)
		known.State = state
	end

	for index = #flying, 1, -1 do
		if TimeCore.EnemyClock < flying[index].Until then continue end
		deepPrism.Burst(flying[index].Id)
		table.remove(flying, index)
	end

	for id in standing do
		if EnemiesController.GiantParts[id] then continue end
		giantSounds.At("PrismBreaks", standing[id].At, 0)
		standing[id] = nil
		deepPrism.Burst(id)
	end
end

return GiantMolten
