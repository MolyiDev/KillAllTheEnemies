--!nonstrict
-- The announcement under the crosshair (HudTop), one at a time: a relic of the local player's found or dropped, a
-- weapon upgrade bought, or a weapon in the black market's new stock, each as one card in one place. init's queue decides which is up and for how long; this draws
-- it off state.Toast (UiClock, its clock written only while one is up).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local hudLine = require(script.Parent.Parent.Parent.Utils.hudLine)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local STEPS = #GunsCore.LADDER_PRICES

-- In px at 1080: the card's size and how far over the screen's bottom (clear of the Gold counter and first person's
-- health bar), and how far over a line GOOBER says over the HUD (hudLine) it rises while one is up; its picture's tile,
-- its padding, its words' tops and sizes; the weapon's ladder steps' top, side and gap (in the relic's line's place).
local Layout = table.freeze({
	SIZE = Vector2.new(560, 120),
	BOTTOM = 344,
	OVER_LINE = 16,
	TILE = 92,
	PAD = 14,
	-- The room round the card inside the group that fades it, for its glow (a CanvasGroup clips: a glow cut off flat
	-- the moment the fade began read as a snap).
	GLOW = 40,
	KICKER_Y = 12,
	KICKER_TEXT = 20,
	NAME_Y = 34,
	NAME_TEXT = 32,
	LINE_Y = 72,
	LINE_TEXT = 20,
	PIPS_Y = 82,
	PIP = 14,
	PIP_GAP = 8,
})

-- Seconds: the way in, the stay alone and with more waiting, the pause between two, the way out. A weapon upgrade stays
-- less (a buy can follow a buy), and a relic it cuts short leaves in CUT.
local Timing = table.freeze({
	IN = 0.26,
	HOLD = 3.4,
	HOLD_QUEUED = 1.3,
	WEAPON_HOLD = 0.96,
	NEXT = 0.08,
	OUT = 0.3,
	CUT = 0.14,
	-- The bought step lights this long after the buy (or the card's arrival, if later), popping white.
	PIP_AT = 0.3,
	PIP = 0.4,
})

local Toast = {}

Toast.IN = Timing.IN
Toast.HOLD = Timing.HOLD
Toast.HOLD_QUEUED = Timing.HOLD_QUEUED
Toast.WEAPON_HOLD = Timing.WEAPON_HOLD
Toast.NEXT = Timing.NEXT
Toast.OUT = Timing.OUT
Toast.CUT = Timing.CUT

local function rarityOf(relic: TData.TRelic)
	return Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutoLocalize = false,
		ZIndex = 4,
		props,
	})
end

-- The weapon's ladder, one step a pip: the step just bought lights last, popping white.
local function pips(state: Types.THudState, isWeapon: () -> boolean, left: number): Frame
	local toast = state.Toast
	local step = state.Weapon.Step
	-- The bought step's light, worked out once a tick for every pip: 0 until it lights, then 1 falling to 0.
	local since = derive(function(): number
		return toast.Clock() - math.max(state.Weapon.BoughtAt(), toast.At())
	end)
	local isStepLit = derive(function(): boolean
		return since() >= Timing.PIP_AT
	end)
	local stepPop = derive(function(): number
		if not isStepLit() then return 0 end
		local k = Motion.Fade(since(), Timing.PIP_AT, Timing.PIP)
		return k * k
	end)

	local children = table.create(STEPS)
	for index = 1, STEPS do
		local isLit = derive(function(): boolean
			local current = step()
			return index < current or (index == current and isStepLit())
		end)
		local pop = derive(function(): number
			return if index == step() then stepPop() else 0
		end)

		-- The pop is on a body inside the list's slot: a list item is placed by its corner, so it would grow from there.
		children[index] = create("Frame")({
			Name = `Step{index}`,
			Size = UDim2.fromOffset(Layout.PIP, Layout.PIP),
			LayoutOrder = index,
			BackgroundTransparency = 1,
			create("Frame")({
				Name = "Body",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				ZIndex = 4,
				BackgroundColor3 = function()
					return if isLit() then Palette.Green:Lerp(Palette.White, pop()) else Palette.Lavender
				end,
				BackgroundTransparency = function()
					return if isLit() then 0 else 0.75
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				create("UIScale")({
					Scale = function()
						return 1 + 0.8 * pop()
					end,
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Steps",
		Position = UDim2.fromOffset(left, Layout.PIPS_Y),
		Size = UDim2.fromOffset(STEPS * (Layout.PIP + Layout.PIP_GAP), Layout.PIP),
		BackgroundTransparency = 1,
		Visible = isWeapon,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, Layout.PIP_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		children,
	})
end

function Toast.Build(state: Types.THudState): Frame
	local toast = state.Toast
	local elapsed = derive(function(): number
		return toast.Clock() - toast.At()
	end)
	-- Leaving from where it is: one cut short while still coming in leaves from how far in it was.
	local shown = derive(function(): number
		local t = elapsed()
		if t < 0 then return 0 end
		local leaveAt = Timing.IN + toast.Hold()
		local arrived = Motion.Decelerate(Progress(math.min(t, leaveAt), 0, Timing.IN))
		if t < leaveAt then return arrived end
		return arrived * (1 - Motion.Accelerate(Progress(t, leaveAt, toast.Out())))
	end)
	local isWeapon = derive(function(): boolean
		return toast.Kind() == "Weapon"
	end)
	local isDropped = derive(function(): boolean
		return toast.Kind() == "Dropped"
	end)
	-- The black market's: the weapon it tells of, nil for any other card.
	local marketGun = derive(function(): TData.TGun?
		return if toast.Kind() == "Market" then DataCore.Weapons.ById[toast.Gun()] else nil
	end)
	local accent = derive(function(): Color3
		local sold = marketGun()
		if sold then return (Theme.Rarities[sold.Rarity] or Theme.Rarities.Common).Accent end
		if isWeapon() then return Palette.Green end
		if isDropped() then return Palette.Pink end
		local slot = toast.Relic()
		return if slot then rarityOf(slot.Relic).Accent else Palette.Grey
	end)
	local tileAccent = derive(function(): Color3
		local slot = toast.Relic()
		if isDropped() and slot then return rarityOf(slot.Relic).Accent end
		return accent()
	end)

	-- A find lands with its rarity's reward, as a card picked at the pod does; a drop with the deal of a card: nothing
	-- was won. A weapon upgrade's sound is the buy's own (WeaponRunController).
	local isUp = derive(function(): boolean
		return shown() > 0
	end)
	vide.effect(function()
		local up = isUp()
		toast.At()
		vide.untrack(function()
			local slot = toast.Relic()
			local sold = marketGun()
			if up and sold then uiSounds.Play("Deal") end
			if not up or not slot then return end
			if isDropped() then
				uiSounds.Play("Deal")
				return
			end
			uiSounds.Reward(slot.Relic.Rarity)
		end)
	end)

	local tile = create("Frame")({
		Name = "Tile",
		Position = UDim2.fromOffset(Layout.PAD, (Layout.SIZE.Y - Layout.TILE) / 2),
		Size = UDim2.fromOffset(Layout.TILE, Layout.TILE),
		BackgroundColor3 = Color3.fromRGB(18, 14, 34),
		BorderSizePixel = 0,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = tileAccent, Thickness = 2 }),
		Components.Picture(function()
			local slot = toast.Relic()
			return if slot then slot.Relic.Icon else nil
		end, {
			Name = "Picture",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}),
		GunPicture.Gun(function()
			local sold = marketGun()
			if sold then return sold end
			local held = if isWeapon() then state.Weapon.Held() else nil
			return if held then DataCore.Weapons.ById[held.Gun] else nil
		end, { Rotation = GunPicture.CARD_TILT }, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}),
	})

	local textLeft = Layout.PAD * 2 + Layout.TILE
	local textWidth = Layout.SIZE.X - textLeft - Layout.PAD
	return create("Frame")({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			local lift = math.round(24 * (1 - shown()))
			local room = hudLine.RoomAt(toast.Clock(), Layout.BOTTOM, Layout.OVER_LINE)
			return UDim2.new(0.5, 0, 1, -Layout.BOTTOM - math.round(room) + lift)
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = isUp,
		Components.FadeGroup("Toast", shown, {
			Position = UDim2.fromOffset(-Layout.GLOW, -Layout.GLOW),
			Size = UDim2.new(1, 2 * Layout.GLOW, 1, 2 * Layout.GLOW),
		}, {
			Components.Card({
				Accent = accent,
				GlowTransparency = 0.5,
				Tint = 0.3,
				Wide = true,
			}, {
				Name = "Card",
				Position = UDim2.fromOffset(Layout.GLOW, Layout.GLOW),
				Size = UDim2.new(1, -2 * Layout.GLOW, 1, -2 * Layout.GLOW),
				tile,
				label({
					Name = "Kicker",
					Position = UDim2.fromOffset(textLeft, Layout.KICKER_Y),
					Size = UDim2.fromOffset(textWidth, Layout.KICKER_TEXT),
					TextSize = Layout.KICKER_TEXT,
					TextColor3 = accent,
					Text = function()
						local kind = toast.Kind()
						if kind == "Weapon" then return Translate.T("WEAPON UPGRADE") end
						if kind == "Market" then return Translate.T("NEW ON THE WEB OF FORTUNE") end
						if kind == "Dropped" then return Translate.T("DROPPED") end
						local slot = toast.Relic()
						if not slot then return "" end
						local rarity = Translate.T(rarityOf(slot.Relic).Text)
						if kind == "New" then return Translate.F("NEW {rarity} RELIC", { rarity = rarity }) end
						return Translate.F("{rarity} RELIC  x{copies}", { rarity = rarity, copies = toast.Copies() })
					end,
				}),
				-- Lettered in the accent; a loadout gun's name can be far longer than a relic's: it shrinks to fit about
				-- its left middle.
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(textLeft, Layout.NAME_Y + Layout.NAME_TEXT / 2),
					Size = Layout.NAME_TEXT,
					Color = accent,
					MaxWidth = textWidth,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 4,
					Text = function()
						local sold = marketGun()
						if sold then return string.upper(sold.Name) end
						if isWeapon() then
							local held = state.Weapon.Held()
							return if held then string.upper(held.Label) else ""
						end
						local slot = toast.Relic()
						return if slot then string.upper(slot.Relic.Name) else ""
					end,
				}),
				label({
					Name = "Line",
					Position = UDim2.fromOffset(textLeft, Layout.LINE_Y),
					Size = UDim2.fromOffset(textWidth, Layout.LINE_TEXT * 2),
					TextSize = Layout.LINE_TEXT,
					TextWrapped = true,
					FontFace = Font.Medium,
					TextColor3 = Palette.Lavender,
					Text = function()
						local sold = marketGun()
						if sold then
							local rarity = Translate.T((Theme.Rarities[sold.Rarity] or Theme.Rarities.Common).Text)
							return Translate.F(
								"A {rarity} weapon hangs in a cocoon for the next half hour. Find it in the lobby.",
								{ rarity = rarity }
							)
						end
						local slot = toast.Relic()
						if not slot then return "" end
						if isDropped() then return Translate.T("Your teammates can pick it up.") end
						return RelicsCore.Describe(slot.Relic, toast.Copies(), Translate.T)
					end,
				}),
				pips(state, isWeapon, textLeft),
			}),
		}),
	})
end

return Toast
