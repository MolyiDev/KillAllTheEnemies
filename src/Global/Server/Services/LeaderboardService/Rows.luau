-- A board's rows as this server shows them, put right at once for one player whose figure is known here before the
-- store says so (a donation granted on this server): their row moved to where the figure puts it.
local Rows = {}

export type TRows = {
	UserIds: { number },
	Names: { string },
	Values: { number },
}

-- `rows` with `userId` (named `name`) at `value`, below everybody at or over it, never past `most` rows. Nil when
-- it changes nothing (they stand there already, or below the last of a full board).
function Rows.With(rows: TRows, userId: number, name: string, value: number, most: number): TRows?
	local userIds, names, values = table.clone(rows.UserIds), table.clone(rows.Names), table.clone(rows.Values)
	local found = table.find(userIds, userId)
	if found then
		if values[found] >= value then return nil end
		table.remove(userIds, found)
		table.remove(names, found)
		table.remove(values, found)
	end

	local at = #values + 1
	for index, held in values do
		if held < value then
			at = index
			break
		end
	end
	if at > most then return nil end
	table.insert(userIds, at, userId)
	table.insert(names, at, name)
	table.insert(values, at, value)
	for index = #values, most + 1, -1 do
		table.remove(userIds, index)
		table.remove(names, index)
		table.remove(values, index)
	end

	return { UserIds = userIds, Names = names, Values = values }
end

return Rows
