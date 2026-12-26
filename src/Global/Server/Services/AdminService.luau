-- The admin panel's requests: one action of AdminCore's, done to the players picked by running its console command as
-- whoever pressed (GlobalCommandsService.Run: the command's own permission, its marks, its words). Every request is
-- checked again here from nothing, whatever the panel showed, and every one from somebody with a role is answered.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local GlobalCommandsService = require(script.Parent.GlobalCommandsService)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkAdmin = NetworkMeta.Server.Admin
local ClientNetworkAdmin = NetworkMeta.Client.Admin

local AdminService = {}

-- Presses a player may have in hand, and how many come back a second: a quick hand never meets it, a script does.
local MAX_BURST = 12
local REFILL_PER_SECOND = 6
-- The answer's words are one line or two on the panel.
local MAX_ANSWER = 160
-- The least time between two looks at what somebody has.
local LOOK_SPACING = 0.1

-- What each player has left of MAX_BURST, and when that was worked out (os.clock).
local budgets: { [Player]: { Left: number, At: number } } = {}
-- When each player last looked.
local lookedAt: { [Player]: number } = {}
-- Who has the panel up: unhurt meanwhile (CharacterService asks IsPanelOpen).
local openPlayers: { [Player]: true } = {}

local function canAsk(player: Player): boolean
	local now = os.clock()
	local budget = budgets[player]
	if not budget then
		budget = { Left = MAX_BURST, At = now }
		budgets[player] = budget
	end
	budget.Left = math.min(MAX_BURST, budget.Left + (now - budget.At) * REFILL_PER_SECOND)
	budget.At = now
	if budget.Left < 1 then return false end

	budget.Left -= 1
	return true
end

-- The players of `userIds` still here, each once, as CommandTypes.who takes them (exact names), and how many were.
-- Whoever pressed is left out of an action that is never one's own.
local function namesOf(player: Player, action: AdminCore.TAction, userIds: { number }): (string, number)
	local names = {}
	for _, userId in userIds do
		local target = Players:GetPlayerByUserId(userId)
		if not target or (action.IsNeverSelf and target == player) then continue end
		local name = `@{target.Name}`
		if not table.find(names, name) then table.insert(names, name) end
	end

	return table.concat(names, ","), #names
end

-- `text` no longer than the panel has room for, cut between letters: a name may hold some of several bytes.
local function short(text: string): string
	local length = utf8.len(text)
	if not length or length <= MAX_ANSWER then return text end
	return string.sub(text, 1, utf8.offset(text, MAX_ANSWER + 1) - 1)
end

-- What was typed, one line of it; nil for what the action cannot take.
local function lineOf(form: AdminCore.TForm, typed: string): string?
	if not form.Text then return "" end
	local line = string.match(string.gsub(typed, "%c", " "), "^%s*(.-)%s*$") or ""
	local length = utf8.len(line)
	if not length or length > form.Text.Max or (form.Text.IsNeeded and length == 0) then return nil end

	return line
end

local function run(player: Player, request: any): (boolean, string)
	local action = AdminCore.ById[request.Action]
	if not action then return false, "That is not in this place." end
	if request.IsTaking and not action.Take then return false, "That can't be taken." end

	-- The panel only sends what the form's bounds hold: anything else was not pressed there, and is not guessed at.
	local form = AdminCore.FormOf(action, request.IsTaking)
	local amount = 0
	if form.Amount then
		local held = AdminCore.Hold(form.Amount, request.Amount)
		if not held or math.abs(held - request.Amount) > 1e-6 then return false, "That number is out of bounds." end
		amount = held
	end
	local option = if form.Choice then form.Choice.Options[request.Choice] else nil
	if form.Choice and not option then return false, "Pick one of the choices." end
	local text = lineOf(form, request.Text)
	if not text then return false, "Type something first, and not too long." end

	local who, count = "", 0
	if AdminCore.NeedsPlayers(action) then
		who, count = namesOf(player, action, request.Players)
		if count == 0 then return false, "They left, or nobody was picked." end
		if action.Target == "One" and count > 1 then return false, "Pick one player only." end
	end

	local arguments = form.Args(who, amount, if option then option.Value else nil, text)
	local reply = GlobalCommandsService.Run(player, form.Command, arguments)
	-- For the server's log: who did what to whom.
	local verb = if request.IsTaking then "take " else ""
	local chosen = if option then ` {option.Word}` else ""
	local typed = if text ~= "" then ` "{text}"` else ""
	print(`[Admin] {player.Name} ({player.UserId}): {verb}{action.Id} x{amount}{chosen}{typed} {who} -> {reply.Text}`)
	return reply.IsOk, reply.Text
end

-- Whether `player` has the admin panel up: nothing hurts them while it is.
function AdminService.IsPanelOpen(player: Player): boolean
	return openPlayers[player] == true
end

-- What is in `player`'s run and not in their save, which the Game place adds (its CommandsService).
function AdminService.RunHoldings(_: Player): { [string]: number }
	return {}
end

AdminService.OnPlayerDisconnected = function(player: Player)
	budgets[player] = nil
	lookedAt[player] = nil
	openPlayers[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

ClientNetworkAdmin.Run.On(function(player: Player, request)
	-- Nobody without a role is shown the panel: what comes from them is not answered.
	if not GlobalCommandsService.HasAccess(player) then return end
	if not canAsk(player) then
		ServerNetworkAdmin.Answer.Fire(player, request.Id, false, "Too fast. Wait a second.")
		return
	end

	local isOk, text = run(player, request)
	-- A command may have sent them away themselves.
	if not player.Parent then return end
	ServerNetworkAdmin.Answer.Fire(player, request.Id, isOk, short(text))
end)

-- Asked again and again while the panel is open on somebody, so it is let go quietly when it comes too fast.
ClientNetworkAdmin.Look.On(function(player: Player, userId: number)
	if not GlobalCommandsService.HasAccess(player) then return end
	local now = os.clock()
	if now - (lookedAt[player] or -math.huge) < LOOK_SPACING then return end
	local target = Players:GetPlayerByUserId(userId)
	local profile = if target then DatabaseService.Get(target) else nil
	if not target or not profile then return end
	lookedAt[player] = now

	local held = AdminCore.Holdings(profile, target.UserId, os.time())
	for key, count in AdminService.RunHoldings(target) do
		held[key] = count
	end
	local list = {}
	for key, count in held do
		table.insert(list, { Key = key, Count = count })
	end
	ServerNetworkAdmin.Holdings.Fire(player, userId, list)
end)

-- Only a player with a role is shown the panel, so nobody else's word is taken.
ClientNetworkAdmin.Open.On(function(player: Player, isOpen: boolean)
	if not GlobalCommandsService.HasAccess(player) then return end
	openPlayers[player] = if isOpen then true else nil
end)

return Ignis.Register(AdminService)
