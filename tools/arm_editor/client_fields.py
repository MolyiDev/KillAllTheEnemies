"""The hold fields the arm editor needs and src does not have yet, put into a COPY of the client (never src): what each does is README.md's
table, and these replacements are the change to make in ViewmodelController.luau when a saved hold that uses one goes in the game."""

VIEWMODEL = "Controllers/ViewmodelController.luau"
MOTION = "Utils/viewMotion.luau"
# (what is in the file, what it becomes); a list of two "what is in the file" is either form (src's, or try_hold.py's, which adds LeftAhead)
CHANGES = [
    # RightSide and RightAhead beside RightDrop; a gun's left hand gets LeftAhead
    (["grips.Right - Vector3.yAxis * (hold.RightDrop or 0)", "grips.Right - Vector3.new((hold :: any).RightSide or 0, hold.RightDrop or 0, (hold :: any).RightAhead or 0)"], "grips.Right - Vector3.new((hold :: any).RightSide or 0, hold.RightDrop or 0, (hold :: any).RightAhead or 0)"),
    (["Vector3.new(hold.LeftSide, hold.LeftDrop, 0)", "Vector3.new(hold.LeftSide, hold.LeftDrop, hold.LeftAhead or 0)"], "Vector3.new(hold.LeftSide, hold.LeftDrop, (hold :: any).LeftAhead or 0)"),
    # Arm also without a Fist, and LeftArm: the left arm's own
    ("else Tune.ARM_THICKNESS * rightDepth", "else Tune.ARM_THICKNESS * rightDepth * (hold.Arm or 1)"),
    ("\tlocal leftLength = leftThickness * Tune.ARM_LENGTH_RATIO", """\tlocal leftShare = (hold :: any).LeftArm or hold.Arm or 1
	leftThickness *= if fist or isPosed then leftShare / (hold.Arm or 1) else leftShare
	local leftLength = leftThickness * Tune.ARM_LENGTH_RATIO"""),
    ("\t\tArmReach = if fist then thickness * fist else Tune.PLACED_ARM_REACH * (hold.Reach or 1),", """\t\tArmReach = if fist then thickness * fist else Tune.PLACED_ARM_REACH * (hold.Reach or 1),
		LeftReach = if fist then leftThickness * fist else Tune.PLACED_ARM_REACH * (hold.Reach or 1),
		RightRoll = CFrame.Angles(0, (hold :: any).RightRoll or 0, 0),"""),
    ("\t\t\tcurrent.LeftLength,\n\t\t\tcurrent.ArmReach,", "\t\t\tcurrent.LeftLength,\n\t\t\t(current :: any).LeftReach,"),
    ("\t\t\tif posed then rig else handle,\n\t\t\tCFrame.identity\n", "\t\t\tif posed then rig else handle,\n\t\t\t(current :: any).RightRoll\n"),
    # a tool that poses itself: the same six offsets, off the hand points its own motion gives
    ("local hand = if rightAt then posedRig * rightAt else handle * current.RightHand", """local hand = if rightAt then posedRig * rightAt else handle * current.RightHand
		if rightAt then hand -= handle:VectorToWorldSpace(Vector3.new((hold :: any).RightSide or 0, hold.RightDrop or 0, (hold :: any).RightAhead or 0)) end"""),
    ("local hand = if leftAt then posedRig * leftAt else leftHandle * current.LeftHand", """local hand = if leftAt then posedRig * leftAt else leftHandle * current.LeftHand
		-- a left hand on the tool moves with it; one that hangs out of the view is off the view
		local isOnTool = current.PoseHold == "Axe" or current.PoseHold == "Guitar"
		if leftAt then hand -= (if isOnTool then handle else posedRig):VectorToWorldSpace(Vector3.new(hold.LeftSide, hold.LeftDrop, (hold :: any).LeftAhead or 0)) end"""),
]


def patch(client):
    """Adds the fields to the client folder `client` (a copy's GlobalClient)."""
    path = f"{client}/{VIEWMODEL}"
    text = open(path).read()
    for old, new in CHANGES:
        found = [o for o in ([old] if isinstance(old, str) else old) if text.count(o) == 1]
        if len(found) != 1:
            raise SystemExit(f"ViewmodelController.luau has changed: '{old if isinstance(old, str) else old[0]}' is not in it once. Bring tools/arm_editor/client_fields.py and web/pose.js up to it.")
        text = text.replace(found[0], new)
    open(path, "w").write(text)


def tell(client):
    """Lets the harness read the hold and the numbers the copy draws with."""
    path = f"{client}/{VIEWMODEL}"
    text = open(path).read()
    head, tail = text.rsplit("\nreturn Ignis.Register(ViewmodelController)", 1)
    open(path, "w").write(head + """
(ViewmodelController :: any).EditorHold = function(name: string, kind: any)
	return OWN_HOLDS[name] or HOLDS[kind]
end
(ViewmodelController :: any).EditorTune = Tune

return Ignis.Register(ViewmodelController)""" + tail)


def still(client):
    """Takes the breathing, the raise and the sway out of the copy: the hold itself."""
    path = f"{client}/{MOTION}"
    text = open(path).read()
    head, tail = text.rsplit("\nreturn viewMotion", 1)
    open(path, "w").write(head + """
local moving = viewMotion.Step
viewMotion.Step = function(frame: TViewFrame, dt: number)
	moving(frame, dt)
	viewMotion.RigMove, viewMotion.RigTurn, viewMotion.GunMove, viewMotion.GunTurn = Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
end

return viewMotion""" + tail)
