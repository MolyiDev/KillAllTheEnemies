-- How tall `words` stand wrapped in `width` px, in px at 1080, as they are drawn under a UIScale of `scale`: measured at
-- the px the engine draws them at, floor(size x scale). Letters do not shrink evenly, so a text measured at 1080's px is
-- a line taller on a phone than the box made for it (UI.md, "A sentence is measured as it is drawn"; a Sentence measures
-- itself). nil when TextService cannot say. Yields.
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)

return function(words: string, font: Font, size: number, width: number, scale: number): number?
	local params = Instance.new("GetTextBoundsParams")
	params.Text = words
	params.Font = font
	params.Size = math.max(1, math.floor(size * scale + 1e-3) - TextSizeBoost())
	params.Width = width * scale
	local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	params:Destroy()
	return if isMeasured then math.ceil(bounds.Y / scale) else nil
end
