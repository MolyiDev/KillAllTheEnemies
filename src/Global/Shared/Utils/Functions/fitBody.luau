-- Puts an avatar's description on the body it is drawn on: the player's own head, torso and limbs (each client draws a
-- part plain only while a worn piece sits on it: equipmentPieces.CoverAvatar), with a picked head shape cleared.
return function(description: HumanoidDescription)
	-- A head shape the player picked (Blockhead, Roundy) is worn over their head: without it the head is its own shape,
	-- which the client can measure (headFit).
	for _, child in description:GetChildren() do
		if child:IsA("BodyPartDescription") and child.BodyPart == Enum.BodyPart.Head then child.HeadShape = "" end
	end
end
