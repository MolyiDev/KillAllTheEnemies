-- Every run event's own panel (each built on EventPanel), by its event's name: HudController reaches them through this
-- one table, as its main chunk is at Luau's 200-local limit. A new event's panel goes here, never in a local there, and
-- its state in the HUD's under the same name: BossBar finds each panel's state by it, to tuck the strip away for it.
return table.freeze({
	Hunt = require(script.Parent.HuntPanel),
	Meteor = require(script.Parent.MeteorPanel),
	Drill = require(script.Parent.DrillPanel),
	Boulder = require(script.Parent.BoulderPanel),
	Potato = require(script.Parent.PotatoPanel),
	Crusher = require(script.Parent.CrusherPanel),
	Siege = require(script.Parent.SiegePanel),
})
