-- Fresh copies of the game's own effects modules for a show drawn in a ViewportFrame (LichCard, GargoyleCard,
-- BogCard, WitchCard): each set its own state and pools, so pointing them at the card's world never touches the game's
-- copies (the range's casts, the theatre's show). The modules are copied from the PlayerScripts path: the game's own
-- instances are never required again here.
local Players = game:GetService("Players")

local CardCopies = {}

-- `names` copied out of `from` (GlobalClient.Utils when nil: an offline film hands its own) into a folder of their own
-- beside a stand-in fxBudget that emits nothing (CardBudget: a viewport draws no particles), so the copies require
-- each other as siblings: every sibling a copy requires is in its list too (tools/lune/cardcopies.luau). The folder
-- stays out of the DataModel: a module needs no parent to be required, and nothing finds them there. Nil when a module
-- is missing from the place.
function CardCopies.New(names: { string }, from: Instance?): Folder?
	local utils = from
	if not utils then
		local client = Players.LocalPlayer.PlayerScripts:FindFirstChild("GlobalClient")
		utils = if client then client:FindFirstChild("Utils") else nil
	end
	if not utils then return nil end
	local folder = Instance.new("Folder")
	folder.Name = "CardFx"
	for _, name in names do
		local source = utils:FindFirstChild(name)
		if not source or not source:IsA("ModuleScript") then return nil end
		source:Clone().Parent = folder
	end
	local budget = script.Parent:WaitForChild("CardBudget"):Clone()
	budget.Name = "fxBudget"
	budget.Parent = folder
	return folder
end

return CardCopies
