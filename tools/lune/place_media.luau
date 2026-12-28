-- Every animation and sound a published place file plays by an instance of its own, an id a line (tools/publish_live.py: each
-- must be granted to the live universe before the place goes out, or it is refused there).
--   lune run tools/lune/place_media.luau <place.rbxl> ...
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local FIELDS = { Animation = "AnimationId", Sound = "SoundId", AudioPlayer = "Asset" }
local found: { [string]: true } = {}
for _, path in process.args do
	local place = roblox.deserializePlace(fs.readFile(path))
	for _, one in place:GetDescendants() do
		local field = FIELDS[one.ClassName]
		if not field then continue end
		local ok, value = pcall(function()
			return (one :: any)[field]
		end)
		local id = if ok and value then string.match(tostring(value), "%d%d%d%d%d+$") else nil
		if id then found[id] = true end
	end
end
for id in found do
	print(id)
end
