-- A voice out of a mouth, as a HOLLOW cone: twelve small jets stand round the way it faces and lean out of it, so at a lens it is turned to what
-- they blow goes past on every side and the face is read through the middle (VFX.md 132).
local Players = game:GetService("Players")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local Piece = require(script.Parent.Piece)

local Jets = {}

local Tune = table.freeze({
	JETS = 12,
	-- Over her brow (a jet leaning up this far) a share of what the others throw.
	BROW = 0.45,
	BROW_SHARE = 0.3,
	SHARE = 1.25,
	-- Of it all, by tier: under a voice of one particle at a time fxBudget thins nothing.
	TIERS = table.freeze({ 0.45, 0.7, 1 }),
	-- What flies is smaller as it nears the lens: this much of it gone by its end.
	SHRINK = 0.6,
})
-- Her screech's own layers (Effects.SpiderFx.Screech), sized for a lens near by: how many a second a jet, how big, how
-- fast, how wide, and how much of its life.
local LAYERS = table.freeze({
	{ Name = "Streak", Rate = 9, Size = 0.62, Fast = 0.62, Spread = 9, Life = 1 },
	{ Name = "Breath", Rate = 11, Size = 0.46, Fast = 0.62, Spread = 13, Life = 0.8 },
	{ Name = "Spit", Rate = 6, Size = 0.62, Fast = 0.7, Spread = 15, Life = 0.8 },
	{ Name = "Shreds", Rate = 1.3, Size = 0.55, Fast = 0.9, Spread = 14, Life = 0.8 },
})

type TJet = { Emitter: ParticleEmitter, Rate: number, Owed: number }
export type TJets = { Mouth: Part, Jets: { TJet } }
-- As Types.TVoice has them.
-- `Brow`: the share over the brow, `Shrink`: how much of its size a piece has lost by its end (nil: the house's).
export type TLook = { Size: number, Rate: number, Clear: number, Open: { number }, Brow: number?, Shrink: number? }

-- One layer of her screech for a voice of size `big`.
local function newJet(
	template: ParticleEmitter,
	look: typeof(LAYERS[1]),
	big: number,
	at: Attachment,
	shrink: number
): ParticleEmitter
	local emitter = template:Clone()
	local keys = {}
	for i, key in emitter.Size.Keypoints do
		local scale = look.Size * big * (1 - shrink * key.Time)
		keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	emitter.Size = NumberSequence.new(keys)
	if look.Life ~= 1 then
		emitter.Lifetime = NumberRange.new(emitter.Lifetime.Min * look.Life, emitter.Lifetime.Max * look.Life)
	end
	local fast = look.Fast * (0.7 + 0.3 * big)
	emitter.Speed = NumberRange.new(emitter.Speed.Min * fast, emitter.Speed.Max * fast)
	emitter.SpreadAngle = Vector2.new(look.Spread, look.Spread)
	emitter.Enabled = false
	emitter.Parent = at
	return emitter
end

-- The jets of a voice of look `data` out of `kit` (Effects.SpiderFx.Screech). `paints`: another's colours by layer; one that has none is not blown.
function Jets.New(
	data: TLook,
	kit: Instance,
	holder: Instance,
	pace: (() -> ())?,
	paints: { [string]: ColorSequence }?
): TJets
	local jets: TJets = { Mouth = Piece.Unseen("Voice", Vector3.one * 0.2, holder), Jets = {} }
	local tier = Tune.TIERS[GraphicsQualityController.Tier()]
	for i = 1, Tune.JETS do
		-- Round the mouth's way from straight up, over her brow. Its frame's -Z is that way, so all twelve are laid once.
		local round = (i - 0.5) / Tune.JETS * 2 * math.pi
		local lean = math.rad(if i % 2 == 0 then data.Open[1] else data.Open[2])
		local out = Vector3.new(math.sin(round) * math.sin(lean), math.cos(round) * math.sin(lean), -math.cos(lean))
		local at = Instance.new("Attachment")
		at.Name = "Jet"
		at.CFrame = CFrame.fromMatrix(out * data.Clear, out:Cross(Vector3.yAxis).Unit, out)
		at.Parent = jets.Mouth
		local share = (if math.cos(round) > Tune.BROW then (data.Brow or Tune.BROW_SHARE) else Tune.SHARE)
			* data.Rate
			* tier
		for _, look in LAYERS do
			local template = kit:FindFirstChild(look.Name)
			if not template or not template:IsA("ParticleEmitter") then continue end
			local paint = if paints then paints[look.Name] else nil
			if paints and not paint then continue end
			local emitter = newJet(template, look, data.Size, at, data.Shrink or Tune.SHRINK)
			if paint then emitter.Color = paint end
			table.insert(jets.Jets, {
				Emitter = emitter,
				Rate = look.Rate * share,
				Owed = i / Tune.JETS,
			})
		end
		if pace then pace() end
	end
	return jets
end

-- Out of `at` along `way`, `hard` as hard, for `dt` seconds.
function Jets.Step(jets: TJets, at: Vector3, way: Vector3, hard: number, dt: number)
	jets.Mouth.CFrame = CFrame.lookAlong(at, way)
	local owed = hard * dt
	for _, jet in jets.Jets do
		local total = jet.Owed + jet.Rate * owed
		local count = math.floor(total)
		jet.Owed = total - count
		if count > 0 then fxBudget.Emit(jet.Emitter, count, at) end
	end
end

function Jets.Clear(jets: TJets)
	for _, jet in jets.Jets do
		jet.Emitter:Clear()
	end
end

return Jets
