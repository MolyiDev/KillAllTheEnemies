-- What the free trials' dialogs say (TrialsCore): the offer card's TRY and the question as one ends. Plain functions:
-- ShopController and TrialsController ask.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)

-- Rich text: what it is and how long it lasts stand out in the body.
local GOLD = "#FFC13B"
local WHITE = "#FFFFFF"

local TrialWords = {}

local function marked(text: string, color: string): string
	return `<font color="{color}">{text}</font>`
end

-- TRY's question: what it gives and for how long.
function TrialWords.Confirm(name: string): string
	local length = marked(TrialsCore.LengthOf(name), GOLD)
	return `Paint your looks any color and move, turn and size them, free for {length}. Then they show their own colors and places again until you buy it.`
end

-- As a trial ends: what buying it keeps.
function TrialWords.Ended(): string
	return `Your free trial is over: your looks show their own colors and places again. Get {marked("STYLE PASS", WHITE)} and your style comes back for good.`
end

return table.freeze(TrialWords)
