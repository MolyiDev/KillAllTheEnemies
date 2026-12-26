--!nonstrict
-- A picture the Index may not show yet: its flat silhouette while it is unknown, which a discovery burns white and the
-- picture comes through. Every page's things are drawn by it, on their cards and on the stage: darkening the picture
-- itself (ImageColor3 multiplies) gave away its colours and its paint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Parts = require(script.Parent.Parts)

local create = vide.create
local Palette = Theme.Palette

-- An EIcons name, or a source of one where the picture changes (nil draws nothing).
export type TIcon = string | () -> string?
-- A reveal's halves (Parts.Burned, Parts.Lit: 0 and 0 is the silhouette, Lit 1 the picture; left out, it never burns)
-- and how far gone the whole is (0 shown, 1 gone; left out, always shown).
export type TSpec = { Lit: () -> number, Burned: (() -> number)?, Transparency: (() -> number)? }

local Revealed = {}

-- A box drawing `icon` over `silhouette`; `props` are the box's own.
function Revealed.Build(icon: TIcon, silhouette: TIcon, spec: TSpec, props: { [any]: any }): Frame
	local lit, burned, faded = spec.Lit, spec.Burned, spec.Transparency
	local function shown(): number
		return if faded then 1 - faded() else 1
	end

	return create("Frame")({
		BackgroundTransparency = 1,
		props,
		-- Kept in the tree while unknown, so its page is loaded by the time a reveal needs it.
		Components.Picture(icon, {
			Name = "Lit",
			Size = UDim2.fromScale(1, 1),
			ImageTransparency = function()
				return 1 - lit() * shown()
			end,
		}),
		Components.Picture(silhouette, {
			Name = "Silhouette",
			Size = UDim2.fromScale(1, 1),
			ImageColor3 = if burned
				then function()
					return Parts.SILHOUETTE:Lerp(Palette.White, burned())
				end
				else Parts.SILHOUETTE,
			ImageTransparency = function()
				return 1 - (1 - lit()) * shown()
			end,
			Visible = function()
				return lit() < 1
			end,
		}),
	}) :: Frame
end

-- The same for a picture whose silhouette goes by its name: everything on the EVENTS, POTIONS, RELICS and PASSIVES
-- pages (Assets/ui/rendered/build.py cuts them, and stops at one missing). An enemy names its own.
function Revealed.Of(icon: TIcon, spec: TSpec, props: { [any]: any }): Frame
	if type(icon) == "string" then return Revealed.Build(icon, `{icon}Silhouette`, spec, props) end

	return Revealed.Build(icon, function(): string?
		local current = icon()
		return if current then `{current}Silhouette` else nil
	end, spec, props)
end

return Revealed
