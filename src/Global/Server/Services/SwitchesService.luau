-- What is turned off live (EConfigKeys.Disabled, SwitchesCatalog, SwitchesCore) on the server, in every place: the
-- value taken in as it comes, what is wrong in it warned about, and the `switch` console command, which shows what is
-- off here and, in Studio, tries a change without touching the live config. ConfigsService sends clients the same value.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local SwitchesCatalog = require(ReplicatedStorage.GlobalShared.Core.SwitchesCatalog)
local commandContext = require(script.Parent.Parent.Utils.commandContext)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)

local args = Conch.args

local PERMISSION_DEV = "command.dev"

local SwitchesService = {}

local function apply(raw: any)
	local off, problems = SwitchesCatalog.Resolve(raw)
	for _, problem in problems do
		warn(`[SwitchesService] left out of Disabled: {problem}`)
	end
	SwitchesCore.Set(off)
end

-- A line a kind with something off, and one when nothing is.
local function show()
	local isAnyOff = false
	for _, kind in SwitchesCore.KINDS do
		local names = {}
		for name in SwitchesCore.Off(kind) do
			table.insert(names, name)
		end
		if #names == 0 then continue end
		isAnyOff = true
		table.sort(names)
		commandContext.Log("normal", `{kind}: {table.concat(names, ", ")}`)
	end
	if not isAnyOff then commandContext.Log("normal", "Nothing is turned off.") end
	if not ConfigsCore.IsLoaded(EConfigKeys.Disabled) then
		commandContext.Log("error", "The live configs have not loaded on this server yet.")
	end
end

-- The kind `word` names, in any capitals.
local function kindNamed(word: string): SwitchesCore.TKind?
	for _, kind in SwitchesCore.KINDS do
		if string.lower(kind) == string.lower(word) then return kind end
	end
	return nil
end

-- What is off now as a Disabled value, with `name` of `kind` in it or out of it.
local function changed(kind: SwitchesCore.TKind, name: string, isOff: boolean): { [string]: { string } }
	local value = {}
	for _, each in SwitchesCore.KINDS do
		local list = {}
		for known in SwitchesCore.Off(each) do
			if each ~= kind or (known ~= name and name ~= SwitchesCatalog.ALL) then table.insert(list, known) end
		end
		if each == kind and isOff then table.insert(list, name) end
		value[each] = list
	end
	return value
end

-- `name` as the kind spells it, whatever capitals it was typed in.
local function spelled(kind: SwitchesCore.TKind, name: string): string
	for _, known in SwitchesCatalog.Names(kind) do
		if string.lower(known) == string.lower(name) then return known end
	end
	return name
end

local function registerSwitch()
	Conch.register("switch", {
		permissions = { PERMISSION_DEV },
		description = "What is turned off live, the names a kind has, or (Studio only) try turning something off or on.",
		-- One signature, never overloads of different lengths, as `market`'s.
		arguments = function()
			return args.optional(
				CommandTypes.switchAction(
					"action",
					"show (default), names, off, on or clear (the last three: Studio only)."
				)
			),
				args.optional(
					CommandTypes.switchKind("kind", "Weapons, Classes, Maps, Enemies, Bosses, Events, Systems, ...")
				),
				args.optional(
					CommandTypes.switchName("name", 'Its name as the game shows it, in quotes ("Eye Book"), or all.')
				)
		end,
		callback = function(action: string?, kindWord: string?, name: string?)
			if not action or action == "show" then
				show()
				return
			end
			if action == "clear" then
				if not RunService:IsStudio() then
					commandContext.Log("error", "Studio only: live, run tools/configs/upload.py --on.")
					return
				end
				ConfigsCore.Simulate(EConfigKeys.Disabled, {})
				commandContext.Log("normal", "Nothing is turned off here.")
				return
			end

			local kind = if kindWord then kindNamed(kindWord) else nil
			if not kind then
				commandContext.Log("error", `The kinds: {table.concat(SwitchesCore.KINDS :: any, ", ")}.`)
				return
			end
			if action == "names" then
				commandContext.Log("normal", `{kind}: {table.concat(SwitchesCatalog.Names(kind), ", ")}`)
				return
			end
			if not name then
				commandContext.Log("error", `Which of {kind}? (switch names {kind} lists them.)`)
				return
			end
			if not RunService:IsStudio() then
				commandContext.Log(
					"error",
					`Studio only: live, run tools/configs/upload.py --{action} {kind} "{name}".`
				)
				return
			end

			local value = changed(kind, spelled(kind, name), action == "off")
			local _, problems = SwitchesCatalog.Resolve(value)
			if #problems > 0 then
				commandContext.Log("error", table.concat(problems, "\n"))
				return
			end
			ConfigsCore.Simulate(EConfigKeys.Disabled, value)
			show()
		end,
	})
end

SwitchesService.OnStart = function()
	registerSwitch()
end

ConfigsCore.Observe(EConfigKeys.Disabled, apply)

return Ignis.Register(SwitchesService)
