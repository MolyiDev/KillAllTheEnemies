--!nonstrict
-- HOW TO BREW (UI/HowTo), the lab's ?: a monster struck gives its shard, two shards make a potion, and equipped it is
-- drunk as the next match starts. GOOBER's first brew (Guide) teaches the same three on the lab itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HowTo = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HowTo)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local RED = Color3.fromRGB(255, 58, 42)

local function picture(name: string, px: number, props: { [any]: any }): ImageLabel
	return Components.Picture(name, {
		AnchorPoint = CENTRE,
		Size = Components.PictureBox(px),
		props,
	})
end

local function place(from: Vector2, to: Vector2, t: number, lift: number): UDim2
	local at = from:Lerp(to, t)
	return UDim2.fromOffset(math.round(at.X), math.round(at.Y - lift * math.sin(math.pi * t)))
end

local HowToBrew = {}

function HowToBrew.Build(state: Types.TLabState, close: () -> ()): Frame
	local since = HowTo.Since(state.Now, state.IsHowToOpen, state.HowToAt)
	local middle = HowTo.PICTURE_AT
	local function acts(index: number, after: number, seconds: number): number
		return Progress(since(), HowTo.ActAt(index) + after, seconds)
	end

	-- 1: struck white, it hops back and its shards jump out of it.
	local function monster()
		return {
			burstPieces.Rays(middle, 330, RED, 1),
			create("Frame")({
				AnchorPoint = CENTRE,
				Position = function()
					local t = Motion.Bump(acts(1, 0, 0.3))
					return UDim2.fromOffset(math.round(middle.X - 46 - 16 * t), math.round(middle.Y + 4 - 10 * t))
				end,
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				picture(EIcons.EnemyExploding, 226, { Position = UDim2.fromScale(0.5, 0.5) }),
				picture(EIcons.EnemyExplodingSilhouette, 226, {
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 2,
					ImageTransparency = function()
						local t = acts(1, 0, 0.32)
						return if t <= 0 then 1 else Motion.Out(t)
					end,
				}),
			}),
			picture(EIcons.ShardExplosive, 122, {
				Position = function()
					return place(
						middle + Vector2.new(-30, 0),
						middle + Vector2.new(104, 62),
						Motion.Out(acts(1, 0.04, 0.46)),
						90
					)
				end,
				Visible = function()
					return acts(1, 0.04, 0.46) > 0
				end,
				Rotation = function()
					return 12 - 60 * (1 - Motion.Out(acts(1, 0.04, 0.46)))
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 0.4 + 0.6 * Motion.OutBack(acts(1, 0.04, 0.4))
					end,
				}),
			}),
			burstPieces.Burst({
				Since = since,
				HasRing = false,
				At = HowTo.ActAt(1) + 0.02,
				Center = middle,
				Size = 190,
				Color = RED,
				Chips = 14,
				Glow = 0.5,
				ZIndex = 5,
			}),
		}
	end

	-- 2: the two shards slam together and are a bottle.
	local function mix()
		local met = 0.3
		local function shard(name: string, side: number)
			return picture(name, 128, {
				Position = function()
					local t = Motion.Accelerate(acts(2, 0, met))
					return UDim2.fromOffset(math.round(middle.X + side * (96 - 80 * t)), math.round(middle.Y))
				end,
				Visible = function()
					return acts(2, met, 0.01) < 1
				end,
				ZIndex = 5,
			})
		end
		-- After the bottle is made the two stand small over it, so the picture alone still says what it took.
		local function small(name: string, side: number)
			return picture(name, 74, {
				Position = function()
					return place(
						middle,
						middle + Vector2.new(side * 122, -58),
						Motion.Decelerate(acts(2, met, 0.4)),
						30
					)
				end,
				Visible = function()
					return acts(2, met, 0.01) >= 1
				end,
				ZIndex = 5,
			})
		end
		return {
			burstPieces.Rays(middle, 330, Palette.Pink, 1),
			shard(EIcons.ShardExplosive, -1),
			shard(EIcons.ShardFast, 1),
			small(EIcons.ShardExplosive, -1),
			small(EIcons.ShardFast, 1),
			create("Frame")({
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(middle.X, middle.Y + 18),
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 6,
				Visible = function()
					return acts(2, met, 0.01) >= 1
				end,
				create("UIScale")({
					Scale = function()
						return 0.5 + 0.5 * Motion.OutBack(acts(2, met, 0.34))
					end,
				}),
				picture(EIcons.PotionTriggerStorm, 198, { Position = UDim2.fromScale(0.5, 0.5) }),
				picture(EIcons.PotionTriggerStormSilhouette, 198, {
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 2,
					ImageTransparency = function()
						return Motion.Out(acts(2, met, 0.42))
					end,
				}),
			}),
			burstPieces.Burst({
				Since = since,
				HasRing = false,
				At = HowTo.ActAt(2) + met,
				Center = middle,
				Size = 210,
				Color = Palette.Pink,
				Chips = 18,
				Glow = 0.6,
				ZIndex = 7,
			}),
		}
	end

	-- 3: it tips, and what it does rises off it.
	local function equip()
		local function power(index: number, text: string)
			local after = 0.34 + 0.16 * (index - 1)
			return Lettered.Words({
				AnchorPoint = CENTRE,
				Position = function()
					local t = Motion.OutBack(acts(3, after, 0.36))
					return UDim2.fromOffset(middle.X + 88, math.round(middle.Y + 40 - 60 * (index - 1) + 50 * (1 - t)))
				end,
				Text = text,
				Size = 31,
				Color = Palette.Green,
				TextTransparency = function()
					return 1 - acts(3, after, 0.14)
				end,
				ZIndex = 8,
			})
		end
		return {
			burstPieces.Rays(middle, 330, Palette.Green, 1),
			picture(EIcons.PotionTriggerStorm, 206, {
				Position = UDim2.fromOffset(middle.X - 92, middle.Y),
				Rotation = function()
					return -34 * Motion.Bump(acts(3, 0, 0.6))
				end,
				ZIndex = 5,
			}),
			power(1, "+DAMAGE"),
			power(2, "+SPEED"),
			burstPieces.Burst({
				Since = since,
				HasRing = false,
				At = HowTo.ActAt(3) + 0.3,
				Center = middle + Vector2.new(50, 0),
				Size = 190,
				Color = Palette.Green,
				Chips = 14,
				Glow = 0.5,
				ZIndex = 4,
			}),
		}
	end

	return HowTo.Build({
		Title = Translate.Mark("HOW TO BREW"),
		Now = state.Now,
		IsOpen = state.IsHowToOpen,
		ChangedAt = state.HowToAt,
		Close = close,
		Steps = {
			{
				Accent = RED:Lerp(Palette.White, 0.12),
				Word = Translate.Mark("KILL MONSTERS"),
				Line = Translate.Mark("Each kind drops\nits own shards"),
				Picture = monster(),
			},
			{
				Accent = Palette.Pink,
				Word = Translate.Mark("MIX TWO SHARDS"),
				Line = Translate.Mark("Every pair makes\na different potion"),
				Picture = mix(),
			},
			{
				Accent = Palette.Green,
				Word = Translate.Mark("EQUIP IT"),
				Line = Translate.Mark("You drink it when\nyour next match starts"),
				Picture = equip(),
			},
		},
	})
end

return HowToBrew
