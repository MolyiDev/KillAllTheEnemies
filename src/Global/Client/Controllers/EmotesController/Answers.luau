-- The plate over a hand held out near the local player, or an emote others join (COPY ME): DAP, whose, and the key every
-- prompt has. It is a ProximityPrompt of this client's on the other player's root, so Roblox decides which prompt has the
-- key (the nearest) and PromptController draws it; whoever has no dap can answer anybody's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PromptController = require(script.Parent.Parent.PromptController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local LocalPlayer = Players.LocalPlayer

local Answers = {}

-- From the root's middle to the feet: the plate stands under them.
local HALF_BODY = 3
-- A prompt switched off is kept this long, for its plate to leave off it.
local KEPT_SECONDS = 1

local emotes: any = nil
-- Every hand out now, with its prompt.
local prompts: { [Player]: ProximityPrompt } = {}

local function nameOf(emote: TData.TEmote): string
	return `EmoteAnswer{emote.Id}`
end

local function isAnswered(emote: TData.TEmote): boolean
	return emote.Kind == "Pair" or emote.Joins ~= nil
end

-- The local player can answer none while they are in a pair themselves, or down, nor join a second while copying one.
local function canTake(): boolean
	local mine: Types.TPlaying? = emotes.Of(LocalPlayer)
	return emotes.CanPlay() and not (mine and mine.Emote.Id == EEmotesIds.CopyThem)
end

local function refresh()
	local canAnswer = canTake()
	for _, prompt in prompts do
		if prompt.Enabled ~= canAnswer then prompt.Enabled = canAnswer end
	end
end

local function take(player: Player)
	local prompt = prompts[player]
	if not prompt then return end
	prompts[player] = nil
	prompt.Enabled = false
	task.delay(KEPT_SECONDS, prompt.Destroy, prompt)
end

local function put(held: Types.TPlaying)
	local player, emote = held.Player, held.Emote
	if player == LocalPlayer then
		refresh()
		return
	end
	if not isAnswered(emote) then return end
	take(player)
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	if not root then return end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = nameOf(emote)
	prompt.ActionText = emote.Title
	prompt.ObjectText = string.upper(player.DisplayName)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = EmotesCore.REACH
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Enabled = canTake()
	prompt.Triggered:Connect(function()
		emotes.Answer(player)
	end)
	prompts[player] = prompt
	prompt.Parent = root
	-- Too late in it to join.
	if not emote.Joins then return end
	task.delay(emote.Seconds - EmotesCore.JOIN_LEAST, function()
		if prompts[player] == prompt then take(player) end
	end)
end

function Answers.Build(controller: any)
	emotes = controller
	for _, emote in DataCore.Emotes.All do
		if isAnswered(emote) then PromptController.Draw(nameOf(emote), emote.Icon, { Around = HALF_BODY }) end
	end

	emotes.OnStarted:Connect(put)
	-- One of the two may be the bench's stand-in, which is no Player: only ever a key here.
	emotes.OnPaired:Connect(function(pair: Types.TPair)
		take(pair.One)
		take(pair.Two)
		refresh()
	end)
	emotes.OnEnded:Connect(function(player: Player)
		take(player)
		refresh()
	end)
end

return Answers
