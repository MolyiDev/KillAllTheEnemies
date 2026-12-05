-- Who may open the conch command console, in both places: a role by the player's rank in the studio's group, and
-- the full role for everybody in Studio and in the test places. Also the commands both places share (gear).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local EquipmentTricksService = require(script.Parent.EquipmentTricksService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkConsole = NetworkMeta.Server.Console
local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local args = Conch.args

local GlobalCommandsService = {}

local CONSOLE_GROUP_ID = 34796361
-- "super-user" is conch's built-in role and passes every permission check, so it is given no permissions here.
local ROLE_ADMIN = "super-user"
local ROLE_DEVELOPER = "developer"
local ROLE_MODERATOR = "moderator"
-- A developer holds the moderator's permission too, so the player-support commands need no second role.
local PERMISSION_DEV = "command.dev"
local PERMISSION_MOD = "command.mod"
-- The lowest group rank for each role; below the moderator's there is no console at all.
local MIN_ADMIN_RANK = 254
local MIN_DEVELOPER_RANK = 200
local MIN_MODERATOR_RANK = 100

local areRolesInitialized = false

-- set_role_permissions fires a network event, so it only works once the lifecycle below has started the server side
-- of conch's network: it is deferred to the first player.
local function ensureRolesInitialized()
	if areRolesInitialized then return end
	areRolesInitialized = true
	Conch.set_role_permissions(ROLE_DEVELOPER, PERMISSION_DEV, PERMISSION_MOD)
	Conch.set_role_permissions(ROLE_MODERATOR, PERMISSION_MOD)
end

local function roleForRank(rank: number): string?
	if rank >= MIN_ADMIN_RANK then return ROLE_ADMIN end
	if rank >= MIN_DEVELOPER_RANK then return ROLE_DEVELOPER end
	if rank >= MIN_MODERATOR_RANK then return ROLE_MODERATOR end
	return nil
end

-- The player's role, given and announced to their client so it binds the console; nil when they get no console.
function GlobalCommandsService.AssignRoles(player: Player): string?
	ensureRolesInitialized()
	local user = Conch.get_user(player)
	if not user then return nil end

	local role: string? = ROLE_ADMIN
	if not RunService:IsStudio() and not EPlaceIds.IsTest then
		local isOk, rank = pcall(player.GetRankInGroup, player, CONSOLE_GROUP_ID)
		role = if isOk then roleForRank(rank) else nil
	end
	if not role then return nil end

	Conch.give_roles(user, role)
	ServerNetworkConsole.AccessGranted.Fire(player)
	return role
end

local function getContextPlayer(): Player?
	return (Conch.get_command_context() :: any).executor.player
end

-- Owns the skin named `look`, whatever its case, of the piece named `target` (a lowercased EEquipmentIds key) and
-- draws its slot as the piece in it; for nil, as the piece in its own look.
local function skinPiece(player: Player, target: string, look: string?)
	local item: TData.TEquipment? = nil
	for name, itemId in EEquipmentIds :: { [string]: number } do
		if string.lower(name) == target then item = DataCore.Equipment.ById[itemId] end
	end
	if not item then return end

	local number = 0
	for index, skin in item.Skins or {} do
		if look and string.lower(skin.Name) == string.lower(look) then number = index end
	end
	if look and number == 0 then
		Conch.log("error", `{item.Name} has no skin named {look}.`)
		return
	end

	local hasChanged = EquipmentService.GiveLook(player, item, number)
	Conch.log("normal", if hasChanged then `{item.Name}: {look or "its own look"}.` else "Nothing changed.")
end

-- Owns every skin of every owned piece, each slot drawn as the last one new to it; with `look`, only the skins of that
-- name, whatever its case. A piece not owned is skipped (GiveLook refuses it), so `gear give all` comes first.
local function skinAll(player: Player, look: string?)
	local wanted = if look then string.lower(look) else nil

	local given = 0
	for _, item in DataCore.Equipment.All do
		for index, skin in item.Skins or {} do
			if wanted and string.lower(skin.Name) ~= wanted then continue end
			-- GiveLook also re-wears an owned skin, which would count it and write the profile for nothing.
			local profile = DatabaseService.Get(player)
			if not profile or EquipmentCore.OwnsLook(EquipmentCore.SaveOf(profile.Equipment), item, index) then
				continue
			end
			if EquipmentService.GiveLook(player, item, index) then
				given += 1
			end
		end
	end
	Conch.log("normal", `Gave {given} skin(s).`)
end

-- `gear give <piece|all>` gives pieces as a boss drop would (in a match, its reveal plays); `gear clear` takes every
-- piece and choice back to a new player's; `gear skin <piece> [look]` owns one of an owned piece's skins
-- (TData.TEquipmentSkin) and draws its slot as the piece in it (a cosmetic), or in its own look without one; `gear skin
-- all [look]` owns every owned piece's skins (or those named `look`).
local function registerGear()
	Conch.register("gear", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself equipment as a boss drop would, or clear it back to a new player's.",
		arguments = function()
			return args.overload({
				{
					description = "Give a piece, or all",
					arguments = { args.literal("give"), CommandTypes.equipmentOrAll("piece", "The piece, or all.") },
				},
				{
					description = "Clear your equipment",
					arguments = { args.literal("clear") },
				},
				{
					description = "Own one of a piece's skins and wear it as a cosmetic, or the piece's own look; or every skin",
					arguments = {
						args.literal("skin"),
						CommandTypes.equipmentOrAll("piece", "The piece, or all."),
						args.optional(
							args.string(
								"look",
								"The skin's name (the piece's own look without one; every skin for all)."
							)
						),
					},
				},
			})
		end,
		callback = function(verb: string, target: string?, look: string?)
			local player = getContextPlayer()
			if not player or not DatabaseService.Get(player) then
				Conch.log("error", "Your profile is not loaded.")
				return
			end

			if verb == "clear" then
				DatabaseService.Update(player, function(profile)
					profile.Equipment = nil
					return true
				end)
				EquipmentService.Sync(player)
				Conch.log("normal", "Equipment cleared.")
				return
			end

			if verb == "skin" then
				if target == "all" then
					skinAll(player, look)
				else
					skinPiece(player, target or "", look)
				end
				return
			end

			local given = 0
			for name, itemId in EEquipmentIds :: { [string]: number } do
				if target ~= "all" and string.lower(name) ~= target then continue end
				local item = DataCore.Equipment.ById[itemId]
				if item and EquipmentService.Grant(player, item) then
					given += 1
					ServerNetworkEquipment.Dropped.Fire(player, item.Id)
				end
			end
			Conch.log("normal", `Gave {given} piece(s).`)
		end,
	})
end

-- `trick <roar|shield|stomp|impale|jar|trophy>` sets one of your worn pieces' tricks off now, ready or not (`shield`
-- grows the plate, `impale` rears the Spider Legs unfed, `jar` opens the Phylactery unfilled, `trophy` hangs a skull
-- on the Trophy Belt): in a match, or in the lobby's shooting range.
local function registerTrick()
	Conch.register("trick", {
		permissions = { PERMISSION_DEV },
		description = "Set off a worn piece's trick now: roar, shield (grows the plate), stomp, impale, jar or trophy.",
		arguments = function()
			return args.string("trick", "roar, shield, stomp, impale, jar or trophy.")
		end,
		callback = function(name: string)
			local player = getContextPlayer()
			if not player then return end
			local wanted = string.lower(name)
			local trick: TData.TEquipmentTrick? = if wanted == "roar"
				then "Roar"
				elseif wanted == "shield" then "BoneShield"
				elseif wanted == "stomp" then "Stomp"
				elseif wanted == "impale" then "Impale"
				elseif wanted == "jar" then "SoulJar"
				elseif wanted == "trophy" then "Trophies"
				else nil
			if not trick then
				Conch.log("error", "roar, shield, stomp, impale, jar or trophy.")
				return
			end
			local isWorn = EquipmentTricksService.Force(player, trick)
			Conch.log(
				if isWorn then "normal" else "error",
				if isWorn then `{trick}.` else `You wear nothing that does {trick}.`
			)
		end,
	})
end

Conch.initiate_default_lifecycle()

GlobalCommandsService.OnStart = function()
	registerGear()
	registerTrick()
end

GlobalCommandsService.OnPlayerConnected = function(player)
	GlobalCommandsService.AssignRoles(player)
end :: TPlayerEvents.OnPlayerConnected

return Ignis.Register(GlobalCommandsService)
