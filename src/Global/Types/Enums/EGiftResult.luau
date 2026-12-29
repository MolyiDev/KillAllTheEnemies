-- How a gift went, as its giver is told (Shop.GiftResult): 0 once it is on its way, the rest why it was never asked to be
-- paid for.
return table.freeze({
	Sent = 0,
	-- They hold it already, or a gift of it waits for them: the pass, the weapon, every slot sold.
	HasIt = 1,
	-- They left the server, and are no friend to send it after.
	Left = 2,
	-- Not on sale now, or a paid random item for somebody they are restricted for, or whose save has no
	-- word on it yet.
	NotAllowed = 3,
	-- They have never played: a gift would wait for somebody who may never come.
	NeverPlayed = 4,
	-- Roblox did not answer: worth another press.
	Failed = 5,
})
