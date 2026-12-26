--!nonstrict
-- The announcement under the crosshair (HudTop), one at a time: a relic of the local player's found or dropped, an
-- upgrade or an ability bought at the stall, a weapon upgrade bought, or a weapon in the black market's new stock, each as one card in one place. init's queue decides which is up and for how long; this draws
-- it off state.Toast (UiClock, its clock written only while one is up).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local hudLine = require(script.Parent.Parent.Parent.Utils.hudLine)
local Gold = require(script.Parent.Gold)
local ReadyTag = require(script.Parent.ReadyTag)
local Types = require(script.Parent.Types)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local STEPS = #GunsCore.LADDER_PRICES

-- In px at 1080: the card's sizes and how far over the Gold counter's top it ends (it moves with it: Gold.Top), and how
-- far over a line GOOBER says over the HUD (hudLine) it rises while one is up; its picture, which breaks out of the
-- card's left end over its rays; its words' places and sizes; the weapon's ladder steps.
local Layout = table.freeze({
	-- It is as wide as the widest of its header, its name and its line, between these.
	LEAST = 420,
	-- A sentence too long for two lines at the widest takes a third, or a fourth where three would be drawn under
	-- READ_LEAST px, and the card is that much taller, never wider (the user: too much horizontal space, at 760).
	WIDEST = 600,
	HEIGHT = 136,
	LINE_STEP = 25,
	READ_LEAST = 22,
	TEXT_LEAST = 18,
	OVER_GOLD = 20,
	OVER_LINE = 16,
	PICTURE = 176,
	PICTURE_AT = Vector2.new(84, 60),
	COUNT_AT = Vector2.new(146, 116),
	COUNT_TEXT = 44,
	WORDS_X = 188,
	WORDS_RIGHT = 20,
	-- The header's left end, clear of the picture, on the card's top edge.
	HEADER_AT = Vector2.new(182, 1),
	NAME_Y = 43,
	NAME_TEXT = 42,
	LINE_Y = 68,
	LINE_HEIGHT = 58,
	PIPS_Y = 86,
	PIP_HEIGHT = 20,
	PIP_GAP = 8,
	-- The least a step of the ladder is wide: it runs the width of the words.
	PIP_LEAST = 70,
})

-- Seconds: the whole's way in, the stay alone and with more waiting, the pause between two, the way out. A weapon
-- upgrade stays less (a buy can follow a buy), and a relic it cuts short leaves in CUT.
local Timing = table.freeze({
	IN = 0.26,
	HOLD = 3.4,
	HOLD_QUEUED = 1.3,
	WEAPON_HOLD = 1.1,
	NEXT = 0.08,
	OUT = 0.28,
	CUT = 0.14,
	-- A weapon upgrade's sound is the buy's own and strikes at once: its picture is down with it.
	WEAPON_FALL = 0.05,
	-- The count on the picture's foot slams this long after the strike.
	COUNT = 0.22,
	-- The bought step lights this long after the strike, popping white.
	PIP_AT = 0.26,
	PIP = 0.4,
})

-- The words' room in the widest card, and beside the words in any.
local WORDS_WIDTH = Layout.WIDEST - Layout.WORDS_X - Layout.WORDS_RIGHT
local BESIDE = Layout.WORDS_X + Layout.WORDS_RIGHT

-- How many lines a sentence stands on in `room` px.
local function linesOf(words: string, room: number, scale: number): number
	local lines = Sentence.Lines(words, room, 4, scale)
	if lines < 4 then return lines end
	return if Sentence.Size(words, room, 3, Layout.READ_LEAST - 1, scale) >= Layout.READ_LEAST then 3 else 4
end

local Toast = {}

Toast.IN = Timing.IN
Toast.HOLD = Timing.HOLD
Toast.HOLD_QUEUED = Timing.HOLD_QUEUED
Toast.WEAPON_HOLD = Timing.WEAPON_HOLD
Toast.NEXT = Timing.NEXT
Toast.OUT = Timing.OUT
Toast.CUT = Timing.CUT
-- The queue's other look, for what can be used now (init has no local left for it).
Toast.Ready = ReadyTag

local function rarityOf(relic: TData.TRelic)
	return Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common
end

-- The weapon's ladder, one step a pip: the step just bought lights last, popping white.
local function pips(state: Types.THudState, isWeapon: () -> boolean, left: number, room: () -> number): Frame
	local pipWidth = derive(function(): number
		return (room() + Layout.PIP_GAP) // STEPS - Layout.PIP_GAP
	end)
	local toast = state.Toast
	local step = state.Weapon.Step
	-- The bought step's light, worked out once a tick for every pip: 0 until it lights, then 1 falling to 0.
	local since = derive(function(): number
		return toast.Clock() - math.max(state.Weapon.BoughtAt(), toast.At() + Timing.WEAPON_FALL)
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
			Size = function()
				return UDim2.fromOffset(pipWidth(), Layout.PIP_HEIGHT)
			end,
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
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				create("UIScale")({
					Scale = function()
						return 1 + 0.25 * pop()
					end,
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Steps",
		Position = UDim2.fromOffset(left, Layout.PIPS_Y),
		Size = function()
			return UDim2.fromOffset(STEPS * (pipWidth() + Layout.PIP_GAP), Layout.PIP_HEIGHT)
		end,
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
	local clock = toast.Clock
	local elapsed = derive(function(): number
		return clock() - toast.At()
	end)
	local isUp = derive(function(): boolean
		local t = elapsed()
		if ReadyTag.IsKind(toast.Kind()) then return false end
		return t > 0 and t < Timing.IN + toast.Hold() + toast.Out()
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
	local look = derive(function()
		local sold = marketGun()
		if sold then return Theme.Rarities[sold.Rarity] or Theme.Rarities.Common end
		local slot = toast.Relic()
		return if slot then rarityOf(slot.Relic) else Theme.Rarities.Common
	end)
	local accent = derive(function(): Color3
		if isWeapon() then return Palette.Green end
		if isDropped() then return Palette.Pink end
		return look().Accent
	end)
	-- How much it throws, by its rarity; a weapon upgrade as much as a Rare, for how often it comes.
	local power = derive(function(): number
		if isWeapon() then return ERarities.Rare end
		local sold = marketGun()
		if sold then return ERarities[sold.Rarity] end
		local slot = toast.Relic()
		return if slot then slot.Relic.Rarity else ERarities.Common
	end)

	local fallSeconds = derive(function(): number
		return if isWeapon() then Timing.WEAPON_FALL else BurstCard.Timing.FALL
	end)
	-- The strike: the picture landing, or the next upgrade bought while the card is up. A relic thrown away was not won:
	-- it lands with no light, ring or chips.
	local strikeAt = derive(function(): number
		local landing = toast.At() + fallSeconds()
		return if isWeapon() then math.max(landing, state.Weapon.BoughtAt()) else landing
	end)
	local isStruck = derive(function(): boolean
		return isUp() and clock() >= strikeAt()
	end)

	-- A find lands with its rarity's reward, as a card picked at the pod does; a drop with the deal of a card: nothing
	-- was won. A weapon upgrade's sound is the buy's own (WeaponRunController).
	vide.effect(function()
		local isOn = isStruck()
		toast.At()
		vide.untrack(function()
			local slot = toast.Relic()
			local sold = marketGun()
			-- A rare thing shows up, not theirs yet: its rarity's reveal, which starts at Epic; under it, a card dealt.
			if isOn and sold then
				if ERarities[sold.Rarity] >= ERarities.Epic then
					uiSounds.Reveal(sold.Rarity)
				else
					uiSounds.Play("Deal")
				end
			end
			if not isOn or not slot then return end
			if isDropped() then
				uiSounds.Play("Deal")
				return
			end
			uiSounds.Reward(slot.Relic.Rarity)
		end)
	end)

	local burst: BurstCard.TBurst = {
		Clock = clock,
		At = toast.At,
		Fall = fallSeconds,
		StrikeAt = strikeAt,
		Accent = accent,
		Power = power,
		IsQuiet = isDropped,
		Picture = Layout.PICTURE,
		PictureAt = Layout.PICTURE_AT,
	}
	local function headerText(): string
		if isWeapon() then return "WEAPON UPGRADE" end
		return if isDropped() then "DROPPED" else look().Text
	end
	local function headerKind(): string
		local kind = toast.Kind()
		if kind == "Weapon" then return `{state.Weapon.Step()} / {STEPS}` end
		if kind == "Market" then return "WEB OF FORTUNE" end
		if kind == "Dropped" then return look().Text end
		if kind == "Good" then
			local slot = toast.Relic()
			return if slot and slot.Kind == "Ability" then "ONE-USE ABILITY" else "UPGRADE"
		end
		return if kind == "New" then "NEW RELIC" else "RELIC"
	end
	local function nameText(): string
		local sold = marketGun()
		if sold then return string.upper(sold.Name) end
		if isWeapon() then
			local held = state.Weapon.Held()
			return if held then string.upper(held.Label) else ""
		end
		local slot = toast.Relic()
		if not slot then return "" end
		return if slot.Info then slot.Info.Title else string.upper(slot.Relic.Name)
	end
	local function lineText(): string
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
		if slot.Info then return slot.Info.Line end
		return RelicsCore.Describe(slot.Relic, toast.Copies(), Translate.T)
	end

	local header: BurstCard.THeader = {
		Text = headerText,
		Kind = headerKind,
		Accent = accent,
		IsInk = function(): boolean
			if isWeapon() then return true end
			return if isDropped() then false else look().IsInk
		end,
	}
	local size = derive(function(): Vector2
		local widest = math.max(
			Layout.HEADER_AT.X + BurstCard.HeaderWidth(header),
			Layout.WORDS_X + TextFit.Width(Translate.T(nameText()), Layout.NAME_TEXT),
			Layout.WORDS_X + (if isWeapon() then STEPS * (Layout.PIP_LEAST + Layout.PIP_GAP) else 0)
		)
		local line = Sentence.Width(lineText(), WORDS_WIDTH, state.Scale(), widest - Layout.WORDS_X)
		widest = math.max(widest, Layout.WORDS_X + line)
		return Vector2.new(
			math.clamp(math.ceil(widest) + Layout.WORDS_RIGHT, Layout.LEAST, Layout.WIDEST),
			Layout.HEIGHT + Layout.LINE_STEP * math.max(linesOf(lineText(), line, state.Scale()) - 2, 0)
		)
	end)
	local function wordsRoom(): number
		return size().X - BESIDE
	end

	return create("Frame")({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			local bottom = Gold.Top() + Layout.OVER_GOLD
			local room = hudLine.RoomAt(clock(), bottom, Layout.OVER_LINE)
			return UDim2.new(0.5, 0, 1, -math.round(bottom + room - BurstCard.Dip(burst)))
		end,
		Size = function()
			return UDim2.fromOffset(size().X, size().Y)
		end,
		BackgroundTransparency = 1,
		Visible = isUp,
		BurstCard.Build({
			Name = "Toast",
			Burst = burst,
			Size = size,
			LeaveAt = function(): number
				return Timing.IN + toast.Hold()
			end,
			LeaveSeconds = toast.Out,
			HeaderAt = Layout.HEADER_AT,
			Header = header,
			Content = function(fade: () -> number)
				return {
					BurstCard.Icon(function(): string?
						local slot = toast.Relic()
						return if slot then slot.Relic.Icon else nil
					end, fade),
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
						ZIndex = 2,
					}),
				}
			end,
			Words = function(slid)
				local nameSlide, nameFade = slid(0)
				local lineSlide, lineFade = slid(1)
				return {
					-- A loadout gun's name can be far longer than a relic's: it shrinks to fit about its left middle.
					Lettered.Words({
						Name = "Name",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.fromOffset(Layout.WORDS_X + nameSlide(), Layout.NAME_Y)
						end,
						Size = Layout.NAME_TEXT,
						Color = accent,
						MaxWidth = WORDS_WIDTH,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTransparency = nameFade,
						ZIndex = 4,
						Text = nameText,
					}),
					create("TextLabel")({
						Name = "Line",
						Sentence.Props,
						TextYAlignment = Enum.TextYAlignment.Top,
						Position = function()
							return UDim2.fromOffset(Layout.WORDS_X + lineSlide(), Layout.LINE_Y)
						end,
						Size = function()
							return UDim2.fromOffset(
								Sentence.Wrap(lineText(), wordsRoom(), state.Scale()),
								Layout.LINE_HEIGHT + size().Y - Layout.HEIGHT
							)
						end,
						TextTransparency = lineFade,
						-- Up to four lines of it: a longer language's words are drawn smaller, never cut. Never TextScaled: its cap counts
						-- after the UIScales, so a phone's words grew to fill the box.
						TextSize = derive(function(): number
							local room = wordsRoom()
							return Sentence.Size(
								lineText(),
								room,
								math.max(linesOf(lineText(), room, state.Scale()), 2),
								Layout.TEXT_LEAST,
								state.Scale()
							)
						end),
						ZIndex = 4,
						Text = function(): string
							return Sentence.Rich(lineText())
						end,
					}),
					pips(state, isWeapon, Layout.WORDS_X, wordsRoom),
				}
			end,
			-- How many are held now, on the picture's foot as on its card.
			Over = Lettered.Words({
				Name = "Count",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.COUNT_AT.X, Layout.COUNT_AT.Y),
				Size = Layout.COUNT_TEXT,
				Color = Palette.Gold,
				IsVerbatim = true,
				IsLeaning = true,
				Clock = clock,
				SlamAt = function()
					return toast.At() + fallSeconds() + Timing.COUNT
				end,
				TextTransparency = function()
					return if elapsed() < fallSeconds() + Timing.COUNT then 1 else 0
				end,
				Visible = function()
					return toast.Kind() == "Copy" or (toast.Kind() == "Good" and toast.Copies() > 1)
				end,
				Text = function()
					return `x{toast.Copies()}`
				end,
				ZIndex = 10,
			}),
		}),
	})
end

-- The same, built once the loading screen has lifted or as the first thing to tell of comes.
function Toast.Later(state: Types.THudState): () -> any
	return Kept.Later(function()
		return Toast.Build(state)
	end, function(): boolean
		return state.Toast.At() > -math.huge
	end)
end

return Toast
