--!nonstrict
-- What an admin just did, across the top of everybody's screen in both places: the admin's head, what it is and who did
-- it, its picture breaking out of the plate; or, for an announcement, their own words. One at a time (AbuseController
-- queues them): the plate opens from its middle, its words come up, and it shuts the same way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

export type TBanner = {
	-- Source words, translated here; an announcement's is already in the player's language (it holds the name).
	Title: string,
	-- The line under it (source words), or the whole of what is announced (the admin's own, never translated).
	Text: string,
	IsSpeech: boolean,
	-- The admin's name and UserId.
	By: string,
	ById: number,
	Icon: string,
	Accent: Color3,
	-- How long it stays, its way in and out included.
	Seconds: number,
}

local Layout = table.freeze({
	-- On the 1920 x 1080: its middle, or lower where what stands at the top (Build's `under`) reaches down to it, GAP
	-- under that (both sets of brackets in it).
	Y = 285,
	GAP = 24,
	WIDTH = 900,
	HEIGHT = 148,
	-- An announcement of more letters than this has a third line.
	SPEECH_HEIGHT = 190,
	LONG = 70,
	FACE = 104,
	WORDS_X = 148,
	PICTURE = 168,
	PICTURE_X = 790,
	TITLE = 58,
	SPEECH_TITLE = 28,
	TEXT = 26,
	SPEECH = 34,
})

local Timing = table.freeze({
	OPEN = 0.32,
	WORDS = 0.3,
	WORDS_DELAY = 0.14,
	PICTURE = 0.42,
	PICTURE_DELAY = 0.2,
	SHEEN = 0.8,
	SHEEN_DELAY = 0.3,
	SHUT = 0.24,
	FLASH = 0.5,
	SLIDE = 26,
	-- The picture rocks up and down this far and this often while it is up.
	BOB = 6,
	BOB_SECONDS = 1.1,
	-- How it follows what stands over it as that comes and goes.
	FOLLOW = 0.3,
})

local AbuseBanner = {}

-- `current` is the one up (nil for none), `shownAt` when it came and `now` the clock, all sources; `under` is the bottom
-- edge of what already stands in the middle at the top, on the 1920 x 1080 (0: nothing).
function AbuseBanner.Build(
	current: () -> TBanner?,
	shownAt: () -> number,
	now: () -> number,
	under: () -> number
): Frame
	local isUp = derive(function(): boolean
		return current() ~= nil
	end)
	local function since(seconds: number, delay: number?): () -> number
		return derive(function(): number
			return if isUp() then Progress(now(), shownAt(), seconds, delay) else 0
		end)
	end
	-- 1 falling to 0 as it shuts.
	local left = derive(function(): number
		local banner = current()
		if not banner then return 0 end
		return 1 - Motion.Accelerate(Progress(now(), shownAt() + banner.Seconds - Timing.SHUT, Timing.SHUT))
	end)
	local opened = since(Timing.OPEN)
	local worded = since(Timing.WORDS, Timing.WORDS_DELAY)
	local pictured = since(Timing.PICTURE, Timing.PICTURE_DELAY)
	local swept = since(Timing.SHEEN, Timing.SHEEN_DELAY)
	local open = derive(function(): number
		return Motion.OutBack(opened()) * left()
	end)
	local words = derive(function(): number
		return Motion.Out(worded()) * left()
	end)
	local accent = derive(function(): Color3
		local banner = current()
		return if banner then banner.Accent else Palette.Pink
	end)
	local function isLong(): boolean
		local banner = current()
		return banner ~= nil and banner.IsSpeech and (utf8.len(banner.Text) or 0) > Layout.LONG
	end
	local function heightNow(): number
		return if isLong() then Layout.SPEECH_HEIGHT else Layout.HEIGHT
	end
	local height = derive(heightNow)
	local function isSpeech(): boolean
		local banner = current()
		return banner ~= nil and banner.IsSpeech
	end

	-- Its middle, followed only while it is up: the HUD's pieces moving all match move nothing here. Put there at once as
	-- it comes, eased after.
	local held = Layout.Y
	local function target(): number
		if not current() then return held end
		-- Not `height`: a derive may still hold the last banner's as this one is put in place.
		held = math.max(Layout.Y, math.ceil(under() + Layout.GAP + heightNow() / 2))
		return held
	end
	local middle = Hand.Spring(target, Timing.FOLLOW)
	vide.effect(function()
		shownAt()
		vide.untrack(function()
			middle(target())
		end)
	end)

	local function label(name: string, props: { [any]: any }): TextLabel
		return create("TextLabel")({
			Name = name,
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextColor3 = Palette.White,
			TextXAlignment = Enum.TextXAlignment.Left,
			AutoLocalize = false,
			ZIndex = 6,
			TextTransparency = function()
				return 1 - words()
			end,
			props,
		})
	end

	return create("Frame")({
		Name = "AbuseBanner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(960, math.round(middle()))
		end,
		Size = function()
			-- It opens sideways from its middle: the height is whole almost at once.
			local share = math.max(open(), 0)
			return UDim2.fromOffset(
				math.round(Layout.WIDTH * share),
				math.round(height() * math.min(0.35 + 0.65 * share * 1.6, 1))
			)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return open() > 0.01
		end,
		Components.Card({
			Accent = accent,
			Tint = 0.55,
			Edge = 3,
			Wide = true,
			Glow = accent,
			GlowTransparency = function()
				return 0.15 + 0.35 * opened()
			end,
			Brackets = true,
			BracketLength = 26,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Components.Sheen(swept, 4, Layout.WIDTH / Layout.HEIGHT),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 8,
				Visible = function()
					return isUp() and Motion.Fade(now(), shownAt(), Timing.FLASH) > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.85 * Motion.Fade(now(), shownAt(), Timing.FLASH) ^ 2
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			}),
			-- What stands on it is laid on the whole plate and clipped as it opens.
			create("Frame")({
				Name = "Window",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 5,
				create("Frame")({
					Name = "Content",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = function()
						return UDim2.fromOffset(Layout.WIDTH, height())
					end,
					BackgroundTransparency = 1,
					ZIndex = 5,
					create("Frame")({
						Name = "Face",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 24, 0.5, 0),
						Size = UDim2.fromOffset(Layout.FACE, Layout.FACE),
						BackgroundColor3 = Palette.Ink,
						BorderSizePixel = 0,
						ZIndex = 5,
						create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
						create("ImageLabel")({
							Name = "Head",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Image = function()
								local banner = current()
								return if banner
									then `rbxthumb://type=AvatarHeadShot&id={banner.ById}&w=150&h=150`
									else ""
							end,
							ZIndex = 5,
							create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
						}),
						Components.Border(8, { { Name = "Edge", Px = 3, Color = accent } }, 6),
					}),
					-- Lettered in the banner's accent; a speech's line, smaller, by the holder's scale (the words keep their
					-- own for their fit).
					create("Frame")({
						Name = "Title",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							local y = if not isSpeech() then 26 elseif isLong() then 22 else 34
							local tall = if isSpeech() then Layout.SPEECH_TITLE else Layout.TITLE
							return UDim2.fromOffset(
								Layout.WORDS_X,
								y + tall / 2 + math.round(Timing.SLIDE * (1 - Motion.Out(worded())))
							)
						end,
						Size = UDim2.fromOffset(Layout.PICTURE_X - Layout.WORDS_X - 70, Layout.TITLE),
						BackgroundTransparency = 1,
						ZIndex = 6,
						create("UIScale")({
							Scale = function()
								return if isSpeech() then Layout.SPEECH_TITLE / Layout.TITLE else 1
							end,
						}),
						Lettered.Words({
							AnchorPoint = Vector2.new(0, 0.5),
							Position = UDim2.fromScale(0, 0.5),
							Size = Layout.TITLE,
							MaxWidth = Layout.PICTURE_X - Layout.WORDS_X - 70,
							Color = accent,
							TextXAlignment = Enum.TextXAlignment.Left,
							IsVerbatim = true,
							ZIndex = 6,
							TextTransparency = function()
								return 1 - words()
							end,
							Text = function()
								local banner = current()
								if not banner then return "" end
								return if banner.IsSpeech then banner.Title else Translate.T(banner.Title)
							end,
						}),
					}),
					label("Text", {
						Position = function()
							local y = if not isSpeech() then 92 elseif isLong() then 56 else 68
							return UDim2.fromOffset(
								Layout.WORDS_X,
								y + math.round(Timing.SLIDE * 1.6 * (1 - Motion.Out(worded())))
							)
						end,
						Size = function()
							return if isSpeech()
								then UDim2.fromOffset(Layout.WIDTH - Layout.WORDS_X - 30, Layout.SPEECH_HEIGHT - 72)
								else UDim2.fromOffset(Layout.PICTURE_X - Layout.WORDS_X - 70, Layout.TEXT + 6)
						end,
						FontFace = function()
							return if isSpeech() then Font.Display else Font.DisplayBold
						end,
						TextSize = function()
							return if isSpeech() then Layout.SPEECH else Layout.TEXT
						end,
						TextWrapped = true,
						TextTruncate = Enum.TextTruncate.AtEnd,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextColor3 = function()
							return if isSpeech() then Palette.White else Palette.Lavender:Lerp(Palette.White, 0.4)
						end,
						Text = function()
							local banner = current()
							if not banner then return "" end
							if banner.IsSpeech then return banner.Text end
							return Translate.F(
								"{what}. From {name}",
								{ what = Translate.T(banner.Text), name = banner.By }
							)
						end,
					}),
				}),
			}),
		}),
		Components.Picture(function(): string?
			local banner = current()
			return if banner and not banner.IsSpeech then banner.Icon else nil
		end, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local bob = math.sin((now() - shownAt()) * 2 * math.pi / Timing.BOB_SECONDS)
				return UDim2.new(Layout.PICTURE_X / Layout.WIDTH, 0, 0.5, math.round(-8 - Timing.BOB * bob))
			end,
			Size = Components.PictureBox(Layout.PICTURE),
			ZIndex = 9,
			create("UIScale")({
				Scale = function()
					return math.max(Motion.OutBack(pictured()) * left(), 0)
				end,
			}),
		}),
	})
end

return AbuseBanner
