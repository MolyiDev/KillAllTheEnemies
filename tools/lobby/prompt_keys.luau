-- Every prompt saved in the lobby's map (FREE REWARDS, AFK WORLD) on F, the key every prompt of the game has.
-- python3 tools/studio_mcp.py run lobby tools/lobby/prompt_keys.luau --save, and the same in the AFK place.
for _, found in game:GetService("Workspace"):GetDescendants() do
	if not found:IsA("ProximityPrompt") then continue end
	print(found.Name, found.KeyboardKeyCode.Name, "-> F")
	found.KeyboardKeyCode = Enum.KeyCode.F
end
