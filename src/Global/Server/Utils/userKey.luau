-- The DataStore key of anything held for one player: the profile, the gift and invite inboxes, every leaderboard. Its
-- shape is what the universe's right-to-be-forgotten templates match (`tools/rtbf/templates.py`), so a deletion request
-- removes it with no hand work: a new store of one player's data is keyed here and gets a template there.
local userKey = {}

local PREFIX = "User_"

function userKey.Of(userId: number): string
	return `{PREFIX}{userId}`
end

-- The player a key belongs to, or nil for a key of another shape.
function userKey.IdOf(key: string): number?
	if string.sub(key, 1, #PREFIX) ~= PREFIX then return nil end
	return tonumber(string.sub(key, #PREFIX + 1))
end

-- The user ids a write of `key` stores beside it (an UpdateAsync callback's second value; left out, the key's are
-- cleared), so the key's own info names its player.
function userKey.IdsOf(key: string): { number }?
	local userId = userKey.IdOf(key)
	return if userId then { userId } else nil
end

return userKey
