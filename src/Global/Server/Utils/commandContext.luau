-- Who is running a console command and where its words go, for every command in both places: the conch console, or the
-- admin panel (AdminService), which runs the same commands and answers with what they say. A command reads its runner
-- from here and logs here, never through conch, or it cannot be run from the panel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Conch = require(ReplicatedStorage.Packages.conch)

local commandContext = {}

-- How a command run from the panel went: the last thing it said, or the first error, which makes it one that failed.
export type TReply = { IsOk: boolean, Text: string }
type TLogKind = "warn" | "info" | "error" | "normal"

-- The panel's runs under way, by the thread each runs in (as conch keeps its own).
local runs: { [thread]: { Player: Player, Reply: TReply } } = {}

-- Whoever runs the command this thread is in; nil outside one.
function commandContext.Player(): Player?
	local run = runs[coroutine.running()]
	if run then return run.Player end
	local context = Conch.get_command_context()
	local player = if context then context.executor.player else false

	return if player then player else nil
end

-- A line from the command this thread is in: to the runner's console, and to the panel's answer.
function commandContext.Log(kind: TLogKind, text: string)
	local run = runs[coroutine.running()]
	if not run then
		Conch.log(kind, text)
		return
	end

	Conch.log_to(run.Player, kind, text)
	local reply = run.Reply
	if not reply.IsOk then return end
	reply.IsOk = kind ~= "error"
	reply.Text = text
end

-- A sum a command was given, whole; nil, the runner told, for what is no sum to give (NaN included).
function commandContext.WholeAmount(amount: any): number?
	local whole = if type(amount) == "number" then math.floor(amount) else 0
	if whole >= 1 and whole < math.huge then return whole end

	commandContext.Log("error", "The amount must be at least 1.")
	return nil
end

-- A number as it is read: 1000000 -> "1,000,000".
function commandContext.Number(value: number): string
	local text = tostring(math.floor(value))
	local count = 1
	while count > 0 do
		text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
	end

	return text
end

-- `count` of something, as it is said: "1 relic", "3 relics", "2,000 potions".
function commandContext.Count(count: number, what: string): string
	return `{commandContext.Number(count)} {what}{if count == 1 then "" else "s"}`
end

-- Runs a command's `callback` as `player`, with `arguments` (which may hold nils: `n` is their count). An error in it is
-- a run that failed, never one that stops the caller.
function commandContext.Run(player: Player, callback: (...any) -> ...any, arguments: { [any]: any }): TReply
	local thread = coroutine.running()
	local reply: TReply = { IsOk = true, Text = "Done." }
	runs[thread] = { Player = player, Reply = reply }
	local isOk, why = pcall(callback, table.unpack(arguments, 1, arguments.n or #arguments))
	runs[thread] = nil
	if isOk then return reply end

	warn(`[commandContext] {why}`)
	return { IsOk = false, Text = "That went wrong on the server." }
end

return commandContext
