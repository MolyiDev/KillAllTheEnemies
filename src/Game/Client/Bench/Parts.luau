-- What of a fight costs what: each part of the picture (the shadows, the lights, the crowd, a folder or a kind of prop of the
-- map) and how to take it out of it for a moment. Only drawn away, on this client: what stands there still stands there.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Common = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Bench.Common)
local brokenFloor = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.brokenFloor)
local creatureFx = require(script.Parent.Parent.Utils.creatureFx)
local enemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local silkLine = require(script.Parent.Parent.Utils.silkLine)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local Parts = {}

type TPart = Common.TPart

local function of(roots: { Instance }, class: string): { any }
	local list = {}
	for _, root in roots do
		if root:IsA(class) then table.insert(list, root) end
		for _, found in root:QueryDescendants(class) do
			table.insert(list, found)
		end
	end
	return list
end

-- `property` of every one of `list` at `value`, until what it returns is called.
local function set(list: { any }, property: string, value: any): () -> ()
	local was = {}
	for _, one in list do
		was[one] = one[property]
		one[property] = value
	end
	return function()
		for one, before in was do
			one[property] = before
		end
	end
end

-- `into`'s functions of these names swapped for others, until what it returns is called.
local function swap(into: { [string]: any }, others: { [string]: any }): () -> ()
	local was = {}
	for name, other in others do
		was[name] = into[name]
		into[name] = other
	end
	return function()
		for name, before in was do
			into[name] = before
		end
	end
end

local function hide(roots: { Instance }): () -> ()
	local undo = {}
	for _, class in { "BasePart", "Decal", "Beam", "ParticleEmitter" } do
		table.insert(undo, set(of(roots, class), "LocalTransparencyModifier", 1))
	end
	return function()
		for _, one in undo do
			one()
		end
	end
end

-- What a blow throws off a monster: its voxels, its light and its stud bricks.
Parts.BURSTS = table.freeze({
	Name = "blows' bursts",
	Off = function()
		local function none() end
		return swap(
			enemyImpacts :: any,
			{ EmitHit = none, EmitCrit = none, EmitKill = none, EmitOverkill = none, EmitVanish = none }
		)
	end,
}) :: TPart

-- What `turns/` turns off and on again in a fight that goes on: what is not a picture, or is written every frame.
Parts.TURNS = table.freeze({
	{
		-- Nothing at all: what the measuring itself reads where there is nothing to read.
		Name = "nothing",
		Off = function()
			return function() end
		end,
	},
	Parts.BURSTS,
	{
		-- Without it a phone's sounds are fetched at full pace through the fight.
		Name = "sounds held back",
		Off = function()
			warmAssets.IsHeldBack = false
			return function()
				warmAssets.IsHeldBack = true
			end
		end,
	},
	{
		-- Every one-shot in the world: the most there is to gain from the sounds played.
		Name = "world sounds",
		Off = function()
			-- For a caller that holds on to what it played.
			local silent = Instance.new("Sound")
			local function none() end
			return swap(SoundsCore, {
				PlayWorldSound = function()
					return silent
				end,
				PlaySoundOnPart = function()
					return silent
				end,
				PlayNamedOnPart = none,
				PlayRandomOnPart = none,
				PlayPooled = none,
				PlayPooledRandom = none,
			})
		end,
	},
	{
		Name = "crowd voices",
		Off = function()
			local before = SoundsCore.SetCrowdVoices(0)
			return function()
				SoundsCore.SetCrowdVoices(before)
			end
		end,
	},
	{
		-- What a phone on Automatic gains once it is two steps down for its frame rate. The slider at Automatic, or the
		-- engine's own share of the drawing stays where the player put it.
		Name = "quality",
		Start = function()
			GraphicsQualityController.Hold(0)
			return function()
				GraphicsQualityController.Hold(nil)
			end
		end,
		Off = function()
			GraphicsQualityController.Hold(2)
			return function()
				GraphicsQualityController.Hold(0)
			end
		end,
	},
	{
		Name = "UI",
		Off = function()
			local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
			return set(if gui then of({ gui }, "ScreenGui") else {}, "Enabled", false)
		end,
	},
}) :: { TPart }

-- Every part of a fight on `arena`, the whole things first.
function Parts.Of(arena: Instance): { TPart }
	local enemies = Workspace:FindFirstChild("Enemies")
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local list: { TPart } = {
		{
			Name = "shadows",
			Off = function()
				return set({ Lighting }, "GlobalShadows", false)
			end,
		},
		{
			Name = "lights",
			Off = function()
				return set(of({ Workspace }, "Light"), "Enabled", false)
			end,
		},
		{
			Name = "map lights",
			Off = function()
				return set(of({ arena }, "Light"), "Enabled", false)
			end,
		},
		{
			Name = "effects",
			Off = function()
				return set(of({ Workspace }, "ParticleEmitter"), "Enabled", false)
			end,
		},
		{
			Name = "post effects",
			Off = function()
				return set(of({ Lighting }, "PostEffect"), "Enabled", false)
			end,
		},
		{
			Name = "highlights",
			Off = function()
				return set(of({ Workspace }, "Highlight"), "Enabled", false)
			end,
		},
		{
			Name = "UI",
			Off = function()
				return set(if gui then of({ gui }, "ScreenGui") else {}, "Enabled", false)
			end,
		},
		{
			Name = "map",
			Off = function()
				return hide({ arena })
			end,
		},
	}
	if enemies then
		table.insert(list, {
			Name = "enemies",
			Off = function()
				local bodies, glow = hide({ enemies }), set(of({ enemies }, "Highlight"), "Enabled", false)
				return function()
					bodies()
					glow()
				end
			end,
		})
	end
	for _, folder in arena:GetChildren() do
		if #of({ folder }, "BasePart") == 0 then continue end
		table.insert(list, {
			Name = `map {folder.Name}`,
			Off = function()
				return hide({ folder })
			end,
		})
		-- The island's own, a kind of thing at a time.
		if folder.Name ~= "Island" and folder.Name ~= "Ceiling" then continue end
		local kinds: { [string]: { Instance } } = {}
		for _, child in folder:GetChildren() do
			local kind = string.gsub(child.Name, "[%d_%s]+$", "")
			kinds[kind] = kinds[kind] or {}
			table.insert(kinds[kind], child)
		end
		for kind, roots in kinds do
			if #of(roots, "BasePart") < 20 then continue end
			table.insert(list, {
				Name = `map {folder.Name} {kind}`,
				Off = function()
					return hide(roots)
				end,
			})
		end
	end
	return list
end

-- The per-frame hooks `quick60/` holds still, by their labels (frameLabel): what our code costs a crowd's frame, the engine's
-- share of it too. Several in a row are one thing.
local HOOKS = table.freeze({
	{ "EnemiesController" },
	{ "EnemiesRender" },
	{ "Enemies.rigs", "Enemies.swaps" },
	{ "Enemies.blends" },
	{ "CreaturesController" },
	{ "Creature.BentMiner" },
	{ "Creature.BurstTick" },
	{ "Creature.CartCrab" },
	{ "Creature.LongNeck" },
	{ "Creature.NestWalker" },
	{ "Creature.RockWorm" },
	{ "Creature.SkullCrawler" },
	{ "Creature.WebSpinner" },
	{ "TelegraphController" },
	{ "WeaponController" },
	{ "BodyPoseController1", "BodyPoseController2" },
	{ "WarmAssetsHear", "WarmAssetsStage", "WarmAssetsTurns" },
	{ "UiClock" },
	{ "MapCrystalsController", "ChestsController", "WeaponPadController", "EventsController", "BossController1" },
})

local function none() end

-- What the monsters' moves throw about, a kind of thing at a time. An emitter's Enabled does not stop a burst (`effects`):
-- fxBudget.Emit does.
Parts.THROWN = table.freeze({
	{
		Name = "thrown bursts",
		Off = function()
			return swap(fxBudget, { Emit = none })
		end,
	},
	{
		Name = "thrown floor",
		Off = function()
			return swap(brokenFloor, { Crater = none, Push = none })
		end,
	},
	{
		Name = "thrown pieces",
		Off = function()
			return swap(thrownPieces, { Throw = none })
		end,
	},
	{
		Name = "thrown silk",
		Off = function()
			return swap(silkLine, { Lay = none, Fly = none })
		end,
	},
	{
		-- The chunks out stand still where they are: what their moving costs, which a new one's not coming does not show.
		Name = "thrown floor moving",
		Off = function()
			return swap(brokenFloor, { Step = none })
		end,
	},
	{
		Name = "thrown pieces moving",
		Off = function()
			return swap(thrownPieces, { Step = none })
		end,
	},
	{
		Name = "thrown shakes",
		Off = function()
			return swap(creatureFx, { Shake = none })
		end,
	},
	{
		Name = "thrown later",
		Off = function()
			return swap(creatureFx, { Later = none })
		end,
	},
}) :: { TPart }

-- A part for each of HOOKS.
function Parts.Hooks(): { TPart }
	local list = {}
	for _, labels in HOOKS do
		table.insert(list, Common.Held(labels))
	end
	return list
end

-- The whole things of a picture that `turns/` turns off too: what `part/` asks of a crowd held still.
local TURNED = table.freeze({ "shadows", "lights", "effects", "highlights", "map" })

-- All that `turns/` turns off and on again.
function Parts.Turns(arena: Instance?): { TPart }
	local list = table.clone(Parts.TURNS)
	for _, part in if arena then Parts.Of(arena) else {} do
		if table.find(TURNED, part.Name) then table.insert(list, part) end
	end
	return list
end

return Parts
