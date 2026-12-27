-- What rides on the monsters or flies at them (a burn's flames, a chill's mist and ice, bolts and flares and what they
-- burn, sparks jumping between bodies, the bits a hit knocks off) held while the match's clock is stopped, and slowed
-- with it: a boss's entrance freezes the crowd, and its fire with it. One place for all of them: a kit is handed to
-- Kit as it is made, an emitter of a module's own to Add, and its beats are timed on Now. Written only as the clock
-- changes, so a match running costs nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local kitLayers = require(script.Parent.kitLayers)
local scaledEmitters = require(script.Parent.scaledEmitters)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local heldFx = {}

-- An ease writes every emitter at most once a step of it, landing on 0 and 1 exactly.
local STEP = 0.05

local kits: { kitLayers.TKit } = {}
local riding = scaledEmitters.New()
local isCrowdHidden = false
-- The clock (Now) as its scale was last changed, the os.clock it was changed at, and that scale.
local clock, changedAt = os.clock(), os.clock()
local scale = TimeCore.TimeScale
-- The scale the kits were last written at.
local written = 1

-- os.clock with the match's stops taken out of it. Never compared with os.clock itself.
function heldFx.Now(): number
	return clock + (os.clock() - changedAt) * scale
end

-- What a pool of thrown pieces is stepped at (thrownPieces.Step).
function heldFx.Scale(): number
	return scale
end

-- Whether what follows the bodies has nothing to do: they stand still, and what is on them hangs where it was. Not
-- while the crowd is out of the picture, when each must see its body gone.
function heldFx.IsResting(): boolean
	return scale <= 0.01 and not isCrowdHidden
end

local function write(asked: number)
	written = asked
	for _, kit in kits do
		kitLayers.SetTimeScale(kit, asked)
	end
	scaledEmitters.Set(riding, asked)
end

-- `kit`, held with the match from now on.
function heldFx.Kit(kit: kitLayers.TKit): kitLayers.TKit
	table.insert(kits, kit)
	kitLayers.SetTimeScale(kit, written)
	return kit
end

-- One emitter of a module's own (a copy riding a body or a bolt), at the TimeScale it was authored with.
function heldFx.Add(emitter: ParticleEmitter)
	scaledEmitters.Add(riding, emitter)
end

function heldFx.AddAll(instance: Instance)
	scaledEmitters.AddAll(riding, instance)
end

-- A body lets go of its emitters: what they threw goes at once in a stopped match, or it would hang with nothing under
-- it.
function heldFx.LetGo(emitter: ParticleEmitter)
	if scale <= 0.01 then emitter:Clear() end
end

-- The crowd out of the picture, or back in it (EnemiesController.HideCrowd): what hung round it goes with it.
function heldFx.SetCrowdHidden(isHidden: boolean)
	isCrowdHidden = isHidden
	if not isHidden then return end
	for emitter in riding.Authored do
		emitter:Clear()
	end
	for _, kit in kits do
		for emitter in kit.AuthoredScales do
			emitter:Clear()
		end
	end
end

TimeCore.OnTimeScaleChange:Connect(function(asked: number)
	local now = os.clock()
	clock += (now - changedAt) * scale
	changedAt, scale = now, asked
	local clamped = math.clamp(asked, 0, 1)
	if clamped == written then return end
	if clamped ~= 0 and clamped ~= 1 and math.abs(clamped - written) < STEP then return end
	write(clamped)
end)

return heldFx
