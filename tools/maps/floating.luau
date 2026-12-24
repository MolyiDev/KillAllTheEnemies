-- What hangs in the air on a built map: every drawn part of its Island, sampled over its underside, with how much of it
-- rests on something. A sheet left behind by the rock it lay on, a block with nothing under it and nothing beside it.
--
--   lune run tools/maps/floating.luau <map.rbxm>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local map = roblox.deserializeModel(fs.readFile(process.args[1]))[1]
local BIN = 12
-- Nearer than this is touching; a sheet with less than SHARE of it held hangs over.
local NEAR, SHARE = 0.2, 0.7

type TBox = { Part: any, Frame: any, Half: any, Low: any, High: any }
local bins: { [number]: { TBox } } = {}
local boxes: { TBox } = {}
for _, name in { "Island", "Bores", "Ceiling" } do
	local folder = map:FindFirstChild(name)
	for _, part in if folder then folder:GetDescendants() else {} do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local frame, half = part.CFrame, part.Size / 2
		local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
		local reach = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		local box = {
			Part = part,
			Frame = frame:Inverse(),
			Half = half,
			Low = frame.Position - reach,
			High = frame.Position + reach,
		}
		if name ~= "Ceiling" then table.insert(boxes, box) end
		for bx = math.floor(box.Low.X / BIN), math.floor(box.High.X / BIN) do
			for bz = math.floor(box.Low.Z / BIN), math.floor(box.High.Z / BIN) do
				local key = bx * 4096 + bz
				bins[key] = bins[key] or {}
				table.insert(bins[key], box)
			end
		end
	end
end

local function isHeld(own: TBox, x: number, y: number, z: number): boolean
	for _, other in bins[math.floor(x / BIN) * 4096 + math.floor(z / BIN)] or {} do
		if other == own then continue end
		local at = other.Frame * Vector3.new(x, y, z)
		if
			math.abs(at.X) <= other.Half.X + NEAR
			and math.abs(at.Y) <= other.Half.Y + NEAR
			and math.abs(at.Z) <= other.Half.Z + NEAR
		then
			return true
		end
	end
	return false
end

local count = 0
for _, box in boxes do
	local part = box.Part
	local low, high = box.Low, box.High
	local isSheet = high.Y - low.Y < 1.2
	-- A lantern's arm, a branch, a rail: held by an end. A Lid lies over its shaft, a stair post's Cap stands out all round.
	if isSheet and math.min(high.X - low.X, high.Z - low.Z) < 3 or part.Name == "Lid" or part.Name == "Cap" then
		continue
	end
	local held, all = 0, 0
	for i = 0, 8 do
		for j = 0, 8 do
			local x, z = low.X + (high.X - low.X) * (i + 0.5) / 9, low.Z + (high.Z - low.Z) * (j + 0.5) / 9
			-- Turned parts: only what is over the part itself.
			local own = box.Frame * Vector3.new(x, (low.Y + high.Y) / 2, z)
			if math.abs(own.X) > box.Half.X or math.abs(own.Z) > box.Half.Z or math.abs(own.Y) > box.Half.Y then
				continue
			end
			all += 1
			if isHeld(box, x, low.Y, z) then
				held += 1
			end
		end
	end
	if all == 0 then continue end
	local share = held / all
	local isBad = if isSheet then share < SHARE else share == 0
	if not isBad then continue end
	if not isSheet then
		-- Held from a side or from above.
		local isJoined = false
		for i = 0, 4 do
			for j = 0, 4 do
				for k = 0, 4 do
					local x = low.X + (high.X - low.X) * i / 4
					local y = low.Y + (high.Y - low.Y) * j / 4
					local z = low.Z + (high.Z - low.Z) * k / 4
					if isHeld(box, x, y, z) then isJoined = true end
				end
			end
		end
		if isJoined then continue end
	end
	count += 1
	print(
		string.format(
			"FLOATS: %s/%s, %.0f%% of it held, bottom %.2f, %.1f x %.1f x %.1f at %.1f, %.1f, %s",
			part.Parent.Name,
			part.Name,
			share * 100,
			low.Y,
			high.X - low.X,
			high.Y - low.Y,
			high.Z - low.Z,
			(low.X + high.X) / 2,
			(low.Z + high.Z) / 2,
			part.Color:ToHex()
		)
	)
end
-- A crystal's rock: how much of its foot, over a disc across the way it grows, has rock right behind it.
local crystals = map:FindFirstChild("Crystals")
for _, model in if crystals then crystals:GetChildren() else {} do
	local anchor = model:FindFirstChild("Anchor")
	local wide = 0
	for _, piece in model:GetChildren() do
		if piece ~= anchor and piece:IsA("BasePart") and piece.Size.Y < math.min(piece.Size.X, piece.Size.Z) then
			wide = math.max(wide, math.min(piece.Size.X, piece.Size.Z) / 2)
		end
	end
	local held, all = 0, 0
	for ring = 1, 4 do
		for turn = 0, 11 do
			local out, angle = wide * ring / 4 * 0.95, turn * math.pi / 6
			local at = anchor.CFrame * Vector3.new(math.cos(angle) * out, -0.4, math.sin(angle) * out)
			all += ring
			if isHeld(nil :: any, at.X, at.Y, at.Z) then
				held += ring
			end
		end
	end
	if held / all < 0.98 then
		count += 1
		local at = anchor.CFrame.Position
		print(
			string.format(
				"OVERHANGS: %s, %.0f%% of its foot on rock, %.1f across, at %.1f, %.1f, %.1f, up %.1f %.1f %.1f",
				model.Name,
				held / all * 100,
				wide * 2,
				at.X,
				at.Y,
				at.Z,
				anchor.CFrame.UpVector.X,
				anchor.CFrame.UpVector.Y,
				anchor.CFrame.UpVector.Z
			)
		)
	end
end
print(`{count} parts hang in the air`)
