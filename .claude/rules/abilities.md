---
paths:
  - "src/**/Ability*/**"
  - "src/**/Abilit*.luau"
  - "src/**/Equipment*"
  - "src/**/Equipment*/**"
  - "src/Global/Data/{Abilities,Classes,Cosmetics,Equipment}/**"
  - "PlanAbilities.md"
  - "PlanCosmetics.md"
  - "PlanEquipment.md"
---

# Abilities, equipment and looks

**Abilities** (Architecture.md, AbilityService, has each class):

- **What a cast does is its kind's**: a `TAbilityKind` module in `AbilityService/Kinds` and one in
  `AbilityController/Kinds` (contracts in each folder's `Types.luau`), a line in both `KINDS` tables and its family in
  `GlobalClient/Utils/warmAssets`, **with every model its effects clone** (one left out draws nothing on its first
  cast: the Decoy flew invisible). One that only changes numbers is a data file.
- **Every ability aims at what is under the crosshair** (`Local.AimPoint`, the guns' rule), a charge's steering too:
  the point where the crosshair's ray meets the arena, or the point on the body the crosshair is on
  (`WeaponController.AimOnBody`), never the first body along the head's line.
- **An ability always does something when pressed**, and **a thing that hunts is seen to travel**, steered while it
  moves, never turned standing.
- **A move that carries the body or grows toward its blow holds the lens wider through it and closes it on the blow**
  (`fovPunch.Hold(key, degrees, seconds)`, let go with 0), never a punch that widens on the landing.
- **An ultimate makes weapons stronger only by adding to its caster's passives** (`TEmpower.Passives`, summed by the
  match's `Utils/passives` and the range, shaped by `wornEquipment.SetBoosts`): never a number of its own on a weapon.
- **An ability's blow goes through the field's `Damage` or `DamageOne`**: that is what makes its kill charge the
  ultimate in full, where any other kill charges half (`RoundCore.GetUltimateCharge`).
- **The body faces where a kind runs it, never the aim** (`AbilityController/Steer`, `Steer.Face`;
  `BodyPoseController.Ahead`).
- **A kind that runs the body lays its speed on as `Steer.PaceOf(speed)`, asked each frame**, never worked out from the Humanoid's `WalkSpeed` (a
  web's hold, slow motion or a screen may be on it: a ride pressed in a web ran at 580 studs a second). The walk's one writer in each place sets `Steer.Walk`.
- **Whatever picks a body to fly at, throw or carry asks `AbilityService/Swallowed`** (what a Giant Slime holds is nobody else's; blows still reach it) and
  `Falls.IsUp`; on the client one somebody else draws is `flungBodies.Hold`, one nobody draws `Bodies.Stow`.
- **Heals reach players only through the field** (`TField.Standing`, `HealthOf`, `Heal`), never a downed one;
  **structures are healed through `AbilityService/Structures`** (`Statues.Heal`, which keeps their drawn wear,
  `Pods.Heal`), never by a kind reaching into DefenseService.
- **A player ability's reach is drawn on the floor only where its player cannot tell where it will land**, through
  `Client/Utils/floorWarning` (`floorWarning.NewFlat`, in its class's colour). **A blow's ring and marks are the house
  look's squares** (a `Ring` and `Print` template, never a ring or line of solid Beam: VFX.md 66), but the Double Axe's
  solid Beams stay (VFX.md 68): **never restyle a piece nobody complained about**.
- **The server never scales a body that is moving** (`GlobalServer/Utils/bodySize` is for a body as it loads or changes
  class): `Model:ScaleTo` there pulls the client's body back to the server's stale copy.
- **A body can be bigger than an avatar** (`TClass.BodySize`): what a client hangs on a body or poses it with reads the
  root's size (`Size.Y / 2`) through `GlobalClient/Utils/bodyFit` (Animations.md 34).
- **A clip that keys some bones only goes up as a KeyframeSequence cut to them** (`GiantPod/anim/vine_only.luau`):
  Roblox's FBX importer gives every bone a pose at weight 1, which holds the rest.

**Equipment and looks** (Architecture.md, EquipmentService): **nothing given is put on by itself** but a class's own looks: it is
marked new (`setNew`) and its receipt offers EQUIP (`TReceipt.Wears`); a new worn piece says its `Material` (how it sounds going
on); **a new worn piece or cosmetic is made paintable from its generator on** (Models.md section 63, then `Assets/models/Equipment/paint_map.py` after every upload of its texture);
**a trick's effects follow its piece's painted glow** (a boss's own are never painted); **no two auras may differ only
in colour** (VFX.md 77); **a piece that floats off the body rides the root, never the Torso**, on eased springs, never
clamped.
