-- Every run event's own panel (each built on EventPanel), by its event's name: HudController reaches them through this
-- one table, as its main chunk is at Luau's 200-local limit. A new event's panel goes here, never in a local there, and
-- its state in the HUD's under the same name: BossBar finds each panel's state by it, to tuck the strip away for it.
-- The mission's plate is here for the same reach, but stands beside the HEALTH card, and so is the wave's last few
-- (EnemiesLeft), a label under the panels, where they all end (ScreenTop, for what is drawn over the HUD) and what stands
-- over the Gold counter (HudLine): BossBar leaves the four out. GOOBER's loaner (Loaner) is no event, but its charge
-- takes the strip's place as a panel does.
local StarterPlayer = game:GetService("StarterPlayer")

return table.freeze({
	Hunt = require(script.Parent.HuntPanel),
	Meteor = require(script.Parent.MeteorPanel),
	Drill = require(script.Parent.DrillPanel),
	Boulder = require(script.Parent.BoulderPanel),
	Potato = require(script.Parent.PotatoPanel),
	Crusher = require(script.Parent.CrusherPanel),
	Siege = require(script.Parent.SiegePanel),
	Mission = require(script.Parent.MissionPanel),
	EnemiesLeft = require(script.Parent.EnemiesLeft),
	Loaner = require(script.Parent.Loaner),
	HudLine = require(script.Parent.Parent.Parent.Utils.hudLine),
	ScreenTop = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.screenTop),
})
