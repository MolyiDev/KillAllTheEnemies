-- The Stone Heart passive as every client sees it: a bitten statue knocked by the bite, chips of it flying into its
-- biters' faces, and chips off a bitten Gargoyle the same way (Utils/statueFx). Steps the statues too, so they are
-- drawn with no Gargoyle kind's slot cast yet. And the class's flight: every Gargoyle showing its wings (their class
-- is the server's word: EquipmentWearController.ClassOf; SHOW / HIDE, AreMarksShown) flies on them instead of walking,
-- a stud off the floor as a Lich glides (BodyPoseController.Glide, winged: its wingbeat), its steps hushed. Every beat is
-- heard as its wings come down (Flap) and blows the floor's dust out under it as the stroke ends (Gust: wingsFx); a
-- hop's or a push's hard stroke, a landing and a stop each have their cue, the statue's own wings' (Sounds.md, the
-- Gargoyle class).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local statueFx = require(script.Parent.Parent.Parent.Parent.Utils.statueFx)
local wingsFx = require(script.Parent.Parent.Parent.Parent.Utils.wingsFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- Who flies is looked at this often (real seconds).
	LOOK_EVERY = 0.5,
	-- The local player's pad on a hop and a landing (by its strength).
	BUZZ = 0.22,
	BUZZ_SECONDS = 0.08,
})

-- Each of the body's cues' sound: the statue's own wings' (Sounds.md, the Gargoyle class). A beat's is on its way
-- down (Flap), a hop's or a push's hard stroke's in its place (Surge: the hop and the push themselves are silent, or
-- their sound came before the stroke it belongs to), a landing's and a stop's at once (the wings are thrown wide at
-- once).
local SOUNDS = table.freeze({
	Flap = "StatueFlap",
	Surge = "StatueLeap",
	Land = "StatueBrake",
	Brake = "StatueBrake",
})

-- The cues of a beat itself (the rest are the body's: a hop, a landing, a stop).
local BEATS = table.freeze({ Flap = true, Surge = true, Gust = true })

local StoneHeart = {}

local lookedAt = -math.huge
-- The characters flying on their wings at the last look.
local flying: { [Model]: true } = {}
local seen: { [Model]: true } = {}

-- `character` flies on its wings (its glide winged, its steps hushed), or (false) walks again.
local function wear(character: Model, isOn: boolean)
	BodyPoseController.Glide(character, isOn, true)
	FootstepsController.Hush(character, isOn)
end

-- The flight goes on every character whose class has this passive and shows its wings, and off one that no longer does.
local function lookAtFlyers()
	table.clear(seen)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local class = DataCore.Classes.ById[EquipmentWearController.ClassOf(player)]
		local passive = if class then class.Passive else nil
		if not character or not passive or passive.Kind ~= "StoneHeart" then continue end
		if not EquipmentWearController.AreMarksShown(player) then continue end
		seen[character] = true
		if flying[character] then continue end
		flying[character] = true
		wear(character, true)
	end
	for character in flying do
		if seen[character] then continue end
		flying[character] = nil
		wear(character, false)
	end
end

-- A cue of a flying body: its sound at its wings (a Gust has none: the Flap before it is the stroke's) and its look
-- (wingsFx), and the local player's pad on a hop or a landing.
local function voice(model: Model, cue: string, strength: number)
	local sound = SOUNDS[cue]
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	-- A cast holding the wings (clenched, or thrown wide over a roar): no beat is seen, so none is heard or drawn.
	if BEATS[cue] and EquipmentWearController.AreWingsHeld(model) then return end
	if sound then Cues.Play(sound, wingsFx.Back(root)) end
	wingsFx.Cue(root, cue, strength)
	if model == Local.Character and (cue == "Hop" or cue == "Land") then
		GamepadController.Rumble(Tune.BUZZ * math.clamp(strength, 0.4, 1), Tune.BUZZ_SECONDS)
	end
end

function StoneHeart.Step(_: number, dt: number)
	local now = os.clock()
	if now - lookedAt >= Tune.LOOK_EVERY then
		lookedAt = now
		lookAtFlyers()
	end
	statueFx.Step(dt)
end

BodyPoseController.GlideCued:Connect(function(model: Model, cue: string, strength: number)
	if not flying[model] then return end
	voice(model, cue, strength)
end)

ServerNetworkAbilities.StatueBitten.On(function(id: number, ids: { number })
	statueFx.Bitten(id, ids)
end)
ServerNetworkAbilities.GargoyleBitten.On(function(characterId: number, ids: { number })
	statueFx.CharacterBitten(characterId, ids)
end)

return StoneHeart :: Types.TPassive
