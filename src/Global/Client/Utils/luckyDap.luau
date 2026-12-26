-- When a super or a mega dap goes off, for what tells of it (the match's card, the lobby's notice): on its blast, off the
-- pair's own clock, which its drawn frames slow. The pair's two need not be Players (the bench's stand-in is a table):
-- read their fields alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local frameLabel = require(script.Parent.frameLabel)

local luckyDap = {}

-- `listener(pair, names)` on every lucky dap's blast, `names` its two players' ("A + B"). `emotes` is EmotesController.
function luckyDap.OnBlast(emotes: any, listener: (pair: any, names: string) -> ())
	emotes.OnPaired:Connect(function(pair: any)
		if pair.Luck == EDapLuck.Plain then return end
		local blastAt = pair.MeetsAt + EmotesCore.INK
		local connection: RBXScriptConnection
		connection = RunService.PreRender:Connect(frameLabel("luckyDap", function()
			-- One of the two left before the hands met.
			local held = emotes.Of(pair.One)
			if not held or held.Pair ~= pair then
				connection:Disconnect()
				return
			end
			if pair.Clock < blastAt then return end
			connection:Disconnect()
			listener(pair, `{pair.One.DisplayName} + {pair.Two.DisplayName}`)
		end))
	end)
end

return luckyDap
