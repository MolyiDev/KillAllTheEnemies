-- The commander's clips (Assets/animations/Pod's pod_clips.py: getting into the pod, the commander's seat) as
-- KeyframeSequences in a folder, sampled at any moment: each joint's value is what an Animator would write to its
-- Transform. The game keeps them under ReplicatedStorage.Models.StationClips (tools/tutorial/put_station.py), the films
-- under ReplicatedStorage.Clips.
local Clips = {}

Clips.JOINTS = table.freeze({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" })

export type TKey = { Time: number, [number]: CFrame }
export type TClip = { Keys: { TKey }, Length: number, IsLooped: boolean }
export type TClips = { Folder: Instance, Loaded: { [string]: TClip } }

function Clips.From(folder: Instance): TClips
	return { Folder = folder, Loaded = {} }
end

local function load(clips: TClips, name: string): TClip
	local found = clips.Loaded[name]
	if found then return found end
	local source = clips.Folder:FindFirstChild(name) :: KeyframeSequence
	assert(source, `no clip {name}`)
	local keys: { TKey } = {}
	for _, key in source:GetChildren() do
		if not key:IsA("Keyframe") then continue end
		local poses = {}
		for _, pose in key:GetDescendants() do
			if pose:IsA("Pose") then poses[pose.Name] = pose.CFrame end
		end
		local row: TKey = { Time = key.Time }
		for i, joint in Clips.JOINTS do
			row[i] = poses[joint] or CFrame.identity
		end
		table.insert(keys, row)
	end
	table.sort(keys, function(a, b)
		return a.Time < b.Time
	end)
	found = { Keys = keys, Length = keys[#keys].Time, IsLooped = source.Loop }
	clips.Loaded[name] = found
	return found
end

function Clips.Length(clips: TClips, name: string): number
	return load(clips, name).Length
end

-- The six joints' Transforms of `name` at `time` seconds (a loop wraps, anything else holds its end).
function Clips.At(clips: TClips, name: string, time: number): { CFrame }
	local clip = load(clips, name)
	local keys = clip.Keys
	local at = if clip.IsLooped then time % clip.Length else math.clamp(time, 0, clip.Length)
	local low, high = 1, #keys
	while high - low > 1 do
		local middle = (low + high) // 2
		if keys[middle].Time <= at then
			low = middle
		else
			high = middle
		end
	end
	local a, b = keys[low], keys[high]
	local span = b.Time - a.Time
	local share = if span > 0 then math.clamp((at - a.Time) / span, 0, 1) else 0
	local out = table.create(6)
	for i = 1, 6 do
		out[i] = a[i]:Lerp(b[i], share)
	end
	return out
end

return Clips
