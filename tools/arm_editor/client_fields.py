"""First person's hold fields, then third person's (from "third person" on). The hold fields the arm editor needs and src does not have yet, put into a COPY of the client (never src): what each does is README.md's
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


# ---- third person ----

def tell_body(client, name):
    """Lets the harness read what the controller of a tool that poses itself holds."""
    path = f"{client}/Controllers/{name}Controller.luau"
    text = open(path).read()
    helds = "books" if "local books:" in text else "helds"
    head, tail = text.rsplit(f"\nreturn Ignis.Register({name}Controller)", 1)
    open(path, "w").write(f"{head}\n({name}Controller :: any).EditorHelds = function()\n\treturn {helds}\nend\n\nreturn Ignis.Register({name}Controller){tail}")


# A weapon's own third person, which first person and the other weapons never read: a gun's is a whole THold by its Name (Tune.OWN_HOLDS), a
# tool that poses itself has what is laid on its motion (Utils/ownHolds). These are the change to make in src when a saved one goes in the game.
POSE = "Controllers/BodyPoseController"
GUN_CHANGES = {
    f"{POSE}/Types.luau": [("\tDrop: Vector2,\n", "\tDrop: Vector2,\n\t-- How far each hand is moved along the gun off its own point (TGun.Hands, which first person reads too), in its Handle's space.\n\tRight: Vector3?,\n\tLeft: Vector3?,\n")],
    f"{POSE}/init.luau": [("rig.Hold = if gun then Tune.HOLDS[gun.Hold] else nil", "rig.Hold = if gun then Tune.OWN_HOLDS[gun.Name] or Tune.HOLDS[gun.Hold] else nil")],
    f"{POSE}/Tune.luau": [("-- The pivots as offsets, built once.\n", "-- A gun held its own way, by its Name, in place of its Hold's.\nTune.OWN_HOLDS = table.freeze({\n%s}) :: { [string]: Types.THold }\n\n-- The pivots as offsets, built once.\n")],
    f"{POSE}/Aim.luau": [("handPoint(gun * grips.Right,", "handPoint(gun * (grips.Right + (hold.Right or Vector3.zero) * scale),"), ("\tlocal leftGrip = grips.Left\n", "\tlocal leftGrip = grips.Left + (hold.Left or Vector3.zero) * scale\n")],
}
OWN_HOLDS = """-- A tool that poses itself held its own way in third person, by its Name: what is laid on its motion's frame (Utils/*Motion). First person
-- never reads it. Move: the palm moved (studs, the torso's space); Turn: the tool turned about it (radians, the torso's axes); Right, Left:
-- each hand moved along the tool, which stays (its Handle's space).
type TOwnHold = { Move: Vector3?, Turn: Vector3?, Right: Vector3?, Left: Vector3? }

local OWN: { [string]: TOwnHold } = table.freeze({
%s})

local ownHolds = {}

function ownHolds.Held(name: string, held: CFrame): CFrame
	local own = OWN[name]
	if not own then return held end
	local turn = own.Turn or Vector3.zero
	return CFrame.new(held.Position + (own.Move or Vector3.zero)) * CFrame.Angles(turn.X, turn.Y, turn.Z) * held.Rotation
end

function ownHolds.Right(name: string): Vector3
	local own = OWN[name]
	return if own then own.Right or Vector3.zero else Vector3.zero
end

function ownHolds.Left(name: string): Vector3
	local own = OWN[name]
	return if own then own.Left or Vector3.zero else Vector3.zero
end

return ownHolds
"""
PALM = ("CFrame.new(-held.Palm * scale)", "CFrame.new(-(held.Palm + ownHolds.Right(held.Gun.Name)) * scale)")
# What each controller's `animate` has, and what it becomes; the "Sized" ones share their two lines
ONE_HAND = {"Spatula": "spatulaMotion", "Staff": "staffMotion", "SkullStaff": "skullStaffMotion", "Flask": "flaskMotion", "Dice": "diceMotion", "Fireball": "fireballMotion"}
TOOL_CHANGES = {name: [(f"bodyFit.Sized({motion}.Held(held.State), scale)", f"bodyFit.Sized(ownHolds.Held(held.Gun.Name, {motion}.Held(held.State)), scale)"), PALM] for name, motion in ONE_HAND.items()}
TOOL_CHANGES["Flask"][1] = ("CFrame.new(-palmOf(held) * scale)", "CFrame.new(-(palmOf(held) + ownHolds.Right(held.Gun.Name)) * scale)")
TOOL_CHANGES["Boombox"] = [("local palm = boomboxMotion.Held(held.State)\n\t\tlocal arm", "local palm = ownHolds.Held(held.Gun.Name, boomboxMotion.Held(held.State))\n\t\tlocal arm"), PALM]
TOOL_CHANGES["Guitar"] = [
    ("\t\tlocal strum = guitarMotion.Held(state)\n", "\t\tlocal name = held.Gun.Name\n\t\tlocal strum = ownHolds.Held(name, guitarMotion.Held(state))\n"),
    ("local rightHand = guitarMotion.StrumHand(state, strum)", "local rightHand = guitarMotion.StrumHand(state, strum) + strum:VectorToWorldSpace(ownHolds.Right(name))"),
    ("local leftHand = guitarMotion.FretHand(state, strum, held.Fret)", "local leftHand = guitarMotion.FretHand(state, strum, held.Fret + ownHolds.Left(name))")]
TOOL_CHANGES["Axe"] = [
    ("\t\tlocal axeFrame = axeMotion.Held(state)\n\t\tlocal scale", "\t\tlocal name = held.Gun.Name\n\t\tlocal posed = axeMotion.Held(state)\n\t\tlocal axeFrame = ownHolds.Held(name, posed)\n\t\tlocal scale"),
    ("local right = state.Hand\n", "local right = axeFrame * (posed:PointToObjectSpace(state.Hand) + ownHolds.Right(name))\n"),
    ("local left = axeFrame * axeMotion.LeftFist(state, held.LeftPalm - held.Palm)", "local left = axeFrame * (axeMotion.LeftFist(state, held.LeftPalm - held.Palm) + ownHolds.Left(name))")]
CONTROLLER_OF = {"Melee": "Spatula", "Staff": "Staff", "Skull": "SkullStaff", "Throw": "Flask", "Cast": "Fireball", "Cup": "Dice", "Shoulder": "Boombox", "Guitar": "Guitar", "Axe": "Axe"}


def luau(value): return f"Vector{len(value)}.new({', '.join(f'{x:.9g}' for x in value)})" if isinstance(value, (list, tuple)) else f"{value:.9g}"


def entry(name, hold): return f'\t["{name}"] = {{ ' + ", ".join(f"{k} = {luau(v)}" for k, v in hold.items()) + " },\n"


def put(client, file, changes):
    path = f"{client}/{file}"
    text = open(path).read()
    for old, new in changes:
        if text.count(old) != 1: raise SystemExit(f"{file} has changed: '{old.strip()}' is not in it once. Bring tools/arm_editor/client_fields.py and web/body.js up to it.")
        text = text.replace(old, new)
    open(path, "w").write(text)


def patch_body(client, name, kind, hold):
    """Has the weapon held by `hold` in third person, alone, in the client folder `client` (a copy's GlobalClient)."""
    if kind not in CONTROLLER_OF:
        for file, changes in GUN_CHANGES.items(): put(client, file, [(old, new.replace("%s", entry(name, hold))) for old, new in changes])
        return
    controller = CONTROLLER_OF[kind]
    own = "local ownHolds = require(script.Parent.Parent.Utils.ownHolds)\n"
    put(client, f"Controllers/{controller}Controller.luau", [*TOOL_CHANGES[controller], ("local gunGrips = require(script.Parent.Parent.Utils.gunGrips)\n", "local gunGrips = require(script.Parent.Parent.Utils.gunGrips)\n" + own)])
    open(f"{client}/Utils/ownHolds.luau", "w").write(OWN_HOLDS.replace("%s", entry(name, hold)))
