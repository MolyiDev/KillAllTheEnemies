# UI.md

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style,
> UI is sleek and modern (`UIMatt.md` is the designer's spec). Sections named after a Last Wave weapon, boss or screen
> keep only their transferable lessons. A path that does not exist in this repo (`src/Survivors/...`, `tools/vfx/...`)
> is in `../Ballarc`.

## Kill All The Monsters: the UIMatt look (read first: it overrides anything below)

Learned porting the In-Game HUD (`HudController`) over four rounds of the user's corrections. Where an older section
of this file disagrees, this section wins; "Superseded here" names the known conflicts.

### The look is his art, measured, with our content

- **A UIMatt screen looks exactly like his render.** The STYLE is his; the CONTENT is ours. What he drew that has no
  system yet is drawn and does nothing. Nothing he did not draw is added (no key badge on SKIP WAVE, no colour change
  on the countdown's last seconds, no extra segments).
- **Measure, never eyeball.** His layout boxes include each PNG's shadow bleed, so a box is not the panel: the drawn
  rect is the PNG's opaque bounds (alpha > 200) mapped through the `Art` ImageLabel's placement. His text sizes come
  from rur's `scene.json` of the original. Render ours (`tools/uimatt/Hud.story.luau`) through the same renderer and
  diff crops side by side before calling a screen done.
- **Every size handed to `Components.Panel` / `Card` / `Slab` / `Plaque` is his OUTER drawn rect** (numbers in the
  `Look` table): a `UIStroke` draws outside the frame and his rects include the edge.

| Piece | What it is |
| --- | --- |
| Dark panel (plates, boss strip, AUTO-SKIP, money plate, Squad, Settings) | Since 2026-12-01 the glass look, not his: dark rim, 2 px violet edge lit at its top, smooth face with a pane of light across its top, a reflection, a line inset round the face, a violet glow (`Components.Panel`) |
| Card (items, upgrades, abilities, hotbar slots) | 3 px accent edge, darker at the top; dark face warming toward the accent at the bottom; a 35 px name band on tall cards; faint corner marks low in tinted faces; the accent's glow at 0.7 |
| Slab (SKIP WAVE, the countdown, the money packs) | 1 px dark rim, 2 px hot pink edge, glossy green or gold face with a dark line under the edge; dark corner marks where he drew them; a pink glow |
| Plaque (keys, the vote count) | grey edge round an ink square |
| Corner brackets | white, 1.5 px, the bend ROUNDED, only where he drew them (not on Settings, the vote count, AUTO-SKIP, the countdown or the money plate) |

- **No streaks on any face** (2026-12-01): his streak texture went with the glass look; its hard lines fought the
  smooth light (the user: "the one that makes lines all over the ui"). Faces are smooth ramps.

### Modern, never a toy: the check every new piece passes (2026-11-23)

The 3D icons are the only toy-like thing on screen, and they sit INSIDE his chrome. A piece he did not draw (badge,
tag, marker, counter, highlight) is still drawn in his language. The Notice's first round came back as "too childish
when the UI is modern-looking":

- **Build it from his pieces**, starting from the nearest thing he drew (the key badge `Plaque`, the index's flat NEW
  tag, his brackets, his glow), so it reads as a sibling. Never a sticker: no thick black outline round a bright chip,
  no glossy cartoon gradient, no rounded "candy" corners (his are 2 px).
- **His palette, used his way**: ink faces with an accent edge and glow; his gold, pink, green, steel, violet. No new
  saturated red or "game-show" colour.
- **A mark on a piece is a tinted white-plastic picture or `Font.Display`**, accent on ink (or ink / white on a flat
  accent block). No chunky dark plastic marks, no ink stroke round small numbers.
- **Motion is calm** (section 5c): fade and grow in from about 0.6 with at most a small lift (a card holding a picture
  grows from nothing and never fades), one flash, ONE ring, a light sweep. No tilt or spin on arrival, no swinging,
  no overshoot, no spray of sparks, no wind-up dip. Idle life is light (a sweep, a glow lift); the only idle motion
  allowed is the one that says the meaning (the upgrade arrow rising through its chip).
- **Place it on his geometry exactly**: a badge's middle on the button's corner or a spot he uses, never "a few px
  in" half over a stroke. Size it against its nearest sibling (a little bigger than the key badge), not by eye.
- **A badge hanging past a corner is part of the piece in the reach check** ("Brackets, picked and side by side"):
  count its half side and its arrival pop toward the neighbour (the CHARACTER button's chip once stood 19 px into a 28 px gap).
- **Bench it before shipping**: next to the control in a story, rendered in rur on the real buttons, at rest and in
  motion, beside his render: "would he have drawn this?"

### Engine facts found here

- **A finger sliding onto a GuiObject fires its `InputBegan`** (its `UserInputState` is `Change`), so one touch can
  begin on every control it crosses: a drag on a volume slider that strayed down moved all three. A press handler on
  a UI piece returns unless the state is `Begin`. `UserInputService.InputBegan` fires for a real press only.
- **A UIGradient blends its keys in squared space at 8 bits** (rur `docs/images.md`, measured against Studio): a dark
  key's channel under about 16 renders as 0 ((18, 11, 34) came out (16, 0, 36), a magenta cast). `Components.Gradient`
  puts each channel's brightest on the frame and lets the keys only scale it down. Every dark ramp goes through it.
- **A UIGradient on text is worked out letter by letter, and again for its UIStroke** (performance/phone, round 16: 660 of
  the HUD's 815 GUI effects a frame): text of one colour takes TextColor3, never a gradient of one colour.
- **His TextScaled boxes are cut to the glyphs**: TextSize is the box's height, a cap is about 0.6 of it.
- **TopbarPlus clips its icons** (widget and button) and clips the button again on every deselect: an icon wearing
  the HUD's panel is unclipped, and again after each deselect, or its shadow is cut.
- **An atlas glyph is fitted inside its cell**: draw it in `Components.GlyphBox(longest)` / a Picture in
  `Components.PictureBox(longest)` to land his measured size.
- **`TextBounds` is in screen px, scaled by every UIScale above the label**, while `UDim2.fromOffset` is design px. A
  word measured by a hidden copy is divided by the root's scale (`vide.untrack(state.Scale)` or `PageScale`), or under
  1080 the slot comes out narrow. Check measured layouts at `--viewport 960x540 --scale 1` too.
- **What a button sinks is `InputSink`, not `Active`** (`None`, `Activate` the default, `All`). `InputSink = None`
  still fires `Activated` (measured in Studio 2026-11-30). Under a mouse, `UserInputService` reports every press over
  a GUI as processed whatever the sink, so how a touch passes is judged only on a phone.
- **`Motion.Progress` reads 0 before its start**: `1 - Progress(t, LAND, FLASH)` flashes the whole way in. Gate it:
  `if t < LAND then 1 else Progress(...)`.
- **Never `:Destroy()` in a `vide.cleanup` what that branch returned** (vide 0.4.1). A `switch` / `show` / `derive`
  child runs its old branch's cleanup FIRST and unparents its instances AFTER; a destroyed instance's Parent is
  locked, the error stops vide's child update halfway and the next swap works from a broken list. A branch that must
  not leave instances alive (rigs, Animators, gun pictures) destroys them a frame later
  (`task.defer(piece.Destroy, piece)`); one that holds nothing of the kind is left to vide.
- **Inside a `vide.batch`, a derive can be read before it caught up** with the source the batch changed: two derives
  off one answer are read with a fallback for the older one (`asked() or level`). Stories never catch it (they write
  sources by hand, not in the controller's order).
- **A UDim's Offset is a whole number** (Position, Size, UICorner, UIPadding, a stroke's BorderOffset): 1.29 is 1.
  Only a Scale, a stroke's Thickness and a UIScale keep a fraction.
- **So anything that moves slowly rides its Position's Scale**, never `fromOffset(math.round(...))`: a drift of 6-34
  px a second waits and snaps in an Offset. Work the move in px and divide by the parent's size:
  `UDim2.fromScale(x / size.X, y / size.Y)` (`ShopController/Backdrop`'s `tile` and `smoke`). Whole px stay right for
  what sits on the grid (an edge, a line, a bob written only on a new px) and for sizes; keep per-frame writes to the
  few layers that drift (each one lays its ScreenGui out).

### Lines and borders in whole pixels (2026-11-30)

**Why.** Every UIScale over a frame multiplies its size; below 1080 (0.77 on an 837 px window, about 0.3 on a phone)
a 1-3 px edge or line is a fraction of a screen px, and Roblox snaps each frame edge to the grid on its own, half up.
A 1 px line frame is one row or none; an edge made as a coloured frame with the face inset is 2 px on one side, 1 on
another, 0 on a third (519 such edges in the stories, rules vanishing under the party screen's titles); a line
`max(1, 1 / scale)` design px tall did nothing because it went in an Offset. A UIStroke draws from its frame's snapped
edge, even on every side; its Thickness is still multiplied by the UIScales (`FixedSize` only means not a share of the
frame), so sized to a whole number of screen px it is crisp everywhere (rur matches Studio's snapping).

**The rules.**
- **No edge as a frame with the face inset in it.** Paint the frame the face's colour and lay
  `Components.Border(corner, bands, zIndex?)` in it: each band (`{ Name, Px, Color, Transparency?, Gradient? }`,
  outermost first) an Inner stroke of whole screen px. A face that holds pictures or a layout can stay a transparent
  frame inside; one standing higher than 2 among its siblings gets the Border's `zIndex` over it. Panel, Card, Slab,
  FlatSlab, DarkPlate and Plaque are built this way.
- **No 1-3 px line as a frame**: `Components.Hairline(px, color, transparency, props, isVertical?)`, on the side its
  AnchorPoint names. Never inside an AutomaticSize frame (it grew a price's width to the whole card). A line of 2 px or
  more there stays a frame.
- **`Heading.Rule` reads its own scale.**
- **Thicknesses go in floats**: `UI/PixelSnap` gives an instance the product of the UIScales over it (followed as they
  spring) and turns design px into a Thickness or Scale of whole screen px (`Whole`, `Bands`). Never write a thickness
  worked out from the scale into an Offset.
- **A rim light stays a stroke on the face** (`Components.RimLight`): on the Border its gradient started lower and
  came out weaker.

**Studio's device emulator shrinks the picture, not the layout** (2026-12-01): with "HD 1080" on a smaller viewport
the client reads 1919 x 1080 (scale 1) and Studio resamples the finished image, so 1 px lines vanish there whatever
the code does. Judge thin lines with the emulator off or at a size that fits, or with `pixels.py`.

**The check.** `python3 tools/uimatt/pixels.py <out> [scale] [Story ...]` renders every story under a UIScale on its
mount (0.7746 by default, 0.3 for a phone) and lists uneven BORDERs, LINEs of non-whole screen thickness and STROKEs
under a screen px. Run it after adding an edge or line. (rur's `--scale` is DPI, which PixelSnap does not see.) What it
still lists is fine: bars of 2 px and more, a rotated close X, text outlines, a few soft half-transparent strokes.

### Phones: what broke on a real one, and the rules that keep it fixed (2026-11-29)

The user's Android (about 880 x 394 points at 1.8 px a point, HUD UIScale about 0.36) sent back 35 screenshots, almost
all one bug:

- **Roblox's Text Size setting grows every label** not `TextScaled` by a fixed number of px, and on a phone it follows
  the phone's font size (on although the Roblox menu read Medium). Measured at Large: +4 px at every size, so under a
  0.3 UIScale a 20 px label drawing 6 px drew 10. Every fixed box overflowed.
- **`TextSizeController` (global) caps every PlayerGui label** at `round(TextSize x every UIScale above it)`, followed
  as the scales spring (the constraint bounds the size AFTER the UIScales; a bare-TextSize cap was wrong both ways).
  `MaxTextSize` stops at 100: a label drawn over 100 px goes uncapped. A label whose Parent is gone is skipped (its
  constraint's Parent is locked).
- **A text measure carries the boost; a capped label does not**: `GetTextBoundsAsync` / `GetTextSize` measure at size
  + 4. Measure at `size - TextSizeBoost()` (`GlobalClient.UI.TextSizeBoost`).
- **To see it in Studio**, set Text Size in the playtest's Roblox menu (it persists). `GuiService.PreferredTextSize`
  is read-only, and rur draws at Medium.
- **Render at the phone's density too**: `--viewport 2400x1080 --scale 0.566` draws pieces at the phone's real px
  (Game stories need `.game.plain.project.json`).
- **A full-screen overlay sets `ScreenInsets = None` and nothing else**: `IgnoreGuiInset = true` alone switches to
  DeviceSafeInsets and stopped short of the notch side. Setting both through vide is order-dependent.
- **The top bar's icons keep their size while the HUD scales**: it is 58 points tall, about the top 160 design px on a
  phone, and anything placed there must clear the icons at phone scale (`HudController`'s `updateTopbarRoom` drops
  SQUAD's word and slides the skip block by `state.TopbarRight`).
- **The Gold packs stay under the UPGRADES column on a touch screen** (the user's call; moving them beside it was sent
  back).
- **A button never takes the finger from the stick** (the user's rule, from SAMM): a finger that lands on a button in
  the stick's area and moves is the stick's, centred where it landed; one that lifts without moving taps the button.
  Roblox marks a touch that starts on a button processed whatever its `InputSink` (`None` included; `Active = false`
  lets it through but never fires `Activated`; measured 2026-12-13 in Studio's touch emulation), and the thumbsticks
  take only unprocessed touches. So `TouchPassController` watches such a touch and, past a slop (2.5% of the screen's
  height), hands it to the active stick's `TakeTouch` (added to the forked PlayerModule's `DynamicThumbstick` and
  `TouchThumbstick`), switching the buttons under it to `Active = false` until the frame after the finger lifts, so the
  release fires nothing (`Hand.Track` lets go of its press). It never takes a touch from a piece with `InputSink = All`
  (the fire button: a button whose drag is its own sets that), a list that scrolls, Roblox's jump button or a screen's
  dim (a button the size of the screen). Studio's phone simulator builds no touch stick while a gamepad is plugged in
  (`PreferredInput` stays `Gamepad` until a touch).
- **The fire button (`TouchFireController`)**:
  - **The lock is an offer for a finger holding still**: it waits for the finger (within 0.15 of the button's
    diameter) and the view (within 2 degrees) to hold 0.4 s, and goes down when either moves; a finger sliding toward
    it keeps it up.
  - **A part of a split picture moved off its whole shows the cut**: the open padlock swings on its long leg's foot
    (`padlock.luau`'s pivot), never lifted past its overlap.
  - **A world point drawn on screen is projected after the camera's step** (`BindToRenderStep` at
    `Enum.RenderPriority.Camera.Value + 2`), never at PreRender.
  - It was drawn at nothing on a phone because a hitch stranded its clock: see "UI time is `UiClock`". The client
    still prints `[TouchFire] <reason>`; take it out once a phone confirms the fix.

### Phones, round 2: one bigger layout, measured against Survive a Million Monkeys (2026-11-30)

The user's screenshots of ours and SAMM's on one phone are `ui/*.jpeg` and `ui/SAMM/*.jpeg` (1600 x 717, 1.82 px a
point): our words drew 1.35x to 3x smaller than SAMM's. The user chose **one bigger layout for PC and phone**,
reorganised for mobile where it helps, not a phone-only layout or a text floor. Every piece since is held to:

- **No word under 20 px at 1080** (about SAMM's smallest captions); names and button words 21 and up. A long name
  wraps to a second line in its band rather than shrinking (`ItemCard`).
- **A word never touches its stroke**: a tile's word keeps 10 px off its edge and shrinks to fit; a chip's padding is
  equal both sides, sized to its measured word.
- **Scaled text wraps whenever two lines come out bigger**, whatever `TextWrapped` says: a one-line title's box is one
  line tall.
- **Words on something that scales (a press, a deal) never re-wrap**: the size cap applies after the UIScales, so a
  shrinking card wrapped its title onto another line. `ItemCard` cuts its lines once at rest (`layOut`, `\n` between)
  and draws them unwrapped at a fixed size.
- **A small card whose picture matters is made taller, never its words smaller**: the classes screen's abilities had a
  slim band of 16 px names (`ItemCard`'s `IsCompact`, gone since 2026-12-21); at 143 x 162 with every card's band the
  picture kept its size, `PICTURE_DROP` under the price. A line across a grid's columns takes `IsWide`.
- **A prompt whose words are about a key says the key inside them: `UI/KeyWords`** (HOLD [SPACE] TO SKIP, LET GO OF [B] TO
  DAP): one template with {key} in it, translated whole, the key drawn there as `Components.WordKey` (a pale cap as wide
  as its name) or the pad's glyph. A key before the words read as one of them ("space hold to skip", "B point with the
  mouse", 2026-12-25). Words that say nothing of a key draw none, and a key is never written as letters (a pad's
  `KeyLabel` is BUTTONR2). A key that only names an action ([F] BUY, a card's corner) stays a badge.
- **Clear the phone's own controls** (on the 2411 x 1080 canvas): Roblox's top bar is 159 tall, its buttons end 647
  in; thumbstick top about 818, jump button top about 830 at the right; the fire button about 354-602 from the right,
  572-821 down. The match HUD's columns end above them; HEAL ALL / NUKE ALL / CHARGE NOW stand beside the abilities.
- **HEAL ALL and NUKE ALL are on the screen only while the moment asks for one** (the user, 2026-12-26, from a player's
  "the first mission starts with 13 buttons"): `state.AskedItem`, one at a time, a squadmate down, then low health, then a
  crowd over 30 (health before the crowd: a late wave is over that line nearly all along). Each leaves a little past the line
  it came at, or it would blink. Moments `AskNuke` and `AskSwap`, control `Downed` (Hud.story). A pad's cursor on a card is let
  go as the card leaves; anything else that comes and goes under a selection owes the same.
- **GOOBER says one thing in a player's first run: that the next gun can be bought** (the user, 2026-12-28;
  `HudController/Lessons`), once the Gold has covered it 10 s and it is still not bought, and once more 40 s later, with
  `Spotlight.Point` on its card: no dim, no slow motion, no press asked for. Never over a toast, a banner, a boss or another
  line. Every button is there from the start, but the Gold packs (wave 6, or a buy refused, with nothing said).
  - Until then the buttons came in one at a time, each explained (2026-12-26). He pointed at what they could not use: of 66
    new players past wave 1, 38 pressed the second ability he had just shown (50 Gold; good play has 41 there) and were
    refused, and the ultimate at wave 5 was near empty. HEALTH's first two levels (120 Gold) put off the Double Barrel (150).
    **Never point at what cannot be paid for or used right now**, nor at what has its own tag (`ReadyTag`).
  - **An arrow over the fight is gold with an ink outline**: in GOOBER's pale blue it was lost on the dig's sky. **One picture
    turned for every side** (`EIcons.Arrow`): `ArrowUp` is another shape and read as another arrow (the user).
  - The squares from his face to the arrow lead the eye there and fade in 1.6 s: all line long they crossed the player.
  - The squares' ink is a UIStroke: a Frame's border does not fade with its BackgroundTransparency.
  - What pops in on a loose spring leaves on a calm one (`Items`): on the loose one it was cut off at full speed.
  - Moment `TeachWeapon` (Hud.story), console `lessons`, check `tools/lune/lessons.luau`; the old films:
    `Assets/ui/items_on_demand/teach/preview/`.
- **Every lobby panel starts under the top bar** (190 on a phone, `panelTop`), never at his 100 or 160: a panel his
  layout puts higher is shortened, not slid under the bar.
- **The lobby HUD scales by the whole height** (`Hud.ScaleFor`). Its top row steps right into the top bar's free
  strip before the plate shrinks (`rowShift`); with no plate the Gems counter stands in the middle.
- **Line pieces up with their neighbours** (the docked Gems counter over the right panel's middle and level with the
  page's top buttons, each page's `GEMS_DOCK`, or centred above the panels where that would reach them).
- **Use a wide screen's width**: side panels stand `pageSpread.Spread()` further out past 16:9; a position worked out
  in the page's 1920 adds the spread for a side panel.
- **SAMM is the bar for sizes and arrangement**: lobby rail a two-column grid on the left with INVITE FRIENDS under
  it, the invite card and gift toast on the right, PLAY / WEAPONS / CHARACTER 22 px off the bottom, EXIT 380 x 84, the
  hotbar slot 156, the tier tabs 170 x 150.
- **On a PC the HUDs draw at 0.8** (2026-12-01): `Theme.HudScale` multiplies by `Theme.DESK_SCALE` when
  `GuiService.ViewportDisplaySize` is `Medium` (laptops, monitors; physical size, not resolution) with no touch.
  Nothing moves or reorganises, only size (the user's rule). What must stay big takes `Theme.FitScale` (the upgrade
  picks, the lobby's entrance); the full-screen lobby pages have their own fit. Roblox has no automatic UI scaling.
  Whether Studio's emulator changes `ViewportDisplaySize` is unchecked. Preview: `Assets/ui/phone/preview/deskscale/`.

**How to check a change at phone size** (before showing one; the user cannot judge 1920 renders):

1. Render each story at design size and run `python3 tools/uimatt/phone_measure.py <renders> --labels --buttons`
   (every label's size in points on the phone, every button under 44 points).
2. Render at the phone's shape: `--viewport 2411x1080` (`--topbar-inset 159` for a lobby screen), the lobby HUD story
   with `{"Touch":true,"Phone":true}` (`"Covered":true` under a screen, `"Moment":"Dock"` on the pages;
   `--background transparent` to lay it over one).
3. Frame it: `python3 tools/uimatt/phone_frame.py out.png hud.png [screen.png] --stick --samm ui/SAMM/<Screen>.jpeg`,
   compare with SAMM's, and keep what the user is shown in `Assets/ui/phone/preview/`.

### Cut off or under Roblox's buttons: what players sent back (2026-12-25, rendered in rur, not playtested)

- **HOLD TO SKIP half under the screen's bottom**: it is centred on the scene's bottom bar, and a story scene's bar read 0 until
  the scene began (and was no vide source, so the plate stayed there). `storyScene.BarShare(sceneId)` reads the film's own bar,
  and the plate rests at least `Layout.BOTTOM` off the edge.
  As a bar slides away it carries the plate out whole: held at that least height, it was left hanging over the match.
- **WEB OF FORTUNE under the top bar**: `panelTop.Lift` only raises a panel. One laid out higher than 175 takes
  `panelTop.Drop` too (the market's header, SPIN's five reels, which are slimmer there).
- **The level plate's "!" on Roblox's chat button**: the plate kept 16 px clear, its Notice hangs 20 past it (`PLATE_CLEAR`).
- **In a HUD, `UI/HudScreen`** has the screen's size and Roblox's top bar in the HUD's px: `Top(left, least)` is the highest a
  piece may start, `FitMiddle` the scale of a centred panel (SQUAD, the results, EXTRACTED). Below `Theme.MIN_SCALE` the screen
  is shorter than 1080 design px, so a height is never taken from `DESIGN_HEIGHT`.
- **The boss's bar under SQUAD on phones no wider than 16:9** (2026-12-26): the top bar's own icons (`state.TopbarLeft`) reach over the
  strip, the boss's bar and an event's panel there, so each stands under them, by its own width (`BossBar`'s `underIcons`); what hangs
  off the bar follows it (`barDrop`, `barBottom`). See it with the Hud story's `Icons` at 781, 1920 wide, `--topbar-inset 159`.
- **A lit button with words close by**: `Spotlight.Focus(..., room)` holds the ring's reach (up to 26 px as it breathes) to `room`.
- **`Theme.HudScale` changes with what the player holds** (a pad on a phone), so `Theme.OnScreenChanged(run)` is the one
  listener: the screen's size, the preferred input, the display size and the top bar. A phone (`Small` with `TouchEnabled`) is never held up at 0.6, pad
  or not; a small PC window reads as `Small` too and still is.

### One thing in one place: words over words (2026-12-26)

The user's sheet of six: GOOBER's line across a toast, the world's words under the wave plate and through each other,
FOUND IN's maps over its caption, Roblox's arrow in the crosshair, a timer at `-0s`, a black gun on its dark card.

- **What makes room is told where the other piece is drawn now, not where it was laid out.** GOOBER's line rises with
  first person's health bar, but the toast was told its top once, as the line came in: going into first person after
  that left the toast 44 px low, across the words. `Radio`'s `placed` is called whenever the drawn top changes.
- **Over the Gold counter only one thing is told at a time**: the line, the toast and the potions' card share that
  place (`Utils/hudLine`). The toast rises over a line; the card waits for both to go and holds the next toast back, but
  a weapon just bought sends it away. The line goes under the squad screen while that is open.
- **Words on an AlwaysOnTop billboard ask `Utils/clearWords` each frame before they are drawn**: every ScreenGui paints
  over them and they paint over each other. Hidden under the HUD's middle top (`screenTop`, which now says how wide it
  is too) or behind a nearer word, and back 12 px and 0.35 s clear, so a step to the side never blinks them. The pod's
  vase names and marker and the chests' tags do; the stall's prices keep their own and ask it about the HUD.
- **A gesture's age is held at its length itself** (`math.min(now - at, seconds)`), never worked back from its end:
  `bannerMoment` had `(at + 3.6) - at`, a hair under 3.6 for most times, so a faded announcement counted as standing for
  good and held down whatever goes under it (the pod's marker hid 100 px too early; only a playtest showed it).
- **What pops under a caption grows down from its top**: a number growing from its middle covers the caption at every hit
  (a treasure's YOUR LOOT; `BossBar`'s `sunk` lowers it by half of what it grew). At rest it looks right: look at the
  top of the pop.
- **A stat's number never reaches its caption**: `StatParts.Meter` fits it to what the caption, measured in the player's
  language, leaves of the row.
- **A nearly black gun on a dark card wears a ring** (`GunPicture.Gun` with `Even` and `Rim = GunPicture.DARK_RIM`): the
  weapon card, the slot and the flight between them alike, or the ring would blink on and off along the way. They are
  the Web of Fortune's own pictures (there in the rarity's colour), here in a square box, so the ring's width varies a
  little from gun to gun ("guns in the standard box").
- **Roblox draws its arrow over `MouseIconEnabled = false` when the mouse comes back into the window** (a reported engine
  bug), until the property changes: `CameraController` writes it true for one frame and false again on a window focused
  or a mouse moved again by the edge. The crosshair is not drawn under Roblox's own menu.
- **Check**: `python3 tools/uimatt/overlap.py [--phone] [--set Goober=true] [Story ...]` lists every word over another
  word or under a plate, in every story's every Moment. A popup over the screen it opened from and a stamp are meant; a
  starred story is drawn without its baked plates, so its cards look see-through and are not; `Admin Joining` has no
  screen size on purpose. Give `--at` several times for what pops.

### UI time is `UiClock`, never `os.clock()` (2026-11-30)

- **What broke**: gestures drew off a `Now` written only while `now < motionUntil`; a phone froze 3 s as a match
  began, so the last write fell short of the gesture's end and the fire button was drawn at scale 0 all match.
  Studio's emulator never froze.
- **The clock** (`GlobalClient.UI.UiClock`): `Now()` counts every frame as at most `MAX_STEP` (0.1 s), so after a
  hitch a gesture goes on from where it was. `Motion(clock)` returns `stir(untilAt)`: written every frame up to
  `untilAt` and once at or past it, so a gesture always lands. `Wake(stepper)` is for a clock that also runs for its
  own reasons: write first, answer whether to go on after, write once more when it stops.
- **A gesture that raises an error is dropped and the rest go on** (2026-12-25): one kept raising it every frame and
  stopped every other gesture.
- **vide's springs are stepped by `GraphicsQualityController`**, a long frame held to `UiClock.MAX_STEP`: on its own
  vide steps all the time that went by at 120 a second for every spring in one frame: 200 springs after an hour away
  took 5.6 s on a PC, and the error report of 2026-12-13 has clients over 15 s in it.
- **Stamps and clocks are UiClock time** (`...At`, every clock source, `stir(UiClock.Now() + seconds)`), child modules
  comparing a time with a state stamp included.
- **Real time stays on `os.clock()`** (countdowns from server seconds, a purchase dialog's wait, input repeat, the
  range's dummies) and is never subtracted from UI time: a countdown reads `endsAt - os.clock()`.
- **Another system's `os.clock()` stamp drawn on a UI clock goes through `UiClock.FromOs`.**
- **Test a gesture under a freeze**: a probe busy-waits 1.5 s on the frame after the gesture starts, then compares
  every element's AbsolutePosition, AbsoluteSize, Visible and transparencies with an unfrozen run (leave out idle loops:
  elements that move between two plain snapshots 0.5 s apart).
- **A phone bug the emulator does not show: suspect a hitch**, and have the client print what it draws (its clock
  against `time()`, position, size, what keeps it off, the first opaque piece over it) to the developer console. A
  connected pad makes the emulator's input Gamepad, which hides the fire button until a click comes in as a touch.

### Icons: every one is a rendered picture, named in EIcons

Icons are rendered low-poly pictures (`Assets/ui/rendered`, its `STYLE.md` has the prompts and workflow). The user
said not to let any icon escape, even ones left flat "on purpose":

- **Draw an icon as `Components.Picture(EIcons.X, props)`, sized with `Components.PictureBox(longest)`.** `EIcons`
  names every picture by what it shows (`Rank`, not `Level`; `Helmet`, not `Classes`), written by `build.py` from its
  `NAMES`; a data table's `Icon` holds an `EIcons` value. The one flat glyph left is Robux (`Components.Icon("Robux")`
  in a `GlyphBox`): Roblox's mark.
- **A sweep is an inventory, not a skim**: grep `Components.Icon`, `Icons.Cells`, `ImageRectOffset`, `Text = "?"` and
  frames laid out as a mark, then list what stays and why. What stays: Robux and the controls that are shapes, not
  things (close X, menu lines, +, `< >` chevrons, `»` separators, the "?" help button, the "?" over an undiscovered
  enemy on the index's stage).
- **`ImageColor3` multiplies**: on a coloured picture it only darkens. The white-plastic marks (Check, Arrow, Replay,
  Skip) take a colour; anything else changes state by darkening, transparency or scale. Design a state change as one
  of those three, never a recolour.
- **A picked tab's icon goes white with its word** (the user, 2026-12-15: "the icon of the button doesn't put itself
  white too"): a tint cannot whiten a coloured picture, so every picture a tab bar wears has a white twin
  (`<Name>White`: its shape and shading in white and light grey, made from it on every build by `build.py`'s
  `whiten`, listed in its `WHITE`), and `TabBar` fades the twin in over the picture as the tab is picked. A new tab's
  picture goes in `WHITE` (the Shard is white already). **A pressed card's weapon whitens with the card** the same
  way: every weapon's standard-box picture has a twin (`<Weapon>EvenWhite`, its shadow kept dark), faded in by
  `GunPicture.Gun`'s `Wash` (the card's `Hand.Wash`), its rim taken to white: the card's wash covered only the part of
  the weapon on the card, never what breaks out over its top.
- **A picture whose name changes is `Components.Picture(function() ... end, props)`** (several atlases: the `Image`
  follows the name as well as the offset).
- **Below about 18 px a picture is its biggest shape**: for a small slot pick the take whose main shape says the thing
  alone.
- **Uploading a changed picture** (2026-12-20, the passives): `build.py --upload` sends only the pages whose pixels
  differ from the `Pictures*.png` already on disk, so a dry `build.py` run first (to look) makes the upload keep every
  old id and nothing changes in the game. Take the changed pages out of `asset_ids.json` before `--upload` (which
  pages: compare the cells against a copy taken before the build, counting only pixels with alpha: the bleed under
  transparent pixels moves on every build). Read `build.py`'s `NAMES` just before the upload and tell the other
  sessions: a block another session has appended unapproved goes up with yours (it did once: their pages had to be
  rebuilt and re-uploaded).
- **Offline**: each story's `SWAPS` maps an atlas's uploaded id to its local PNG, keyed by one picture on that page, so
  a re-upload needs no story edit; a new atlas page needs a line in every story (`tools/uimatt/*.story.luau` and the
  three in `src/Lobby/Client/Stories`).
- **Each shard type's picture is its model rendered** (`TShard.Icon`, `EIcons.Shard<Type>`, `events/render.py`'s
  `shard_*`, leaning over to its right; 2026-12-20): drawn as it is, never the white `EIcons.Shard` tinted to the type
  (Architecture.md, the black market's shards paragraph). The white one stays for shards in general (a tab, a header).
- **A boss's own picture is its head rendered from its mesh** (`Assets/ui/rendered/heads/`, named by
  `TEnemyBoss.Icon`), not a generated take. A new boss needs one.
- **An event's mark is its own models rendered as the index draws them** (`Assets/ui/rendered/events/`: posed, glowing
  and seen as `IndexController/EventPicture` shows them, laid on the canvas with the heads' shadow and glow), on its
  panel, its banners and wherever `TEvent.Icon` goes; the meteor panel's meteor and crystal and the hunt panel's chest
  too. The treasure bodies, whose body will be any enemy, are drawn as what they spill: the game's own pixel coin and
  Gem (`ReplicatedStorage.Models.Coin` / `.Gem`, the user's call 2026-12-12). A new event, or a changed model or
  pose, needs `render.py` and `build.py --upload` again.
- **No live model where a picture will do, in the match or the lobby** (the user, 2026-12-12: ViewportFrames are dear
  on a phone, the Index's drag and click on the models were never needed, and a shot mid animation is enough). Each is
  its live picture rendered by the game's own picture code (`Assets/ui/rendered/live/capture.py` runs
  `Capture.story.luau` in rur and keeps each 1024 canvas, so the render in the same box draws what the box drew, its
  shadow included; a Pixelated map is swapped for an 8x nearest-neighbour copy, since ror draws maps smooth):
  - **Guns**: `TGun.Icon`, level in a square box; every still gun is `GunPicture.Gun`, which sizes the render to the
    fit Build would give it (a lean, a wide `Fit`, from the model's own parts) and turns it by the lean. The hotbar,
    the weapon card and its flight, the weapons screen, the shop's cards and receipt, the daily and free rewards, the
    range's strip. A turn on hover or in a showcase is gone; a claim's spin and the receipt's sway turn in the plane.
  - **Abilities and passives**: `TAbility.Icon` (`AbilityPicture.Icon`, at the kind's zoom) on the match's column, the
    range's and the classes screen; a passive drawn as a scene has `TClassPassive.Scene`. **The abilities' are no live
    render since 2026-12-15**: each shows what its ability does, drawn offline from the class's own models with
    painted spikes, lights and broken floor round them (`Assets/ui/rendered/abilities/`, its README first: the user's
    rules are there, no enemy in any and every effect painted in pixels). A changed one is `pictures.py`, `zoom.py` (its
    Zoom into `VIEWS`) and `build.py --upload`; `capture.py` leaves them alone.
  - **The health kit** (`EIcons.HealthKit`, `Assets/models/Upgrades/health_kit.py icon`: Models.md section 109), **relics, potions and the run's passives** (`TRelic.Icon`, `TPotion.Icon`, `EIcons.Upgrade<Name>`: `Assets/models/Relics/icons.py
    Relics | Potions | StallGoods --ship`: the squad screen, the toast, the Index, the lab, the upgrade cards) and **events** (`TEvent.Icon`, `Assets/ui/rendered/events/`) everywhere.
  - **The Index's unknown things** (every page): a flat white silhouette (`<Name>Silhouette`), tinted dark, burned white by
    the discovery and crossfaded into the picture, drawn by `IndexController/Revealed` alone. **Never the picture itself
    darkened**: `ImageColor3` multiplies, so its colours and paint still show (the user, 2026-12-25). `build.py` cuts the
    EVENTS, POTIONS, RELICS and PASSIVES pages' (`SILHOUETTES`) and stops at a thing added to one without its own.
  - **The Index's enemies**: `TEnemy.IndexIcon`, standing mid stride as a card at rest drew it, over its white
    silhouette `TEnemy.IndexSilhouette` (`IndexController/Picture.Still`: the silhouette tinted and burned as before,
    crossfading as it is discovered). The Mutation Lab's shard cards and picks draw the shard's own `TShard.Icon`, never an
    enemy (many enemies drop one type). The enemies' rigs and clips live in the places: `Assets/models/Enemies/index_export/`
    exports them from the Lobby's Studio (`export.py`; `--game` for the bosses' other versions, which only the Game place holds), and the story poses each from its walk's keyframes (rur steps
    no Animator, and sends ror a bone's CFrame but not its Transform).
  - **Equipment and cosmetics**: `TEquipment.Icon`, `TCosmetic.Icon` (`TLook.Icon`; the Broom Ride's is its broom),
    as their cards drew them (`GunPicture.Look`): the equipment grid, its details and slots, the locker's cards and
    slots, the boss bar's drops, the drop card (swung in and rocked in its plane) and the shop's receipts. **Only a
    worn look keeps a paint** (the user, 2026-12-12, after Just Volleyball: a look taken off forgets its colours,
    `EquipmentCore.Wear` and `ForgetUndrawn`; a saved outfit keeps its own), and only a painted worn look is drawn live
    (`Parts.Picture`), so a screen holds at most a live picture a worn slot.
  - A picture inside a CanvasGroup is drawn, where a ViewportFrame draws nothing: the squad screen's relic cards hold
    their pictures again.
  - A new gun, skin, passive scene, Index enemy, piece or cosmetic, or a changed model or view, needs
    `capture.py` (and `export.py` for an enemy) and `build.py --upload`. **Still live**: the results' avatar and the
    classes screen's, the dressing room, the outfits, a painted worn look and the shop's theatre.

### Notices: what waits behind a button (2026-11-23)

`GlobalClient/UI/Notice` is the chip a button wears while something waits behind it, in both places: an up arrow while
the Gems held buy or raise something there (WEAPONS, CHARACTER, a weapons tier tab, an owned gun's corner), "!" while
something is new or ready (ORDERS, INDEX, LAB, the top bar's Daily). **One sign for "something waits", never a count
beside a "!"** (the user, 2026-11-26). The weapons slab and tabs share one rule, `WeaponsController/Parts.HasOffer`;
the signals are written into the lobby state (`CanUpgradeWeapons`, `CanUpgradeClasses`, `IndexCount`, `OrdersReady`).
Benches: `src/Lobby/Client/Stories/Notice.story.luau`, `tools/uimatt/LobbyHud.story.luau`.

- **The mark leads all the way to the thing** (the user, 2026-12-21: with only the button marked they claimed the daily
  orders and never knew an achievement waited one tab over). Whatever lights a button's "!" lights the tab it is on too,
  the same way: `TabBar`'s `IsWaiting(index)` gives a tab off show the "!" on its top right corner, the lit glow and the
  light crossing it every 2.6 s, on a clock of the bar's own. Never a count (the orders' tabs wore a small "1" and it
  was not seen) and never the light alone (the daily screen's SPIN). A screen whose button gets a new reason to call
  gives its tab the same reason.
  Something won to wear goes all the way too (2026-12-25): CHARACTER, EQUIPMENT or COSMETICS, the slot's filter or the rail's
  section, and NEW on the card (`Parts.HasUnseen`, `Parts.NewRibbon`); EQUIPMENT opens on the new piece itself.
  CHARACTER's up arrow goes the same way: the CLASSES tab (`WaitingKind = "Upgrade"`, a gold glow), the class's card, the
  ability's card, each asking the rule under it (`Classes.HasAnyOffer`, `HasOffer`, `CanRaise`).
  WEAPONS' too (`WeaponsController/Parts.IsOffered`): on a gun owned in the top left corner, on one the Gems held can
  buy over the band's right end (`ItemCard.OverBand`), as a price fills the top row.
- **A Notice never crosses a panel's inner line** (10 px in from its edge; the user, 2026-12-21): on a tab its middle is
  5 px under the corner and 2 out (`TabBar.Layout.NOTICE_AT`), clear of the line and of the longest word.

- **A badge is one of his pieces, not a sticker** (the first chip, gold or red with a thick ink rim, a chunky arrow,
  sparks and a swinging "!", was "too childish"): the Plaque is his key badge (ink square, 2 px edge) in the accent;
  accents are his gold (can raise) and pink (calls). `Notice.GAME_LOOK` is what the game draws.
- **Its middle is exactly on the button's top left corner**, over the bracket's corner, a little bigger than the key
  badge (40 on a rail card, 48 on a slab, 26 on the top bar, where it takes the panel's top RIGHT corner). Inside the
  piece the hand scales, so it rides hover and press.
- **Its mark takes the accent by tint** (white-plastic `ArrowUp` / `Exclamation` times gold or pink on ink).
- **Calm motion**: grows from 0.6 while fading in with a 12% lift, one flash, one ring; the call is light (sweep and
  glow) plus, for the arrow, the one move that says "up" (out through the top, back up from under, no dip).
- **What a chip cannot do is not built**, and every piece that fades reads one `opacity` derive.
- **It comes on springs, it calls on the clock**: the call is a curve of the caller's `Now` from its `CallAt`, so the
  lobby's buttons call one after another (`Gesture.NOTICE_STAGGER`) every 2.6 s while anything waits, the button
  behind lighting on the same beat. The face clips the arrow, so the chip never turns (a turned frame stops clipping).
- **Going is slower than coming** (0.16 s up, 0.34 s down): one fast spring was gone in two frames, a blink. Out of
  the renderer under 6% of its size, or a speck lingers.
- **It shows only once its button has landed.**

### Ribbons: NEW across a card's corner (2026-11-23)

`GlobalClient/UI/Ribbon`: the word on a band across a card's top corner (the index's cards, the upgrade card's NEW /
LV n). NEW BEST and the drop card's NEW EQUIPMENT are not ribbons (a stamp on a number, a heading).

- **The card's child, sized to it, clipping the band at the card's OUTER edge**, so the band runs off the card and
  reads as wrapping it. A plain `ClipsDescendants` frame clips its turned children (no CanvasGroup needed); brackets
  stand outside it. No folds: straight frames over a turned band always cut it.
- **Lit in this UI's smooth light**: one `Components.Gradient` ramp across the band (toward white at the top, through
  its colour, deeper at the bottom), its shade 3 px down fading out; no outline. Hard lit rows and a square glint were
  sent back as "the pixel look from Ballarc, the light from the top is too square". Turned frames, not a picture: any
  colour and size, the word a child of the band.
- **The word must fit its short side**: `Ribbon.MinAlong(wordWidth, thickness)`.
- **Beats off its own stamps on one shared clock**: slaps in from beyond the corner (0.2 s, decelerating, mostly
  clipped), swells 35% with no wobble, white flash, one ring, the light along it; every 3.2 s the ribbons on show catch
  the light in turn (`CallOrder`). Taken off, it flashes and is pulled out through the corner; the clip ends it.
- **Built on show, it waits `Delay`** for its card's deal; shown later it slaps in at once.
- **What a pick turns over is not news**: the ribbon follows `IsRevealed`, not `IsFaceUp`, so a spin never replays it.

### One card: what is picked from a grid, and the lobby rail (2026-11-24)

`GlobalClient/UI/ItemCard` is the one card for a thing picked from a grid (guns, equipment, abilities, the index's
enemies and recipes) and the lobby HUD's rail. Four near-copies had drifted ("all different but really close"):
**coherence means one component, not four matched by hand.**

- **One value each, whatever the size** (`Look` in the module): tint 0.35 with his corner marks, a 28 px dark band
  with the title (15 px, shrinking only to fit), an accent rule along the band's top, 24 px badges 8 px in from each
  top corner, brackets 20 long. A price or ULT is `ItemCard.Chip`. The picture is centred over the band.
- **Corner meanings, the same on every screen**: top left says what it costs or that it can be raised (price, ULT,
  the Notice's arrow); top right whose it is (green tick equipped or worn, small lock not owned). The big padlock over
  the picture means not discovered; NEW is the ribbon.
- **One feel**: under the hand the picture rises 4 px and grows 10%, the rule stretches and lights, the glow lifts; a
  press pops the picture. Picked: brackets close, glow brighter, the band flares and settles warm, the rule at full.
  Dealt in, a `Sheen` crosses it. A gain is the caller's `Flash`, `Ring` and `Pop`.
- **A new grid uses it**; a new state is a badge in one of the two corners or a light the card already has, never a
  fifth look.

### Motion in this style

- **Nothing that grows is left on the default anchor.** A `UIScale` scales its frame about its `AnchorPoint`, and so
  does a function `Size`: on the default (0, 0) a punch, pop or swell grows right and down and reads as sliding, and
  the user reads it as the tell of a piece made without care ("the top left gives the AI look"; again on 2026-12-12,
  the treasure hunt's TIME LEFT and the siege's PRIZE punching from their corners). Anchor it at its middle (0.5, 0.5),
  or its left or right middle when it is aligned that way, and place it by that point (Position = old corner + half
  its size, so it rests where it did). Top-left only where growing from the corner is the point: a bar's fill growing
  from its left edge, a root filling its parent whose UIScale is a layout scale, a list stacking down from its top. A
  piece a UIListLayout places ignores its AnchorPoint: a centred row already grows from its middle, otherwise the
  scale goes on a child anchored in the slot. Before calling a piece done, read the AnchorPoint of every element
  with a UIScale or a function `Size` in it. **`python3 tools/uimatt/anchors.py` lists every one that does not** (written
  2026-12-16, after the achievement card's medal went out popping from its corner): run it after any UI change.
- **One ring, and square** (the user, 2026-12-28, of the sent invite's landing: "uses a circle echo when we always use square"): a small
  corner (6 px, or the piece's own), never `UDim.new(0.5, 0)`. A shockwave is a single outline growing by pixels at one weight; the two-ring echo described for Last
  Wave is not used. A shape that is not round throws itself: a star lit throws one echo of the star (the user: "the
  echo should have the same star shape as the star"; `LevelStars`).
- **Never hide a moving thing with Visible**, a fill included: turned Visible it draws a frame where it last stood.
  Fade it (`Transparency` 1).
- **A sweep rides an envelope** (`Components.Sheen`): nothing at either end, so it never pops off.
- **One element changes shape rather than two swapping** (the WAVE plate becomes NEXT WAVE IN; the countdown square
  pops out under it and is swallowed by it; the boss strip slides out from behind it).
- **Juice is motion; at rest the screen is his render.** A colour or part that changes his look at rest is not juice.
- **A readout written every frame is written at the resolution it draws at** (SKIP WAVE's cooldown rounded to the
  fill's pixels): any write redoes the ScreenGui.

### A screen's life: open, swap, leave, scroll (2026-11-23)

Check a new screen against each line before showing it.

- **One screen up at a time.** Anything that opens a screen over another goes through `LobbyController`'s
  `swapTo(open, isOpen)`: the screen up leaves first, the new one comes in `SWAP_SECONDS` (0.2) later. A new lobby
  screen joins `isPlayerScreenUp` and `closeScreens`; a `selected` event a screen fires itself must find it already
  up and do nothing.
- **One way out, in one place: EXIT.** Every lobby screen and modal leaves by his pink EXIT, 302 x 72 at (809, 969)
  on 1080 (middle (960, 1005)): the thumb learns one spot. No corner X. A panel ends by y 940. EXIT is one component,
  `ExitButton.Build(gone, onPress, props)`, on the screen, not the panel; it drops in with the first panel
  (`ScreenMotion.Gone`) and shrinks away as the screen shuts. Something opened over a screen has no close of its own:
  EXIT goes back one step. A click on a modal's dim still shuts it. Screens that follow one another with the same way
  out share ONE EXIT that stays put (the pad's `Party/Exit`, from the party screen through the queue): one shrinking
  while another dealt in at the same spot read as a new button.
- **A screen fits 1920 x 1080 to the whole window and centres it** (`min(height / 1080, width / 1920)`, `PageScale`),
  never the lobby HUD's scale (which takes Roblox's top bar off first and stood screens 54 px higher).
- **Everything leaves together**: panel, tabs and scroll are one `Components.FadeGroup`. A piece left out holds at full
  while the panel fades, then vanishes ("some things snap").
- **Nothing is on screen before its entrance**: a card deals in through a group of its own, with room round it for
  glow and brackets (a group clips). A veil over a card shows as a dark card. **Only what is in view as the screen opens
  deals** (2026-12-17: the achievements' 43 cards scaled together every frame lagged their open): `Scrollbar.Seen(window,
  height, from)` answers whether a piece's span of the canvas was in the window as its screen's pieces started coming
  in (`from`, read again only then); one out of it stands as it will end. The test goes inside the piece's clock derive,
  ahead of any read of the clock (`if not isComing() then return 1 end`): a vide derive runs on every tick of what it
  reads whether or not anything reads it, so a gate outside it saves nothing. A list's pieces share one derive where they
  move alike (the achievements' `Grown`), and the scrollbar's own entrance stays ungated.
- **A screen opens where it lands**: a scroll's `CanvasPosition` is set on the frame as it is built, never deferred.
- **Never the engine's scrollbar** (`ScrollBarThickness = 0` and `ScrollBarImageTransparency = 1`: at 0 the engine
  still drew a 1 px thumb): `GlobalClient.UI.Scrollbar` in the margin, with room made for it **only while the list
  overflows** (`Scrollbar.Spread` / `Widen` from the bar's `Room`; content glides aside before the bar unrolls). Size
  the canvas in offset.
- **Buttons side by side answer the hand alike**, and a picture on a button rides the button's growth with little of
  its own (a gift box swelling 15% in a still slab read as "only the icon grows").
- **Something sold is shown big enough to want**, with a picture of its own in a Showcase look.
- **Text is laid out for its longest case**; a chip names a benefit ("+ 15,000 GEMS"), never restates the offer.
- **Bench every moment that moves** (Enter and Leave as `rur-native sequence` strips, read frame by frame): the snaps
  above were visible only in motion.
- **A number a purchase changes is the server's**, sent with its state, never a Core constant read on the client (a
  VIP with three free spins was told two).

### One look, one gesture: the shared screen parts (2026-11-30)

Six rounds in one day came back for one reason: one kind of element drawn or moved differently from screen to screen
("you still don't have coherence"). Matching numbers screen by screen never held. **Coherence comes from ONE component
per kind of element**: a screen places the shared part and hands it its clock; a new look is a change to the shared
part, made once for every screen.

| Kind of element | The one place it lives | What it is |
| --- | --- | --- |
| A screen's open and shut, panels, cards, rows, numbers, EXIT | `GlobalClient.UI.ScreenMotion` | `Drop`, `Shown`, `Landed`, `Deal`, `Piece`, `Count`, `Title`, `Rule`, `Gone`, `PanelDelay`, every number in `ScreenMotion.Timing` |
| Tabs that pick what a screen shows | `GlobalClient.UI.TabBar` | plates, pink slab, gold words, header rule, the pick's gesture; the daily screen's header is the model |
| Lines, window / panel / section titles, gold info words | `GlobalClient.UI.Heading` | `Rule`, `Title("Window" / "Panel" / "Section")`, `Info`, `Look` |
| A details panel's ?, cost block, SHOW / HIDE, a slab's glyph and spaced word | `GlobalClient.UI.DetailParts` | the weapons screen is the model |
| A wide card's icon, before its words | `GlobalClient.UI.CardIcon` | no tile: the picture straight on the card at 0.77 of its height, a soft light in the card's colour behind it (`Light`, `Longest`, `Place`); the index's pages are the model |
| A stat, a bonus | `GlobalClient.UI.StatParts` | `Meter`, `Bonus` (`IsStacked`), `LevelRow` |
| The way out | `ExitButton.Build` driven by `ScreenMotion.Gone` | one spot on every screen |
| A paid random prize's odds | `GlobalClient.UI.OddsPanel` | the black market's RESTOCK is the model for rarities, the spins' SPIN ODDS for prizes |
| A question over a screen (a confirm, a warning, a last offer) | `GlobalClient.UI.Dialog` | the settings' RESET ALL is the model: the tile and its ring, the title, a few words, a quiet way back on the left, the answer on the right (`Dialog.Slab`, or a price) |
| A countdown's words | `formatCountdown` (`GlobalShared.Utils.Functions`) | "6D 2H", "13H 24M", "45S" |
| A word on colour (a header over a card's edge, a price, NEW BEST, a count) | `Components.Tag`; stamped on, `UI/Stamp` (`IsHeader` for a card's header) | the gloss plate CLAIMED and COMPLETE wear, never a flat Frame with a label |

**An icon never stands in a square of its own on a card** (the user, 2026-12-27, of the index's pages: "I don't like the
squares background for the icons"; rendered in rur, not playtested). A flat dark tile with a thin edge read as a hole in the
gloss, framed the picture twice and kept it small. Five screens each drew their own: the index's pages, ALL CLASSES, a
class's passive, LEVEL REWARDS and the lobby's notice, all `CardIcon` now. Picked over the picture breaking out of the card
(in a list each touches the next), the card's end in solid colour (it fights the name, and a pink icon is lost on pink) and
a gloss tile (still boxed, still small): `Assets/ui/index/preview/icon-tile`. A square round a player's face stays: it
frames a photo.

**The motion (`ScreenMotion`):**

- **One direction: top to bottom.** Panels drop 30 px onto their places decelerating over 0.42 s, fading on their own
  clock (0.3 s, never on the move: 5o), 70 ms apart with the screen's main panel first; the light crosses each as it
  lands. A piece that travels alone drops 16 px, never rises. Out: everything lifts 14 px and fades together in
  0.22 s; nothing plays its entrance backwards, flies off sideways or shrinks away alone.
- **Grids fill as a diagonal wave from the top left** (`Deal(panelDelay, row, column)`, step = row + column, 30 ms,
  after 0.12 s). Cards grow from nothing in place. The user: "grid animations should be diagonal rather than linear".
- **A panel's content is one short wave of rows**: rows 30 ms apart, each a `Piece` (a button grows), numbers a
  `Count` (0.45 s), stars 50 ms apart; all landed by about 0.85 s. A pick replays the wave on what changed.
- **Titles slide 22 px in from the left and fade (0.32 s), their rule drawing out behind; they never drop.**
- **EXIT comes with the first panel** (from 0.06 s, in by 0.36 s): landing last it was "so slow and late".
- **Tab picks are the daily screen's gesture everywhere**: the slab glides (0.3 s, damping 0.72), the picked glyph
  hops or turns, the light crosses the slab, the gold words change places, a white light runs down the header's rule.

**The look (`Heading`, `DetailParts`), one value each:**

- **Lines**: his lavender (140, 111, 210) at 0.55, at least a whole screen px.
- **Titles**: window 44 px with a 32 px glyph; panel 29 with 23; section 24 with 23, always with its rule.
- **Gold info words**: 21 px bold gold, no glyph.
- **Tab bars**: tabs 186 x 60, 22 px apart, the rule 9 px under, content 16 px under the rule.
- **Primary slabs**: 72 px face, words 30 letter spaced, a 30 px glyph on every one.
- **Details panels**: the name 56 shrinking to fit, stars 26 px 32 apart, one stat face colour, one ?, one cost
  block, one SHOW / HIDE. One name size across a row of cards (the widest that fits all).
- **Words**: "+40" (no space), "12 / 50" (spaces), times from `formatCountdown`.
- **Different on purpose**: the weapons side panels 480 wide (440 elsewhere); the daily and spin cards 49 px in; the
  orders' and Mutation Lab's cards 26-27 px in; the weapons header's rifle in the art's own grey.

**How to check a UI change so the user does not find the difference first:**

1. **Grep for the kind of element before drawing one**: use the shared part, or add an optional field to it, never a
   local copy.
2. **Compare like elements across screens at rest**: `python3 tools/uimatt/compare.py rest <out>` writes
   `<out>/elements.txt` (every text look, rule and small picture with the screens that draw it: a look only one screen
   draws is suspect), then crop headers, titles, cards, slabs and details panels into one sheet.
3. **Film every open and close**: `compare.py film <out> <Story> <Moment>`, then `compare.py sheet <out.png> x0 y0 x1
   y1 <film dirs>` crops one region out of every frame of every film, a screen a row.
4. **Run `tools/uimatt/sweep.py`** after any UI change.
5. **Render the wide case** (3000 x 1080): a page-sized `CanvasGroup` clips the spread side panels while they fade
   (the classes page's `pageGroup` is as wide as the spread).

### Stats: one part, one path for a level landing (2026-12-01, rendered in rur, not playtested)

`GlobalClient.UI.StatParts`: a stat is a row of picture, caption and number over a level bar (a cell a level bought,
the next level's reach a green ghost), or over a line when there is nothing to measure against; a bonus is its
picture, amount and words on a band lit from a bar at its left. The cost block (`DetailParts.Cost`) is a lit plate
glowing Gems blue from its left, gold at the top. Previews: `Assets/ui/stats/preview`.

- **One gesture, one code path**: a level landing on any screen goes through `StatParts.LevelRow`. Anything that
  moves alike on two screens is one function.
- **A level landing never replays the row's entrance**: numbers and bar roll on from where they stood, a newly shown
  stat from its value a level before (`ValueFrom`), never 0.
- **A bar has to mean something**: health had a bar against nothing ("it has nothing to compare to"). Only levels and
  a scale of steps (threat) get one.
- **What a bar meets is square there** (`Components.Corner(radius, side)`): fully rounded it read as a pill stuck on.
- **Room on a phone decides the layout**: words every item shares are left out of each item's panel.
- **A row that shrinks to fit gives its pieces fixed widths** (measured words; tags sized by their own word drew
  uneven room under the row's UIScale). **A measure that answers at once offline is deferred**: never write a source
  from inside the derive that reads it (vide's "attempt to call a boolean value").

### Cards in the world (the upgrade pick, `UpgradePickController`, 2026-11-21; the upgrade pod since 2026-12-11)

The cards are no longer held before the camera: they stand on the upgrade pod's faces (`Client/Utils/upgradePodShow`,
VFX.md 88), the designer's card (`Client/Utils/upgradeCard`) on a SurfaceGui each. What still holds:

- **`SizingMode = FixedSize`, or `CanvasSize` is ignored** (PixelsPerStud showed a zoomed corner). The canvas is the
  card plus a margin for glow and brackets; a card flown to its taker shrinks by its part's size, the canvas stretched
  over it.
- **Two SurfaceGuis a card, one on each side of its part** (`upgradeCard.Front` on the Front, `upgradeCard.Back` on the
  Back): a SurfaceGui is drawn only from its own side, so with one the card was see-through from behind whenever it
  turned. It comes up face down and turns over, and a redeal swaps the new card in while the back is to the eye.
- **A card out turns toward its player** (`upgradePodShow`'s `aimCard`, VFX.md 88): one standing at the middle card
  reads the side ones too. The turn rides the card's own joint (`upgradePodPieces.Item`'s `turn`), never the canvas.
- **While its pod is hot a card says so on its face** (`TCardState.Heat`): HOT +1 with the flame, a fuse along its foot,
  its glow in the heat's orange; the heat is written in fuse-px steps (300), as each write lays the card out again.
- **Filming it offline**: `Assets/effects/upgradepod/preview.sh` with `ROR_RUR` set (and `ROR_NO_GUIS=screen`), through
  the real modules.

### A screen for both places: Settings (2026-11-21)

`src/Global/Client/UI/SettingsUI` (the view) and `SettingsController` (sources, clock, what each setting does).

- **A view that starts a gesture by itself keeps the clock ticking** (`actions.Stir()`; controller stamps go through
  its `stamp`, which does both).
- **Anything read off `Now` is a `derive`**, so it reruns only while its own value changes.
- **A glide is drawn in the steps it shows**: a slider's fill derived in whole px, its number in whole percents.
- **A drag listens to the whole screen only while it holds** (`InputChanged` / `InputEnded` connected on take,
  dropped on release).
- **Words fade by their own transparency**: a CanvasGroup is for a piece of many parts; a lone label under one is a
  screen-sized texture for nothing.
- **A stamp may be in the future**: `Motion.Progress` clamps to 0 before its start, so a stagger is stamps a beat
  apart, no timers.
- **His art missing is rebuilt from its sibling, and said so**; a state he drew only one of borrows the nearest thing
  he did draw (a row with nothing to reset wears his dimmed reset button).
- **A saved setting is stored only while it is not its default** (`SettingsCore`): no migration to add one, and a
  changed default reaches everybody who never moved it.
- **A slider is a `SettingsCore.Sliders` row** (its `Min`, `Max`, `Default`; the volumes and FIELD OF VIEW), placed by its `Section`,
  over that section's switches. **The field of view is read as `CameraController.BaseFov`**, never 70, by whatever writes the player's
  own camera; a scene keeps its shots' own, and hands back at the player's (`ReturnPose`).

### A full lobby page: Classes (2026-11-22)

`LobbyController/Classes` (the page; `Stage.luau`). Story `tools/uimatt/Classes.story.luau`.

- **A page over the lobby steps the HUD aside, not under a dim**: `state.IsCovered` / `CoveredAt` send the level
  plate, rail and action row off the way they came; the currency pills stay. Controls and HUD keys are off while
  covered.
- **Two kinds of way in**: a piece standing on the screen (`presence`) comes in decelerating and leaves accelerating
  on its own; a piece inside a panel (`arrival`) only comes in and rides out with its panel. Details of a pick
  (`dealt`) come in on open and on every pick.
- **One element moves rather than two swapping**: the white ring glides between the ability cards on a spring.
- **An ability is drawn the same on every card** (`GlobalClient/UI/AbilityPicture`; the Decoy as the player's avatar
  in the doll's pose). **A class's cards are its own models, never new ones** (the user, 2026-12-08: "I don't want to
  make even more models"): one model where it says the move, or a scene of several posed in one moment of it
  (`GlobalClient/UI/AbilityScenes`) with plain card pieces round them (floor slabs, chips, speed lines, ghosts, a floor
  glow). A card is about 100 px: one subject filling it, its pieces close and few (Bull Rush took four rounds). A wide
  model in a square box is drawn with its pieces pulled together; pieces that cannot be told apart at that size are left
  out. The box's stroke draws over the picture. **A picture fills its card's room**: each view's `Zoom` grows it to the
  room over the band, clear of the lit top edge, lowered by each screen's `Drop`, with room for a picked card's picture
  to grow, measured from a render (`Assets/ui/classes/cards/render.sh <round>` then `measure.py <round>`; run again
  after changing a view or scene; `harness.py` sets up the local model copies). A pick swings the camera round the
  model (`Turn`).
- **A textured material (Slate, Rock) in a viewport blanks the whole viewport in rur**: a card piece is SmoothPlastic or
  Neon.
- **An ellipse is not a UICorner** (that makes a pill): stretch `rbxasset://textures/whiteCircle.png`, its edge short
  strokes in a CanvasGroup that fades as one.
- **Montserrat has no ★ or ✓**: the atlas's `Star` and `Check` cells draw them.
- **The avatar is a copy in a WorldModel** (`copyCharacter`), turned on RenderStepped only while the page is up; a
  press that barely moved is a click.
- **ror draws nothing for a viewport model that holds a Humanoid**: a story's stand-in avatar carries none.
- **In a folder module, `init.luau`'s `script` is the folder's ModuleScript**: siblings are `script.Parent.X`.

### Levels bought: stars, and presses as fast as the hand (2026-11-30, rendered in rur, not playtested)

`GlobalClient/UI/LevelStars` (abilities and guns). Benched in the `Classes` and `Weapons` stories' `Spam` moment.

- **A level counts upgrades bought**, as in SAMM: level 1 shows every star empty; there are `MAX_LEVEL - 1` stars.
- **The next star wears a gold outline in the star's own shape** (a copy of the rendered star a third bigger behind
  the dimmed one). **Only the first star not lit is outlined**: one pressed for after it waits until the one before
  has lit (outlining every star whose Gems were in the air read as filled too early).
- **The landing is the star's own**: struck in on a kick, one echo of the lit star growing to 2.6x and fading.
- **A purchase press is never dropped or greyed out because the last one is in the air.** Each press is asked at once,
  priced at the level the presses before it reach (`UpgradeAsks`, oldest first) against the Gems they still owe; each
  level's Gems fly into their own star on their own stamp (`UpgradeFlights`, `LevelStars.SetOff`). What a press buys
  (price, `UPGRADE TO LV n`) steps on each press; what was bought (stars, stats) steps as each lands.
- **A press whose answer replays a gesture is held while that gesture runs** (BUY is off from the press until the gun
  lands, `heldSync`, `BoughtAt`): a refusal's Sync was read as the purchase and threw the Gems again.
- **A spam path is benched as a sequence and read frame by frame**: one picture of the end state hides the order.

**The last two levels, paid in shards too** (2026-12-16, rendered in rur, not playtested): `UI/ShardParts` (the plates),
`UI/ShardFlight` (the flight and the star's burst), both screens through `DetailParts.Cost`'s `Shards`. Stories: `Weapons`
and `Classes`, moments `ShardsRest`, `Shards`, `ShardsShort`, `GemsShort`, `Max`.

- **Two prices, two plates side by side** (the user, 2027-01-01: "two separate panels instead of one inside another"; it was
  a cell inside the Gems' plate): as a level asks for shards the Gems' plate draws back to the left half and the shards'
  opens from the block's right edge, always `GAP` (10) from it, a plate for each type (two are two rows, the same gap
  apart). Their words come in once there is room for them; the plates keep their colours all the way, opening and
  closing (an emptied one closing read as a box left behind).
- **Every word in them is measured** (`TextFit`): 20 EXPLOSIVE ran out of its box, which had been sized on MAGIC. The
  amount gives way to its word first, a row's word takes what its count leaves, and the Gems held are
  written 48.2K once whole they would leave their plate. Check with the longest type, not the default one: `Classes`
  with `"Class": "Dragon"`, `Weapons` with `"Gun": "FlareGun"`.
- **Its words are the Web of Fortune's cost row's** (the user, 2027-01-01, who asked why the two differed): lettered, the
  type's word in its colour, held in green or (short) gold, what is asked in lavender, the shard with its outline. An
  ability's one plate keeps the Gems' layout: the amount asked in lavender, YOU HAVE plain as the Gems' is, its number
  green or gold. In a row the count gives way only to a word that would go under `TextFit.LEAST`.
- **Held / asked is `ShardParts.HeldOfAsked`, in both places** (the user, 2027-01-01: "some things are on top of anothers"): a
  count in two colours is pieces side by side, and the slash's ink was drawn over the digit before it, in the game as in
  rur. The slash is a piece of its own with `SLASH_GAP` (3) on each side: pieces of lettering side by side need more
  than their ink between them. `HeldOfAskedWidth` is the room it takes (the market's was a guess, 98 for a 9.9K/9.9K of 114).
- **A plate is its own meter**: it fills in its type's colour with how much is in, edged brighter once it is full, so what
  is missing is a gap seen before any number is read. The edge is a frame over the plate: a stroke on the plate itself
  is hidden by its baked rim.
- **A refusal flashes only what is short, and in white**: the house's refusal pink is Magic's own colour, and a pink flash on
  a pink cell said nothing. The Gems flash pink only when it is the Gems.
- **The shards land on the Gems' landings** (the same schedule, one tick for both), climbing in pitch, out of their own plates
  while the plate runs down: cost and gain are one picture. The star then lands harder (`IsGrand`) and bursts into the
  shards it was paid with.
- **The crown is struck as the last star lights**, not as the press is made: the block reads MAX at the press (what a press
  buys), the celebration waits for the landing (what was bought).
- **Never hand a vide source where the callee passes an argument** (it sets the source): `GemFlight`'s `From` is called with
  the piece's index, so a source is wrapped in a function.
- **A story swaps a picture again when its `Image` changes**, or the crown and every icon that follows a level draws nothing
  offline.

### Checking every screen for runtime errors: `tools/uimatt/sweep.py` (2026-11-30)

A story whose requires wait for something only the place holds never mounts and used to pass as clean (the `Classes` story
did: the shop's stage waits for `ReplicatedStorage.Effects`): it is listed as NEVER MOUNTED since 2026-12-16, and
the story makes a stand-in folder.

`python3 tools/uimatt/sweep.py [StoryName ...]` runs every story under `tools/uimatt` and `src/**/Stories` through every
Moment in rur (3.5 s, no pictures) and lists each distinct error with its trace; exit 1 on any. Run it after a change
to a shared UI piece or to vide usage. **A screen's new source goes into its story's state the same day**, or the
story stops mounting and checks nothing. It cannot find errors in the controller's own update order (a purchase's
answer): those are a playtest's.

### A reward claimed: Daily Rewards (2026-11-22)

`DailyRewardsController` (Screen, Cards), the flight in `GlobalClient/UI/GemPayout`. Story
`tools/uimatt/DailyRewards.story.luau`.

- **A claim is beats on one card, never a swap**: wind-up while the server is asked (squeezed, the gem rattling, at
  least 0.14 s however fast the answer), let-go on the answer (flash of the card's shape, one ring, the gem bursting
  into the Gems), the stamp 0.3 s later, then the card settles. Every beat is a curve of `Now - ClaimedAt`.
- **A transient read at "all done" must be back at rest**: cards not mid-claim read the clock as infinitely late, so a
  grow written `1 + k * share` left every gem 1.6x. Write a transient as zero at both ends.
- **The pill holds what is still in the air** (`LobbyController`'s `GemsHeld`, summed over the screens flying Gems,
  each exposing `HeldGems()` / `IsLandingGems()`): snapped to Gems minus held on every landing, punched on the last.
- **A ViewportFrame stands over its card's CanvasGroup**, riding the same offset and scale, not inside it.
- **Every week can be looked at from day 1** (the user, 2026-12-31: "so they can see the prizes that they can get"). Weeks 3 and 4 were behind a lock: a prize that is to bring somebody back for 28 days has to be seen on the first.
- **Idle life is light only** (today's card glows and sheens every 2.6 s; nothing bobs). The call is a stamp that
  keeps the clock ticking only while its light crosses: a per-frame breathing glow redrew the ScreenGui every frame.
  Today's card pings once dealt in and again when midnight brings a new day; tomorrow's winks once a claim settles; a
  week's last day claimed turns to the next week; day 7 thumps harder; the screen opens by itself once a visit when a
  reward waits and nothing else covers the lobby.
- **The Gems climb in pictures** (after SAMM): days 1 to 6 draw gem, trio, pouch, pile, heap, chest (`Cards`'
  PICTURES), a day 7 of Gems the vault; behind each a still sunburst and soft light, dimmed once claimed (still, so a
  waiting screen redraws nothing).
- **A day that names no gun pays Gems** (`IsGems`), as one whose gun is owned does. Any day may give one: a small card (week 1's day 2) shows
  its pack in the Gems' place, its name where the number stands, and PERMANENT as a tag on its plate with DAY n stepped aside (day 7's ribbon
  covers half a small card). What comes on top of Gems (a snack, a spin, a brew with shards) stands beside them, and a level reward's under
  its title with its own small picture (`LevelRewardsController/Card`); shards are told short there (+3 SHARDS), their type in the picture.
- **A piece and a cosmetic can be a day's prize too** (`TEquipment` / `TCosmetic.IsDailyPrize`, 2026-12-30: the War Horn on day 14, the Mine Cart on day 21): a day's card reads its top prize
  (`DailyRewardsCore.TopOf`: a gun, a piece or a cosmetic) for its name, rarity, tag, pack and reveal (`weaponReveal`, by Kind). The equipment's slab says DAY n in pink, the locker's foot DAY n OF THE DAILY REWARDS, and a press
  shows that day (`EquipmentController.ShowDay`).
- **A gun only the daily rewards give** (`TGun.IsDailyPrize`) wears DAY n in pink with the gift box where the price
  would be; its cost block (`DetailParts.Cost`'s `Gift`) reads DAILY REWARD over FREE ON DAY n; its slab says DAY n.
- **A class only a level gives** (`TClass.LevelPrize`: the Dragon at 250, 2026-12-31) says LEVEL n in pink where a class's price is, how far the player is over its slab
  (`Classes`' `prizeLine`), and a press leads to LEVEL REWARDS. There it is **seen from the first level**: a plate at the road's foot
  (`LevelRewardsController/Goal`) until its own row comes up, and that row's card is in its rarity's colour with its picture out over the card.
  Claimed, it is revealed as a day's prize is (`weaponReveal`, Kind Class), over EQUIP or AWESOME!.

### The art behind a thing on show: Showcase (2026-11-23)

`GlobalClient/UI/Showcase` draws behind the weapons, classes and index stages and day 7's prize. Looks: Rings (his,
drawn by each owner), None, Rays, Dots, Orbit, Spotlight; `Showcase.GAME_LOOKS` is what each place draws. Bench:
`src/Lobby/Client/Stories/Showcase.story.luau` (UI Labs); each screen's rur story has a `Look` control.

- **A story the user opens goes in the client tree** (`src/<Place>/Client/Stories`), where UI Labs finds it; the entry
  script loads only `Controllers`, so it never runs in game. Images swap to local PNGs only behind an `Offline` control
  (rur reports `IsStudio` too). Write it as a generic story (`render(props)`, `vide.mount` into its own frame, a cleanup
  that unmounts) with controls `UILabs.Ordered(UILabs.Choose(list, 1), n)` and `UILabs.Boolean`: a plain list is
  "Malformed control object" in UI Labs (the `tools/uimatt` stories work only in rur).
- **One white atlas, tinted** (`Icons.SHOWCASE`, `icons.py`'s `showcase()`): a soft or fanned drawing is a texture; a
  UIGradient cannot make a radial falloff.
- **Each look owns its way in, idle and cheer**, keyed off `Shown`, its own clock and `CheeredAt` (a UiClock stamp
  from the owner). The clock runs on Heartbeat only while `IsActive`.
- **Particles go over the thing on show**: `Build` returns the art behind and the pixels for the owner to put over the
  gun or avatar. What goes round the thing is a pair, one in each layer, swapped at the path's ends beside the thing.
- **The weapons stage has no floor** in any look but his rings: the gun floats (the user's call).
- **A look owns its floor**: an ellipse in perspective from `Icons.SHOWCASE_FLOOR`, rims one width all round (a
  stretched circle goes hair thin front and back). Cells are twice the shown size.
- **The art takes the thing's rarity** (`WeaponsController.Parts.RARITIES`, `TClass.Rarity`).
- **A gesture's extra turn ends on the drawing's own symmetry** (a whole turn, or the share the drawing repeats at): a
  120° cheer spin made the next cheer jump back.
- **Work out once what every pixel of a look shares** in one `derive`, each pixel's own pose once a frame.
- **A glowing pixel is two siblings**, the light under the square (a child draws over its parent).
- **Inside a card the art is clipped by a plain unrotated ClipsDescendants frame**, inset by the edge, under the band.
- **Idle motion is a write every frame**: on day 7 the art sits in the card's CanvasGroup, which then redraws every
  frame. Measure on a phone before calling that free.

### A reel: Daily Spins (2026-11-22)

`SpinsController` (Screen, Reel, ReelMotion, Payout); the SPIN page of the daily screen. Story
`tools/uimatt/Spins.story.luau`.

- **The header's words are one style on every lobby panel**: a gold `Font.Display` 20 px line at the header's right,
  ending where the rule ends; a glyph 10 px left of the words, never apart from them.
- **The reel is a pure function of a plan and the clock** (`ReelMotion.At`): wind back, throw, flat out until the
  answer, brake (velocity falling as the square of the time left, the last card 0.3 to 0.75 s), stop inside the
  prize's card and smoothstep onto its middle. The plan is replaced on the answer, never changed in place. Simulate in
  lune before looking (tick gaps, total time, landing on a whole slot).
- **Nine cards walked round, each the slot nearest it that is its own modulo nine**, so a picture changes only as it
  wraps; a per-card gesture keyed off its slot caps the slot distance.
- **One reading of the reel a frame**, made in Screen and handed to the reel and SPIN's die.
- **Moving pieces are parked, never hidden with Visible** (`Parts.PARKED`); a layer that does not move may use
  Visible.
- **What is constant for a piece is worked out once per prize**, not in its Position each frame.
- **Rays behind a card are turned, so the well does not clip them.**
- **The prize is held, then paid in**: the server writes the profile and fires `Spins.Landed` in the same frame, so the
  HUD's hold (`XpHeld` too) is in place before it draws.

### Several reels at once: SPIN's count (2026-11-24, rendered in rur, not playtested)

SPIN turns x1, x3 or x5 reels (`SpinsCore.COUNTS`; the picker is `Lobby/Client/Utils/countPicker`). Free spins go
first; then it sells the count picked (`SpinsCore.PRODUCTS`). The server spins the count in one write and answers
every prize.

- **The page grows down to hold the reels, then up** (`SpinsController/Shape`): one reel is his render; two stack at
  his size; three or more as slim reels. The panel keeps its top until it reaches 940, then rises.
- **A count changing is one element changing shape**: every well, card and row moves to the new shape on one
  decelerating 0.5 s curve. `ReelsAt` is written before `Reels`, or the shape reads a stale stamp and snaps.
- **The reels throw together and land one after another down the page**, 0.32 s apart and the last 0.22 s later
  (`ReelMotion.PlanAfter`: a later brake can land sooner as the stop moves a lap, so it is searched in 0.01 s steps).
  Each lands with its own punch and pays as it lands. Ticks are shared and no closer than 28-30 ms.
- **One pointer for the stack** (a pointer over each reel read as clutter): its gold line runs down through every reel.
- **A slim card centres its glyph and value together** in one row.
- **Bought spins and brews wait for Roblox's dialog to close**: they start once arrived and
  `PromptProductPurchaseFinished` has fired (or 10 s after arriving). Starting on the grant turned the reels under the
  dialog.

### The spins' odds (2026-12-22, rendered in rur, not playtested)

Spins are sold for Robux, so the SPIN page shows every prize's chance before one is bought (Roblox's paid random items
rule): `SPIN ODDS`, a panel right of the daily screen's, on show with the page whether the next spin is free or sold.

- **It is `OddsPanel` with a second kind of row.** An outcome with a `Picture` is a prize's card (picture, amount over its
  word, percent, the bar along its foot); one without stays the black market's line, unchanged to the pixel. Both share
  the tenths that add up to 100%.
- **The numbers are worked out, never typed**: `SpinsCore.Chances(luck)`, the chances the server draws by. With DOUBLE
  LUCK the doubled prizes turn green over a clover and "2x", and "2x DOUBLE LUCK" stands under the rows. Where paid
  random items are restricted the pass does nothing, and the plain odds show.
- **The best prize is first and the only row full of its colour**; the rest follow by how rare they are.
- **In**: the panel drops second, its rows grow one after another, the percents count up as their bars fill, the light
  crosses the panel, then the jackpot. **A win**: as a reel lands, its prize's row punches, flashes and throws one ring,
  and keeps a white outline while the others step back, until the last reel's light is out (`Deal`, `WonAt`).
- **It stands level with the panel's middle**, 560 tall, so it lines up with one reel and glides as reels are added.
  The daily panel stays where it is on both tabs, so on 16:9 the odds are 214 wide (`Prize.ROOMY`'s slimmer rows, no word
  smaller than 20) and their brackets end 60 px off the screen's edge, 40 at 1280 x 720. Past 16:9 they widen by up to
  100 px, then stand up to 25 further off (`pageSpread`).
- **It is laid with the flights, not on the page**: the shell cuts its pages to the panel. A group that fades a panel
  needs room round it (`MARGIN`), or its brackets and glow pop in as the fade ends.
- Prices are 9 / 25 / 39 Robux for 1 / 3 / 5 spins. Previews: `Assets/ui/spins/preview/odds`.

### A party, its queue and its board (2026-11-23)

`LobbyController/Party` (init: the host's screen; Map, Mode, Picks, Queue, Board over each pad, Parts). Stories
`tools/uimatt/Party`, `Queue`, `Board` (with `Scale` controls).

- **ADD BOT** (2026-12-31, `PartyBotsController/Plates`, story `BotPlates`): a plate over each black body for the host; a bot's own says BOT and its class, with REMOVE at the pod's
  foot, under the feet of who sits there and clear of START NOW and FRIEND BOOST (`REMOVE_LOWEST`, the page's px). **They hang from the pod's doorway, straight under its name**: off the seat, deep in the pod,
  they stood 26 px aside on the inner pods and 77 on the outer ones (the user saw it). The gui is `DeviceSafeInsets`, as the camera's own viewport: with `None` a phone's notch
  shifted them all. On a pad A on ADD BOT goes on to the next open place, so A, A, A fills the party. Pictures: `Assets/ui/party/preview/bots_plates_lined_up.jpg` (this screen, a phone, an iPad).
- **A CanvasGroup only while it fades** (`Components.FadeGroup`): a group re-renders its whole texture on any change
  inside, so a panel left in one redraws 1500 x 1000 px on every hover. Content sits in a plain frame at rest.
- **Render at the scales the game runs at** (0.833, 0.667): a bracket ending on its clipping window's edge lost a leg
  at 720 (a closing set's windows reach `BRACKET_SLACK` past the stroke).
- **A slot sized by children sized by it never settles**: size each slot from its word's measured `TextBounds`, not
  AutomaticSize.
- **One glider, one set of brackets**: the slab gliding under the picked tile has none of its own.
- **A glider wears the colour of what it passes** (a jump to a harder pick heats up on the way).
- **A carousel is two layers on one curve**, meeting edge to edge; the name follows a beat later. **It slides the
  whole page**, veil, padlock and rows included; controls stay put.
- **The maps are a path, not a select screen** (dots and wrapping arrows read as "pick any map"): numbered points on a
  track filled in each opened map's colour, a locked point wears the padlock, arrows stop at the ends, the screen opens
  on the newest map. A locked map stands under a veil with one plaque per requirement and progress on each.
- **The path shows only what has been reached, the next map and a '?'** (`Parts.PathCount`), past the last map too, so
  there is always something to play for.
- **An unlock is a moment the host is held for** (`Parts.Unlock`, once a map, `TProfile.MapsShown`): rows tick off,
  the padlock strains and opens (`Utils/padlock`, shared with the index), the veil lifts with one flash, ring and sweep
  as the map warms from grey, the track runs on, NEW slaps on. Nothing else until `HOLD`.
- **A readout's punch on change is `Parts.OnChange`**, never a hand-written `last` local.
- **Billboards run on springs**, not the lobby's `Now` (a board over every pad would keep the clock ticking). A pad's
  board is hidden from the players on it.
- **The lobby streams**: pads are a Persistent Model (set in Studio), or a client finds none at start.

**The redesign (2026-11-30)**, after "not mobile-friendly, the difficulty buttons are too little and in the future we
might add modes":

- **Two columns: what is played on the left (MODE, then MAP), how on the right** (DIFFICULTY as four cards, PARTY SIZE
  and ACCESS side by side, CREATE across the foot; `Parts.Columns`). No CONFIG and no access note ("useless").
- **A mode gets a plate with its words** (tabs in the header gave "no place to read what the game mode is about"):
  picture, name, one line short enough beside the arrows; arrows only once there is a second mode (`Parts.MODES`).
- **The difficulty cards carry a ladder of pictures** (one skull growing meaner, `SkullPlain` to `SkullBurning`), the
  share of the prizes it pays, or locked its padlock and the boss that opens it on two lines ("KILL 2ND BOSS", "ON HARD"). A locked card pressed shakes; a pick throws one
  ring in its colour.
- **Only the next one to unlock says what it asks** (the user, 2026-12-22: "less information"): the ones past it are a
  dim padlock and their name, and one pressed early shakes, says "Unlock Hard on this mission first" and the next one's
  padlock answers for it. Each mission has a ladder of its own, so a card that differs lands again as the globe turns.
- **A difficulty unlocks on its card** (`Parts.DifficultyLock`, `Parts.Unlock`; `Picks`' `Opened`): the map opens on the
  mission with one to play, the padlock strains and gives (`Utils/padlock`), the skull bursts out of the dark with a
  flash, a ring and chips in its colour, UNLOCKED! turns to what it pays, and only then the next card makes room and
  its two lines land. Two at once play one after the other; a press on one ends it. Each is played once
  (`TProfile.DifficultyShown`), told to the server as its padlock goes, so a screen shut before then plays it next time.
  `Party` story, Unlock, UnlockTwo, UnlockEnter, Turn; `Assets/ui/party/preview/difficulty_card_unlock_2026-12-22.mp4`.
- **The screen heats with the difficulty** (`Parts.Heat`): panel edge, glow and the map's wash turn toward its colour
  (0.15 on Normal to 1 on Hell). Never the header rule.
- **Sizes for the phone** (0.365 pt a design px): difficulty cards about 66 x 82 pt, no word under 20 px, the panel
  from 190 to 940.
- **The open is the shared one, fast** (in by about 0.6 s; a 0.8 s tail was "too slow at the final"). Anything beside
  a header is dealt too: shown from the first frame it read as a mistake.
- **Film a press's gesture with rur's `--actions`** (`{"type":"click","t":0.3,"node":"Hell"}`); `Activated:Fire()` does
  not exist in rur.

### A mission unlocked, and its price (2026-12-24, rendered in rur, played in the Lobby by probe)

The map's page of a mission still shut, and the moment it opens, paid for or reached (`Parts.MissionLock`, `Parts.MissionUnlock`; `Party/Page`,
`Pins`, `Foot`). `Party` story: Story, Buy, Bought, OpenEnter; `Assets/ui/party/preview/mission_*_2026-12-24.*`.

- **One slab at the foot, for whatever is next**: FINISH GUARD THE DRILL, or DEFEAT THE RED QUEEN with only its boss left (grey; a press goes there), LEVEL 5, or gold UNLOCK NOW with
  its Robux beside LEVEL 3 / 5 and a pip a level. The slab makes room and the level comes out from behind it; it never swaps with another.
- **One thing asked at a time**: no price on a mission whose turn has not come.
- **The unlock, from the padlock's click**: the mission's light gathers behind its picture and the picture draws in; the padlock goes and the
  picture bursts out of the dark in its light, chips of its colour fly, the whole panel's edge and glow flare in it; its name lands again a
  line at a time; UNLOCKED! is stamped where the tag was; CREATE is lit last, so the eye ends on what to press. Stars fall behind the planet.
- **A colour that changes at once changes under white**: gold went to green in one bare frame until a flash was laid on it.
- **Words that land later rest until then**: given a `SlamAt` still to come, Lettered holds them big (the second line hung over the story).
- **It plays under nothing**: a purchase's grant waits for Roblox's dialog to close, and the pad's 30 s are held meanwhile.

### Baked faces (2026-12-13)

The gloss faces (`Card`, `Slab`, `FlatSlab`, `DarkPlate`, `Panel`, `Plaque`) are drawn as one 9-slice picture each
(`UI/Baked`), baked by `tools/uibake/bake.py` from the live components in rur. What the picture holds and why:

- **The corner cells hold what is fixed in px** (the rounded corners, the rim and edge bands, the light along the top and
  the shade along the bottom, a panel's inset line, a card's name plate and header); **the middle stretches both ways**
  with the ramp and the glass, which are shares of the height. So one picture fits a look at any size, and its corners
  scale with the UIScales over it as the live look's do (measured in Studio). The middle rows are squeezed to a strip
  of 32 px: the 9-slice stretches them back.
- **A look is keyed by its part and its fields** (`Baked.Fields`: the Luau that builds them), never its size. A field
  that is a source with no end of values (a card's accent that animates) keeps the face live; a slab's `Kind` source
  swaps pictures, every kind baked beside the one seen.
- **Rendered 16x finer and averaged down** (premultiplied): where two layers round the same edge (the rim over the edge
  band, a light's ends) each is blended alone by its coverage and the one under bleeds through the edge pixels, a
  conflation artifact any anti-aliased renderer has. The user saw it on the live corners; the bake has none.
- **2 px a design px**: pixel for pixel on a 4K screen; a phone draws the UI at 0.3-0.6 of it. All 123 looks fit on one
  1024 page (one download, ~4 MB of texture), the middle rows squeezed to 32.
- What stays live: the glow (`UIShadow`, under a see-through frame it still casts), sweeps and washes, a reflection
  (laid over the picture: it changes across the width), and **the brackets**: baked, their 1.5 px line drew clearly
  fainter in the game (the user, 2026-12-13). A stroke is drawn at the screen's own px (1.2 px at a 0.8 HUD lands as
  one solid px); a picture is resampled and spreads it over two at part strength, and the brackets' 65% see-through
  on top all but hid it. A face's thin edges sit against solid colour, so its bake reads the same. A thin line alone
  over the world stays a stroke.
- **A face that warms from one colour to another is two pictures**, the second faded in over the first (`Baked.Layer`;
  `Components.Panel`'s `LitStroke` and `Lit`, the top bar's buttons), not a `Stroke` that is a source, which is drawn live.
  A face far from the height its look was baked at gets a picture of its own (`Small`, about 34 px): a taller one's squeezed
  to it showed a seam across its middle (2026-12-25). Before and after: `Assets/ui/baked/preview/topbar_buttons_before_after.png`.
- **A card that goes from one accent to another is a picture an accent** (`Card`'s and `Tag`'s `IsStepped`: the ability and
  ultimate cards, the upgrade cards, the boss's tag), and one that fades has the second colour laid over it (`LitAccent`,
  `Lit`: an upgrade's punch to gold), its `Glow` given apart. A word tag (`Tag`) is baked by its height
  too. The boss tag's short moments (shielded, fallen, a loot's, an event's) stay live: their pictures would open a
  second page. **There are two pages** since 2026-12-26: the first is full, the second 14% (36 looks), so a new look costs no page.
- **A builder handed to `Baked.Face` builds everything afresh and returns instances only**: it runs again each time the
  face goes back to live, so a colour goes on the outer frame (`liveGradient`), never as a property in its list (the HUD
  failed to build on it, 2026-12-25). Before and after: `Assets/ui/baked/preview/hud_pieces_before_after.png`.
- **The one approximation**: inside the top and bottom cells (6-14 px) the ramp is baked as it falls at the look's most
  seen height, a px or so off on a much taller or shorter piece.

Bake again after any change to the look's code: `bake.py build --upload` re-bakes every look at its height
(`Assets/ui/baked/baked_at.json`); new looks come from `harvest` (every story) and `add <log>` (a Studio output with
`[BAKE-MISS]` lines). `bake.py compare <Story> [viewport] [scale] [moment]` renders a story live and baked side by side
from the local page and prints the difference (desktop 0.3-1.0/255, phone density 0.4-1.5).

### Buttons and cards, the gloss look (2026-11-30)

Every button, card and plate in both places is one gloss look, built in `Components` and nowhere else. The user picked
it off a web mock ("I like a lot how the buttons look with their gradient, colors and a lot of additions"), then sent
it back three times; the rules below are what came out. Bench: `tools/uimatt/Buttons.story.luau` (every slab kind at
rest, hover, picked, mid-sheen, the cards, flat slab, Gems counter, a plaque, CREATE, EXIT). Previews:
`Assets/ui/buttons/preview`.

| Piece | For | Built from |
| --- | --- | --- |
| `Slab(spec)` | words on colour (CREATE, EXIT, BUY, a glider under the picked tile, the Gems counter and its +) | `gloss()` with its kind's `GLOSS` colours |
| `FlatSlab(spec)` | the lobby's PLAY / WEAPONS / CHARACTER (one colour, `Face`) | `gloss()` with colours worked out of `Face` |
| `Card(spec)` | anything carrying a picture (every `ItemCard`, HEAL ALL, ability and upgrade cards, the mode plate) | its own, a name plate when `Band` is set |
| `DarkPlate(spec)` | every button NOT picked (tabs, tiles, TRY / SHOW, REROLL, week tabs, the count picker) | its own |
| `Panel(spec)` | a window or surface, never a button | its own, the glass look (picked off `tools/uimatt/Panels.story.luau`) |
| `Plaque(props)` | key badges, the vote count | its own |

**How a slab is built** (`gloss()`), outside in, every corner rounded (`GLOSS_CORNER` 6): a rim frame in the kind's
deep colour with a `UIShadow` glow in the kind's own colour (each button its own colour, never pink on every kind); an
edge frame 1 px in, a vertical ramp; the face 2 px in, a ramp (light top, full colour a third down, deep bottom); on
the face two Inner `UIStroke`s, the top light and the bottom shade (`RimLight` white and black); brackets outside. A
card is the same with a dark face warming toward the accent at the bottom, a pane of light across its top (`Glass`),
the two rim lights, and its name on a plate.

**The rules, each one a round sent back**

- **Every light is a stroke on the face, inside its border.** `UIStroke.BorderStrokePosition = Inner` (released
  2025-12-04; rur draws it) follows the frame's own UICorner exactly, one frame may carry several, a UIGradient
  parented to the stroke fades it, and a panel's inset line is another inner stroke moved in by `BorderOffset =
  UDim.new(0, -inset)`. Never rebuild a light from extra frames: an inset bar left a gap at each end ("I can clearly
  see because of that is a frame"), an inset frame with an outer stroke left a line of face above the light. Count
  strokes: Roblox asks for under 300 on screen on low-end devices; a card adds 2, a slab 2, brackets 4 or 5.
- **Corners round enough for the light to follow**: slab and card 6, plates and panel 5.
- **The light stays on the edge** (`GLOSS_REACH` 0.07 of the height): it turns the corners and stops (a light fading a
  third down the sides lost on the bench).
- **No dark lip at the top of a face under a light**: it showed as a line under the rim light.
- **No line inside a card** (it ran behind the pictures and met the name band) **nor inside a button** (2026-12-08,
  the user: "in the panels it's good but not in the buttons": it boxed the word in, a button drawn in a button). A
  panel keeps its inset line: on a window it reads as the window's frame. A question box
  (`UI/Dialog`), the bubble GOOBER talks in (his lessons, WELCOME BACK) and the PAUSED card have none (the user,
  2026-12-29 and 30).
- **A card's name stands on a plate** in the accent (picked over Clean, Window and Bevel; `card-styles.png`): lit at
  its top, deep at its bottom, square where it meets the picture and round only at the card's corners (the rounded
  band with a square top half over it, `plateKeys(accent, share)`). The name is white, edged dark.
- **Picked changes nothing on the card but the brackets and the glow** ("don't really change from the 'selected'
  state").
- **Unpicked is a lit dark plate, not flat ink** (`DarkPlate`: violet edge lighter at its top, ink face lifted at its
  top). Flat ink read as a hole beside the gloss.
- **Everything beside a gloss button is gloss** (a flat pill and a dark + square "doesn't seem to have the same
  style"): the counter is a gold `Slab`, its + a green one.
- **Overlays take the piece's corner** (a wash, flash or ring uses its radius, 6, the ring 8).

**Brackets with the gloss look**: resting `BRACKET_OUTSET` 6 (4 read as touching), 8 under the hand. A picked piece's
closed outline stands at 8, never further, its corners rounded to `BRACKET_CLOSED_RADIUS` 12 so it runs parallel to
the piece's edge ("the selected outline is too close"). Closing, the legs run in on a critically damped spring
(`Merge.DAMPING` 1) and stop as one outline: no swell or flash after the meeting ("remove the punch after it").

**Checking a change to the look**

1. Render `Buttons.story.luau` at 1x and at `--scale 4`; crop a slab's corner, a card's corner and EXIT: the light
   turns the corner with no gap and no line of face above it.
2. Render every story in both places and compare with the sheets; render one at `--scale 0.667` (720p), where a 4 px
   gap drew under 3 and read as touching.
3. Show the user rur renders of the real components, never a web mock: a mock "looks different from what it will look
   in the game".

### PLAY in his MENU's place (2026-11-23)

The middle slab of the lobby HUD's row (`LobbyController/Hud`, `Play`): the word alone, heavy and centred (an icon
beside it read as a gap), drawn at 1.12 with WEAPONS / CHARACTER at 0.78, bottoms on one line (the user's call). It sends
`Lobby.Play`: a free pad as host first, else an open party.

- **A press is beats off a stamp (`PlayAt`), not springs**: rur films it with no click and it costs nothing once over.
- **Scale a slab whole**: laid out at his size inside, a `UIScale` on the button, placed by its drawn middle.
- **Something that trails a word hangs off a zero-wide first item of the word's own row** (`Components.Tracked`): no
  measuring.
- **A white flash over a whole face is squared and short** (0.2 s): linear over 0.3 s the slab read pale, like a
  disabled button.
- **Idle life is light only** (the call every 4.5 s, half a period off the Gems glint); a refusal is `Motion.Shake`
  plus the toast and the refusal's sound (`uiSounds`' `Back`).

### Two pages, one screen: Daily (2026-11-23)

The daily rewards and spins as his DAILY | SPIN tabbed modal, opened from the top bar's Daily button.
`DailyController` (init, Shell) round the two pages, each owned by its own controller (`SetShown`, `BuildPage`).
Stories `tools/uimatt/Daily.story.luau`, `TopbarDaily.story.luau`.

- **The page's `IsOpen` means "on show"**, so each page's open and shut replays on every tab picked. The page coming
  is stamped `SWITCH_DELAY` in the future; a page taken off before it came in is stamped `-math.huge`.
- **One panel takes each page's shape** on a spring carrying a little past. **The page coming rides the panel's top;
  the page going holds still** and the panel closes round it (`Shell.Lift`).
- **Siblings stack by ZIndex, not order** (`ZIndexBehavior.Sibling`): back, pages, header and flights are layers.
  **The header is over the pages, the flights over the header.**
- **Words that change places wait for the ones going** (`INFO_GAP`).
- **A tab calls for its page** while something waits there ("Notices": the mark leads all the way). While the reel turns, a tab
  picked shakes and is refused.
- **A claim shown moves on to SPIN by itself** while a spin waits there (`DailyRewardsController.ClaimsShown`), and
  the tab's glyph strikes on any pick (`TabAt`), so a pick the screen makes looks like the hand's.
- **A button that leads to things waiting wears a "!"** (`Topbar.Dress`'s `Count` and `CallAt`), mounted on
  TopbarPlus's button, not in the skin (the skin is under TopbarPlus's image). Daily, Codes and Settings shut each
  other.

### Brackets, picked and side by side (2026-11-23)

Every screen in both places follows these; a new piece follows them before it is shown.

**The rules**

- **In the fight's HUD, brackets are for what is pressed** (the cards, the packs, SKIP WAVE), where they answer the hand: the
  Gold counter, the wave plate and the boss's bar have none, though he drew them, nor have the top bar's buttons (the
  user, 2026-12-25). Side by side: `Assets/ui/baked/preview/hud_brackets_pc.png`.
- **One distance everywhere.** Every set of brackets stands `Look.BRACKET_OUTSET` (6) off what it frames and opens
  `BRACKET_OPEN` (2) more under the hand, inside `Components.Brackets(rise, transparency, length, isClosed)`. A caller
  passes the hand's rise (`Brackets = hand.Rise`) or `true`, never a distance. Tuning it per screen was turned down
  ("that is not harmony"); so was 3 everywhere ("too close"). Leg length and transparency still vary by piece.
- **Make the room, not the distance**: when two pieces' corners meet, the gap grows. Where his layout fixes the span,
  the pieces get a few px narrower, and the inside of a piece placed from its corner shifts with it.
- **Closed brackets take no fade**: once the legs meet, the outline is drawn at `BRACKET_CLOSED_TRANSPARENCY` whatever
  `transparency` says, so a set that closes and then has to leave goes out in one frame (the mission map's CREATE, the
  user, 2026-12-16). One that comes and goes is never closed: it lands on the piece's own closed outline, melts into it
  and leaves with the piece, as a child of it (`Party/Pins`' Lock).
- **What is picked wears its own brackets closed into one outline** (`isClosed` / `BracketsClosed`): never a second
  ring laid over or gliding between items, never a picked slab with brackets over a plate with brackets (a double
  corner). Let go, it parts where it met. Something always picked is closed from the start.
- **A glider takes the scale of the piece it lies on** (each tab hands back its `hand.Scale`).
- **What rides a card takes the card's scale** (the equipped tick).
- **A fixed ring over a moving card** (the reel's pointer) fades the brackets of the card under it.
- **A wide card that only selects is Operate, not Take**: a 256 px Take card grows 8 px a side before its brackets
  move.
- **A screen over the HUD sends it aside**. The Gems pill stays over every screen but settings; the level plate stays
  over the daily screen, where spin XP lands; both stand in Roblox's top bar strip in a gui above the lobby's screens,
  the plate shrunk to stop short of Roblox's buttons (`GuiService.TopbarInset.Min.X`).
- **A turned frame stops clipping what is in it** (the engine): nothing that wobbles may hold a clipping window. A set of
  brackets that never closes is an outline faded past its legs by a gradient (`openBrackets`), so it turns with its card;
  behind windows, each corner of a wobbling Gold pack was a whole square (the user, 2026-12-30). A set that closes
  (`isClosed`) still clips: its piece never turns.
- **"Touch me" is a jelly, not a turn**: SPIN's beckon pops, hops, trades width for height as it dies out and throws one
  ring (`SpinsController.Beckon`).

**The check: worst case, not rest.** A piece's brackets reach furthest at the peak of a press with the hand on it:

    reach = half its side x (peak - 1) + (OUTSET + OPEN) x peak        peak: Take 1.085, Operate 1.05, no hand 1
    gap >= reach + OUTSET (the neighbour at rest) + 2 (air)

The peaks come from a spring sim of `Hand` (its pop was halved for this: Take 0.03, Operate 0.02). A piece scaled
whole scales its brackets too. At OUTSET 6: a 120 px Take card needs 22, a 200 px one 26, a 364 px Operate slab 26; a
piece whose brackets only open (it does not grow: order cards, settings and squad rows) reaches OUTSET + OPEN, so two
stand 16 apart. Every screen's gaps were set from this formula (the lobby's WEAPONS | PLAY | CHARACTER row is 58, the
Notice on CHARACTER's corner counted). Check the same reach against what has no brackets too: a badge or section word
above the first row, a price tag over a slab's edge, a title over a column, the clipping edge of a `ScrollingFrame` (a
sealing outline adds its 2 px).

**How to run it.** Fix the whole class of problem, never only the screens in the screenshot: list every bracket site
(`grep -rn "Brackets" src`), work each row's numbers, change them all, render every story in both places at rest, and
say which press and hover cases were checked by numbers only. A bulk rewrite of call sites orders its patterns so one
cannot eat another's output (`Brackets = hand.Rise,` once became `true`).

### The Mutation Lab's second round: what broke and why (2026-11-23)

`src/Lobby/Client/Controllers/MutationController` (story `tools/uimatt/Mutation.story.luau`). Each fix is a rule for
every screen:

- **A self-sized tag sizes from its word, never a scaled child**: `AutomaticSize` ignores scale-sized children, so in
  Studio the frame came out padding-wide (rur drew it right). The label itself is `AutomaticSize.X` with its own
  UIPadding (`Parts.Tag(..., padX)`).
- **A page's deal-in holds while the screen shuts**: restarting `Dealt` from the shut stamp dropped every piece back
  ("all the panels snap down"). Shut, it returns 1.
- **A periodic sweep needs its clock awake**: `Now % period` froze half way since `Now` runs only during gestures. A
  crossing is a stamp (`CalledAt`) written every period, with `stir` for its length.
- **A UIGradient turns in its frame's 0-1 space**: 20 degrees on a 1024 x 72 button lie almost flat.
  `Components.Sheen(travel, z, aspect)` corrects it to 20 degrees on screen.
- **A neighbour's gap is checked against the bigger of the two reaches** (a 1022 px Operate slab reaches 34).

### The Mutation Lab's batches (2026-11-24, rendered in rur, not playtested)

BREW's count menu (`Lobby/Client/Utils/countPicker`) offers x1, x3, x5, x10 (no MAX: never an open-ended batch). Free
brews go first; then it sells the count picked (`PotionsCore.BREW_PRODUCTS`). Results are `MutationController/Tray`.

- **A batch is shown inside the panel, in the souls' place**: the souls' section fades and sinks out as one group, the
  header turns into BREWING 5 POTIONS with a count, one card a potion deals in; the souls come back once the tray has
  left.
- **Lowest first, the best last**: sealed cards shake harder as the flask brews; after the answer each climbs through
  the rarities (0.06 s a step) and lands, the best after a longer pause; the result card follows the best landed so
  far, so headline and row agree.
- **A landing is calm and graded**: a punch (6-13%), a flash that never goes full white (0.45 to 0.75: a white card read
  as blank), one ring, the glow up, the tag stamped from 1.55x; Epic and up get Showcase rays, a Mythic's card shakes.
- **Each potion flies out of its own card**, staggered.

### A first time taught on the real screen, and the "?" (2026-12-26)

A player wrote that brewing is confusing. A page of words over a screen somebody just opened is closed unread, so:

- **The first time is played, not read**: GOOBER (`MutationController/Guide`) gives the shards of one potion and lights one
  real button at a time (`UI/Spotlight`); only the lit one takes a press, and it is the game's own button. SKIP stands
  beside him from the first ask, and leaving half way picks up at the brew. The next screen to teach copies this shape:
  a gift, two to four presses, a sure good result.
- **The "?" is `UI/HowTo`**, one part for every screen: a button as tall as the tabs, and a card of three pictures with a
  line each. It lands beside the tabs as GOOBER jumps into it, so its place is known from then on.
- **A "?" never comes or goes in a cut** (the user, 2027-01-01: "appears and disappears in a snap"): one that stands on one
  page or pick and not on the next takes its size from `UI/Presence` (ScreenMotion's curves), and is `Visible` while that
  is over 0, never by the page's or the pick's own test. EQUIPMENT and COSMETICS have one each, each at its own place: one
  moved between the two jumped 180 px. Benches: `Equipment.story` Turn, `Weapons.story` Special.
- **A passive's picture on the classes screen stands still** (the same day): its thump, swing and ring as it landed were
  taken out. The plate's way in stays.
- **Say what the button does**: it read DRINK, but pressing it only equips the potion, so it says EQUIP and EQUIPPED, and
  the card says when it is drunk.
- **A line stays until its voice has ended**: the last bubble left at 2 s under a 2.8 s clip. A hold is the clip's length
  and half a second.
- **What is missing says how much and from where**: "3 / 8" on a shard there are too few of, and the monsters that drop it
  (their silhouettes) on one never met, never a dark card or "???".
- Filmed on the real controller with a stand-in server: `Assets/ui/mutation/guide/render.py live Play|Back|Skip|Regular`
  (`SCREEN=2400x1080 SCALE=0.566` for a phone).
- **The second one, the first boss piece** (2026-12-27, `EquipmentController/Guide`; filmed by `Assets/ui/equipment/guide/film.py film
  Play|Keep|Skip|Back|Refused|Help`): both are built from `Lobby/Client/Utils/gooberLesson`. What it added:
  - **What a press changes is seen undimmed**: the light goes out on the press, the piece falls on or comes off, and the next line waits
    for it (`Tune.WORN`).
  - **What a player might not want is a choice, both sides of it one press**: the lit card, and KEEP IT ON over the foot that says WORN.
  - **Played in Studio it showed what the film cannot** (2026-12-27): the mouse is still on the button just pressed, so its hover
    word (UNEQUIP?) spoke over the lesson; a full locker puts the lit card on the second row, where the call had no room under it and
    covered it (Spotlight now goes over it); a pad's key makes a call wider (`TCall.Right`, a panel it may not reach).
  - **A plate over another button opens like a curtain** (`Plate`'s `IsCover`): grown from its middle, both words were read at once.
  - **The pad's first selection waits for the picked card** (`EquipmentController.PickedCard`): a turned page is not drawn for its first
    frames, and a card taken off the page leaving is hidden next, when the engine throws the selection anywhere, a board in the plaza too.
  - **A lit card holds the pad's selection** (`Asks`): walked off with the d-pad, A was pressed on a card that did nothing. Its call says
    A (`TCall.PadKey`), as every other button wears its own.
  - **Play it with a pad too**: `tools/studio_pad.py`. A probe wrapping `Document.new`'s `dataStore` keeps every write of the playtest
    in memory, off the shared profile.
  - **A plate laid over a side panel's button reads `pageSpread`**: on a phone the panels stand further out, and it was left 100 px short.
  - **A lesson nobody opens teaches nobody** (the user: "A Player can miss this out completely by never going into the equipment tab"): it is led to from the
    lobby, and starts from whichever tab is up. **A tab at a time**: a pad's shoulder turns one, so COSMETICS lit from CLASSES was a trap.
  - **What is taught is put to use at once**: COSMETICS looks useless to who owns none, so the lesson ends in a gift worn there, and skipping it costs the gift.
  - **A way out for good is not a "skip the line"**: SKIP TUTORIAL opens a question (`LessonSkipController`), HOLD TO SKIP on its left, KEEP GOING its big button.
    What was to come waits under it.
  - **The call has room of its own, on the screen's scale** (not the page's): over a slab of the HUD his bubble stands 176 px at 1080 clear of it, and follows it as the HUD
    is laid out again. SKIP TUTORIAL stands off the dotted line. Each was found by playing it, the phone's shape last (the notch's margins, the Gems counter over a title).
  - **A card he asks for is dealt first** (`Parts.IsDealtFirst`): the gift, NEW no more on the next visit, was far down the grid and he lit NONE.
  - **A line borrows only a voice already in the game** (`Voices`' values): a take in `Assets/sounds/Voices` may never have been shipped, and
    `sounds.Voices.Goober.<name>` then throws in the Sync, the whole page with it.

### The lab in a match: the soul chip and the potions' card (the card remade 2026-12-26, played in Studio)

`Game/Client/Controllers/MutationController`. Bench: `tools/uimatt/MatchMutation.story.luau`, the real controller on
rur's loopback client while `MatchMutation.harness.luau` fires its real Blink events from the server.

- **Fading a panel's words is not fading the panel**: face, glow and brackets stayed solid, then "disappear in a snap".
  Each panel sits in a CanvasGroup standing `MARGIN` out round it, faded whole.
- **A chip beside a plate grows from its side** (left middle, away from the plate).
- **A piece beside or over another is placed from that piece, under its scale**, never by numbers copied from it: the
  chip and the old banner kept the money plate's old place at the full scale, so once the Gold counter moved and the HUD
  drew at `Theme.HudScale` the chip hung 14 px low on a PC and 62 on a phone, and the banner covered the counter there.
  They read `Gold.Right()` and `Gold.Top()` now (`Assets/ui/hud/preview/mutation/beside-the-gold-counter.png`). What is
  drawn over the HUD in the middle of the top from a ScreenGui of its own asks `GlobalClient/Utils/screenTop` for the
  bottom edge of what stands there (`HudController` answers), as the admin banner does: at a fixed place it covered the
  boss's DAMAGE SHARE and DROPS.
- **A new kind takes the chip over in place**, punched: restarting its way in blinked it out for a frame.
- **What a potion gives is told by drinking it** (`MutationController/PotionCard`, on `UI/BurstCard`'s pieces): one card, a
  potion at a time in the order of their rarity, its stopper out, emptied gulp by gulp with an effect landing on each, then
  whole again as its light strikes, and tossed as the next one falls. `Plan` works out every beat once, for the picture and
  the sound alike. The one drunk at GOOBER's stall skips the stopper and the gulps: the body has just done them.
  Bench: `tools/uimatt/PotionCard.story.luau` (`Assets/ui/potions_taken/mock.py card film Three 8`; `Every` tells all 21).
- **A picture is ready only while something on the screen draws it** (measured in Studio, 2026-12-26). Each of these left it
  missing for its first 0.35 s as it was shown: `PreloadAsync` by its id (it answers Failure at once), `PreloadAsync` on a
  label since destroyed or never parented, a label with `Visible = false`, one at `ImageTransparency = 1`. A label of a
  few px at 0.99, kept on the screen, has it ready in the same frame (`PotionCard.Hold`, `IsReady`, `LetGo`).
- **A new potion needs three more pictures**, `Potion<Name>Open`, `Empty` and `Stopper`: `bottles.py`, then `lay.py --ship`, in
  `Assets/ui/potions_taken` (its README), then `Assets/ui/rendered/build.py --upload`.

### A page under another screen's tab: Equipment (2026-11-23)

`src/Lobby/Client/Controllers/EquipmentController` (init, Screen, Grid, Stage, Info, Parts), the classes screen's
EQUIPMENT tab (`Classes.Build`'s third argument). The in-match drop is `Game/Client/Controllers/EquipmentDropController`
(Card). Stories `tools/uimatt/Equipment.story.luau`, `EquipmentDrop.story.luau`.

- **Two pages on the same panels swap what is IN the panels, not the panels**: the coming page's panels are up at once
  over the other's and only their contents deal in; the stages cross-fade. Fading the whole page over the other read
  as a jumble.
- **The screen hands a page in; a view never requires a controller** (a controller's `init` loads NetworkMeta, which
  waits for remotes that do not exist offline, so every story would hang): `Classes.Build(state, actions, { Pieces,
  FadeSeconds })`; the drop card is its own module for the same reason.
- **A lit tab's glyph grows in its own box**, so the word slides over to make room.
- **A SpecialMesh draws at its mesh's own size whatever the part's, but a picture frames the PART**: give the handle
  the mesh's bounds (read off the `.mesh` file's vertices), which changes nothing worn.
- **A pair worn far apart is pulled in for its picture** (`equipmentPieces.Arrange`'s spread).
- **A private mesh renders offline from its download** (rur gets 401): the story swaps ids for `file://` paths.
- **Two stages share one avatar and one art** (`Lobby/Client/Utils/avatarTurntable`: `Build`, `Art`); rarity colours
  are `Theme.Rarities` in both places.
- **One put-on motion for the world and the stage** (`equipmentPieces.Step`): a piece falls onto its spot by writing
  its weld's C1 and its mesh's Scale only, so the body never moves for it; the stage's copy drops it the moment the
  server answers, and the avatar cheers as it lands.
- **EQUIPMENT and COSMETICS are one page in two modes** (the user, 2026-12-06): the same grid, stage and info panel,
  `state.Mode` picking what is in them; a mode turned while up stamps `ModeAt` and `Parts.Dealt` deals the contents in
  again while the stage stays. A look is picked on COSMETICS (no per-piece skin strip).
- **Both columns work as the grid does** (the user, 2026-12-07): a slot's press picks what it shows and puts its
  slot's cards on the grid; a double press takes it out (WEARING) or off (COSMETICS). On COSMETICS, worn is what the
  avatar draws (`Parts.IsWorn`); TAKE OFF on the held piece draws the slot bare (HIDDEN), the one way to hide a slot.
  The COSMETICS tab is now the locker (`EquipmentController/Locker`): "Kill All The Monsters: the cosmetics locker".

### COLORS: painting a cosmetic on the same page (2026-12-07, rendered in rur, not playtested)

A look with colour slots (`TCosmetic.Colors`, `TEquipment.Colors`) is repainted in a third state of the same panels,
contents swapping, never panels: `state.IsPainting`, stamped `PaintingAt`. Code: `EquipmentController` (init: picks,
throws, roll, asks; `Grid` swatches and RANDOM / RESET; `Info` slot rows, UNLOCK COLORS; `Stage` each repaintable look
as a `lookPaint.Live`; `Flights` the paint thrown). Story moments Paint, PaintLocked, PaintPick, Random, Unlocked,
PieceColors, PaintPiece (render 1 s in). Renders in `Assets/ui/equipment/preview/colors/`.

- **COLORS spans the TRY / SHOW row** (`DetailParts.Show`), reads DONE while painting, and on a cosmetic not owned
  opens its bundle. On the pad X is COLORS / DONE and B leaves painting before it shuts the screen.
- **A row a colour slot**: a `DarkPlate` with a gloss chip of its colour, the slot's name and the swatch's (OWN COLOR
  for a slot's own) in gold, the slot being painted closed in its brackets; the chip swells as its swatch changes.
- **A swatch card is a colour, not a picture**: `ItemCard` with the swatch as accent, ORIGINAL first with the
  Replay mark. **No name on it**: four across, names fit only at 13 px, under the 20 px floor; the name is written on
  the row. The lock sits top right on every swatch but ORIGINAL until the pass is held.
- **Without the pass a pick is a free try-on**: shown everywhere, never sent; the slab is UNLOCK COLORS with Roblox's
  glyph and the pass's price, opening its offer card. The pass arriving sends the try-on and takes the locks off in the
  grid's diagonal wave. No ring on each card: 28 rings at once crossed into a net.
- **With the pass every pick is sent at once**; each Sync answers the oldest ask, only the last paint's answer is
  compared, and a refusal puts the picks back with the refusal's gesture.
- **A pick is thrown as paint** (5j): the card pops, flashes and rings in its colour, ten squares (a lifted shade, a
  thin light edge so black reads) burst over a 150 degree fan facing the avatar, hang, and are pulled into the look on
  bowed cubics, landings from 0.5 to 0.9 s on a closing gap (`Parts.Timing.PAINT_LAND`, `PAINT_LAST`). The first
  landing paints the look (the stage's wave, `lookPaint.Live:Set`), knocks it, the avatar cheers (at most once a
  second). Thrown all round the card half went the long way round; pulled on s squared a short trip was crossed unseen
  in its last frames (`PULL_WARP` 1.1).
- **RANDOM rolls like a reel slowing down**: every row flickers through swatches on ten steps (gaps 0.05 to 0.2 s),
  slots stopping one after another on `ColorsCore.Harmony` (a main colour, an accent across, a third beside a step
  lighter or darker, a trim that is metal or neutral 65% of the time, earth tones only beside their own); one throw
  paints the whole look in one wave. RESET throws the own colours back; with nothing to reset it is refused.
- **What rur cannot show**: rur's viewports take an EditableImage's pixels once, so the stage keeps its first painting
  in films; the wave is filmed on the real meshes by `tools/ree/lookpaint.sh`.
- **Sounds**: the shared ones only (Sounds.md, "One thing happening, one sound"): the reels' start as RANDOM rolls, the
  stamp as the pass arrives, a refusal's. A splat on landing and a shimmer on the wave would be new cues, for a listening
  round (open).

**On the weapons screen (2026-12-21).** Its first COLORS was the locker's panel dropped over the info panel: the skins and the info
panel left in one frame and came back in one, EXIT closed the colours instead of the screen, and the user read it as not made for the
weapons. A mode of a panel changes what is IN the panel (`WeaponsController/Info`, `rowMotion`'s `isPaint`): what goes fades over
0.12 s, what comes deals in 0.07 s later as the open's wave, what both share (name, skins, bottom slab) never moves, and the button
that opened it puts it away (`DetailParts.Show` with COLORS / DONE). Story moments Paint, PaintLocked, PaintDone.

### The shop (2026-11-23)

`src/Lobby/Client/Controllers/ShopController` (init, Screen, Cards, Gift, Parts, Backdrop, Stage, Receipt), the
catalog in `GlobalShared.Core.ShopCore`, grants in the global `ShopService`. Story `tools/uimatt/Shop.story.luau`.

**Layout and life**

- **One scroll, tabs that glide to a section**: the lit tab follows the scroll, a press glides `CanvasPosition` 0.45 s.
  `CanvasPosition` is in **screen** px (section tops are design px): every read and write goes through
  `Scrollbar.Units`, or below 1080 the bar stops half way and the last section never lights.
- **A card is not a button**: it lights and opens its brackets without growing, so two 884 px cards fit 24 px apart.
  Only the price and the gift are pressed (Take; the gift's box rides its slab with 6% of its own; their gap from
  `giftGap`).
- **A ScrollingFrame says its `CanvasPosition` is 0 as it is made** (`vide.changed` hears it): the shop took that as the
  player's scroll, lit FEATURED and so opened there whatever section was asked for, on its first open. Ignore it until the
  frame is held. A story's `ToggledAt` at `-math.huge` hid it: the screen takes that for no open yet, and no section below the
  first was ever drawn or measured by `textfit.py`.
- **A grant is beats on its card off one stamp** (`GrantedAt`): flash and one ring, chips punched in turn, the price
  turning OWNED at the flash's peak, the Gems bursting into the pill. The server fires `Granted` in the frame it writes
  the profile, never after the save.
- **Paid random items are not offered where PolicyService restricts them** (no Extra Daily Spin or 2x Luck pass, no
  VIP spin chip, no spin or luck granted there).
- **The gift list is one, over whatever sells** (`Gift`, 2026-12-25): the shop, the offer card and the black market's ALL
  page (`ShopController.OpenGift(name)`). IN THIS SERVER, then FRIENDS: only those who have played (`GiftFriends`, at most
  100, in the game now first), as Roblox's whole friends list can be 1,000 long; a row is built and its head asked for only
  near the window (`Kept.InTurn`), and only in the copy on show. It stays up while the server checks a pick: the row says
  WAIT, then why not (OWNED, TRY AGAIN), and a dialog turned down leaves the list to pick from.
- **What can be given has a card that never goes away**: a locked slot in the locker is gone once every slot is open, and a
  gift button on it would go with it, so the slots have cards of their own among the passes, and a market weapon
  keeps its gift button once owned.
- **The passes never leave a hole** (the user likes the shop symmetric, 2026-12-21): two to a row in `ShopCore.OFFERS`' pairs,
  and while the small ones on show are odd, PREMIUM REWARDS (the dearest) goes across the row under VIP with its perks as
  chips (`Parts.WidePass`). Never a pass made up to fill the row. Restricted players see other counts: check both.
- **Cards big enough to want what they sell**: the hero across the row (1792 x 440), bundles 884 x 440, Gem packs two
  to a row (884 x 230) with the biggest across, passes 884 x 240. Small cards four to a row were sent back.
- **Every offer has its own picture** (`LOOKS` in Cards; store thumbnails `Assets/ui/store/make.py`).
- **The whole screen leaves together, a card is not on screen before its deal, the scroll opens on its section from the
  first frame, and the scrollbar is our own with room made for it**: "A screen's life" (the shop is where each was
  learned). The bar's grab area is 28 px, wider than the 8 px drawn, stopping short of the list.
- **A text column ends level with the price's bottom**; **a chip names a benefit**.
- **A card shows ONE kind of thing: its own picture, or guns' models, never both** (a vest with a gun leaning on it
  read as two pictures fighting).
- **The featured offers are one hero card that turns** (`Cards.Hero`, `Parts.HERO`), through the class bundles only
  since 2026-12-05 (the featured gun was taken out). Pages slide on one decelerating curve (parked off the card, never
  hidden), the title a beat behind, the edge warming to the next accent, the coming page's chips punched. The lit pip
  fills over `PAGE_SECONDS` (7) and turns by itself, paused while the hand is on the card or anything is over the shop;
  that count (`PageShown`) is the shop's idle clock.
- **What it gives is his two tags joined** (`Parts.Pair`).
- **A card is first seen once** (`spec.Seen`: its deal starting, or scrolled 120 px in). An effect that marks it keeps
  a plain flag: an effect writing a source it reads fails ("attempt to call a boolean value").
- **The Gem packs are the colour of what they give** (Tint 0.55 against 0.4). A generated picture asked for "a flat
  bottom" came back sliced and read as cut off.
- **No count-up on amounts**: a number on a card is read, not watched.
- **Anything that animates is anchored at its middle, or its left middle when left-aligned**, never the top left ("the
  top left gives the AI look"); a list places the slot, the animated row is a child anchored in it.
- **`GunPicture` fits the model to its box's HEIGHT**: a gun drawn big gets a tall transparent unclipped box past its
  cell.
- **A title that names something going away holds it while it leaves** (keep the last value, not the nil).
- **The store's names follow one convention** (EXTRA POTION SLOT, DOUBLE LUCK, DOUBLE GEMS, EXTRA DAILY SPIN). The
  products' and passes' names, prices and icons on Roblox are set from `ShopCore` and `Assets/ui/store/make.py`: a
  change to an offer is a change there too.
- **The store icons on Roblox are a faceted burst** (the user's pick, 2026-12-16, of `Assets/ui/store/mockup/looks.py`):
  Roblox rounds every picture it shows (a pass in a circle, the prompt's corners), so the shop card's square face (look
  A, "really good" for our own purchase screens, which already wear it) loses its border and brackets there, and the old
  glow disc and thin ring was the smooth ring the icons never use. The burst's spikes are flat facets lit from the upper
  left, the tips inside the crop, the picture in a dish of wedges under a dark halo of its own (a gold crown ran into
  gold spikes without it). **It grows with the price** (`make.py`'s `JUICE`, by Robux bracket): more spikes, a second
  row behind from 400 R$, brighter rays, more pixels. A price change moves an icon's bracket.

**The cards' faces** (rounds 6 to 14, 2026-12-05, after "underwhelming" beside SAMM's): shipped as
`Parts.GAME_LOOKS.Art = "Themes"`. A painted look is `ShopController/Backdrop.luau`: sets of pieces (`TSet`) over a
gradient of the card's colour in three layers (behind the picture, over it, over the Arsenal's gun cells but under the
words). Pictures from `Assets/ui/shop/backdrops/make.py` and `brew.py`, white or light-and-shade so the card's colour
tints them; `upload.py` writes their ids into `Backdrop.IMAGES`. The bench's other looks stay in `Parts.Looks`.

- **Picked**: the saving as a red SAVE label over the price's right end, tilted; EXCLUSIVE as red tags; no inner stroke
  on price and gift; the Deep gradient (accent at the top, dark at the foot) and Duo (dark on the words' side, accent on
  the picture's) under rays and spirals; **drop shadows under every word on a painted face** (`Cards.faceWords`: a
  black copy 4 px down at 0.15); Sparkle for the Gem packs; the Arsenal's bolted wall, turning sight and scanner line;
  the Starter Pack's turning sunburst; the brewing passes' smoke over a stirring whirlpool; VIP a quilted
  stud-buttoned wall with a gold shine ("pretty premium"); Double XP chevrons climbing with a wave of light; Double
  Luck drifting clovers with a gold shimmer; Double Shards every type's shard falling; Premium Rewards slanted shafts of light with gold motes; Extra Daily Spin
  the wheel spun up, coasting to a stop and flashing.
- **Never copy the reference's motifs** (warning stripes "straight out copied", an ammo belt "gives too much the look
  samm already has", searchlights): take the principle (a backdrop that fits what is sold, moving), never the picture.
- **Patterns alone are boring** ("just boring patterns"): what was liked moves (rays turning, dots glinting, smoke
  rising, a spiral stirring, a line scanning).
- **Each face comes from what the offer is about**, offered as three looks filmed side by side; themes are redone one
  offer at a time. Sent back: a banknote rosette, satin, speed streaks, a honeycomb, an aurora, a vortex, a holo foil,
  a brick staircase, motion arcs, toy bubbles ("too cartoonish / silly") and refined glass bubbles.
- **Motion that pulls the eye must be worth looking at**: chasing bulbs round a minor pass were "a lot in a thing that
  doesn't really give the player that much". The busiest motion belongs to the offers that matter most.
- **Measure what a piece is seen against before tuning it** (smoke at 0.4 vanished on the card's own gradient). A
  rising piece on a 240 px card rises behind or round the picture, never over the words.
- **A light running through a pattern's own lines** is the tile drawn twice, the second under a UIGradient whose band
  moves by its Offset (`Backdrop`'s `Wave`). A coast starts at the speed the spin-up ended (`spun`). A wheel of wedges
  turning more than half a wedge a frame reads as turning backwards.

**Offline, in rur**: a ViewportFrame needs `ROR_ROBLOX_CONTENT` as well as `RUR_ROBLOX_CONTENT` (or it draws nothing,
no error). Group-owned meshes refuse delivery: the story swaps them for SpecialMeshes reading local copies
(`Assets/models/Guns/meshes/<id>`, `Assets/models/Equipment/meshes/<id>`) and renders at `--time` 1 or later. Film with
`rur-native sequence --no-png --crop x,y,w,h` and read frames into a sheet; judge a pop at 40 ms a frame.

**Words are never scaled to arrive or punch** (round 15, "not smooth, reads as little snaps"): a word is drawn at
`floor(TextSize x UIScale)` (measured in Studio) and a tag is as wide as its word, so a scaled piece of words moves in
whole sizes with still frames between. The card only drops and fades; a chip is lit as it arrives (the light swells
and dies on `Bump` squared). Measure by one tag's width a frame off a 60 fps film (`compare.py film ... Enter|Turn 0 1
60 1`). Still scaled, and so still stepping: the arsenal's cells, VIP's perks, the card's 1.2% grant punch.

### A Robux purchase's receipt (2026-11-23, rendered in rur, not playtested)

`ShopController/Receipt` (the drawing), `Receipts` (what an offer's receipt shows), the queue, sounds and Gems in
`ShopController/init`. Every Shop.Granted (bought, or a gift received: FROM NAME) and every gift sent plays one, one at
a time, once Roblox's dialog has closed and the lobby is not showing the last run. Bench:
`src/Lobby/Client/Stories/Receipt.story.luau`.

| Beat | What | Seconds from shown |
| --- | --- | --- |
| Charge | The dim falls, the light behind gathers to 0.3, a shadow widens where the card will land | 0 to 0.3 |
| Drop | The card falls from above the screen, faster and faster (t^2) | 0.3 to 0.46 |
| Slam | The reward's sound by price (Epic under 300 R$, Legendary under 800, else Mythic) on the landing of the receipt's own, which starts with the Charge and is cut to these beats (move one, move both), one flash, one ring, a 6% sink and 14 px dip, the light all out and cheering | 0.46 |
| Tab, name | THANK YOU! grows in over the top edge; the name stamps down from 1.6x | +0.1, +0.2 |
| Lines | Each slides out from under the card and the lines above, grows from 0.6, lands, rolls its count (8 ticks, climbing), lands it or is unlocked (a gun, a class: each higher than the last); Gems burst into the pill | first +0.62, gaps 0.4 closing x0.9 to 0.2 |
| Ribbon | FOREVER on a pass | +0.22 after the last line |
| Finale | Light and art cheer again, the card thumps, the light crosses it | +0.25 |
| AWESOME! | His green slab grows in from 0.6; idle, the light crosses every 2.6 s | +0.35 |

- **A bundle's words, its card and its receipt list the same things, one line each** (2026-12-16; `lune run
  tools/lune/bundles.luau "$PWD"` checks every class bundle's description against what it gives, and what a buyer, a
  friend and a player holding part of it are paid). Gargoyle Flight was folded into the Stone Wings on the card, and its
  receipt line had an empty picture: a look with neither picture nor render is its place's mark.
- **A purchase that could not be given has a receipt of its own** (2026-12-16; `Receipts.Undelivered`,
  `Shop.Undelivered`: Architecture.md, Persistence): GEMS FOR YOU!, what was bought as the card's name and picture, why in
  one plain line (IT DID NOT WORK IN YOUR RUN, YOU HAVE EVERY SLOT ALREADY), then its Gems, which fly to the counter.
  **Several share one card** (4 THINGS YOU BOUGHT, a line each, up to `MAX_UNDELIVERED`): one crash leaves them all and
  they come together as the player joins, so it is told once; one that comes while the card still waits its turn joins it
  (`enqueueUndelivered`). Its lines are the Gems' accent, which is baked. Rendered at a desk's and the phone's shape:
  `Assets/ui/shop/preview/undelivered/`.
- **What it gave to wear is offered, never put on** (the user, 2026-12-25): EQUIP in green on the left, AWESOME! in violet on
  the right (alone it stays green and in the middle), and under both where it is changed, CHARACTER > COSMETICS or >
  EQUIPMENT (`TReceipt.Wears`, `Receipts.WhereOf`). A key or a pad's A still means AWESOME!, so nothing goes on by mashing.
  The buttons are `UI/PrizeButtons`, the daily rewards' reveal's too.
- **What a receipt says is the server's**: a bundle's gun or class already owned is paid as Gems, and Shop.Granted carries that
  refund as its own line.
- **A line comes out from under the line above it** (ZIndex falling down the list), never over the landed ones.
- **A hurry ripples**: lines still to come land 40 ms apart, AWESOME! 0.12 s after the last (all in one frame blurred).
- **Its own clock and gui** (`ReceiptNow`, DisplayOrder 6, the pill's gui raised to 7): the shop under it redraws
  nothing, and its Gems fly over the dim.
- **The card behind cheers as the receipt leaves** (`GrantedAt` stamped then).
- **Its card is painted as its shop card is, and its particles are the offer card's** (the user, 2026-12-08: "custom
  backgrounds and particles ... in theme with their background of the shop"): `Backdrop`'s theme for the receipt's
  `Theme`, `IsCentered`, half painted as it falls, all as it lands; class bundles keep the Gems look (a theme of their
  own changed the hero card too and was sent back). The offer card's motes rush on as the card lands; bursts on the
  landing, the finale and each line. The particles run on UiClock time.

### The boss's bar and its drops (2026-11-25, rendered in rur, not playtested)

`HudController/BossBar`: a boss's health, the damage share and its drops with their chances, after SAMM's.

- **Copy the reference's composition before anything else**: a DROPS panel hung under the bar was "too much vertical
  space, use the horizontal space". SAMM's full-width bar with DAMAGE SHARE left under it and DROPS right is the
  layout. A request to add something to an element is a round on the whole element (variants), not an add-on.
- **In the world, no panel won** (of seven looks benched): the strip's panel fades out and its portrait shrinks to
  nothing as the boss comes on, the bar standing on the world, its letters inked (a stroke a tenth of the letter, at
  least 1 px). Nothing between the title and the bar.
- **A card holding a picture is never see-through**: not on arrival (it grows from nothing), not when missed (it
  darkens), not ever ("don't add transparency to them"). Letters may still fade.
- **What goes under a picture is the card's own width**: the card is one piece, picture on top, a band with the chance
  (WON / OWNED) under it.
- **Judge a bare piece on bright ground** too (`--background 232,212,158`, the arena's sand).
- **The fall is where drops feel won**: the rolls are the server's (`EquipmentDropsService`, each player's on its own
  thread); a light runs over the cards twice and slows, a piece won is struck white, punches, rings once and closes its
  brackets; the rest darken. A piece already owned reads OWNED. Every segment emptied runs a light across the cards.
- **A panel fading as a whole** is a CanvasGroup with room for its UIShadow (`SHADE_ROOM`); pieces laid on it stay
  outside the group.

### A boss's armor on its bar: cracks that are the pieces (2026-12-24, rendered in rur, played in the Game place by probe)

`HudController/BossArmor`, drawn from `BossArmorArt` (one atlas page, generated with its cells by
`Assets/ui/boss_armor/build.py`; `--upload` writes the id). Two ink zigzags stamped on each cracked piece were sent back
("I don't like the ui cracks"): the same mark everywhere, joined to nothing that happened.

- **A crack is the edge of a piece.** The segment is cut by straight cracks out from the point it was hit at (a fan, none
  carried straight on through it: crossing lines read as a window), smaller near that point, each piece a bevelled facet lit
  from the upper left. The same picture holds each piece cut out, so what flies off is what stood there.
- **What is off him and what is only hurt are two looks**: his health is the light in the crystal, the plate stands on in dark
  glass until the piece breaks, so the break has a whole plate to throw however little health was left.
- **The bar follows his body**: a piece cracks at half of its segment too (`crystalRex.stepArmor`), not only when it came
  cracked from an ambush.
- **The beats**: the cracks run out white hot (0.32 s) and cool; they heat up as the piece nears its end and flare at each
  blow; the break whitens for 0.09 s, then lets go: fast out, hung by the drag, then falling, every fourth piece at the eye;
  the next piece's cracks catch. No idle loop: at rest nothing reads the clock.
- **Out of the layout while unseen**: the flying pieces and each plate's pictures are `Visible` only while they show. The
  pieces come on for the 0.09 s blaze, still clear, so none is seen a frame where the last break left it; one clear glow
  stays on, so the picture they are all cut from is loaded before the first crack.
- A picture that runs out from a point is a `UIGradient` window over it (`reveal`), `Enabled` only while it runs.
- Moments: `BossArmor`, `BossArmorArrive`, `BossArmorCrack`, `BossArmorBreak`, `BossHeart` (Hud.story).

### A treasure body on the boss bar (2026-12-10, rendered in rur, played in the Game place)

`HudController/BossBar`, fed by `EventsController.Treasure.Bar` (Architecture.md, EventsService). The user: the damage
share "like the boss healthbar that says how much each player did and how much they are receiving in real time so its a
little more competitive", and the bars never colliding. Moments `Treasure*` in `tools/uimatt/Hud.story.luau`, filmed by
`Assets/ui/treasure_bar/render.sh` (on the arena's sand, cropped to the top).

- **One bar, never two**: the strip grows into the treasure's bar exactly as into a boss's, and the server never runs a
  treasure with a boss (it digs as a boss's wave starts). A second bar beside the boss's would have needed its own
  place, and the first one tried at the banner's height overlapped it.
- **Its own colour, the boss's motion**: the fill, chips, rings and tag in the loot's colour (gold, the gem's blue), the
  tag LOOT, DIGGING! (blinking white), then JACKPOT! or GOT AWAY (grey). A loot's colour is light: its tag's word is
  ink. The seconds before it digs stand where a shield's marks do, turning red and ticking with a punch over the last 5.
- **Each line ends in its cut** (`+N` after a picture of the loot), and **YOUR LOOT** stands in the drops' place, big,
  so a player outside the top two still sees their own. It counts up on a spring and punches at most once every
  0.22 s: a punch per send (ten a second) shook it. A cut only climbs (the jackpot read before any spill), so a hit
  never takes loot off the screen; at the fall the split comes as paid, and the lines and YOUR LOOT settle on what the
  Gold counter gets. GOT AWAY counts YOUR LOOT down to the spills kept: it reads as the loot leaving.
- **The banner moves under the bar** (`Announce`'s `IsTreasure`, centred at 336 px): at 290 it sat on the grown bar's
  last 18 px. Its panel leaves out the line inset round the face (`Components.Panel`'s `HasInsetLine` as a source),
  and YOUR LOOT's number is inked as a 20 px letter (2 px): a tenth of its own 44 px was "too much stroke".
- **The bar is silent for a treasure**: the boss's Arrive, Break and Defeated cues are the boss's.
- **The fall must still feed the lines**: a boss's feed empties as it falls, so the bar stops reading lines at a fall;
  a treasure's last split arrives in the same frame as its end, so for a treasure it keeps reading.
- A picture whose icon changes after mount is not swapped for its local file by the story (the Gem came out blank in
  rur); in game it loads from its id.
- **Another event's body takes the same bar** (the Cursed Totem, 2026-12-10, `EventsController.Totem.Bar`): a
  `Types.TEventLook` (its colour, the tag CURSE, then BROKEN! or SANK) with the damage share and no drops, silent. Its
  prize is drawn as a treasure's loot (it sets the Gold look too: the seconds before it sinks, each line's cut, YOUR
  LOOT), the event's tag and colour taking precedence over the treasure's.
  Whichever event came last is drawn (each keeps its last fall). Moments `Totem` and `TotemBroken`, filmed by
  `Assets/ui/totem_bar/render.sh`.
- **An event's banner and its bar are one thing** (the user, 2026-12-10: "the announcement morphs onto the health bar
  ... and when it finishes it transitions again to the announcement"). The opening banner is read for 1.25 s
  (HudController's `EVENT_READ`; the totem's bar waits for its landing anyway), then the bar comes on and the banner
  flies into it (`Announce.FlyIntoBar`): a dip away, whitening (the wind-up), then faster and faster up into the fill
  bar, stretched along its way, its words gone in the first quarter, its glyph on a bow to the tag; it lands with a
  white strike past the bar's edges, a ring and chips, the tag and the strip punched, and the bar fills from that
  landing. At the end the bar holds its fall's word 0.75 s, then flies down and draws in on the
  picture of how the event went (`Announce.FromBar`, `EventCard`; since 2026-12-23): it is that picture as it lands. Flights live in `Announce` (over the bar, in HudTop); times in `BossBar.EVENT_*`.
- **An event's bar stays through the countdown, under the square** (the user, 2026-12-10: "the timer of the next wave
  is on top of the health bar of the totem"): a cleared wave tucks the strip, but an event still standing runs on, so
  its bar steps down 87 px ahead of the square (`Wave`'s `eventDrop`), rides the GO square's swell and follows it up
  into the plate as the wave starts. The bar's window is drawn under the countdown. Moments `TotemPrep` and `TotemGo`.
- **Every banner stands straight under the strip** (`Announce`'s `GAP`, 24 px: the two sets of brackets 12 px apart;
  the user, 2026-12-10: the space between them went once banner and bar were one): it follows the strip's or grown
  bar's bottom edge as it moves (`BossBar.Build`'s `bottom`), and while a countdown runs, the square's (`Wave`'s
  `clearOfSquare`), so it steps out of the timer's way. This replaces the fixed 290 and 336.
- **DAMAGE SHARE's lines start 8 px under its caption** (108, not 98: the first line touched the caption).

### The treasure hunt's panel, no bar (2026-12-10, rendered in rur, played in the Game place)

`HudController/HuntPanel`, fed by `EventsController.Hunt.Bar` through `updateHunt`. The user: "There is no need to
have a healthbar on this one, just a custom announcement with the piles of dirt that are left and the timer." Moments
`Hunt`, `HuntHurry` and `HuntFound` in `tools/uimatt/Hud.story.luau`, filmed by `Assets/ui/hunt_panel/render.sh`.

- **An event with nothing to wear down is its banner, kept up**: the panel lands as a banner does (born white, one
  ring, the glyph punched in, the sheen) and stands in the banners' place for the whole hunt. A banner that comes
  meanwhile (a nuke, a friend joining) stands under it (`HuntPanel.Build` returns the edge the banners follow).
- **What it holds is what a player hunts by**: a chest picture for each one buried (a grey silhouette until found: a
  darker one was not seen on the face), the dirt piles left with the dirt pile picture, the time left (red and punched
  each second over the last 10). A chest found punches its picture in from twice its size with a gold ring, flashes the
  face gold and punches the glyph; a pile dug out punches its count, struck white.
- **The end is a stamp, then the banner in its place**: ALL FOUND! or TIME UP over the chests, held 1.4 s, the panel
  leaving a little small, and the closing banner stamped ahead to land as it goes (`announce`'s `after`, on UiClock,
  never `task.delay`).
- 620 px wide: at 680 the middle stood empty with three chests.
- New pictures `DirtPile` and `TreasureChest` (`Assets/ui/rendered/STYLE.md`, take 1 of each).

### The meteor shower's panel (2026-12-11, rendered in rur, not played)

`HudController/MeteorPanel`, fed by `EventsController.Meteor.Bar` through `syncMeteor`. The user: "remove the
announcement, it should stay for the whole event, just like the one of the treasure hunt. Make sure it's the most
satisfying and juicier it can be." Moments `Meteor`, `MeteorFuse` and `MeteorMined` in `tools/uimatt/Hud.story.luau`.

- **Every event panel is one part**: `HudController/EventPanel` builds the shell (landing, ring, glyph, title, word
  stamped at the end, flash, sheen, leaving) and the columns; `HuntPanel` moved onto it unchanged (its films matched
  pixel for pixel). A new event without a bar is a spec and its own row and columns.
- **A panel takes the NEXT BOSS strip's place** (the user, 2026-12-12: "the boss progress card is not really needed"
  while an event runs): the strip tucks up behind the wave plate as the panel lands where its top was, the closing
  banner lands there too, and the strip drops back in once that banner has gone. Its tuck is timed by the panel, not the
  phase (`BossBar`'s `away`), so a countdown ending under a panel does not bring the strip in again. `BossBar` finds every
  panel's state by its name in `EventPanels`. Moments `Drill` and `DrillJackpot` with `"Phase": "Fighting"` show it.
- **The glyph lands as what it is**: the meteor streaks in from the upper right with two ghosts, then the landing's
  punch; every meteor down after thumps the panel 4 px, punches the glyph and the INCOMING count.
- **The row tells each crystal's whole life**: a grey silhouette in the sky, punched in lit from 1.8x with a violet ring
  as it comes up, beating (a chirp: from 0.8 to 3.4 a second over its 13 s fuse, never jumping) with its fuse under it
  running violet to red and shivering over its last third, jolted with a white ring at every chip, punched in from 2x
  with a gold ring, a gold check a beat later and the face flashed gold when mined out, shaken, swollen and shrunk burnt
  red with a red ring and a red flash when it bursts (a dim violet one read as "still to come").
- **The Gold rolls**: GOLD MINED counts from what it showed to the new sum over 0.45 s, punched and struck white, the
  coin bumped; drawn at 32 px from four digits and 26 from five, "123K" past that, so it never touches the edge.
- METEORS LEFT touched its divider at 18 px: the label is INCOMING.
- The panel lives in `HudEvents` (every event panel's root since 2026-12-17; its beat writes every frame while a crystal stands, on `state.Breath`).
- **Under a rock roof it is CRYSTAL RAIN** (2026-12-23, `state.Meteor.IsRain`): the same panel in the crystal's picture, dropped straight down into it, RAIN OVER at its end, and closing cards of its own (`EventKinds.RainDone`, `RainNone`). `EventPanel`'s `Picture` and `Title` may be
  functions for this. Moments `Rain`, `RainFuse`, `RainMined`. The index keeps one entry, Meteor Shower, whose words are true of both.
- New pictures `Meteor` and `MeteorCrystal` (`Assets/ui/rendered/STYLE.md`, take 1 of each), the closing banners'
  icon too.

### Event panels: no word leaves its space (2026-12-12, rendered in rur, not played)

The user: "Most of the texts of the events in their custom announcement ui go out of their space into the space of
other things, for example the crusher one when it shows 'crusher recalled' it goes into the gold section ... when it
shows 'crusher recalled' it doesn't even should show the coins and gems". The end word had the row's 252 px between the
name and the columns; CRUSHER RECALLED needs about 380. Filmed by `Assets/ui/event_panels/render.sh` (every panel's
moments, `before/` is the old look), new Moment `CrusherRecalled` in `tools/uimatt/Hud.story.luau`.

- **At the end the columns go, then the word comes**: as an event ends its face flashes and its two columns (the
  spec's `Columns`, apart from `Children`) lift a touch and shrink to nothing over 0.2 s (InBack, about their middle);
  only then is the word stamped in, with the row to the panel's right edge (508 px). The closing banner counts the pay,
  so nothing is lost. A word stamped while the columns still stood covered them for a frame or two.
- **A text that can be long is fitted, never left to spill** (`EventPanel.Fit` / `FitSize`, measured once a text in
  GothamBlack, a little wider than the Heavy drawn): drawn smaller down to 18 px, never less. A player's name past that
  is cut short with "..." inside its sentence (`EventPanel.Named`: WOLFIETHEMIGHTY... HAS IT), never the sentence's end.
- **A punch or swell grows a word only as far as its space** (`EventPanel.MostScale`): the end word's stamp, the
  Siege's prize word (WOODEN punched at 2x ran out of the panel), the Boulder's IT'S AFTER YOU! RUN! swell.
- The title, the column labels and the Crusher's x33 UNDER (right of its pips, as many as it has slams) are fitted too.

### The wave's last few: "3 ENEMIES LEFT" (2026-12-19, rendered in rur, seen landing and clearing in a Game place playtest)

`HudController/EnemiesLeft`, reached through `EventPanels` (HudController's local limit; BossBar skips it as it skips the
mission plate). The user: a little label under whatever is up at the top saying how many are left, only at 3 or fewer,
never with a boss, "the most satisfying and juicier it can be". Moments `EnemiesLeft` (Phase Preparing too),
`EnemiesLeftBanner` and `EnemiesLeftBoss` in `tools/uimatt/Hud.story.luau`, filmed by `Assets/ui/enemies_left/render.sh`.

- **The count is `Rounds.Remaining`**: every body still to kill across the open waves, spawned or still to come. A boss
  up or with its way full is in it, so the label waits for the boss (`isBossOn`), never shows the boss as "1 LEFT".
- **It stands under the lowest of what is over it**: `middleBottom()` (the strip, a bar, an event panel), the
  countdown's square and a banner while one stands (`Announce.Build`'s second return), following them on a
  `Hand.Spring` and placed at once as it comes.
- **Lettered on the world, no panel** (as the Siege's GET ON A TURRET!): the Exterminator's crosshair, the count and the
  words, all in the house pink, level. It lands white-hot from 1.6x and cools, the crosshair locks on a beat behind it;
  a kill slams the count (Lettered's own), bumps the crosshair and strikes the words 0.7 to white; the last kill pops it
  away white (1.3x), anything else takes it away small. **No ring off the crosshair**: the user did not like the circle
  echo (2026-12-19), on landing, a kill or the last kill. The `Stamp` cue
  greets its landing only after a count above 3 was read (nothing sounds on load); the kills and the clear have their
  own sounds.
- **A lettered row fades as one** (`Components.FadeGroup`): faded piece by piece, each label's ink and block showed
  through its face and the crosshair's copies went dark. The scale sits outside the group, which would clip it.
- **Lettered's `Shine` is near invisible on a word**: its band is the word's own colour 0.2 to white, over a face whose
  top half is white already. Nothing used it before; a light across lettered words needs a white band of its own.

### Edge marks: where a thing to find is (2026-12-12, rendered in rur, played in the Game place)

`EdgeMarkController` (init, `Mark`, `Types`), after Last Wave's off-screen indicator. The user: "sometimes the zombie
gem spawns and I just don't really know where it is", "the most satisfying and juicier it can be in our style". Moments
`Arrive`, `Calls`, `Hit`, `Hurry`, `Done`, `Lost` and `Orbit` in `src/Game/Client/Stories/EdgeMark.story.luau`, filmed
by `Assets/ui/edge_mark/render.sh`.

- **One element, never a swap**: on screen the mark stands over its thing, the pointer down at its head; as the thing
  leaves the screen the same mark pins to the edge and the pointer turns toward it. Its spot is the projection, never
  a second piece; pinned (or catching up after the thing crosses behind the camera) it follows on a 0.07 s ease, on
  screen it is exact.
- **Built from the house parts**: a 72 px `Components.Card` in the thing's colour holding its picture, its brackets
  breathing (the focus marker's breath, UI.md 5m). **No distance on it** (the user, 2026-12-12: "the meters are
  necessary? We can remove them?": the pointer and its tap say where). The pointer is a square turned so a corner
  points the way, sunk behind the card's
  edge, lit toward its tip by a gradient in its own space: any angle, never a picture turned (the rotation traps).
  It is `Components.Pointer`, shared with the results' UPGRADES AVAILABLE tag (pointing up at LOBBY): any piece that
  points at another takes it.
- **Juice on our motion rules**: grows from nothing past its size (a card holding a picture never fades), born white,
  one ring, the picture punched in, the brackets closing in from 12 px out while they light, the pointer sliding out
  from behind the card, the light across it. Every 2.4 s it calls with the one move that says what it is: a tap toward
  the thing, the pointer reaching and whitening, the glow lifting, the light across, and while pinned a ring. A spill
  punches it, jolts it and flashes it in its colour; its last 5 s before it digs tick with a punch, a red ring and the
  face flashed red (the bar's own tick); digging, it shakes and blinks white; killed, it swells with a white flash
  and a lit ring of its colour and shrinks into nothing; escaped, it greys, holds, sinks and shrinks.
- **It keeps out of the HUD**: pinned, its middle keeps its reach (64 px at 1080: the pointer's tip, tapping) inside a box clear of the columns
  (300 px at the HUD's scale from the left, 370 from the right, measured off a playtest at the desk scale), the top
  fifth and the bottom quarter. Its ScreenGui is full screen (`ScreenInsets = None`) so its px are the camera's, at
  DisplayOrder -2, and off while no mark is up or the UI is faded for a scene.
- **Shown only while it helps** (the user, 2026-12-12: "with the drill only when the player is far or not looking at
  it, with the crystal siege only when the player is not on a turret"): each event's mark says when (`IsWanted`, and
  `ShowFrom`: the studs from the camera's focus it must be to show while on screen, 6 more to come back). A tall
  thing counts as on screen while its foot is (`Height`), so up close it folds instead of pinning to the top edge
  pointing up (the totem did, 14 studs off, in the playtest). Folded, it shrinks to nothing over 0.2 s; it comes back
  arriving again, whole entrance and all.

| Event | Marks | Shown | Jolted | Ticks | Ends |
| --- | --- | --- | --- | --- | --- |
| Gold / Gem Zombie | the body | on screen from 18 studs | each spill | 5 s before it digs, shaking while it digs | killed: taken; dug out: lost |
| Cursed Totem | the totem, from its fall | on screen from 40 | each crack | 5 s before it sinks | broken: taken; sank: lost |
| Meteor shower | each crystal | on screen from 30 | each piece mined | its fuse's last 5 s | mined: taken; burst: lost; fizzled: gone |
| Gem Drill | the drill, over its health bar | on screen from 60 (its bar shows nearer) | each jam | none | done: taken; broken: lost |
| Crystal Siege | the crystal | manning no turret, on screen from 35 | each tenth of its health lost | none | held: taken; broken: lost |
| Crusher | the press's top | on screen from 70 | as it arms | none | done: taken |
| Boulder Run | the boulder | only to whoever it hunts, only off screen | none (being hunted brings it in) | none | burst: taken |
| Hot Potato | the bomb | to all but its holder, only off screen (the mark over the bomb shows it in view) | each pass | none (its moment is felt, never read) | went off: taken |
| Treasure hunt | nothing: finding the mounds is the event (the user, 2026-12-10) | | | | |
| The upgrade pod (`UpgradePickController`, 2026-12-26) | the pod | while it holds a hand for this player, on screen from 40, over its words, whose px it is stood on (the user's: as the missions' and events') | each loud beat of its arrows | the last 5 s before the rest is picked for them | all picked: taken; left: gone |
| A boss's chest (`ChestsController`, 2026-12-26) | this player's own, in its light's colour | on screen from 30 (its YOURS shows nearer) | each loud beat of its arrows | none | opened: taken; gone: gone |
| A rest's pod (`PodController`) | its door (the EXTRACT card's chest, green) and its lever (the KEEP GOING card's flag, pink) | while the choice is open and the player stands free, from any distance; each folds into its own prompt as that shows; the lever's only on screen (`IsPinnable = false`: it would pin on top of the door's) | none | none | sat in: the door's taken; sent back: the lever's taken; the other gone |
- **Two marks never lie over each other** (2026-12-26: a boss's chest, its pod's door and its lever pinned on one spot): the later one steps
  aside, along the box's side for one pinned there (`EdgeMarkController`'s `APART`).
- **Arrows on the floor and a gold beat go with the mark where the player has somewhere to go** (2026-12-26, VFX.md 140,
  `Utils/goalGuide`): a mission's crystals, both of them, and the Cursed Totem (until broken); a boss's chest (until opened); the mission's drill (into its ring), the Gem Drill, the
  Crystal Siege (to its turrets), the Crusher (to its plate's edge, never under it), the upgrade pod (while it holds a hand for them, over all the others: it
  leaves), until they are there. Never what comes to the
  player or runs from them (treasure bodies, the potato, the boulder, Bravo's carriers, the T-Rex), the meteors' crystals (more
  marks on a floor being warned, and 13 s each) nor the hunt (finding is the event).
- **A mission's goal is said as each of its stages comes**, a banner under GOAL (`MissionPanel.GoalKind`), and stays as the line
  under its plate's bars: SHOOT THE CRYSTALS.
- **The pod's marks** (2026-12-14, the user: players who did not find the prompts thought the rest was a bug): the
  same picture and colour on the card at the top and over the pod say which card is chosen where, so the cards stay
  read, never pressed. An ended mark plays its end whole even when what ended it also unwants it (`place`), or a pod
  sat in folded its door's mark away under its "taken" flash. Played in the Game place (both marks over their spots,
  the door's pinned off screen); its phone layout is unchecked.
- **Not checked yet**: the phone's layout against the box (its columns are measured on a PC only), a mark behind the
  camera in a playtest (the story and the maths only), the Gem Zombie, and the events' rules past the totem, drill and
  siege starting without an error (the meteor, crusher, boulder and potato marks are unplayed; the `Height` fix is
  unplayed).

### The loading screen (2026-11-26, rendered in rur, played in the Game place)

`GlobalClient/UI/LoadingScreen` (Backdrop, Title, Bar), run by `GlobalFirstShared/LoadingScreen.client` in both places.
Bench `tools/uimatt/Loading.story.luau`.

- **Covered from the first frame**: the script puts up a flat frame of the backdrop's base colour by hand (vide and the
  UI modules have not replicated yet) and only then removes Roblox's default screen. The real screen needs the whole place
  in, so a slow join stands on this frame: after 0.8 s it says LOADING... where the bar's words come (a player took the
  empty one for a broken game, 2026-12-25), and it goes by itself if the real screen is not drawn 45 s after the place is in.
- **The place says when it is ready, the screen says when it lifts** (`UI/LoadingGate`, required by the StarterPlayer
  path from both sides so there is one copy): the lobby on the profile, a run on `MatchStarted`. The lobby's HUD
  enters on `OnLifted`; anything new that pops up on joining waits on it too. The gate lifts itself after 120 s.
- **A pre-roll ad plays over the join, and the game runs behind it** (Roblox, mobile, from 2026-12-15; no opting out):
  the screen loads under the ad and lifts only once `Player.Presence` is Connected (`GlobalShared.Utils.playerPresence`,
  45 s at most), the tap to skip is not offered before then (it hears the taps on the ad's own buttons), and every
  sound bus is held silent by an `AdHold` equalizer. Checked on a simulated 20 s ad (a probe answering `IsHere`); the
  real one is the Player Emulator's Show Preroll Ad, which only a person can turn on.
- **It waits for the first screen's images and nothing else** (2026-12-21), asked for while the place still replicates and
  for 6 s at most once it is in; the UI's other images, its sounds, the music, the dome and the T-Rex's kit come in behind
  it. The first screen's are 29 of the 75: the baked faces' two pages, the flat glyphs and the pages of the pictures named in
  `tools/uimatt/first_images.py` (2026-12-26: a picture on a place's first screen is named there, by its EIcons name). The
  script writes their ids in `GlobalFirstShared.firstImages`, in ReplicatedFirst: asked for before the place comes in, not
  behind its map. Both builders of ids run it.
  A place that opens on none of the UI says so (`LoadingGate.NeedsImages`: the tutorial's intro, a mission's opening). What it
  is held for can be skipped only where `LoadingGate.CanSkipHold` says so (the tutorial's: PRESS ANY KEY TO SKIP).
- **Fetched is not ready** (2026-12-26): the engine readies a picture only while something on the screen draws it, so a page fetched
  behind the screen and first drawn as a HUD came up was blurred or missing for 8 to 10 s on the A13 (the gun, the next boss's face,
  GOOBER's own), whose map was loading then. `UI/HeldPictures` draws what is about to be needed, too small and faint to see, through
  scenes and hidden HUDs; `Utils/hudAhead` holds a match's first HUD so while its opening plays, `PotionCard` its bottles. Let go
  once drawn: each page held is a phone's memory.
- **What holds it is our own start, not the downloads.** On the A13 the lobby was ready 29 s after the screen began, 21 of
  them after the place was in, with the client frozen (Survive a Million Monkeys: 26 s from launch to playable, ours 48
  and 58). The lobby built every shut screen at the join, the locker's 16,000 objects twice (again as the profile came).
- **A shut screen is never built at the join**: `UI/Kept`'s `Mount` (a whole screen), `Later` (a piece) or `Due` (a source
  to switch on) builds it as it is first opened, or on its turn once the screen has lifted: one at a time, 0.2 s apart or
  twice what the last one took. What a build hands its controller is nil until then. Studio, PC: 44,600 UI objects at the
  lift -> 11,100, ready at 5.6-7.7 s -> 4.0-4.8 s. **On the A13: 29.3 and 29.4 s -> 11.9 and 10.9 s**, from the
  screen's start; from the server connecting, 32 s -> 15.0 and 13.5 (Survive a Million Monkeys: about 18, one join timed
  by hand). The UI's images still had none in as the 6 s ran out: some pop in after the lift.
- **A spring stepped by hand blows up on a slow frame**: the results' camera kick (260, 22) threw the camera billions of
  studs off under about 12 fps, which a phone just past its loading screen is. Solve it over `dt` (`Stage`'s `stepKick`)
  or cap `dt`, and try it with the client slowed (a busy wait of 80 ms a frame).
- **What is seldom opened is built only as it is opened** (the user, 2026-12-21: the settings, ORDERS, the locker's
  TITLES, the staff's admin panel): `Kept.Mount(..., true)`, or `vide.show(Kept.Opened(isWanted), build)` for a piece.
- **A screen is slow to build by its number of objects** (4-6 us each on a PC with vide, bound properties more), so build
  what is seen: a payout's flying pieces on its first burst (`GemPayout`: ORDERS held 2,000 of its 3,700 for them), a
  list's rows as they near the window (TITLES, whose looks are up to 60 pieces a row), the settings' rows out of sight a
  moment later (`Kept.Soon`), a reel once it is drawn and its light once it turns (SPIN built five).
- **Every moment is a stamp, math.huge until it happens, and an infinite age is NaN** in any curve that does more than
  clamp (`cos`, `sin`, `%`): ages go through `clock.Since`, -1 before the moment.
- **A loading screen is a loading screen**: skulls, kicks, rings and a sound per letter were "too much to be just a
  loading ui". It keeps the title dealt in once, the bar (fill chasing the load, a floor on its speed once complete), a
  flash and READY, a few pixels in the backdrop, and ONE sound, the exit's.
- **It leaves in squares**: 9 rows of squares shrinking to their middles from the centre out. Each square is a
  `ClipsDescendants` window onto its own copy of the whole backdrop held in place, built hidden while loading, so the
  swap frame changes no more pixels than the drift. A 1 px texture cannot go in such a copy (window and copy round
  apart), so the loading backdrop has no streaks.
- **The content leaves by its own parts, never through a CanvasGroup made for the way out**: a group switched on mid
  screen draws nothing for its first frames (in game the title blinked out; rur drew it fine).
- **A curve for a moment that has not come reads no clock**: read the stamp first, return early on NEVER, then read
  `Now`, so bindings at rest are not reworked every frame.
- **Measure a swap, don't eyeball it**: film at 60 fps and count pixels changing between frames outside the content.
- **A component made from plain code builds every derive inside its own `vide.root`**: in game, a derive before the
  root threw "cannot use derive() outside a stable or reactive scope", yet rur drew it because a story runs inside UI
  Labs' vide scope. A story standing in for a script calls it from `task.defer`.
- **Big Montserrat caps stand wide apart**: MONSTERS at 132 px is pulled in 6 px a letter.

### The lobby's notice at the top (2026-12-16, rendered in rur, played in Studio)

`LobbyController/TopNotice` (`showNotice(kind, text)`; another controller's line through `LobbyController.ShowToast`). It was the last plain box
of the first UI (an edge, one centred line), and the user sent it back: "the notifications are not in our style".

- **A notice is a card like the match's announcements**: the glass `Panel` with its edge and glow in the kind's colour, the kind's rendered
  picture on a dark tile, one word in that colour (LOCKED, FRIENDS ONLY, TIME'S UP), the line under it in white at 27. The word says
  what happened, so the line never repeats it ("Locked: ..." went).
- It is cut to its words' measured width (`AutomaticSize` labels, read back), never to a guess a letter.
- Asked for again while it is up it stays and shakes its picture's head: a second press is answered, and nothing flickers.
- **It stands under the Gems counter's row, not only under Roblox's top bar** (2026-12-28; its brackets crossed the counter's): the bar
  keeps its 58 px on every screen while the row grows with it, so **whatever hangs from the top is placed off the lower of the two**:
  `panelTop.Reach` (screens), `LobbyController.TopReach` (the player list, which a tablet's row runs over to), `touchRailTop` (the
  touch rail), `Hud.TOP_ROW_BOTTOM` (the AFK panel, the shop's receipt), never a number copied from the counter's size.
  The notice also stands under the AFK panel (`AfkController.PanelBottom`), under the emotes' hand where it would cover it on a
  tablet, and in the counter's own place while that is away (`IsBare`: on a phone the party's panel starts right under the bar and
  was drawn over it). The admin banner stands under all of it (`screenTop.Follow`, in the lobby too). Moment `Notice` of
  `LobbyHud.story` with `Desk`, `Tablet`, `Phone`, `Bare` or `Afk`.
- `tools/uimatt/TopNotice.story.luau`, Moment `All` for every kind on one page.

### Announcements: one family (`UI/BurstCard`, 2026-12-23, played in both places)

The user, beside Survive a Million Monkeys' "ARMING KEY": ours was "a lot more underwhelming". Everything that tells of
something with a picture is now one card and one gesture: `HudController/Toast` (relics, the stall's upgrades and
abilities, weapon upgrades, the Web of Fortune), the squad's banner (`Announce`: nuke, heal, revive, joined; the event
banners that fly into the boss bar keep their own), the order card, the achievement's header, and the lobby's three
toasts (`ToastParts.Offer`, `TitleToastController/Toast`). Films: `Assets/ui/announce/preview`.

- **The picture is the only thing that slams.** It falls, lands squashed, pops, and the card shoots out from behind it
  white-hot and cools through its own colour (white fading alone over a dark face went grey). A header stamped on "takes
  protagonism from the actual icon, also it overlaps with it": it unrolls along the top edge after the pop
  (`BurstCard.Header`), beginning clear of the picture. Words slide in from the left as every title does. A title toast
  has no picture: the title itself is what falls.
- **The picture's motion is one curve and one float, each with no join** (the user: "pretty linear and the first time it
  goes up, it goes down in a snap"). The pop (`BurstCard.Pop`) is a critically damped spring let go with a kick: squash,
  peak and rest in one formula, 0.1 s up and half a second home. The float (`BurstCard.Hung`) is `1 - cos` from the strike,
  so it starts from a standstill under the pop's end; the old one was a sine faded in by a straight ramp, which climbed
  in a line and turned within a frame. Its tilt has a clock of its own.
- **The light a picture throws lies over the card's face, under its words** (the user, of the achievement's rays behind the
  panel: "is that good?"): behind it they only stick out round its edges. The face is dark for it (`Tint` 0.16): on a
  face in the light's own colour the rays are lost.
- **A slow float turns about a far point (`UI/Hang`), it is never written to Position**: the engine draws a Position in whole px (a
  rotated picture's too), so 8 px over a second and a half ticks; a rotation is drawn in fractions, and a frame 400 px
  away turning a hair carries the picture a quarter px at a time (measured in Studio, 2026-12-23; the picture itself
  has to be tilted a little, a level one snaps).
- **How much it throws is its rarity's** (`Power`): one ring always; chips, light and rays by rarity. An offer is
  Common's, whatever it offers.
- **A card is as wide as its words, to a maximum** (the user: "too much horizontal space that they don't take"): the
  widest of its header (`BurstCard.HeaderWidth`), its name (`TextFit.Width`), its sentence (`Sentence.Width`: one line,
  or two even ones) and its prizes (`PrizeParts.RowWidth`). `Sentence.Wrap` keeps a word from standing alone.
- **The maximum stays near what the card was before the family** (the user, of the title's at 580 where it had been 392:
  "it might be too much compared to before"): the lobby's right side 450 (a title) and 470 (an offer), a find's or a
  bought good's 600, an achievement's 620. A longer sentence takes another line and the card grows taller, never wider,
  and never under 22 px where a fourth line saves it. Measure every real title, relic and ability, not the story's few.
- **A sentence is measured as it is drawn** (`Sentence`'s `scale`: every UIScale over it): the engine draws words at
  `floor(TextSize x UIScale)` px and small letters do not shrink evenly, so one measured at 1080's px came out up to 7%
  wider and wrapped onto a line more than its box had: "2 IN STOCK" lay under the stall tip's fourth line at a 0.58
  window, and at a phone's 0.36 one description in eight did. `GetTextSize` at the floored px in the scaled room gave
  the engine's own line count for all 141 descriptions at 18 scales (Studio, 2026-12-23).
- **A sentence that is read is `UI/Sentence`**: near white, bold, its numbers in gold. Lavender at a medium weight was
  8.5:1 and thin where theirs is 17:1; ours is 16:1. Lavender stays for captions (the squad's column titles).
- **A tip's name stands on a plate in its rarity's colour** (`Relics.Tip`), its sentence on the dark under it; a prompt's
  key is a light cap on the dark plate, gold and sunk while held.
- **A picture fetched as it falls falls empty**: a friend's headshot is preloaded before the toast is due.
- **An AutomaticSize frame is not drawn while its middle is outside its clip**: a tag unrolled by one gives its halves
  fixed widths (`TagPair`'s `Width` and `KindWidth`), or its words come before their plate.
- **A lettered picture's size decides its baked outline** (`[LETTER-MISS]` in Studio's output names a missing one): pick
  a size that lands on a baked weight before asking for a new bake.

- **How an event went is one of them since 2026-12-23** (`HudController/EventCard`; what each kind says, throws and counts is
  `EventKinds`). Won: the loot spills out of the picture under the card's foot and is pulled up into its counts, never
  across the words; each total lands with a ring, chips and the card lit once more. Lost: a small grey or red card with no
  light. The opening banner (`Announce`) and the panels that stay up during an event are read while fighting: calm.
- **A card that waits hidden is built with `Kept.Later`** (`Kept.Mount` for a lobby toast): the HUD's cost 13.6 ms and 1,300
  objects at the join on a PC, 0.3 ms since. Always the same `Power` or `IsQuiet` is given as a value, not a function:
  `BurstCard` then makes only the chips it can throw.
- **The party's invite is one of them since 2026-12-23** (`Party/Invitation`, on `ToastParts`' `Portrait`, `Button`,
  `TimeBar` and `Screen`): the inviter falls onto the card and stands out of their frame; an invite waits at most 1 s for
  their face. A wrapped text that is not a `Sentence` is measured with `Utils/drawnHeight` (the classes screen's).

### A screen whose only button is the way on says what is behind it (2026-12-29, rendered in rur, played on the A13)

The tutorial's results (`LobbyEnteringController/Gift`; story `LobbyEntering`, Moments `Gift` and `Open` with `Gift`, `TakeAt`, `IsAuto`;
films in `Assets/ui/lobby_tutorial/preview/gift_*.mp4`):

- **The prize over the button, the button its verb**: the gun on a `BurstCard` (FREE WEAPON across its edge), GET IT under it.
- **One slam**: the gun; the button only fades in after it.
- **A press strikes the card again** (`StrikeAt` moved to the press: flash, ring, chips, pop) and the screen goes 0.22 s later, so
  the press is seen to have done it. By the hand or by itself, it is the same press.
- **The one press that matters is lit in the dark once** (`Spotlight.Focus`'s `dark` 0.1): after what it gives has been seen
  and the counts have landed, never over them; about 1.5 s, the arrow between its words and it (`Clear`), nothing blocked.
- **A button about to press itself fills with light from its left**, a bright front on it, faint enough (0.2) that it never
  reads as switched off; at the press the whole face is struck white.
- **A picture that slams waits for its picture** (`HeldPictures`): on the phone the card came down empty.

### A surprise offer: the invite gift toast (2026-11-26; its card since 2026-12-23: "Announcements: one family")

`InviteGiftController` (init, `Toast`) offers 5,000 Gems once a lobby visit for a friend's first join by its invite
(`InvitesService`, `Invites.Gift`), after SAMM's "Invite @Name to play!". The payout is the shop's receipt.

- **Something the player did not ask for never covers the screen** ("it should be just a prompt on the right"): an
  unasked offer is a toast on the right in the party invite card's language, sliding in from the edge and waiting
  while any screen, pad, invite or loading screen is up (`SetBlocked`). The receipt is for what the player is
  owed.
- **It is shown once: covered by a screen while it is up, it is lost for the visit** (the user, 2026-12-26). It used to
  come back with its 8 s started over, so a player going through the menus met it at every one they shut, 7 times in
  42 s. The free trial's follows the same rule; a title's or an emote's comes back only if it had not landed yet.
- **The reference's size, measured, not the sibling's**: SAMM's prompt is 392 x 97, right edge 38 px in on 1080; ours
  was 392 x 112 there until 2026-12-23, and is now 150 tall and as wide as its row (380 to 470), the friend's head and
  shoulders breaking out of a low frame with a green online dot, the X inside the top right corner ("the 'x' should be inside the ui").
- **An offer that is not always there gets taken**: it goes after 8 s (`Toast.LAPSE_SECONDS`), its time draining along
  its bottom (gold, warming to pink over the last 3 s). Running out is not a turn-down: the server is not told.
- **A toast's buttons wear no brackets, and its time drains along the card's own foot** (the user, 2026-12-14): the
  bar runs inside the card's edge from side to side, its ends rounded as the face's corners, so it never reads as a
  line joining the card's corner brackets, and a button's brackets never lie on the words over it. Its header
  (SURPRISE GIFT, NEW TITLE and +N MORE) unrolls on the top edge (`BurstCard.Header`).
- **A `UITextSizeConstraint`'s sizes are screen px, after every UIScale**: the line's `MinTextSize` 16 under a phone's
  0.33 page drew it three times its 20 px box, cut off and over INVITE. A line that shrinks to fit is `TextScaled` in
  a box its height, with no constraint of its own.
- **An X is the one already in the UI** (`HudController/Squad`'s `closeButton`: pink slab, two thin bars turning a
  quarter under the hand). Look in the tree and its history before drawing a control that exists.
- **Name one friend** (`ExperienceInviteOptions.InviteUser`): online now (`Player:GetFriendsOnline`) before the rest
  (`Players:GetFriendsAsync`), never one in this server or who has played (`GetFriendsWhoPlayedAsync`), since only a
  first join pays. Each call is guarded; with none, "Invite a friend" with the gift's picture.
- **Anchor what animates at its middle.**
- **Its strike is its picture's**: `UI.InviteGift` `Stamp` sounds as the head lands (`Toast.STAMP_SECONDS`), and the
  Gems slide in quietly after it. INVITE and X play only the universal
  button sounds.

### A free trial told: the trial toast (2026-12-20, rendered in rur, seen in a Studio playtest)

`TrialsController/Toast`: the STYLE PASS trial was only met by opening its card. It is the gift toast's sibling, the
same card, place, motion, X and draining bar, so the right of the lobby has one kind of unasked offer: FREE TRIAL
on top, the offer's picture breaking out where the friend's head stands, "Try STYLE PASS for free!", TRY and the
stopwatch with 24 HOURS where the Gems are. One at a
time on the right: it waits for the gift, a party's invite and a title won, never the other way. TRY opens the card
with its question over it as the card's buttons deal in, so the press leads straight to TRY IT, with the price
behind it for CANCEL.
- **Every toast on the right is built from `UI/ToastParts`** (the gift's, a title won's, a free trial's): the
  slide, landing flash and ring, the X, the draining bar, the green button (its arrow lettered as its word) and the
  holder off the right edge; an offer whole is `ToastParts.Offer`. A toast owns only what is its own (a head, a title,
  what it pays).

### Titles: words worn over the name (2026-12-13, rendered in rur, not playtested)

The titles (Architecture.md, The lobby, Titles) after Survive a Million Monkeys' list. The words are the player's own
flair, so they may be loud (a face of their own, ramps, glow, particles); the chrome round them stays his.

- **One renderer for every place a title is drawn** (`UI/TitleText`): head tag, locker rows and the title over the
  stage avatar's head, toast. A rarity says how much the words do: COMMON one flat colour, UNCOMMON a ramp that stands,
  RARE a glow, EPIC a ramp that travels and a light through the letters, LEGENDARY a breathing glow and something in
  the air, MYTHIC every letter its own (bobbing or stuttering). No two titles share a face and a ramp.
- **A text glow is stacked strokes** (three, widest and faintest outside, the inner one toward white), each on a copy
  whose text is clear: a stroke draws whatever its text's transparency (rur's text.md, measured on Studio). One wide
  stroke read as a hard halo, a sticker's edge. UIShadow's Text mode is not on everywhere.
- **A travelling ramp is a ColorSequence rebuilt each step** from the look's colours sampled round a loop (9 keys),
  never a UIGradient's Offset slid past its ends (it clamps to the end colours).
- **Blackletter is unreadable in capitals** (GrenzeGotisch's NECROMANCER read as noise): those looks are written in
  title case. Judge every new face at its smallest size (the row's 30 px, the head tag's 40 drawn far off).
- **A title moves only on a clock its owner writes while it is seen**: the head tag while near and drawn, the locker's
  rows only while in the window, nothing on the Low tier; a clock that stands draws it still, so a story sets the
  look at any moment.
- **Long titles shrink to their box** (`TitleText.Width`, measured once a title and size), never wrap or clip.
- **A list row whose Card colour is a source is drawn live** (`Components.Card` bakes only fixed fields): the rows keep
  their rarity's colour fixed and say LOCKED by padlock and a dimmed title, so they are baked.
- **The locker's TITLES has no WEAR foot and no preview card** (the user, 2026-12-13): a row pressed wears its title,
  the title worn shows over the avatar's head on the stage (never one not owned, not even to look at), and the rows rise a quarter of a card's rise under the hand (a
  card's took a row four cards wide out of the window). Its rows grow in as every list does, a wave from the first row
  in the window, so a filter changed far down never shows rows waiting shrunk.
- **A title's size is its rarity's, never its font's or its length's** (`TitleText.DrawnSize`): every title's letters are
  drawn one height for its rarity (Common 0.82 to Mythic 1.2 of an Epic's), and a long one shrinks to a width cap, both
  from its measured ink (`UI/TitleInk`, generated by `tools/uimatt/title_ink.py` off `TitleInk.story.luau`: run it after
  adding a title or changing one's font or words). QUARTERMASTER (a long, wide Epic) read bigger than Warlord (a short
  blackletter Legendary) when each was drawn at the caller's size (2026-12-13).
- **A title is drawn the same everywhere, the shop's chips too** (`ShopController/Parts.TitlePair`: the title on an ink
  plate in its rarity's edge, then TITLE quiet), never its name in plain words.
- **The hardest achievements' titles wear their medal** (`TLook.Crest`, `Medal.Crest`, before the word and counted in
  `TitleText.Width`; `IsBare` where the medal stands beside it already), so a head tag shows what was done, and each has an
  effect no other title has: KING OF HELL burns (`Flames`: squares born behind the letters), IMPOSSIBLE tears (`Glitch`:
  slices thrown sideways, its two ghosts showing at rest), FLAWLESS has cut stones going round it, behind and before
  (`Orbit`), 100% tosses chips of every rarity's colour (`Confetti`), LONE WOLF stands in snow, NOT A SCRATCH gleams twice as
  often (`ShineEvery`). What comes out from behind the letters is drawn under them (`IsBehind`): over them, the flames
  hid the word.
- **A sparkle is the Gems counter's twinkle** (`UI/Twinkle`: a white cross whose arms taper at both ends and thin as
  they shorten), never a sparkle of a title's own.
- **Nothing a title draws ends in one frame**: every particle fades in and out with no speed at either end, and stays
  within `TitleText.REACH` (0.4 of the text size) of the word's box, so a holder leaving that room never cuts one off;
  a title that stops moving (a head tag the camera leaves, `IsAnimated` false) fades its light and particles out over
  `LIVE_FADE` on the UI's clock. Warlord's embers vanished in a frame at 40 studs before this (2026-12-13).
- **A card laid out for N chips does not take N + 1** (the Shark Launcher's three end level with its price): the title
  went on its tag row instead.
- Stories: `tools/uimatt/Titles.story.luau` (every title, All / Big / Still / Stop), `TitlesLocker` (the locker's section
  alone, the head's title left of it; the classes screen's story waits offline in OUTFITS' requires), `TitleToast`, `HeadTag` (Title, TitleOff).
  Renders in `Assets/ui/titles/preview/`.

### The admin panel: who, what, how much (2026-12-16, rendered in rur, played in both places)

`GlobalClient/UI/AdminUI` (Players, Cards, Profile, Details, Options, Flights), story `tools/uimatt/Admin.story.luau`, previews
`Assets/ui/admin/preview`. For somebody who does not want to learn commands:

- **It reads left to right as the sentence it does**: who, what, how much, the button. Every card is a whole thing to do
  (an item with its verb), so there is no second list to open.
- **The button says what it will do** ("GIVE 1,000") with who for over it, and says why when it cannot ("PICK A PLAYER"),
  in grey. A refused press shakes it.
- **A dangerous press asks in place**: the same button turns to SURE? PRESS AGAIN with the wait draining along its foot (3 s;
  a second press under 0.35 s is a double click and does nothing). No modal.
- **The payoff is the thing flying into the player's row** (5j), on the server's answer, never before it: the picture dips
  while it asks, lets go, the pieces land a whole tone apart, the row flashes and throws up what it got, and quick presses
  add up on that tag.
- **One line carries who it is for and then the server's answer**; the one going is gone before the one coming shows.
- **One switch turns the whole catalogue round** (GIVE / TAKE, over the cards): a second set of cards for taking would double
  every list. Taking, the button is red, the pieces fly out of the row and home into the picture, which gulps each, the
  notes going down; the row flashes red. It is back on GIVE whenever the panel shuts.
- **What somebody has is on the cards that give it** (a tag: 19.2K, LV 6, 3/10, OWNED), so there is no separate list to
  compare with; the strip over the PLAYER tab is the sum, each tile a way to its list. With TAKE on, what they have none of
  stands back.
- **As many pieces fly as were given, five at most**: one potion threw eight pictures and read as eight potions (the user).
- What an action needs besides a number (a rarity, how long, a reason) comes up in its own box over the number's, and the
  picture makes room: the least a picture is left is 96 px.
- **The banner for admin abuse** (`UI/AbuseBanner`, story `AbuseBanner`): the admin's head, what it is, who did it, and the
  picture breaking out of the plate. It opens sideways from its middle, so it never drops over what is being read.
- A story's `SWAPS` run as it mounts: a picture that changes later needs its `Image` followed too.
- On the top bar a screen's dim (the settings', this one's) lies over the icons: a press on one shuts the screen first.

### Lines spoken: the radio in the letterbox (2026-12-17, rendered in rur, played in the Game place)

Every line in the game (the station intro, the pods' arrival and extraction, the tutorial) is `DialogueController.Goober`
or `.Say`, drawn by
`GlobalClient/UI/Radio` (shared with the Lobby since 2026-12-21) **in the scene's bottom bar, never in a box**: lines are only said under a letterbox, so a
scene hands its bar over first (`Begin(barShare)`, as it does to `CutsceneController`) and lets go as it ends
(`End()`, `End(true)` on a skip's cut to black). Ported from Last Wave's dialogue card, its letters
(`GlobalClient/UI/TypedLine`) in our fonts and ink.

- **The pieces, left to right, centred as one**: a voice meter (four bars kicked by each letter typed, flat once the
  line is whole), the speaker's name in their colour, a thin rule, the words. Laid out in screen px from the frame's
  size (no UIScale), so every bar and rule is a whole pixel. The column keeps `SIDE` clear at the right for HOLD TO SKIP.
- **Nothing of a line leaves the bar** (the user's, 2026-12-21: "the little heads should not go out of the black bars,
  just like the text"). A letterbox with lines takes its height from `Client/Utils/sceneBar.Share(share)`, never its own
  constant: the share it asks for, or what the face (whole px, so 48 px on a phone) or two rows need with their margins,
  0.142 of the user's phone. Words are 40 px at 1080 (30 read as a caption to the face); a longer language that would
  take a third row is drawn smaller (Japanese and Chinese wrap between letters, `TypedLine`'s `canBreak`), and fitted again once its
  letters are measured. In a bar GOOBER's sign stands beside its head (`SetSignBeside`), over the HUD over
  its corner. The line is clipped to the bar as drawn, and rides with a bar that slides.
- **A line comes in**: a trace in the speaker's colour drawn out along the bar's **top edge** (first drawn through the
  words' middle, it read as a strikethrough), the name slamming in white and cooling to its colour; each letter slams
  from 1.45x, rises the last of the way and cools from the speaker's colour to white. A `<font color>` word is lit and
  bobs. Held, it falls out letter by letter; a new line makes the old one fall first.
- **A voice cut off** (`Cut`, the station's lines ending in `--`): the letters jitter, flicker to static and drop out
  while the meter flatlines.
- **Paced for voiced lines**: 0.018 s a letter, short holds at marks, so a station line reaches its `--` before its cut.
- Every letter and the name hold their own `UITextSizeConstraint` (written with the size), so `TextSizeController`
  leaves them alone while they slam.
- **GOOBER says every line the game says** (the user's, 2026-12-18: no RADIO, no PILOT): `DialogueController.Goober(text,
  mood, hold)` draws GOOBER's face (`UI/Radio/Goober`, `GlobalClient/UI/GooberFace` with `IsPortrait`) where the
  meter was, 32 x 24 face pixels at 4 px each (whole px, never under 2), slamming in with the name and shrinking as the
  line fades. The radio drives it through `Radio.TPortrait`: a line after silence boots the screen on in its mood, the
  mouth talks at the voice's pace, a cut voice glitches it and the last line out switches it off. `Say(text, speaker,
  colour)` is left for a voice with no face (Bravo's troopers on the radio, the meter jumping).
- Story: `tools/uimatt/Dialogue.story.luau` (its header lists the moments; Longest, German,
  Russian and Japanese are the ones that can outgrow a bar); films in `Assets/ui/dialogue/preview/`.

### The trip home: EXTRACTED (2026-12-20, rendered in rur, seen in a Game place playtest)

`Game/Client/Utils/extractedPanel` is the panel a run's extraction ends on (PodController, over the lift-off's black)
and the tutorial's results (TutorialController/Screens, over the escape's black): one panel in the results screen's
look, so the two read as siblings of SQUAD WIPED. Its buttons, card brackets and light are the results' own
(`Utils/resultParts`, which Results draws with too). Story: `tools/uimatt/ExtractCard.story.luau` (Extracted,
NoMission, Voted, Tutorial), filmed by `Assets/ui/extracted/render.sh` (`PHONE=1` at the phone's density, `TO=<s>` for
longer); the old card's film is kept in `Assets/ui/extracted/preview/before`.

- **A trip home is not the end of farming** (the user's, round 2): the run's panel holds PLAY AGAIN and LOBBY under the
  results' countdown (`PodCore.EXTRACTED_SECONDS`, 20 s). The whole squad home: MatchService holds the run as under the
  wipe's results (State Ended, `isHomeward`: nothing to buy, no revive) and all of it voting starts the run over in
  place. Some of the squad home while the rest fights on: that lot votes on its own (`homewardLots`) and goes together
  to a fresh run of this one's map, difficulty and mission on a reserved server (`launchRun`, as a pad sends a party).
  The countdown out: who voted goes on to a fresh run, the rest to the lobby. The client hears it on the results'
  events with no results up (`MatchController.Homeward`).
- **The countdown is RETURNING IN and a badge whose seconds drop in**, the results' gesture, ticking higher over the
  last five; no bar (the user did not like the flat bar).
- **Stats are the details panels' stats** (`StatParts.Meter` over a line, counting in turn, the picture punching as it
  lands), never ink plates edged in colour (sent back).
- **Every picture beside words is lettered with them** (`Lettered.Picture`): the pod, the plates' gems and flag, the
  stats, Bravo's faces, the shard, the mission's trooper. Bravo's two are pictures of the mission's render
  (`bravo_head`, `bravo_bust`, cut from `Assets/ui/missionmap/art/bravo.png`).
- **Each source of Gems is a plate that pays in turn** (RUN GEMS, the bonus, the mission), each its own
  `GemPayout`, thrown at `PAY_REACH` of the lobby's reach so no Gem leaves the panel; the count and TOTAL climb only on
  landings, the gem swells on a smoothed pressure and the last landing strikes it (a white flash of `GemWhite`, one
  echo of its shape, a sheen across the card, a Legendary reward); PLAY AGAIN then catches the light now and then.
- **The HUD stays away while it is up** (`UiFade` hidden until `hideCard`): the crosshair's ScreenGui is over
  everything and once showed over the black. The mouse is freed for the buttons; a pad lands on PLAY AGAIN.
- **Home with the mission not done** (2026-12-20: a rest comes after every boss, the mission done or not): the mission's
  plate says MISSION NOT DONE by the warning sign, in gold, dimmed at +0 as an empty plate is (Moment `MissionLeft`).
  Before it, the tip over the pod's EXTRACT says so: its line adds "The mission isn't done: its 100 Gems stay behind"
  and a row under it letters MISSION NOT DONE beside the warning sign (`nearTip.TInfo.Warning`, drawn by the HUD's relic
  tip: `Relics.Tip`, its row eased in and out, its words faded ahead of the row closing). Story:
  `tools/uimatt/PodTip.story.luau` (Early, Solo, Done, Finish, Stay); renders in `Assets/ui/podtip/preview/`.
- **What dying costs once the mission is done** (2026-12-21, rendered in rur, not playtested): KEEP GOING's tip adds "Die
  and you lose the mission's 100 Gems" (Moment `Stay`), and SQUAD WIPED's Gems card says MISSION PRIZE LOST 100 GEMS by the
  warning sign, level with GEMS EARNED, fading in once the count is up (`Results`' `missionLost`, Moment `MissionLost`).
  The amount carries no minus: "-100" right over TOTAL read as taken from the player's Gems.
- **The tutorial's says what comes next**: the sample is in the lab, ANALYZING (its scan running down the shard)
  "A WAY TO BREAK THE CRYSTALS", and the next mission's card (`TutorialCore.NEXT_MISSION`, the first PLAY's own
  title, accent and count, with the meteor's crystal) says THE FIRST STEP TO BRAVO. ALIVE is `UI/Stamp` at 0.84, its word at 20 px.

### The roll for armor (`Utils/armorRoll`, `UI/PieceCard`, 2026-12-21, rendered in rur, its values read in a Game playtest)

- **The mission map says it among the PRIZES**: a card a piece (`PieceCard`: its picture, its 5% on the rarity's band, a green
  tick once owned), and the piece under the hand says its name where MISSION BONUS stands. The well grew 56 -> 96 px; the room came
  out of CREATE (112 -> 84) and the size row (108 -> 100).
- **A prize that is not the whole pay says so** (a player, 2026-12-26: "a mission gives 100 gems and the first class costs 4,000,
  that's 40 missions"; it is about 12 runs, the waves and the boss paying 194 of a run's 333): the map's PRIZES became MISSION BONUS
  over a strip along the well's foot, WAVES AND BOSSES PAY TOO (`Party/Page`'s `runPay`), and the waiting party's card says MISSION
  BONUS. As a bare white sentence under the numbers it "looks cheap": a line beside lettered prizes stands on a strip of its own,
  lit in its prize's colour, lettered, with its picture. The well is 112 px, the room out of the hero (258 -> 247).
  The strip and its lit edge fade out before the first piece of armor: a line running in behind a card reads as a mistake (the
  user's; `Components.Hairline`'s `fade`).
- **A mission's story is measured as it is drawn** (`Party/Page`'s `storySize`, `Utils/drawnHeight` at the page's scale): fitted at
  1080's px it took a fourth line on a phone and lost its last words (101 of 116 letters drawn at 0.5 and under; all of them now).
- **EXTRACTED plays it on a strip over its buttons**, after the Gems' strike, while there is a piece left to win. A light runs
  along the four, the same first pass whatever comes of it. **A miss is only that pass** (0.7 s, no word, no thump): four in
  five are misses. **A win is the light coming round again**, slower at each card, stopping with the brackets shut: the card
  shakes and whitens, the piece bursts out over the darkened panel, is struck white, named with what it adds, and flies home
  to its tick. The fourth runs a light along all of them and says COMPLETE.
- A light that hops keeps a share of itself until the next hop (`Timing.REST`): faded out in a fixed 0.3 s it left the strip
  dark between the slow last steps, and read as over.
- Moments: `ArmorWon`, `ArmorLast`, `Extracted` (a miss) in `ExtractCard.story.luau`; in a match, `mission armor`.

### Something won: one reveal (`UI/Reveal`, 2026-12-21, rendered in rur)

The user liked EXTRACTED's reveal and asked for it wherever something is got; a boss's drop, a small NEW EQUIPMENT card
beside the bar's own roll, was "pretty underwhelming" next to it. The reveal is a shared part now: **out of the card it was
won on, struck white with rays, rings, chips and a flash of its colour, named with what it does, then into where it is
kept**. The rarity sets how much (`POWER`: chips, rings, rays, seconds). A caller gives the two ends, the middle and the dark.

- **In a match** (`EquipmentDropController/DropReveal`) it leaves its own card on the boss bar 0.6 s after WON strikes it
  (`BossBar.CardAt`), stands between the bar and the crosshair, shades only what is behind it (the squad may still be
  shooting) and flies into the player's body. `EquipmentCore.DROP_SHOW_SECONDS` must stay longer than the longest one (4.3 s,
  a Mythic): the upgrade pod waits by it.
- **In the lobby** (`Lobby/Client/Utils/weaponReveal`, on the user's yes, 2026-12-21): day 7's weapon and the free rewards'
  SCAR, over the darkened screen, and **back into the card they came out of: that landing is what claims it** (day 7's card
  stays wound until then, `ClaimedAt` being the moment it is home; the stamp, the spin and the Gems follow). Its picture is
  off the card while it is out (`IsGunOut`). A weapon owned already pays Gems and is not revealed.
- **What is not on yet waits for EQUIP or AWESOME!** (the user, 2026-12-31; `RevealScreen`'s `Choice`, played in Studio with the mouse, Enter
  and a pad): a day's weapon, piece or ride hangs in the middle over the receipt's own two buttons (`UI/PrizeButtons`, shared with
  `ShopController/Receipt`) and the line that says where it is changed; it goes home once one is pressed, and **every moment of the claim is set
  as it lands** (`DailyRewardsController`'s `letGo`: the stamp, the Gems, the week's turn, on to SPIN), never at the claim. Enter, B and a press
  beside the buttons are AWESOME!. The screen shut meanwhile sends it home. In GOOBER's lesson, whose shield takes every press, it has no buttons
  and goes back by itself. The free rewards' SCAR is put on as it is given, so it says EQUIPPED. **A window over a screen with tabs gives
  `GamepadController.Screen` a `Prev` and `Next` of its own**, even ones that do nothing: LB / RB otherwise reach the screen under it, which takes
  the selection back to its cards.
- **`UI/RevealScreen.Play`** is any reveal over the whole screen: its ScreenGui, clock and sounds; a caller hands it the
  layout, the words and the two places read off the screen. A story sets its `Host`. An AbsolutePosition counts from under
  Roblox's top bar: a point projected from the world has the GUI inset taken off first.
- **Not for what comes often or has a stage of its own**: relics, Gems, achievements, the shop's receipts, the market.
- **A picture on a card is fitted by what is drawn, never by its box** (`PieceCard.DRAWN`): sized up by the box, the vest and
  the pack stood on the band and out of the edge, and the user asked whether it was meant.
- A piece needs its white twin (`rendered/build.py`'s `WHITE_ARMOR`, `WHITE_PIECES`), or it is never struck white, and `Reveal.Warm`
  ahead of the moment (as the boss comes, as the panel opens): drawn nowhere else, the first one was still being fetched.
- Moments: `EquipmentDrop.story.luau` (a control a boss piece), `DailyRewards` (Prize), `FreeRewards` (Grand).

### WELCOME BACK: GOOBER hands over a gift (2026-12-22, rendered in rur, not playtested)

`ComebackController` (`Screen`, `Goober`, `Streak`, `Gift`, `Goal`; every moment in `Timing`), story `Comeback`, films and
sheets by `Assets/ui/welcome_back/render.py`.

- **A piece pushed aside as it swells reads as anchored in its far corner.** GOOBER was anchored at his middle, but swelled 6%
  while he was moved 22 px left, so his right edge stood nearly still ("it seems that it has its anchor point on the bottom
  right"); `anchors.py` cannot see that. A growth, a turn and a move are three gestures, never one on another.
  **`python3 tools/uimatt/middles.py <Story> <Moment>` plays the story and measures every middle that moves as its piece
  changes size**: only what flies should be on its list.
- **A gun on a card goes in the standard box** (`GunPicture.Gun` with `FIT`, `FIT_LEAN`, `Even`): sized by its length alone, the
  Revolver's grip hung out of the panel. `render.py guns` draws every weapon on the card and measures its outline.
- **Words for a wide bubble are set as large as the widest line fits**, both lines centred, between 28 and 62 px, and a line
  said stays up: one taken away on a fixed time was gone 0.04 s after its last letter.
- One button does it all (B and Escape the same); a press while it is coming in lands it all at once.

### A story's spotlight: a button taught in its own place (2026-12-18, played in the Game place)

The user, after SAMM's and Ballarc's tutorials: "it presents the buttons where they are, not in a rare position that
you never will have them, and unlocks them one by one". `GlobalClient/UI/Spotlight` (ported from Ballarc's) dims the
screen round one target in one Frame wearing a 6000 px UIStroke in the dim's night blue, so the target stays pressable
through the hole; it irises down onto the target and back out on a spring (UiClock-stepped), glides from one target to
the next, rings the hole in the speaker's colour (breathing with it), writes the call beside it and runs squares from
GOOBER's face to it while GOOBER speaks.

**The call is the real key, big, then what it does** (the user's, 2026-12-21, of "OR ANY SHOULDER BUTTON": "I don't even
know what that means"; the badge on the card "may be too little"): `Components.KeyBadge` on the sources the card's own
badge reads, TAP on the same cap on a touch screen, and the whole call takes a press. It stands beside the target on the
side with room, never under it: under a card at the screen's edge it lay across the squares. They leave the speaker's face
by its top, rise clear of its line and lead to the key (straight off its side they struck through its name). **A marching
line melts into what it leads to** (`DOT_OUT`, its last 66 px, or 40% of a short line, which was never solid otherwise): the last square hidden whole left a hole until the next
came up, and the tip blinked 4 times a second (the user's, 2026-12-21). The
key never dips by itself (that reads as a press nobody made); its light breathes, and it goes down for a hand. Traps:
**a badge given a second `Visible` in its props has two writers**, and whichever source changes last wins (the keyboard
cap came back behind the pad's glyph: `KeyBadge` now drops its key on a pad). **Nothing in the call sizes itself**
(2026-12-22, the user's: the key "too disconnected from the text and the text from the ability square"): a frame that
sizes itself round a child as wide as itself comes out too wide under a `UIScale` above 1 (572 px round 413 px of letters
after the landing), so a hole opened on both sides of the word. `Lettered.Words` held such children (fixed: "lettered
words across the game") and so did the call, whose press covers the whole row: its size is worked out from
`TextFit.Width`. rur does not show it: read the boxes in a playtest. Pictures: `Assets/ui/tutorial_prompt/render.sh`.

`hudLocks` hides every button a story has not taught yet (the pieces read `Shown(name)`, required by one path).

**In the lobby** (2026-12-21, played in a Lobby playtest on a desk screen and the simulated Galaxy A16;
`LobbyTutorialController`):

- **The dim does not stop a press.** Survive a Million Monkeys' does not either: a tap on its dimmed EXIT threw the player
  out of the step. `Shield` puts four catchers round the lit button, and `Utils/lobbyGuide.Guard` holds every screen's
  actions to the one press asked for, so a pad's keys are held too.
- **A button for the mouse wears no key**: the words stand alone (a CLICK cap was taken off, the user's, 2026-12-21: the ring says
  it), a touch screen says TAP and a pad draws its button. One along the screen's foot wears its
  call over it (`IsAbove`), GOOBER's line over that: the line's place is worked out from the slabs, the call at its loudest
  and what a phone keeps clear at the bottom, or the call jumps over the line.
- **A line kept to a part of the screen** is `Radio.SetBar`'s `room` (its middle and the most it takes across): between a page's
  two panels, where EXIT and the skins make way for it. GOOBER's sign then stands beside its head.
- **A price given away is struck out in front of the player** (`UI/PriceStrike`): a line across it, a breath, FREE slammed over
  it. Whoever pays is seen paying: the Gems fly out of GOOBER's face (`lobbyGuide.SetPayer`), bigger than a purchase's.
- **What it was worth is said big** (`LobbyTutorialController/Payoff`): the page alone never says it, as an upgraded ability goes
  straight on to its next level's stats. The one number it changes counts up from what they had, its gain stamped after.
- A button is looked up by what is drawn, never with `GamepadController.FirstIn`: a page takes the selection off its buttons
  that have a pad key, and the finder skips them.

### The view button: first person on a touch screen (2026-12-20, rendered in rur, the swap seen in a Game place playtest)

`HudController/ViewButton`, between the wave plate and SKIP WAVE, on a touch screen only (a mouse has its wheel, a pad
its R3). It calls `CameraController.ToggleFirstPerson` (into first person, back out to the distance it went in from) and
shows the view the camera is in, an eye or a figure from behind (`EIcons.ViewFirst` / `ViewThird`, white plastic),
crossfading when the view changes however it changed (`state.ViewSwappedAt`). Its face is AUTO-SKIP's, field for field,
so one baked picture serves both; the face is 74 px, level with SKIP WAVE, and the press lands on 120 px round it (a
phone draws 1080 px as 394 points, and a finger wants 44). Its middle is halfway between the widest plate's edge and
SKIP WAVE, following the skip block's step for the top bar; with less than 120 px between them (a 4:3 tablet) it is not
drawn. The Hud story's `FirstPerson` control shows the eye. Previews: `Assets/ui/phone/preview/viewbutton/`.

### The emote wheel (`UI/EmoteWheel`, `EmotesController/Wheel`, 2026-12-24, rendered in rur, its hand checked headless)

`UI/EmoteWheel` draws it from a state and a clock (`Build` the wheel alone, `Screen` all of it over a HUD); `EmotesController/Wheel`
is its hand (key, mouse, stick, finger); `UI/EmoteButton` the touch screens' button, stood by each place's HUD.

- **Its faces are painted a slice at a time, never one mask turned by the engine** (`Assets/ui/emotes/art.py`, `EmoteWheelArt`, 4 to 8 slices): the
  light comes from above on every slice, and a slice is four pictures and no gradient. A wheel loads its own count's sheets alone
  (the locker's always the eight). The
  script also works out where each slice's picture and two lines of words fit; an empty slot is the same face darkened by `ImageColor3`. **An emote not got never stands on it**
  (`EmotesCore.LayoutOf`; the user, 2026-12-26): its slot is empty.
- **The match goes on under it**: `CameraController.SetPointing` holds the view and the gun and hides the crosshair while the body walks,
  `BlurController.SetSoft` is the light blur for what does not cover the world, and `UiFade.Middle` takes the Gold, the hotbar's row and the
  boss's shares and drops aside. A new piece in the screen's lower middle reads it too.
- **The mouse is read as moves from the middle, clamped** (110 px at 1080), so the way back is as short from a wide throw; a free cursor is
  held where it stands meanwhile. A slot already picked is kept 5 degrees past its edge.
- **A key two actions share** acts for the other one as a tap of it is let go: ask `EmotesController.Wheel.Acts(isDown, input)`, which answers at once
  for a key of its own. `tools/lune/emotewheel.luau` plays every press.
- A lucky dap's card is `Announce`'s `DapSuper` / `DapMega`, the lobby's a line at the top (`LobbyController/Emotes`), both on the blast
  (`Utils/luckyDap`).

### Superseded here

- The pixel kit: pixel-snapped Slabs, the bezel, Silkscreen, stepped glows, row sheens, blinking square particles, gold
  edges on hover. Those are Last Wave's look.
- Two rings or an echo thrown 70 ms behind the first: one ring.
- `pixelMotion`, `UiSpring` and the `GlobalShared.Utils.Vide` wrapper named below are Ballarc's; this repo uses vide
  directly (`Packages.vide`), `UiClock` and the `Motion` curves.

## Start here for Last Wave (updated 2026-11-05)

Everything from here to the end of this file is Last Wave's (Ballarc's) UI history, cut to what transfers: engine
facts, motion and juice method, measured numbers, and the user's taste rules that are not about pixel art. Its look
(the pixel Slab kit, the cut face, Silkscreen, bezels) is not this game's. Module paths named in these sections
(`facet`, `pixelSlab`, `SkillTreeUI`, `src/Survivors/...`, `src/FeedTheCore/...`) are in `../Ballarc`, if anywhere.

### Decisions to carry into the next session

- Keep this file for UI quirks, fixes, rejected approaches, style and reusable lessons; feature plans go elsewhere.
- Preserve the user's selected look and tuned values. Apply the specific correction asked for; do not reopen approved
  choices or restyle the whole HUD. Read a file right before a targeted edit: another session may have changed it.
- Make meaningful events satisfying: anticipation, an immediate response, a readable payoff and a clean settle.
  Frequent events get bounded light / position / pitch feedback; never every event as loud as a completion. Success,
  cancellation and ordinary hiding are distinct states.
- For a substantial redesign, make a story with the real drawing component, synchronized Before / After states and
  selectable variants where a taste choice is open, defaulted to the state being judged. An experiment is not the
  selected design because it compiles.
- Legibility and input first: label ambiguous numbers, reserve room for hover growth, test small screens and long
  content. Touch selects without hover; pad selection uses the component's own highlight. Move focus before
  destroying its old target.
- Keep drawing components fed by their owning wrapper, so stories mount them without live gameplay. A reward sound or
  celebration follows confirmed success, never an optimistic click.
- Objective reminders stop when their objective is complete, even for players who never contributed.
- Reward expiry grants an offered reward; image availability never gates a feature; cosmetic loads have deadlines.
- Client UI bookkeeping is plain Lua state, never Attributes or CollectionService tags.
- Cache drawn state, skip unchanged writes, let settled or hidden effects sleep; recheck every input to a draw gate
  and include the final frame that hides an ended effect. Pool recurring particles and counter sounds. Counting
  assignments is not a measured frame-time gain.
- Report source checks, offline simulation, Studio probes, visual review, listening and profiling as separate
  evidence.

## 1. The idea, in one paragraph

Last Wave's "cut face" panel style (`facet`). Its lessons that carry over: **nothing is outlined in black** (an ink
outline round a lit surface reads heavy and muddy: when something looks wrong and you cannot say why, check whether
it is outlined; a link drawn as a bar inside a near-black stroke became a thin filament with no stroke), and **a
`UIShadow` feathers a box whatever it hangs on** (section 3), so light that has to follow a shape comes from art drawn
in that shape.

### The three rules

Last Wave's: corners cut, never rounded; the outline is light in the surface's own hue, never ink; depth is a shade,
never a black lip. Only "never ink" carries over; this game's corners are rounded (the gloss look).

## 2. `facet`: the component

Last Wave's nine-sliced cut-face panel (a Plane and an Edge ImageLabel). Not used here; this game's panels are
`Components.Panel` / `Card` / `Slab`. One lesson: **a property that a static caller passes as a table and a bench
passes as a source** lets a bench redraw a surface live without a rebuild, while a static screen builds no effect
nodes at all.

### Reserved keys

Not used here (`facet`'s props).

### Numbers

Not used here (`facet`'s cut, cell, slice and asset ids).

## 3. Rules that will bite you

Things that cost real time to find. Read them before debugging them again.

### If it looks wrong, check these first

| Symptom | Almost always |
| --- | --- |
| An image draws nothing at all, no error | a **Decal** id in `Image`; it wants the Image inside it |
| A whole animated thing draws nothing, no error | a **0 sentinel** that a clock starting at 0 can now hit ("Three silent ones") |
| Some layers vanish and the rest animate fine | they read a **source nothing writes any more** |
| One mirrored half of a pair is not clipped | it is **rotated**, and `ClipsDescendants` skips those |
| Something reads heavy or muddy | it is **outlined in black** somewhere |
| A glow is a soft **box** round a non-box thing | it is a **`UIShadow`**, which always feathers a box |
| A tooltip lands on the thing it describes | a **rotated** frame reports its unrotated rect |
| A shadow is sliced off along a straight line | a `CanvasGroup` cut to the element's own size |
| A gradient's step lands nowhere near where asked | it is **rotated** on a non-square element |
| A swept band stops in a corner and pops off | its reach is a share of the **width** and it has width + height to cross; put it on an envelope |
| A click off a panel does not close it, or closes it from inside | the panel is not **`Active`**, or something floating over it is not |
| Icons resize a moment after a page first opens | an **async measure** landing after the picture was shown; hide it until measured |
| A pressed button sinks and its word stays put | the press moved only the face; everything on it moves through one `place` function |
| Two screens read the same sentence at different speeds | each set its own copy of a pace the component already had |
| A panel has more air on one axis than the other | something was **reserved on one axis** (headroom, a lift, a grow) |
| A bloom reads as a thick coloured stroke | a **step** in its alpha at the shape's boundary |
| A glow reads heavy and diffuse | its **tail**, not its peak: compare in bar-heights, not px |
| A gradient on a frame does not reach what is inside it | a `UIGradient` only affects **its own parent** (5f) |
| Two gradients refuse to multiply | one has to sit on a **`CanvasGroup`** (5f) |
| A 90°-turned gradient will not move when `Offset.X` is set | `Offset` is in the **element's** space, not the ramp's (5f) |
| A press feels soft although everything moves | the press-in shares the **pop's** underdamped spring (5f) |
| A soft light has a clearly visible end | its mask is a **triangle**: a slope jump reads as an edge (5f) |
| A hover "ticks" instead of lifting | one spring is doing **the rise and the light** (5f) |
| A button feels like one more upgrade | it is **lifted** and lit from outside; a control does neither (5f) |
| Two frames meeting at 0.5 leave a hairline | their edges round **independently**; cut them from one whole-px number |
| ...and overlapping them left a bright line | semi-transparent layers **compose** where they overlap |
| Everything measures as zero in a probe | the playtest's **ViewportSize is 1x1** (section 11) |
| A hover answers a cursor that is somewhere else | a GUI mouse event is **raw screen** and `AbsolutePosition` is not |
| A readout is fine on the bench and gone in the game, top left | the **Roblox unibar**; a plugin widget has no topbar |
| A gap in px doubles the zoom on a scaled map | a `UIScale` carries a descendant's **offsets** with it |
| Motion feels toy-like | **rotation**, or low damping over a long period |
| `Out of local registers ... exceeded limit 200` | a scope has 200 locals; group constants into frozen tables (5g) |
| Smooth, then quietly not, and nothing looks wrong | a spring that **never settles**, stepping its layers forever (5g) |
| A button's word jitters between two sizes after a hover | a raw spring's tail ringing round a whole pixel: text draws at whole font sizes (5g) |
| `attempt to index nil` on a local declared right there | it is read **inside its own initializer** (5g) |
| An effect fires but reads a value one event stale | a probe or handler **sampled once** where it had to poll (section 11) |
| A bloom reads as a flat plate | the face in front of it is **see-through** (5d) |
| A thin blue line along one edge of a dark frame | the engine's **default 1 px border** ((27, 42, 53)) on a frame whose background was turned on later: `BorderSizePixel = 0` on every raw frame |
| A wider hit area does nothing past a panel's edge | the panel's clip clips **input** too |
| A fill draws at FULL when it should draw nothing | its gradient was **disabled** at the empty end: that stops the mask, not the layer (5h) |
| A number over a rising fill vanishes as the fill reaches it | one ink, two grounds: **two copies cut by the same line** (5h) |
| A readout is legible when measured, invisible on screen | something is drawn **over** it (5h) |
| A part shows its default look the first time only | it is **made by the layout** after the paint ("Lazy parts and late text") |
| A mark is missing on things that loaded already on | built lazily on a change while the load path snaps the state; one entry point builds then sets |
| Words grow up into a picture | the line count was an **estimate**; measure the drawn `TextBounds` and lay out again |
| Bought fast: the number runs ahead, a spend plays with no pieces, the wallet freezes | a **single** hold or pending record per key ("Tickets in quick succession") |
| A key's letter is unreadable on a light surface | the keycap art's letter is a **hole**; fill it from behind (5k) |
| A state change reads as turning into another thing | the two states are **different drawings**; keep the pieces, change size, colour and light (5k) |
| Growing into a state bounces, shrinking into one does not | the shrink is on the **leaving** curve; a settle is an arrival (5k) |
| Stepping in and out of a state mid-move jumps | two curves share one travel; run legs **from the current value** (5k) |
| A story works in UI Labs and fails "already registered" in a playtest | the template copy re-registers an Ignis module (5k) |
| A variant set is judged "exactly like the old one" | the candidates were given the **control's motion** (5k) |
| Something flashes at its resting place for a frame, then snaps | it was hidden with **`Visible = false`**; park it instead |
| A page runs ~6% too wide, fixing itself only sometimes | its size was divided by a `UIScale` not on the frame it measured |
| Every button stops answering after a popup closes | the popup never reached **Hidden**: its invisible full-screen dim stayed up |
| The page under a popup ignores presses ~0.5 s after it closes | the popup stays **Active** through its leave: `Interactable = false` as the leave starts |
| Buttons light up under a modal's dim | a SurfaceGui's covered buttons still get `MouseEnter`: the page under it `Interactable = false` while it is up |
| A click inside a modal's panel closes it | the panel is a plain Frame; put a handler-less `ImageButton` under it |

### Lazy parts and late text

- **Whatever makes a part paints it**: a part built on first need by the layout (after the paint) keeps its creation
  colour until something repaints. The `ensureX` that makes it calls the matching `paintX`.
- **One entry point for a state that builds things**: load, refresh and toggle all go through it; "snap without
  playing" is a flag on it, not a second function that skips the build.
- **Text line counts are estimates until drawn** (`TextBounds` reads 0 before the first draw): measure after the draw
  (`round(Y / TextSize)` lines), remember it by text, size and width, lay out again. Skip a truncated label.
- **Never fit text by writing sizes in a loop that reads `TextFits`**: it can describe the previous layout. Use
  `TextScaled` with a `UITextSizeConstraint` from the card's unit.
- **Centre a picture in the room it really has** (between title and words), never the card.

### Pixel glyphs (tick, cross, star)

Last Wave's pixel glyphs (`pixelSlab.Glyph`). Not used here (this game's marks are rendered pictures, "Icons"). The
lesson that carries: **one drawing per mark, shared, never per-screen copies; centre a glyph's box (drawing plus
shade), not its drawing.**

### Tickets in quick succession

Every currency moment must survive the player buying or claiming again before the last one finished:

- A counter holds a **stack**: `Hold()` once per purchase or payout, `Pay(amount)` per slice a flight moves,
  `Release()` once when that flight is done; the last release hands over to the real balance. One flight's end never
  releases another's hold.
- Every press that holds is released on **every** answer (success with nothing flying, refusal, screen closed), or
  the counter waits out its deadline and looks frozen.
- A pending record per press, **queued** per key, never one per key (a second press overwrote the first).
- A repeat press before the answer prices the **next** level against the balance less what is in flight.
- A card holds once per purchase and strikes once per landing, each with the state that came for it.
- Labels ("+N") add up while on screen (re-pop), a flight lands a piece a newer throw took instead of dropping it, and
  repeated chimes climb a pitch chain instead of stacking.
- **Send what the server stored, never a drawn card's index**: a list whose order the client builds can map a click to
  another item at another price. A server-side rate limit can discard distinct quick claims: guard on the reward's
  state (complete, unclaimed, the flag written before the payout) instead.
- A flight re-reads its target's anchor every active frame (the wallet can move mid-flight).

### The player's Text Size setting, and `TextSizeController`

Roblox's **Text Size** setting (`GuiService.PreferredTextSize`, Medium to Largest) enlarges every label that is not
`TextScaled`; on mobile it follows the phone's font size, so it is on for players who never opened a menu, and Studio
at Medium shows nothing. No opt-out property: only `TextScaled` and a `UITextSizeConstraint` stop it.
`TextSizeController` (global) gives every fixed-size label in `PlayerGui` a constraint following its `TextSize`; this
game's version and its numbers are "Phones" at the top of this file.

- **New UI needs nothing**: set `TextSize` and parent into `PlayerGui`.
- **Decided once, on arrival**: turning `TextScaled` on later, or adding your own constraint after the label is in
  `PlayerGui`, leaves two constraints fighting. Create your constraint with the label.
- **Outside `PlayerGui` is not covered** (a Billboard / SurfaceGui in `Workspace`, `CoreGui`): give those their own.
- **Not verified on device**: rich-text `<font size="N">` runs under the cap. Check on a phone at Largest.

### Three silent ones: a module that draws NOTHING, and no error anywhere

Code runs, selene is clean, the output is empty, the screen is blank:

- **A 0-as-absent sentinel that a new clock can now hit**: `shownAt == 0` meant "not up" until the clock became one
  that starts at 0. **When a timebase changes, grep the file for what it compares against zero**; prefer a boolean.
- **A `source` nobody writes any more**: when two numbers become one, **grep for the old one's READERS, not its
  writers** (the readers drew at "gone").
- **A rotated descendant of a `ClipsDescendants` frame** is simply not clipped (a `CanvasGroup` clips it).

### A GUI mouse event is in RAW screen space and `AbsolutePosition` is NOT

Measured in a playtest (cursor at raw (400, 400), inset (0, 58) in Studio):

| What you asked | What came back |
| --- | --- |
| `MouseMoved` / `MouseButton1Down` args | (400, 400), the window's real top-left |
| `UserInputService:GetMouseLocation()` | (400, 400) |
| `InputObject.Position` | (400, 342), a whole inset higher |
| `Mouse.X` / `Mouse.Y` | (400, 342) |
| `AbsolutePosition` of a button at `fromOffset(200, 200)` | (200, 142) under `IgnoreGuiInset`, (200, 200) without |

`AbsolutePosition` is always measured from under the topbar, whatever the gui's `IgnoreGuiInset` or `ScreenInsets`
(an inset-ignoring gui reports its top edge as negative Y); no setting makes the spaces agree. A GUI event's
coordinates read against `AbsolutePosition` are a whole inset low (36 px in a game window, 58 in Studio): **the
reaction works, it just answers the wrong place**. Subtract the inset from event coordinates (zero under a
SurfaceGui, whose canvas has no topbar).

- **An `InputObject` needs no correction**: it is already in `AbsolutePosition` space. Check which space a number came
  from before correcting anything.
- **A DRAG hides the bug** (the same error in the start offset and every read cancels): a drag working is no evidence
  the space is right; a click on a scrollbar's empty track is.

### An ACTIVE frame is a hit test you never have to write

"Click off the panel closes it" needs no coordinates: `Active = true` on the panel's root sinks the input landing on
it, which every `UserInputService` listener sees as `gameProcessed` and drops. Buttons inside keep working (drawn above,
reached first). **A click that dismisses does not also act** (closing a menu must not fire what is under the cursor).
**Anything not made Active is outside** (a floating card over the panel): a decision for every floating child.

### A `UIScale` carries a descendant's UDim OFFSET with it

Measured: an offset of -8 under a UIScale drew 8 / 4 / 2 px at scale 1 / 0.5 / 0.25. A fixed **share** of something
under a scale is written as a Scale (both halves carry the zoom and it cancels), not as px. (Whether a UIScale scales
`UIStroke.Thickness` was later measured here: it does, see "Lines and borders in whole pixels".)

### A page laid out from `AbsoluteSize` must divide out its OWN `UIScale`

`AbsoluteSize` includes every `UIScale` above it **and on it**. A page growing in on a root UIScale that re-laid
itself out from its root's `AbsoluteSize` placed everything for a smaller page each frame, and the contents drifted to
a corner. Lay out from `AbsoluteSize / scale.Scale`, rounded, and only when that unscaled size changed. A layout that
reads a PARENT's size is safe.

### `<font size='N'>` in rich text is PIXELS, not a share

A rich-text `<font size='6'>` is 6 px whatever the label's size: never put a fixed size in data text (a "2x" suffix
became a speck at 20 px). Compute a smaller suffix from the label at draw time (`math.round(label.TextSize * share)`).
Changing a data string makes Roblox's cloud translation see a new string.

### A ROTATED UIGradient's ramp spans the element's HEIGHT, not its length

Measured on a 544 x 35 bar: a gradient turned 45 degrees keeps a true 45 degree edge on screen, but its 0-1 ramp
spans about the element's **height**: a step asked at t = 0.983 landed at 57% of the bar, a ColorSequence crushed into
a band in the middle. **A turned gradient is only safe on a roughly square element.** (`Components.Sheen(travel, z,
aspect)` corrects a sweep's lean for the aspect.)

### A SWEPT band's travel is a share of the WIDTH, and it has width PLUS height to cross

`UIGradient.Offset` is in fractions of the element's size, so a band turned 45° needs a reach of `(w + h) / w` to
cross corner to corner (1 on a square, 1.273 on a 150 x 232 tile); a flat ±1.15 ran out in a corner and sat there.
Then it popped: a critically damped spring spends a long tail creeping the last half percent, and a band at flat
alpha is parked there and vanishes when the spring retires. **Put the band on an envelope** (`sin(π · swept)`,
nothing at both ends), so nothing is left to park: an effect that must be carried off the element to stop being seen
bets on a number you have not measured.

### The top-left corner is the PLATFORM'S: measured, 208 × 58

`GuiService.TopbarInset` returned min (208, 0) max (1918, 58) at 1918 x 1080: the Roblox unibar owns the first 208 px
across and 58 down (58 in Studio, 36 in a game window: use the larger). Read `TopbarInset`, not `GetGuiInset()` (which
gives only the height). **A bench cannot see it** (a UI Labs widget has no topbar): a bench used to place something
draws what the placement must avoid. The unibar expands (chat opens a window far bigger): clearing the block is the
floor, not the whole argument. (On a phone this game's measured top bar is in "Phones".)

### A caller must NOT add its own `UIPadding`

Two `UIPadding`s on one parent is undefined: when a component owns the padding, the caller passes it in.

### Pad a CONTROL less than a PANEL

A panel's padding on a button-height slab ate half the interior (the word drew at 46% of its old size): a button
takes about 14 where a panel takes 20.

### A frame turned `Visible` draws where it was LAST laid out, for a frame or two

`Visible = true` and a new `Position` in the same frame draws the previous layout first, then catches up; `task.defer`
does not help, and a probe reading `AbsolutePosition` shows the right numbers. **Never hide a moving thing with
`Visible`**: keep it visible, park it off-screen (`UDim2.new(0.5, 0, 0.5, 100000)`) with a boolean for what `Visible`
meant, and draw it in place the moment that flips. An off-screen selectable is still a gamepad target. `Visible`
stays fine for things that do not move when they appear (a flash, a face swapped in place).

### What a frame of UI costs: one write redoes the whole ScreenGui's VISIBLE elements

Measured 2026-11-09 (`performance/runui-2026-11-09/RESULTS.md`):

- **Any write to a ScreenGui redoes every visible element in it that frame**, even a write that moves nothing: about
  0.5 us an element on PC, transparent frames included (this game's census measured ~1.15 us). On a Samsung A13 each
  written ScreenGui costs about 0.25 ms on its own.
- **Hidden elements cost nothing, and writing a property its current value costs nothing.**
- **A frame parked off-screen is visible**: park only what needs it.
- **Touch input walks every ENABLED ScreenGui** each frame (1.26 ms on the A13): a screen that closes disables its
  ScreenGui a little after it hid (on as its content turns Visible).
- **An ambient loop (a breath, drifting motes) can draw at a low rate** (12 Hz); hits, thumps, sparks and sheens stay
  every frame.
- **Moving an effect into its own ScreenGui helps only if it is that gui's only writer.**
- **Do not judge from a forced read**: reading `AbsolutePosition` after a write shows a per-sibling cost the real frame
  does not pay. Time the frame.

### Rotation: three traps, and why nothing on these screens turns any more

1. **A rotated frame lies about its size**: Roblox reports the unrotated layout rect (a 96 square turned 45 draws 136).
2. **A rotated `ImageLabel` is resampled** (a nine-slice as nine quads, each seam rounding its own way): a lit edge
   spreads unevenly and diagonals stair-step. Author a shape AT its angle and draw it at `Rotation` 0.
3. **A turn turns the light with it**: any art with a light direction states where light comes from, and the turn
   moves the statement.
4. **A turned frame turns about its MIDDLE whatever its AnchorPoint**: place a turned line by its midpoint with
   AnchorPoint (0.5, 0.5).

Also: a turned frame stops clipping its children and is not clipped by a `ClipsDescendants` parent.

### Uploading art: Decal id ≠ Image id

Open Cloud `asset_type: "Decal"` returns the Decal's id; `ImageLabel.Image` wants the Image inside it and silently
draws nothing when handed the wrapper. Upload as an Image, or recover the real id from the Decal's `Texture` in a
playtest.

### The bevel is absolute UNTIL the element is thinner than two cells, and then the CELL sets the edge

A nine-slice never scales a corner up, but Roblox scales the borders **down** proportionally once the element is
smaller than their sum: an edge authored inside a corner cell renders at `edge × min(1, height / (2 × cell))`, and the
cut with it. On short elements (bars) **the cell is the dial on how bright the outline looks**; a line under a pixel
wide loses brightness to coverage as well as width.

### A UIShadow feathers a BOX, so nothing with cut corners may wear a visible one

A `UIShadow` is cast from the parent's alpha and feathered as a rectangle, so on any shape that is not a rectangle it
grows square corners once strong enough to see. It is only safe where nobody could find a corner: a faint slow breath
in one colour on a dark screen (held at transparency 0.48-0.58 at its brightest, no spread, a tight blur). **If you
can tell what shape a `UIShadow` is, it is too strong.** Light in an object's shape comes from art drawn in that shape
(5d).

### Two frames that must meet have to be cut from ONE number: not positioned at a half, and not overlapped

Every frame edge rounds to a pixel independently, so two halves placed at 0.5 of an odd width can miss and leave a
1 px column of world. Overlapping semi-transparent halves composes a **bright** line instead. Take the element's
rounded width, floor half for the first, give the remainder to the second, place both by offset. Under a `UIScale`
offsets are not integers again; then put each layer in a `CanvasGroup`, draw the halves opaque inside it and let the
group carry the alpha (opaque over opaque is opaque).

### A layer laid over another must answer every question that one answers

A layer stacked on a layer copies its whole state (when it draws nothing, when its gradient switches off), not only the
obvious mask, or it draws the sliver the other suppressed.

### A `CanvasGroup` clips the shade off

A shadow lives outside its caster, so inside a `CanvasGroup` cut to its own size it is sliced flat: give the group
room (a margin) or drop the shade there.

### Don't give 54 nodes a shadow each

A second effect saying what is already said (a pool of light already lifts the piece) is the place to count the cost.

## 4. Shape is meaning

Last Wave's skill tree told a cheap node from a dear one by which face it was drawn on (cut corners, a lit stroke),
never by size or angle. What carries over:

- **Never turn a thing to make it read as important.** A dear node drawn as the cheap one's art turned 45 degrees was
  retired for the traps in "Rotation" (section 3): the turn turned the light, and the resampled edge spread unevenly.
  Say "dear" with a different drawing (a stroke, a light), not an angle.
- **A line drawn inside a shape stops where a corner facet begins**, rather than crossing it.
- **Whether a corner is gone and whether it catches light are two questions**: a corner can carry the light without
  being cut.
- **Most of a new variant is already uploaded**: check with `md5sum` across the art folder after a generator run which
  pictures are new and which came back byte for byte.

### The skill tree is on FOUR faces, and none of them turns

Last Wave's face table. Not used here. The rule that carries is the section's own: nothing turns (above).

### A node's light is a PICTURE, not a `UIShadow`: and so is the hotbar's

A light is a bloomed copy of the thing's own silhouette (5d), drawn as a **sibling** of the face, never a child (it is
bigger than the face, and a child clipped to the face is no light). It sizes itself as its parent plus twice its
margin, so a caller never restates the face's size. `Visible` says whether it is lit and the breath writes only
`ImageTransparency`, so a per-frame pass writes only lights that are on. A light's reach set to the gap between
neighbours makes a row of lit things read as one lit stretch rather than a row of lamps.

### If you ever turn a node again

Kept as traps: a panel turned inside a `CanvasGroup` has its corners cropped (the group renders at its own size), and
`Rotation` passed to a component that hands the same props to two layers (a text and its shadow) lands twice.

## 5. Hierarchy: three surfaces, three voices

**The thing you buy, the thing telling you about it and the thing counting your money must not wear the identical
face**, or the screen has no hierarchy: the bought thing loudest (its own hue and a light), controls legible, notes and
persistent readouts quiet. **Colour is the thing being bought**: nothing unbought has any, and each arrives in its hue
as it is paid for, so what is lit is the shape of what the player owns.

## 5b. Light, and how much of it

### A UIShadow glows the shape of what it is HUNG ON

A shadow on a **cell** that merely contains an object gives a glowing box, whatever its numbers or colour. To glow an
object, cast from its own silhouette: a second picture of the same model (same camera, same turn) rendered flat (full
ambient, black key, bodies opaque and unlit), tinted and parked behind the real one, carries the shadow. It costs a
second ViewportFrame and set of parts: fine for two small models, never for a big one.

### Blur and spread are shares of the CASTER

The same `UIShadow` numbers put a far bigger halo round a big element than a small one, so a light's reach is stated
in design px, not as a share. An object that is the style's source lights itself; everything else may borrow the
shared signal colours.

### Driving a silhouette copy

Pose the copy off **the same values as the original** (one CFrame written to both), never its own arithmetic, or it
lands a frame behind and reads as a smear. It dims with its original, but `ImageColor3` on a lit render is a
multiplier while on a flat silhouette it is the colour: the same state is two different writes.

### Connections

A link between two things is a thin filament of light with **no stroke** (a 12-unit bar inside a near-black stroke was
mostly ink). A dash at full wire thickness on a diagonal is a rotated square, a chip rather than a dotted line: dashes
are thinner than the wire (0.6 of it).

### Light on the STATE, not on the balance

A "you can act now" light asks whether anything is actually affordable or doable, never whether the player holds any
currency: a slot lit while saving toward something dear is a light players learn to ignore.

## 5c. Motion: serious, and still juicy

Modern and serious does **not** mean still. It means:

- **Rotation is the cartoon channel.** Spend almost none of it: a hover knock of 1.5 degrees over 0.2 s is a glint,
  10 degrees ringing over 0.4 s is a wobble. Lift, scale and light carry the rest.
- **Fast attack, firm settle.** Short periods with high damping (0.6-0.85) read as responsive; long periods with low
  damping as floaty and toy-like. Hover: 0.17 s at 0.82.
- **Spend the flourish on the one moment that earns it.** The purchase keeps a real overshoot (0.26 s at 0.58): a
  screen with no flourish anywhere is dead, and everything else is restrained so that one reads.
- **A refusal is a jolt, not a swing**: one short hard knock that stops dead (7 units, 0.14 s, 0.7 damping); a wobble
  reads as the control playing.

| | Before | After |
| --- | --- | --- |
| Hover knock | 10°, 0.4 s, 0.20 | 1.5°, 0.20 s, 0.62 |
| Hover lift | 16, 0.30 s, 0.30 | 14, 0.17 s, 0.82 |
| Purchase pop | 0.34 s, 0.42, squash 0.84 | 0.26 s, 0.58, squash 0.88 |
| Refusal | 13, 0.26 s, 0.18 | 7, 0.14 s, 0.70 |

Things that FLY between elements (collects, bursts, payouts) have their own recipe in 5j.

### A thing that ARRIVES and LEAVES is not a hover, and a spring is the wrong tool for it

A reaction to a cursor is a spring (interrupted constantly, no end). **An entrance is not**: both its ends are the
point, and a spring only approaches, spending its last frames on a hair of movement (a thing dissolving, not taken
away). Drive it by hand over a stated number of seconds and land it ON its number.

**Three curves, not interchangeable**; which one a layer takes depends on what that layer does:

| | Shape | For |
| --- | --- | --- |
| `easeOutBack` | sails **9.9% past** its mark at 60% through, settles back | anything that MOVES, arriving |
| `easeInBack` | lifts **7% off** the mark, then runs out at **4.4x its average speed** | anything that MOVES, leaving |
| `1 - (1 - t)²` | away at once, gentle onto the mark, no overshoot | anything that APPEARS |

**But not for a whole screen or its pieces (5o)**: a window plus forty tiles all sailing past their marks is a toy
("retro or cartoonish"). A screen and everything landing in it arrive on a decelerate `(0, 0, 0, 1)` and leave on an
accelerate `(0.3, 0, 1, 1)`, never passing their marks (this game: `ScreenMotion`). The back pair stays for single
things (a title, a row of buttons) and the purchase.

- **A curve that overshoots a POSITION leans; one that overshoots a TRANSPARENCY clips at 1 and stalls.** A whole
  gesture on the smooth curve reads robotic; all of it on the back pair reads as a snap.
- **A reveal may be slow onto its mark and never out of the gate**: an ease-in-out leaves at a dead stop and the title
  arrives a beat after what it announces. The frame a reveal is asked for is the frame the thing happened on.
- **Changing the gesture means re-picking the curve** (a wipe on `easeOutBack` crosses in 5 frames of 24: a snap).
- **One clock underneath, read through two shapes**: keep the raw linear travel and derive both, so they cannot
  drift.

### A SIZE is punchy and a TRANSPARENCY is not

Two ways to appear from the middle, and picking between them is a decision: **stretch it** (walk its `Size` out of
nothing and clip what stands on it: snapping open, physical) or **wipe it** (a `UIGradient` whose opaque radius grows
from the centre with a soft edge: arriving, nothing moves). On a wipe:

- **Put it on the GROUP** (a `CanvasGroup`), not the layers: one edge takes every layer and they cannot disagree.
- **Size that group to the content**: a gradient's fractions are of its element, and a full-screen group spent most of
  the sweep crossing empty screen (what could be seen happened in 9 frames of 24).
- **Leave a short fade under it** (about three frames), not none, or the middle uncovers in one frame.
- **The kick has to live somewhere**: a `UIScale` outside the group resamples the rasterised type as it moves; inside,
  it clips at the canvas edge. Pick knowingly.

### Scale the SURFACE, not the announcement: and then clip what stands on it

When something opens by size, scale the **plate** and keep the type as its **siblings**, so they hold size and place
while the surface moves (a UIScale on the lot is a cheap zoom). Siblings are not carried by the scale, so a clipping
window closes on the axis the gesture opens on, locked to the plate's width, uncovering everything on the plate as the
plate reaches it.

- **`ClipsDescendants` does not clip a rotated descendant; a `CanvasGroup` does.** Keep `GroupTransparency` at 0, or
  the children are flattened and faded together.
- **A window clears everything the thing draws AT REST** (its light's reach, the tallest a knob can push the type), or
  it crops while standing still.

## 5d. Lit surfaces: the bloom and the crystal

Two kinds of art for surfaces that are lit rather than drawn. Last Wave's files (`FacetBloom`, `FacetCrystal`) are not
in this game; the rules are how to author any glow or pattern picture.

### `FacetBloom`: light in the shape of the thing

A glow drawn as art in the shape of what it comes off (a `UIShadow` cannot follow a shape).

- **A blur of a silhouette starves its corners; author the falloff from the DISTANCE.** Measured: one px out, 21
  against an edge, 8 against a corner, gone by 4 px at the corner. Running `peak · ½ · erfc(d / σ√2)` over the signed
  distance to the outline gives one profile all the way round, rounding off at a corner (the same profile a blur gives
  against a straight edge).
- **One bloom per light: never scale a bloom to set its reach.** Scaling the art scales the silhouette in it, so the
  halo's corners stop matching the face's (the light poked past the cut at every corner; a plain square never shows
  it, which hides the bug). Bake each light's falloff at its own reach and draw it at the face's own scale.
- **A pass that never decides a pixel is not a subtle pass**: check two-pass art across the whole image.
- **A glow scales with its object**: light off a bigger thing is bigger. One fixed px margin read 16% of a bar's
  brightness on the bench and 40% on the game's thinner bar. Size the layer and its slice from the thing's rendered
  height. The margin holds 3σ or the tail is cut square at the image's edge.
- **Do not paint the silhouette back in at full strength**: a step in alpha at the boundary is an edge, and the glow
  became a thick coloured stroke. A Gaussian sits at half its peak on the boundary.
- **Masking a glow to a fill**: the mask is a **ramp**, not a step (a step slices the halo down a straight line); the
  ramp is **centred** on the fill's end (so the end glows as hard as the sides); and the mask's depth **walks to
  nothing over the last reach** of the bar (`depth = clamp((1 - fill) · w / reach, 0, 1)`), or a bar healing to full
  snaps its glow on in one frame.

### A BLOOM IS FLAT AT PEAK INSIDE ITS OWN SILHOUETTE, so it needs an OPAQUE face in front of it

A distance-field bloom is full peak everywhere inside the outline: behind a see-through face it shows as a flat plate,
brighter in the middle than at the edge (measured 0.260 against 0.130), a second object rather than light. **Tightening
its reach makes it worse** (a crop keeps the flat inside), which is the tell: stop shrinking and look at what is in
front. The face over a bloom is opaque out to the outline, with no band left between face and ring.

### A DIAMOND'S BLOOM IS A SQUARE'S, TURNED: and that is one of the two places a turn is allowed

A bloom has no lit edge, no baked light direction and (drawn stretched, not sliced) no seams, so a square's bloom
turned 45 is a diamond's exactly, and a uniform scale keeps its silhouette on a shape with no absolute cut. A share of
1.0 (silhouette exactly on the outline) is the ceiling: past it the flat middle comes out from under the face.

### The REACH and the WEIGHT are two dials and they FIGHT

Dropping a light's alpha dims the edge **and** pulls the tail in; raising its share pushes the tail out **and**
brightens the edge. "Flatter over the same footprint" is a pair: of every pair that holds the reach, take the one with
the least light on the object's own edge (solved, not guessed).

### `FacetCrystal`: the light breaks

A white low-poly pattern over a lit fill. The lessons for any pattern on a UI surface:

- **`ScaleType.Crop`, not `Stretch` or `Tile`**: tiled it reads as wallpaper; stretched onto another aspect it becomes
  smeared slivers. Crop keeps each shape as drawn.
- **Roblox has no alpha mask for UI**: `ClipsDescendants` clips to a rectangle only, so a non-rectangular shape comes
  from the art or a gradient. **Fade a pattern out at both ends rather than inset it** (inset, the ends read bare). A
  nine-slice shrinks its corner cells on an element under two of them, so a taper is sized from the rendered cut.
- **Every facet catches light; none is painted dark** (a dark facet is an outline with area). **No line between two
  facets**: planes are told apart by the step between their values; drawn lines read as a wireframe.
- Draw a lattice one cell past the frame and crop, so the shapes at the edge are whole shapes cut by the frame.

## 5e. What was picked, and what the losers taught

Sections 5e to 10e come from BeACastleLord's cut-face HUD (`../BeACastleLord`, `src/FeedTheCore`): the names,
files and numbers there are that game's, the lessons are general. This game's look is UIMatt's (top of this file);
where one of our modules is built on a lesson it is named.

Candidates are drawn side by side on one bench off one clock, because a variant judged alone is judged against a
memory of the last one. **Once one is picked, the losers are deleted.**

### How a round actually runs

1. **Candidates differ on the OPEN QUESTIONS and nothing else.** Entrances, springs, state colours and the box the
   picture gets are identical across them, or the bench compares amounts of juice.
2. **Include a do-nothing control**: what the screen already is. Every candidate has to beat it.
3. **Draw them at the size and place the game draws them**, on one bench, off one clock: one input drives all (§10e).
4. **Expect the winner to be ASSEMBLED, not chosen.** Each loser is the control for one half of it; a straight vote
   on finished things picks the least wrong one.
5. **Then delete them and shrink the bench to the winner**, the same day. The abstraction a variant set needs (a
   `Variant` word, a table of boxes, a branch every piece of arithmetic goes through) is paid back only while the
   round is open, and a bench that outlives its round keeps inviting a comparison that is over.

The owner can overrule step 5 for a round (the prompt's `Lit`, §5k): then the loser stays.

### The slot: `Socket`

Three candidates each put "picked" in one place (the edge, the face, the cut); the user wanted all three at once:
a hole in the face lit from its floor, the edge walking to white, a band struck along the corners' 45 degrees.

### The bar: `Crystal`

- **A highlight has to be the colour of what it highlights AND narrow enough to read as a line.** A brighter last 2%
  of a 35 px bar's fill read as "a patch of a different colour stuck on the end"; at any width that survives on a
  bar that short it is neither.
- **Never spend "dim" on decoration in a reading.** Light living inside the fill, dim at the tail, read as a bar
  half unlit: on a health bar dim already means something.
- **An overlay's strength travels with the colour under it.** A white field at 0.6 lifted a crimson fill by 70 luma
  and a pale strip by 16 on 215. Set it per colour, never once for every bar.

### A bar's LENGTH is free, and on the lord's bar it is now the body

A fixed-length bar cannot tell 20 points from 170, and **raising the maximum reads as the fill sliding backwards**.
Spend the length on the maximum (Valheim's bar: 0.09 to 0.30 of the screen, the floor set by the readout printed on
it). **The anchor point decides which way it grows**; layers reading the rendered size survive it; **the growth gets
a little overshoot and the fill under it none** (a reading that wobbles is lying). Not where the maximum moves by
steps that would want a bar several screens wide.

### The Core's MARK: four were drawn, the drawn diamond shipped

- **A mark that is a light rather than a reading may be the brightest thing on its sheet**, and says so with a
  bloom, not an outline stroke round it. Its strength was picked by eye in Studio off a ladder of five drawn at 4x
  (§10c), after a quieter rung lost.
- **A bloom on a turned gem is the gem's child**: it rides the parent's rotation, so a square bloom lands on the gem
  at 45 degrees with no second `Rotation` to keep in step; `ZIndex = -1` puts it behind the face.
- **A `ViewportFrame` renders every frame it is `Visible`**: never on a readout mounted for the whole run.

### What no variant ever touched, because it is what the object DOES

Held fixed across every variant, because they are behaviour, not look: the arrival and exit, neighbours' flinch, the
pick's pop, a cooldown sweep drawn on the real silhouette, and **one wash of white on the frame of the press** (the
only part of a punch that lands on the press itself; the springs arrive frames later). A bar: two springs chasing
one number with the band between them (white while taken, warm while given back), and shards off a real hit.

### The build slot: four were drawn, one shipped

**The whole tile is the hole, price included**: a recess round only the picture puts the price on a ledge outside,
two objects. Every candidate gave the picture the same box (a bigger picture wins for the picture).

### The boss bar: four were drawn, `Banner` shipped

The name spaced and centred over a long thin bar, unfurling from its middle; **what must be shot off is a square
each on the name's line** (threshold cuts crossed the number and said nothing about how the fight is won). **The boss
takes the top line while up**; the other readout steps down on a critically damped spring, the two moves staggered
so they never cross (down 0.22 s before the banner opens, the banner furled 0.3 s before it comes back).

### A CROWN face has a table line inside it, and content has to clear it

An inner line in a face is a number on the face (`Stroke`), not a rule about names; content starts past it. **The
box grows, the content does not shrink** (where the content is a fixed footprint).

### A PANEL'S AIR IS THE SAME ON ALL FOUR SIDES, so reserve headroom on neither

Room reserved over a row for a picked slot's lift drew 36 px above against 12 below: **a reservation on one axis is a
reservation you can see.** The air is `padding + stroke` on every side; room a gesture spends goes to the thing it
belongs to (the tile's own pad), never the panel round it. **On a face with an inner line the air is measured from
where the line ends**: the eye measures from there ("the top is cramped" was 9 px against 24 counted that way).

### The card's juice: the knock went, the typewriter stayed

- Rotation is the cartoon channel (§5c), and a rotated nine-slice is resampled. A card arrives by **a rise and a
  fade on two critically damped springs** (8 px over 0.28 s, the fade 0.12 s), coming up out of what it belongs to.
- **A progressive reveal is the object arriving, not a flourish.** "Rework the juice" was read as removing the
  typewriter too, and it came back: take the flourishes laid on top, leave the arrival.

### A readout does not bounce when it is hit

A readout kicked to 1.16 on an underdamped spring each blow is toy chrome. **A blow is a colour, not a movement**: the
sheet stings red and falls back, and the bar's flash and chips say where it landed. A critically damped arrival
stays. This holds for any bar or panel that is read rather than pressed.

### A ceiling going UP is celebrated, and the sheet MOVES for it

The rule above is about a HIT. **A reward may move the readout**: light and colour alone read as a status changing
(the user: "I expect the thing to move, shake or do other thing when the bar is being filled up and upgraded").

The beats: **charge** (edge lights, the sheet pulls in to 0.96, 0.12 s), **sweep** (a comet of white crosses the
track, numbers roll, the sheet trembles harder, 0.5 s on `0.35t + 0.65t²`), **strike** (numbers land, the bar
flashes, the sheet thrown to 1.09 in one frame and jolted 8 px, an outline leaves it, `+N` printed), **after** (back
with no pass under its size, `(1-t)³` over 0.35 s; the chip holds 1.5 s and lifts away).

- **Roll the value and its ceiling by the SAME share**: `(c0 + dc·s) / (m0 + dm·s)` only moves from the old share to
  the new, so a full bar stays full.
- **The curve pulls INTO the landing** (1.65x its average speed on the last frame); an ease-out reads as settling.
- **Only the sheet moves** (its own `UIScale` about its middle); what stands beside it is not carried.
- **A tremble is two sines a side at rates that never line up**, written in whole px. Simulate it at 60 fps before
  picking the reach: 2.5 rounded to nothing for most of the sweep.
- **A ring is a stroke on an empty frame, never a copy of the surface** (the sheet's own picture drawn again came
  with its lit corners and bevel); **off a wide sheet it grows by pixels, not by scale**, or it runs off sideways.
- A raise on a raise restarts from the numbers on screen and the chip prints the sum.

### Every light on the build bar is WHITE

Gold says "you can act on this". On a menu where every slot can be acted on, gold claims what it cannot deliver;
white is what the picture's own tint brightens to, one statement in one ink.

### Ink round a letter is a SHARE of the letter, on the build bar too

A flat 3 px outline on a 22 px price was 13.6% of the letter against the HUD's 6.25% and read as a sticker. **Ink is
a share**: stroke 0.07, shadow 0.0625 ("2 at 32", §6; ours is `Theme.INK_SHARE`).

### An EMPTY band is louder than anything you could put in it

A blank price band reads as a price that failed to load. **Put there the fact a player actually hesitates over**:
for a demolish, `REFUND` (nothing is lost), in the place, size and colour a price takes. It is a field on the option
read only when the cost is empty, so it never stands in for a price that exists.

## 5f. How a surface answers the cursor

What a surface does while a pointer is on it. Our `UI/Hand` (one reaction for every button) is built on this
section. Three kinds of pressable thing must read as three kinds: a **RUNG** (a cheap upgrade, one number moved), a
**VERB** (a dear one: a new thing to do) and **BACK** (the way out).

### Before any of it: get the pointer's position right

The pointer's place in an element is not `(event.Y - AbsolutePosition.Y) / AbsoluteSize.Y`: the two are in
different spaces and it comes out a whole GUI inset low (§3). A wrong one does not look like a bug: everything moves
smoothly and the screen just feels **off**. A bench with the same error agrees with the game, and neither is right.

### The reaction, now that it is one

- **The bearing**: one ramp across the face turned at the cursor. It beat a round spot, which read as a lamp held
  against a gem rather than the gem catching light.
- **The rim**: an inner light along the edge (the inner shadow done as light).
- **The shine behind**: the face's own bloom, lit by the cursor.
- **The cut edge** walking a little toward white.
- **The press**: the light swelling and the square going in, both on the fast spring, so both land on the frame the
  button went down.

### What makes a VERB dear

A difference of degree has to be held in the head across two squares; **a difference of KIND is seen on one.** A
verb gets both:

| | Rung | Verb |
| --- | --- | --- |
| Every light | x1 | x1.35 |
| The lift | x1 | x1.25 |
| Overshoot | 1.06 | 1.10 |
| On commit | one band across the 45 | two, on both diagonals, a beat apart (two on one frame are one smear) |

One shockwave ring either way (a second, later one is not used in this game).

### The reference was a glossy button, and two of its three lights translate

Its shine **behind** is the face's own bloom lit by the cursor, and faint ("you have to look for it"); its shine
**inside** that follows the mouse is built (below, there is no radial gradient); its **inner shadow** is an absence
of light, never ink; and **the shine expanding on the click is the whole press signal**, with no flash.

### The bearing is not inset, and the spot was: the reason is what each one IS

**A spot is a lamp shining ON a surface**, so it stops short of the rim and leaves the reference's inner-shadow band.
**A bearing IS the surface catching light**, so it runs to the cut: inset, the face reads as a sticker with a lit
picture on it. The bearing won, so nothing is inset now; the spot's technique is kept below because it is the only
way to get a round light in Roblox UI.

### A BEARING on a non-square element

A rotated `UIGradient`'s 0-1 ramp spans about the element's **height** (§3), so on a 260x91 button:

1. **The boundary has to TRAVEL, not pivot**: `Offset = (u-0.5, v-0.5) * 0.5` walks the front along the slab.
2. **Flatten the angle toward the long axis**: `atan2((v-0.5) / aspect, u-0.5)`, or a cursor near the middle stands
   the ramp on end and the button goes flat.

It still goes quiet near the horizontal middle (lit share 0.26 at the ends, 0.17 in the middle): inherent to a
one-dimensional light on a wide thing, and the case for a blob on buttons.

### The inner shadow, drawn as absence

A dark band painted inside a rim is an outline with area. **What an inner shadow does is stop the glow short of the
edge**: draw the light on the face's own silhouette inset by a few design px (10 on a square, 8 on a control) and
the untouched band reads as depth with nothing dark drawn. The rim stacks on it: lit band at the edge, untouched
band, moving light.

**No white flash on the press.** "A face that goes white has stopped being the object for a frame." The light's
growth is on the same fast spring and lands on the same frame.

### `FacetInner`: the rim, and it is the bloom's other half

The rim is a Gaussian **peaked on the outline**, dying inward (sigma 10 design px), off the same distance field the
bloom is cut from: one band of light on the cut edge, the bloom its outside half, the rim its inside half.

- **Authored at full alpha**: a bloom is a state (strength baked in), a rim is a reaction (the caller writes its
  strength every frame).
- **A nine-slice's centre cell must hold 3 sigma**, or the middle of every face wearing it is painted with the rim.
  Measured: a 34 px cell against sigma 10 leaves the centre at 0.0000, and edge and corner read 0.996 alike (a blur
  gives 21 against 8: §5d).
- One picture per silhouette, not per face. A control's hairline rim is its own picture (sigma 5), never the same one
  drawn smaller: the reach is baked into the art.

### A mouse-following spotlight, with no radial gradient and no alpha mask

Build it as **the product of two 1D bumps**: the face's own plane picture masked by a bump along X, inside a
`CanvasGroup` carrying a bump along Y. The group flattens its child and its gradient multiplies that, so the result
is a blob where they cross, inside the cut by construction.

- **A `UIGradient` does not reach descendants**: that is the only reason for the `CanvasGroup`.
- **`Offset` is in the element's space whatever `Rotation` is.**
- **A turned ramp is only true on a roughly square element** (§3).
- **It lags the cursor 0.09 s on purpose**: welded to the pointer it reads as a decal on the mouse; a breath behind
  it reads as light. Under ~100 ms nobody calls it lag.

### A soft light with a hard end: the mask must be a WINDOW, not a triangle

"I can see where it finishes" was not the strength. A `NumberSequence` interpolates linearly, so a three-point bump
is a triangle, and **a jump in the slope of an alpha reads as an edge** (Mach banding). Use a **Hann window**,
`0.5 * (1 + cos(pi * d / radius))`, zero slope at both ends and the peak: 8 steps a side is 19 keypoints (the limit
is 20). Measured at radius 0.34: worst slope jump 1.79 against the triangle's 5.88.

**A press must SPREAD a soft light, never tighten it**: narrowing and brightening is what makes a soft edge legible.
It grows (0.34 to 0.62 on a square, 0.46 to 1.25 on a control) and lifts only a little.

### A radius can be bigger than the element it is drawn on

Keypoints cannot leave [0, 1], so sample the curve over the span it reaches and evaluate it at its true radius: past
half the element the window is truncated at a real value on the edge (0.655 at radius 1.25), light running off the
side. **The endpoints carry the evaluated value**; forced transparent they put the step back.

### A round light on a wide object needs two different fractions

Each bump is a share of its own axis, so state the radius in shares of the **height** and give X
`radius * height / width`, with the aspect of the **lit (inset) box**, not the face's (244x75 is 3.24:1, not 2.84).

### The rise and the light are two different speeds

One spring for both made the hover feel snatched. **A rise is a movement and has to be readable; a light is an
acknowledgement and has to be there on the frame the cursor lands.** One target, two springs: the lift 0.28 s at
damping 1.0 (0.17 s at 0.82 arrived and ticked back), every light 0.12 s at 1.0. Fast attack, firm settle (§5c),
applied to two channels that wanted opposite answers. `UI/Hand` uses it.

### The three states must differ in KIND, not in strength

| | Lift | Rim | Spot | Back | Edge | Commit |
| --- | --- | --- | --- | --- | --- | --- |
| **Affordable** | 1 | 1 | 1 | 1 | 1 | 1 |
| **Reachable** | 0.55 | 0.7 | 0.55 | 0 | 0 | 0 |
| **Owned** | 0.3 | 0.45 | 0.45 | 0 | 0 | 0 |

- **Only an affordable square throws light OUTWARD**: light past its own edge asks to be pressed.
- **An owned square still blooms inside when pressed**: "you already own this" is not "nothing happened", and a press
  that lights nothing is a press the screen did not hear.
- **The commit gestures (band, shockwave, overshoot) play only when the press will succeed.** Celebrating a press the
  server is about to refuse tells him he bought something.

### A saturated hue is a spotlight, not a field, and a bloom is a field

A palette holds together by chroma tiers (structure low, the arms one middle value, signals high and only on digits
and single words). A gold bloom at chroma 0.100 sat in no tier, 138 degrees from the body's hue, over 2.2x its
square's area, and read as "not part of this screen". **A saturated hue works as a spotlight (a digit, a word, a thin
line) and fails as a field.** The line kept the gold; the light took its hue at L 0.94, C 0.055, derived from the
line's so the two never drift. Bright light whitens toward its core.

### One light colour per state, and nothing new ever appears

Rim, spot, shine and shockwave take **one** colour: whatever light that state already shows (the offer's gold, the
owned pool's hue, an unlit square its own dimmed ring, a control its own edge). Two unrelated lights on one object,
or a coloured halo on a square drawn dark, is a colour arriving from nowhere.

### Nothing on the lattice moves except the square under the cursor

No **knock** (rotation is the cartoon channel, §5c) and no **shove** of the neighbours: a hovered square rises and
pulls its wires in, neighbours moving out push them back, and the map reads as drifting. One square rises.

### An UPGRADE and a BUTTON cannot wear the same reaction

> **A thing you TAKE comes toward you and is lit from OUTSIDE**: it rises, blooms past its edge, throws a shockwave
> when bought and overshoots coming back. **A thing you OPERATE holds still and is lit from WITHIN**: no lift, no
> bloom behind, no shockwave, no overshoot; its own fill walks toward white and the press goes IN.

| | Upgrade | Control |
| --- | --- | --- |
| Lift | 14 design px | 0 |
| Lit by | bloom behind, rim, spot | its own fill (+0.14, dipping to -0.08 on press) plus the spot |
| Rim reach | sigma 10 (~24 px) | sigma 5, a hairline gone by 12 |
| Bloom behind | 0.34 transparency | 0.86 |
| Press | 0.92 | 0.965 (a wide slab losing 8% reads as the screen flinching) |
| On release | shockwave, overshoot, band | nothing |

### Split the press-in from the pop

A press written into the same underdamped spring an arrival pops out of wobbles down over a quarter second: the
channel that says "heard you" was the slowest thing on the square. **The press-in rides a fast critically damped
spring (0.09 s, damping 1); the overshoot is a second spring struck on release.** Only the flourish that earned it
ever wobbles.

### A scope gets 200 locals, and a constants block can hit it

See §5g, "200 locals is a scope".

### The rest of the vocabulary, and what each one is for

Besides the above: a fill wash (a control lit from within), **parallax at two depths** (the glyph with the pointer,
the back bloom against it: the tile tips with no rotation; never the rim, which would cross the cut or leave a bare
strip), a glint at 45 degrees on release (twice on a verb), a shockwave when bought.

**A shockwave is the shape's own edge picture grown by the ELEMENT at a fixed `SliceScale`**, so its line stays 3 px
and the cut keeps its depth (scaling the art fattens both). A `UIStroke` ring is always a rectangle, so a ring off a
cut shape is that shape's picture, chosen as it fires (pooled rings serve several shapes) by the same function that
picks the shape's face. It does not thin as it travels (that would move the cut): the fade carries the dying.

## 5g. What a reaction costs when nobody is touching it

A reaction is paid on every element, not the one under the hand: a map of ~54 squares multiplies everything here by
54 before it reaches a frame.

### A vide spring that returns to ZERO never settles

Vide retires a spring inside `|x0 - target| / 10000`, where `x0` is **the last position WRITTEN to it** with
`config{position=}`, not where it is. A spring nobody has written has `x0 = 0`, so heading back to 0 its tolerance is
exactly zero and the decay never arrives. Measured against vide's own condition: a press 0 to 1 settles in 34 frames,
1 back to 0 **not inside a minute**, 1 to 0 pinned in 34 frames. **A stepping spring re-runs every layer hanging off
it every frame**, so brushed squares pile up hundreds of writes a frame.

**The fix: write the position it is already at before moving the target** (`config{position = current()}`), on every
transition, not only the way down. Our `Hand.Spring` does it; a spring that can go back to 0 is one.

- **The pin belongs to whoever owns the SOURCE.** A row whose slots read the row's hovered / pressed / picked
  sources moves every slot's target with one write, so every writer pins the whole row first.
- **An impulse spring needs it too**: `config{position = current(), impulse = n}` pins and kicks in one call
  (`position` is applied before `impulse`).
- **Calling a spring's getter with a value is not a pin**: it sets the position and zeroes velocity but leaves `x0`
  (vide 0.4.0 `spring.luau`). Fine for snapping exactly onto a target.

### A spring's tail flips a word a font size

Seen 2026-11-28 on the party screen: after a hover or a pick a word jittered between two widths every 9-10 frames for
up to a second, fullscreen only.

- **Text is drawn at a whole font size**, `floor(TextSize x every UIScale above it)`. At 1920x1080 a 1080-designed
  screen is at exactly 1, so every size rests ON a whole pixel, and 16.999 draws as 16.
- **A vide spring rings round its target** until within 1/10000 of its travel, and each swing below rest is a whole
  font size smaller. In a Studio viewport (~0.73) the size rests far from a boundary and nothing shows. **Look at text
  animation at a page scale of exactly 1.**
- **The fix is in `Hand`**: `Hand.Spring` reads as home within `SPRING_SETTLE` (0.2%) of its last travel and holds
  there exactly; `Hand.Kick` and a button's pop within `KICK_SETTLE` (0.5%). Measured in ree
  (`performance/optimization-2026-11-26/harness/text_settle.luau`): a word after the hand leaves went from 3 size
  reversals over 0.60 s to 1 by 0.27 s. It also halves the UIScale's writes.
- **A spring that scales text is a `Hand.Spring` or `Hand.Kick`, never a raw `vide.spring`.** A raw spring is fine on
  a colour, a position, a fade or a scale over no text; a time-based curve lands exactly and is safe.
- **A spring wrapped in a `derive` loses its setter** silently; `Hand.Spring` forwards a number to the spring
  (the Scrollbar places its bar that way).
- Not the player's Text Size setting. A `UITextSizeConstraint` clamps `floor(TextSize x UIScale)` after every
  UIScale, so a global cap cannot be used as written on UIScaled screens (it would shrink text above 1080 and flatten
  every punch).

### A layer at full transparency is still DRAWN

Gate it on the value that drives it: `Visible = f() > VISIBLE_FLOOR` took an idle square from 13 drawn objects to 7,
for one derive that only changes on the square under the hand. (`Components` and `Hand` do this.)

### 200 locals is a scope, and a module's top level is a scope

`Out of local registers when trying to allocate X: exceeded limit 200` (CLAUDE.md has the rule; neither linter sees
it, `tools/lune/compile.luau` does).

- **The error names the wrong thing**: whatever local is allocated next, once a helper 700 lines below the edit. Read
  what you just added, not the line number.
- **Group related constants into one `table.freeze({...})`** (one register; 34 registers went back to 8).
- **A `do` block gives the derivation back free**: `local GLYPH do local padding = 18 ... GLYPH = table.freeze({...})
  end` keeps the arithmetic readable without keeping the registers.
- A file at the ceiling: treat a new top-level local as a bug and plan a split.

### A local cannot be read inside its own initializer

```lua
local hit = create("TextButton")({ MouseMoved = function() print(hit.AbsoluteSize) end })  -- hit is a GLOBAL here
```

The local is in scope only after the statement, so the closure captures a nil global. Declare first, assign after.
It lints clean and fails only when the handler fires.

### Frozen groups, and what they cost

Nothing: a frozen table read inside a closure that runs on change. They buy the register budget and keep one
gesture's knobs together.

## 5h. A READOUT drawn on a surface that moves

A cooldown badge over a hotbar slot was the first thing that had to stay **legible** while the surface under it
changed. Six rounds, one fault in six costumes: a readout is not decoration, so every rule that lets decoration be
approximately right fails on it.

### The two extremes of a FILL are not the same extreme

A gradient switched off stops the **mask**, not the layer, so the fill draws across its whole silhouette: right at
FULL, catastrophic at EMPTY (an empty badge drew full). **Answer the two ends separately**: a half with nothing to
show is drawn fully transparent, a half completely covered has its gradient disabled.

### A GLYPH over a rising fill needs TWO INKS, cut by the same line

A letter over a fill has two grounds under it and the line climbs through it. Draw the glyph **twice** at one place,
one ink for the lit ground and one for the dark, each masked to its side of the line, the mask being the fill's own
step **remapped from the object into the glyph's box** (miss the remap and the letter changes at the wrong moment).

- **The lit-ground ink is a CONSTANT.** An ink tracking the fill's brightness measured better (5.5:1 all the way) and
  was taken out: both copies were then the same colour for most of the climb, and **the two copies changing over at
  the line IS the readout.**
- **No fixed pair of inks is safe on a ground that sweeps black to white**: the best pair solved over the sweep holds
  2.4:1. Know the limit rather than chase it.

### The COUNT belongs to the tool, the KEY belongs to his hands

**A readout speaks when it has something only it can say.** Time until a move is back is a fact about that weapon,
worth reading on a stowed one (the player deciding whether to switch needs it); the KEY is a fact about the key under
his finger now, so only the held one says it. A row all printing the same letter is a row all claiming it.

### Ink cut out of light is NOT the face's own colour

Ink on a lit ground only has to separate from that ground. Taken all the way down to the face's own near-black it
reads as a hole punched through; lift it toward the UI's accent and keep the contrast (~8:1).

### The READOUT is the top of the ladder, above even the flash

A count under a press flash one ZIndex higher was "not readable" twice and was treated as a colour problem. **A
flash says the object was pressed; the number says what it is for, and nothing draws over that.** State the ladder in
one frozen table, and give the component's root a place in its parent's ladder too.

### A LETTER'S box is not a PICTURE's box

An icon fits the inscribed square; a single character can be half again as tall before its corner reaches the face.
Held in the icon's box, capitals came out 8.3 px on a 52 px gem. Give the letter its own box and keep the box (holds
and masks) apart from the **size** (what the eye reads). On a diamond **half the string's width plus half its height
stays inside half the face's span**: dropping a leading zero (`.8` not `0.8`) buys more than shrinking the type.

### The numbers that decide legibility are MEASURABLE, so measure them

Every round settled by looking was settled wrong. Contrast is WCAG relative luminance (ten lines of Luau), a glyph's
width is one `GetTextBoundsAsync`, a glow's reach an `erfc` of a distance. "Not visible" and "too black" are reports,
not diagnoses: here they were a disabled gradient, a ZIndex and a box, in that order.

## 5i. The two revives: Keystone and Gem

BeACastleLord's down screen (the Core lifting a downed player for ten seconds) and waking caption, picked from four
drawings each on one bench (2026-09-16). The motion lessons are §5j's. What else carries over:

### The down tells its story with no words

- **No caption for what the effect already shows.** "THE CORE HAS YOU" over the Core's body visibly pouring into the
  gem was a second, weaker telling.
- **A readout held at what is true for the player**: the downed player's bar read FULL (a hidden pool of 60 clamped
  to 20) and now reads `0 / max` until the heal lands.
- **A colour meant to change near the end is held, then eased**: red walking linearly to blue read as blue with 5 s
  left; held until 45% and smoothstepped, the same shade shows at 3 to 2 s. Work out in lune when a shade becomes
  visible before picking the curve.
- **The release lands on the gameplay frame**: the gem blows inside the revive's event handler; only the cosmetic
  squash before it runs on the local clock toward the known deadline (§5j "Timing").
- **The blast is felt**: a camera shake (3 swings over 0.3 s) and +3 degrees of field of view on its frame.
- **Work in shares of a full-screen flow frame**, the anchors read as functions at the moment of a throw (both bars
  move and grow), so it stays right under a bench's `UIScale` and off whole-px offsets (§5j).
- **Worked out offline before it was run**: the paths drawn with the module's constants in twenty lines of Python
  (§10c), the strays measured, a six-frame strip of the burst, before any of it went near Studio.

### The shards texture on a diamond: `Components/crystalDiamond`

A rectangular texture on a diamond: Roblox has no alpha mask for UI and `ClipsDescendants` does nothing on a turned
frame, so **a `CanvasGroup` turned 45 degrees holds the field turned back -45 at sqrt(2) the size**: the texture
stands upright on screen and only the silhouette turns.

### The waking says DAY, and says it to him

Words address the player ("YOU HELD TO WAVE 12", "YOU NEVER STARTED A WAVE"), never a role or a "last one" who does
not exist. **An indicator that is not a wait is drawn already full**: a fill climbing under a number reads as a meter
with nothing to wait for.

### What the shipped screens got wrong that the bench now shows

A caption landed on the hotbar at 1080 (its box y 957-987, the slots from 967) and stale words described a fight
that had changed. **Check where every line's ink lands against the HUD in lune**, and reread words when the rules
under them change.

### Benching whole screens side by side

**Each cell is the whole screen laid out at the widget's size and shrunk by a `UIScale`** (inner frame `1/k` of the
cell, scale `k`): the full layout with the real HUD behind it, not a smaller layout. Positions and sizes are exact in
the grid, but **judge type and light at full size**: anything that reads a rendered size and writes an offset is
scaled twice (a bar bloom in a half-size cell reached a quarter of what it should). Checked by a playtest client
mounting the bench and reading numbers back frame by frame, then by firing the server's events at the game's own
client from a probe (§11).

## 5j. Juice that satisfies: things that fly into things

Five rounds of "not satisfying enough" and "that looks strange" on one collect taught rules for any effect where
things travel into an element: a payout into a purse, XP into a bar, a heal into a health bar, chips off a blow. Ours:
`UI/GemFlight`, `UI/GemPayout`, `SpinsController/Payout`, the party's invites, the HUD's Gold slab and boss bar.

### The shape of a satisfying collect

1. **Nothing travels in a straight line.** Every piece is on a curve whose bends are a SHARE of its trip.
2. **Every piece has a LAUNCH, a HANG and a PULL**: out fast, slowing to a stop, accelerating into the target. The
   contrast of speeds is the satisfaction; a constant speed is a conveyor belt.
3. **The reward lands WITH the pieces, one at a time.** The target holds what it was and each landing hands over its
   slice, so the number climbs in ticks you can count.
4. **The big moment has an anticipation**: pull in, go white, release. A release with no wind-up is a pop.
5. **The payoff is ON the gameplay frame.** A flourish ahead of or behind what it celebrates reads as lag.

And keep quiet **anything that happens per piece**: per piece means a dozen times a second.

### Paths: cubic curves with legs measured against the trip

A stream piece is a cubic from `from` to `to`, its control points in the chord's frame (`d` its length, `along` its
direction, `side` the perpendicular):

```lua
P1 = from + along * (d * rand(-0.05, 0.25)) + side * (fling * d * rand(0.25, 0.6))
P2 = to - along * (d * rand(0.10, 0.35)) + side * (swing * d * rand(0.15, 0.5))
-- fling is +1 or -1 at random; swing is -fling 40% of the time (an S) and fling otherwise (a C)
at = cubic(from, P1, P2, to, t ^ 1.1)
```

- **Shares, never px.** Fixed 70-180 px bends on a 700 px trip read as a lens of straight lines (widest stray 99 px);
  as shares the same trip strays 86 to 257 px.
- **Warp time only a little** (`t^1.1`): a cubic with long legs already leaves fast and floats; `t^1.35` made pieces
  peel off slowly, which is not "torn off".
- **Mix S and C** (40% S): all C is a fountain with one silhouette.
- **Jitter the source and throw in clumps**: 12 design px of jitter, one to three a throw, the next
  `2 / rate * rand(0.6, 1.4)` later, so the source is pulled at rather than dripping.
- **Flights of 0.75 to 1.2 s** at 12 a second leave 15-20 in the air: fills the trip without becoming a beam.

### Bursts: throw, drag, hang, boomerang

```lua
-- THROW: evenly round the circle, then jittered, so the star has no gap and no pattern
angle = (i + rand(-0.4, 0.4)) / count * 2 * math.pi
-- FLY against drag: 1 - e^(-k t) of its reach, so half of it in ln(2) / k
at = origin + out * (1 - math.exp(-k * age)) -- k = 7: half in 0.1 s, 83% by 0.25 s
-- TURN once, at HangAt, onto a cubic into the target
P0 = hang
P1 = hang + heading * carryPx -- keeps going the way it was thrown, 90 to 200 design px
P2 = land + (hang - land) * 0.35 + across * (turn * dist * rand(0.15, 0.35))
P3 = land -- `turn` is the side the throw was already curving toward
-- PULL: from standing, faster and faster
at = cubic(P0, P1, P2, P3, s ^ 2)
```

- **24 pieces, 150-300 design px of reach**: fills the space round the source without making the pull a second trip.
- **The turn is a boomerang, not a corner.** A pull started where the drift died, bowed a fixed 110 px on a 900 px
  trip, turned every piece on a point and brought them home as one cone. Carry past the hang and bow by a share,
  the way it was already turning.
- **Spin hard off the blast and let it decay**: 900 degrees a second times `e^(-2 age)`.

### Place the landings; never leave them to the flights

Random flight times put all 24 landings inside 0.41 s, a frame apart: a jump, not a count. Each piece is told before
it flies when and where it lands and what it carries:

```lua
shuffle(pieces) -- WHO lands when has nothing to do with where it was thrown
for rank, piece in pieces do
	local order = (rank - 1) / (count - 1)
	local arrive = 0.55 + 0.9 * order ^ 0.8 -- 73 ms between the first two, 31 between the last two
	piece.HangAt = rand(0.22, math.max(0.22, math.min(0.42, arrive - 0.3))) -- the pull gets 0.3 s at least
	piece.HomeFor = arrive - piece.HangAt
	piece.Target = barAt + barSize * Vector2.new(fillFrom + (fillTo - fillFrom) * rank / count, rand(0.35, 0.65))
	piece.Heal = rank / count
end
```

- **Gaps that close** read as a rattle speeding up to the finish: the feeling of a payout.
- **Each lands at the head of the fill the ones before it made**, so a piece visibly IS the slice it adds.
- **The reward is monotonic and always completes**: a landing hands over its share only if it is more than given, the
  last is exactly 1, a deadline (1.8 s) hands over the rest even if nothing flew, and a new event settles the old
  one's debt first.

### What a piece looks like on its way

| | Rule | Numbers |
| --- | --- | --- |
| Birth | pops into being, overshooting its size | `easeOutBack` over its first 0.08 s |
| Silhouette | the UI's own shape, not a dot | 7-12 design px in a stream, 9-17 in a burst |
| Colour | a LIFTED shade of its source: a chip at the source's exact colour reads as a hole | a burst picks per piece from a few shades and white |
| Arrival | shrinks as it arrives; a stream piece whitens as it is drunk in | to 30% from 60% of its life, colour `lerp(white, t³)` |
| Exit | fades over its last frames, never pops out | weight `(1 - t) / 0.08` |
| Streak | a line along the motion it just made, measured on screen | `speed * 0.05 s` up to 80 design px, 35% of the piece wide, a gradient to nothing at its tail, centred half a streak back (a frame turns about its middle) |

### The receiver: hold it, feed it, thump it once per landing

- **Hold the displayed number at what it was until the pieces arrive**, and release it on the landings: any payout
  the server settles before the animation (our Gems pill and level plate: `HeldGems` / `HeldXp`).
- **Every landing thumps gently and the last one strikes** (a pulse of 0.4, then 1 and a flash). The one scale kick
  left on a readout (§5e), because it is a reward arriving.
- **The source visibly pays**: the stream leaves the head of a fill that drains, so cost and gain are one picture.
- **An indicator that is not a wait is drawn already full** (§5i).

### A reaction that fires per piece must survive the rate

A dozen pieces a second is the normal case. Two things right for one piece failed at twelve:

- **A spark where each piece leaves or lands** read as the bar itself pulsing. Cut.
- **A spring kicked per piece** landed on the last one's wobble and shivered for ten seconds. Use a **smoothed
  pressure**:

```lua
-- on each landing
wanted = math.min(wanted + 0.18, 1)
-- every frame
wanted *= math.exp(-dt / 0.35) -- drains
shown += (wanted - shown) * (1 - math.exp(-dt / 0.08)) -- eased, so a clump is a surge and not a step
scale = 1 + 0.05 * shown -- and the rim lights by 0.45 * shown
```

It settles near `rate * 0.18 * 0.35` (about 0.75 at 12 a second); over a whole stream it rippled 0.6 px on a 104 px
gem. **Simulate any per-piece reaction at the real rate** (twenty lines, §10c) and look at the ripple, not the mean.
Snap both numbers to 0 once tiny, or the scale is rebuilt every frame forever.

### Timing: the stream ends with the fill, and the payoff is the gameplay frame

- **A stream that fills something ends when it is full.** Cap each flight by the time left and stop throwing under
  the shortest flight:

  ```lua
  local room = secondsLeft - 0.05
  if room < FLIGHT_MIN then return end -- the stream is over
  piece.Life = math.min(rand(FLIGHT_MIN, FLIGHT_MAX), room)
  ```

  Without it pieces were still flying when the burst came and were carried into it. What still flies on an early end
  fades with its target.
- **The explosion IS the gameplay event.** An anticipation played AFTER the server's word had the player up a tenth
  of a second before the gem went. **The anticipation runs on the local clock toward the known deadline** (read
  straight off the seconds left, no state of its own) and **the release fires inside the event handler**. Predict
  only the cosmetic, never the outcome.
- **Act in the handler, not on the next step**: a network event is handled after that frame's `PreRender`, so a flag
  left for the loop costs exactly one frame (a probe counted the event on frame 599 and the blast on 600).
- A colour change near the end is held, then eased (§5i). No caption for what the effect shows.

### The big moment

| Beat | What | Numbers |
| --- | --- | --- |
| Anticipation | pulls in and goes white | squash `1 - 0.2 c²` over the last 0.1 s, a white wash of `c` |
| Release | swells and is gone | +55% over 0.14 s, faded by the same share |
| Flash | its own silhouette growing off it | 0.3 to 1.9 of its side over 0.22 s, 0.25 transparency at peak |
| Shockwave | one outline of its own shape | 3.4x over 0.45 s; 3 px at 0.15 transparency |
| Felt | the camera | shake 3, roughness 0.4, 0.3 s; field of view +3 degrees, back over 0.3 s |
| Payout | the pieces | 24, on placed landings |

The lights come from a fixed pool sized for two blasts overlapping, sized off the source's own side.

### What was rejected, so nobody draws it again

| Rejected | Why it failed | Instead |
| --- | --- | --- |
| A caption saying what is happening | the effect already says it | no words |
| Nearly straight paths | bends in fixed px vanish on a long trip | bends as shares, S and C mixed |
| A burst that homes at once | every piece turns on a point, one cone | throw, drag, hang, boomerang |
| Landings left to the flights | all 24 inside 0.41 s | placed on a closing-gap curve |
| Sparks at source and target | a dozen a second is a pulsing bar | nothing per piece |
| A spring kick per piece on the receiver | shivers at a real rate | a smoothed pressure |
| Pieces flying after the fill | the stream never ended | flights capped by the time left |
| A fill on an indicator that is not a wait | reads as a meter | drawn full |
| A readout bouncing on a hit | toy chrome | a colour sting (§5e) |
| Anticipation after the gameplay event | the event lands first | anticipation before, release on it |
| A colour walk that starts at once | shows too early | hold, then smoothstep |

### Building it so it stays cheap and right under a bench

- **Work in absolute px and write SHARES of a full-screen flow frame.** A share is right under a bench cell's
  `UIScale` and is never snapped: a UDim offset is an integer, and slow motion written as one visibly steps.
- **Two units**: `screenUnit = flow.AbsoluteSize.Y / 1080` for distances added to a point, and `screenUnit /
  viewportUnit` divided out of any length written as an offset under a `UIScale`.
- **Measure once per frame**: cache the flow rect, both units, the fade at the top of the step (an Instance read is
  ~10x a local; a loop placing 24 pieces read the rect four times a piece).
- **Fixed pools walked round-robin, fire and forget**, sized for the worst overlap (here 48 pieces, 6 lights).
- **Write a constant once** (a burst piece's colour when thrown); guard a write that sits still with
  `if value ~= src() then`.
- **Early-return when idle, and keep the gui on while anything is out** (a `busy` source written only on change).
- **Anchors are READERS, not positions**: `SetAnchors({ Source = fn, Target = fn })`, asked at the moment of a throw.
- **One drawing, no hooks** once a round closes: variant callbacks are paid back only while it is open (§5e).

### Checking it, cheapest first

1. **Simulate the rates in lune**: the receiver's ripple, the last landing against the deadline, when a colour shows.
   Paste the constants straight out of the module.
2. **Draw the paths offline** (PIL, twenty lines, §10c): the fountain as a still, the burst as a six-frame strip.
   Measure the stray from the straight line.
3. **Probe in a playtest frame by frame** (§11): pieces alive per frame, lights before the blast (0), pieces on the
   blast frame (exactly the burst), the receiver's biggest scale step, the readout's text changes with their times.
4. **Play the game's own client path** by firing the server's events at it, and count FRAMES from the event to the
   payoff.
5. **Then it gets looked at.** Every rejected row came from somebody looking; probes only prove a fix stayed fixed.

## 5k. The world prompt: Gem, and changing state without becoming something else

BeACastleLord's one press prompt over a thing in the world, with three states (`Gone`, `Far`: the seed, out of reach,
no key; `Near`: the offer, pressable) and two events (the take, a lost press). Ours is `UI/WorldPrompt` through
`PromptController` (the keeper's prompt in this file). `Gem` shipped: a lit rim round an opaque dark face, the light
behind it, the key standing off a drop shadow, an echo of its outline as the offer opens. `Lit` (the same gem full
of light) stays on its bench at the owner's word: do not clean it up unless asked.

### What lost, and what each one taught

| Rejected | Why | Instead |
| --- | --- | --- |
| A seed that is a solid chip and an offer that is a dark gem | read as the mark disappearing and being replaced | the same face in both states |
| A chip that crossfades into the key | two things swapping, not one changing | what only the offer has grows out of the middle |
| Points that snap out wide on the offer | a jump in size is a new object | legs from the current value |
| Every candidate given the old mark's motion | a reskin of the control is not a candidate | each variant moves its own way |
| Candidates made still (no rotation, breath in the light) | next to the old mark they read as dead; the owner wants life in a world prompt | animate in the variant's own vocabulary |
| A heartbeat swell on the opening | only the ripple was wanted | the outline alone, 0.15 s after the open starts, 0.7 s, growing 1.9x |
| Closing on the leaving curve | no bounce going Far while Near had one | a settle is an arrival (below) |

### A state change REUSES THE PIECES

The owner's words: "it looks more that it's reusing the shape and only changing colors instead of being changed".

1. **Both states draw the same pieces**; only size, colour, weight and light change. Checked by a probe listing every
   drawn, not fully transparent `GuiObject` each frame of a change: the list must not change (except the key's own).
2. **The face keeps its material**: grey turning into dark is a swap.
3. **The rim is already most of the way to the offer's colour on a seed**; grey turning blue reads as a new object.
4. **The light is there on a seed** (at 0.35), so it grows instead of appearing.
5. **What only the offer has grows out of the middle** (the key pops from 0.4 of its box), never fades in beside
   something fading out.

### A SETTLE is an arrival, even when it shrinks

`easeInBack` is for leaving the screen. A thing shrinking into a smaller state is arriving at it: `easeOutBack` both
ways. **But one curve per direction on one shared travel jumps on a reversal** (at half way 1.09 against -0.09). Run
**legs**: each starts from wherever the value is, takes its share of the full time by the distance left (floored at
0.35 of it), and settles on `easeOutBack`. Measured: biggest step a frame 0.102 one way or the other, 0.123 reversing
every 0.08 s, no jump. **Colour and light ride the plain linear travel: a colour never overshoots.**

### A keycap's LETTER IS A HOLE

The key art (`Assets/ui/keys/art`) is white only where the cap is: **the letter is cut out and shows what is behind
it.** Every cap spans 0.75 of its picture; a keyboard cap's corners are rounded ~0.14 of the cap; pad buttons are
coloured circles. On a dark face the letter reads 19:1; on pale ice with nothing behind it 1.5:1.

- **Put a dark fill behind the key** (a disc 0.73 of the key's box: inside every cap in the set, so only the part in
  the letter shows) **and a dark shade** (a soft bloom at 0.92 of the box; wider, its tail darkens the rim behind).
- Every key stands off a drop shadow; a cap tinted toward the light it sits on disappears.
- **Before putting any key picture on a light surface, check it for a hole and measure its cap share.**

### The billboard's box

- State everything in shares of one unit (the mark's box) and leave room for the press: **check anything thrown
  against the billboard's edge, including the press swell**.
- `Enabled` off while nothing is drawn (a `CanvasGroup` is a render target).
- A billboard's `Brightness` pushes colours into HDR and **no bench shows it**: judge it in the world.

### A mount whose handle MOVES holds it through the press

A prompt hung on an `Attachment` moved site to site "disappeared instantly" after a press: the next site was in
range, took the handle the frame the server answered, and moved it away mid-punch. **Hold the handle where the press
was made for the take's whole length**, counted on the prompt's own clock. Every kind of handle gets the press's
sound and burst (a place read from an Attachment as well as a part). **A paid press is the price card PAYING**, in
sequence with no bounce: a nod toward the mark that stops dead (7 px, 0.14 s), the edge to white, each cost struck
and counted to 0 one after another (0.07 s apart), the card drawn into the mark while the mark is thrown out, a light
camera shake. A refusal that comes back after all fills the costs back up.

### The bench: `Stories/Prompt`

- **A `BillboardGui` cannot sit in a widget**: draw its children in a square cell of the billboard's studs times
  **px per stud = H / (2 * distance * tan(FOV / 2))** with the game's camera FOV and the widget's height, so a
  "distance in studs" control draws it at the world's size.
- A component may take a bench-only `look` (variant, time scale, key); the game passes nothing.
- **Springs a bench can slow are stepped by hand** with vide's own integrator: semi-implicit Euler at 120 steps a
  second, `k = (2 pi / period)²`, `c = damping * 2 * (2 pi / period)`, snapped onto the target inside 1e-4.
- **A spring can run past zero** (a press from 1.34 to 0.08 dipped to -0.07): clamp any size built on it, or the
  frame is drawn inside out.

### Probing a story in a playtest

- **A story that requires a controller fails in a playtest** with `[Ignis] Module ... is already registered` (the
  StarterPlayer template's copy). In a probe, wait for the client to boot, move the running module into the
  template's place (require caches by instance) and require a `Clone()` of the story.
- `FindFirstDescendant` may not be enabled: walk `GetDescendants`.
- **`label.Image` is the PROPERTY**, not a child named `Image`: use `FindFirstChild("Image")` for a child.

## 5l. The loot screen (the pack): what it took, so the next one takes less

BeACastleLord's pack (`PackUI`, `itemTile`): about fifteen rounds of "show me, change it", most on the same few
mistakes. **Run this list before showing a loot, inventory or locker screen.**

### What a loot screen needs, decided once

- **Rarity is colour AND shape**: the tile lit from its floor in its rarity, with a faint sigil whose sides climb
  with rarity (triangle to octagon), readable without telling hues apart.
- **One picture per idea, everywhere it appears** (better, worse, a trade, the same, new): the tile's corner, the
  card's comparisons, the stats and the help key use one set. Two pictures for one idea, or one for two, is what
  players get wrong.
- **A comparison is signed as well as iconed**: `Damage: 3 [down] -2.6`, never `[down] 2.6`. A line the worn thing
  lacks gets NEW and no amount; with nothing worn there, compare nothing.
- **Both cards say where their thing is** (IN BACKPACK / EQUIPPED); rolled lines print in the sheet's stat order so
  two cards line up row for row.
- **Unseen things wear NEW until the hand has been on them and LEFT.**
- **What the hand is on wears brackets, on every device** (§5m); the thing it would replace a dimmer pair, and its
  slot answers as if hovered while the others step back.
- **Equip by device**: touch has no hover, so a tap picks the tile for the card and the card's own button (bottom
  centre, inside the frame) equips; with a pointer or pad the card already answered, so a press on the tile equips.
- **An equip moves things IN PLACE and the list stays sorted** (tiles keyed by THING slide to their cells); only
  opening and a sort rebuild. Rebuilding on every equip was called out at once.
- **The card says WHICH thing before a word is read** (edge, fill and light in the rarity), the thing itself a big
  **watermark under the words in a DARK ink**: light words over a light picture lose their edge where they cross.
- **Weigh only what the hand is on NOW**: a comparison with no hand on anything reads as a stuck hover.
- **One number answers "is this better", printed**, his the plain sum of what he wears, so a swap moves it by exactly
  the two cards' difference. His other numbers are a drawer behind ONE STATS button.
- **A change in that number is paid in** (§5j); several payments ADD (each chip carries its own amount). A fall has no
  chips. It never changes size.
- **A thing dropped falls** (`easeInBack`, in a `CanvasGroup` the size of the CANVAS: one the size of the tile clipped
  its light), its hit button destroyed first so the tile closing up under it gets the hand.
- **For someone who does not read cards**: worse things stand back 40%; a card opens on `BETTER +23` / `WORSE -105` /
  `SAME POWER` in big words; **EQUIP BEST** shows only while it would do something, its hover previews the result,
  and it equips a slot at a time 0.14 s apart so each is seen; the thing that opens the screen wears the same arrow.
- **Icon-only buttons say their word on hover**, the word measured; **a help key, not a tutorial** (one row per
  non-word thing on screen, drawn as the screen draws it).

### The second pass: one number, and a screen a child can use

Asked over one session after the screen was "done", so offer the lot up front next time: hide the stats unless
expanded (**a screen opens on the SHORT answer**), one number for overall power (printed), a thing's job is its
slot's (keep such a rule to one sentence), a drop button, readable "even for a child" (above: nothing removed, each
fact said a second, simpler way), and "remove DETAILS, STATS does everything" (**ONE switch per idea**).

**Ask before building, not after** (three of six rows corrected the first build): *is this for someone who reads
cards?* (numbers by default or not), *can this action lose the player something?* (§5p), *is there already a switch
for this idea?*

**What it cost in the code:**

- **A card has a HEIGHT BUDGET**: add up the fullest content in lune before adding a row.
- **A new row that needs a mark needs ART**; with none, a WORD is right and an icon borrowed for a second idea wrong.
- **A payment into a number must ADD from the first version** (a "restart from the readout" cut every burst but the
  last when eight came at once).
- **A getter that reads the HOVER runs for every tile on every step of the hand**: keep what it derives per revision.
- **A function near the 200 locals is a child module waiting** (count before adding; new state goes in a table).
- **A bench's rolls are checked for duplicates when a pool shrinks.**

**Checking it**: lune for every number; a client probe mounting the story in a playtest printing only on change;
drive with the bench's own controls first (simulated input cannot hold a press, and a moving real mouse eats the
simulated clicks: say which presses were not exercised); a `Choose` control's value in a probe may not be what the
story expects, so set it by hand.

### Icons in a corner: the art becomes the icon

- **The corner's own join runs out and traces the icon**: the hairline comes in from one edge, stops on the icon's
  outline, the outline (same width, strength, tint) carries it round, it leaves for the other edge, and the body is
  lit inside. An icon laid ON the join lost twice ("an icon on top of the art"). "Blend with the art" means this.
- **Only a face with NO baked corner art can do it**; **make the code refuse the doubled case** rather than rely on a
  bench default (UI Labs keeps a control's last value).
- **The join's distance from the corner caps the icon's size** (the icon is centred on the join's middle).
- **At a corner's size an icon is solid and fills its box**; check at 720p (a 28 px icon is 19 screen px).
- **A gap through a point takes the point's tip with it**: cut between points, never through them.
- **Build per-icon pieces only where an icon can be** (every piece in every corner was ~300 hidden objects).

### Things that come and go

- **Nothing blinks out.** A mark leaving on the frame the hand arrived read as a flicker: wait 0.15 s, swell 7%,
  shrink on `easeInBack` while fading on the soft curve. Anything the player's action removes deserves the same.
- **A button for a thing he cannot do is not on the screen**: counts read LIVE (a press spends in place before
  asking); a button that stops being held fades and shrinks where it stands while the rest slide to stay centred,
  each fading as one inside its own `CanvasGroup`.
- **A re-sort is seen, not swapped**: tiles land one after another from the first cell (0.28 s each, 0.018 s apart),
  one clock per build.
- **The hand leaves a beat late**: crossing the GAP between tiles blinked the comparison; a leave lands only if
  nothing was entered within 0.12 s.
- **A card that comes and goes FADES as a whole** and keeps drawing the LAST thing it showed while it fades out.
- **A card arrives when what it describes changes** (rise 8 px and fade in, as one `CanvasGroup`).
- **A dim that follows the hand is eased**, pinned before each new target (§5g).

### Pitfalls this screen hit, and the fix for each

| Symptom | Cause | Fix |
| --- | --- | --- |
| Tiles under an open panel still lit | `MouseEnter` fires on everything under the pointer, covered or not | hide what is under |
| `attempt to call a nil value` building a row | each button read springs of buttons built after it | make every spring and source first |
| An icon after a label's text overlapped it | `TextBounds` measured the fallback font | correct it with `GetTextBoundsAsync` (§8b) |
| Others' files reformatted | `stylua src` rewrites every file | run `stylua` on your own files only |
| A press shrank a button into its corner | a `UIScale` scales toward the `AnchorPoint` | anchor pressed things at their middle |
| A picture meant to break out of a card was cut | a `CanvasGroup` clips | put it on the card's plane, under the contents |
| A row ran its label into its numbers | measured on the value shown | measure the WIDEST value a row can show |
| Markers ran onto neighbours | things framed stood closer than a marker's reach | stand them a full gap apart |

### How to get there in fewer rounds

- **Draw it offline before it is wired**, with the real art and the game's arithmetic, at 1080p and 720p.
- **Every open question is a control on the bench**, the default the current pick; delete the losers on the verdict.
- **Read what was asked literally**, and build the literal reading first when a word could mean two things.
- **Measure what the complaint is about**, from where the eye measures.
- **When references are character cards, the figure is INSIDE the frame and the frame crops it.** Ask whether the
  frame crops the picture or is crossed by it before building.
- **"Inside the frame at the bottom centre" is a place**: grow the card rather than put the button elsewhere.
- **A picture under words is judged by the words**: the fix was darker, not fainter.
- **"Go with these settings" is the verdict**: delete the losers that day and write what each lost to.

## 5m. The focus marker: brackets that say what the hand is on

BeACastleLord's `focusMarker` (about ten rounds). Our pad selection, `UI/PadMarker`, is built on it. The recipe:

- **On every device, not only a pad.** Xbox's focus guidelines ask for exactly one visible focus; a hover glow on a
  tile is not that (the eye has to find which of forty glows).
- **ONE marker that TRAVELS**: four corner pieces on springs (period 0.2, damping 0.72: a little overshoot). On a move
  **the corners on the side it heads for get a quicker spring** than the trailing ones (leading period x
  `1 - Stretch * lead`, floored at a quarter), so it stretches toward where it goes and snaps shut on arrival. That
  is most of the juice.
- **It takes the SHAPE of what it frames, corner by corner**, each corner drawing both a square and a cut piece and
  crossfading, so a move from a square tile to a cut one MORPHS rather than swaps.
- **A cut piece runs PARALLEL to the face's cut at the marker's gap**, so the air is even all the way round: offset
  outward by `o` from a cut `c` deep, the chamfer runs from `(A - o, A + c + o(1 - sqrt 2))` to its mirror.
- **A fill on a mark goes on its INSIDE, toward the target.** Lost: the whole chamfer thickened, a fill outside the
  corner (a lump where the face has none), a tooth on the chamfer, a second hairline.
- **Arrive from outside, leave by the same road**: appear 12 px out and close in while fading in (tau 0.06 s). Leave
  on a TIMED clock: drift 10 px out on an ease-out while the light goes on the CUBE of the time left, so it is gone
  as the drift ends (an eased fade left a fifth of the light sitting on the corners).
- **Linger across gaps**: wait 0.14 s on the last thing, so a sweep across a grid is one glide.
- **Breathe at rest, pinch on press** (2.5 px out and back over 1.4 s; 3.5 px in while held). A compared marker
  breathes in time and does not pinch.
- **Register, do not hard-code**: a screen keeps a map of frame to shape, reports hover from its hit buttons, walks
  `GuiService.SelectedObject` up to a registered frame for a pad, and sets every registered button's
  `SelectionImageObject` to an empty frame so the engine's own box never shows.
- **Costs nothing at rest**: runs only while it has a target or is fading, every eased value snapping within 0.001.

### Two easing mistakes this marker made, which any hand-rolled motion will

- **A PERIOD fed through `2 pi` as if it were a time constant makes "0.1 s" finish in 0.05 s** (it read as blinking
  on). Name the argument what it is: `tau`, 95% there after `3 tau`.
- **An exponential never arrives**: at rest eight pieces rewrote slightly different numbers for half a minute. Snap
  within an epsilon; a vide source handed the same number does nothing.

### Last Wave's marker: `cornerSelector` + `focusBrackets` (rules from the Codex rounds, 2026-11-02)

One client-wide marker: `cornerSelector` picks its target every `PreRender` (the pad's `SelectedObject`, else the
newest mark a screen set), `focusBrackets` draws it. Rules for every screen:

- **Only on what the hand is on.** Never on the picked item as a resting place; a pick has its own look.
- **Clipped by its list, and kept inside it**: brackets sit up to 3 units outside their box, so for a target in a
  ScrollingFrame each side the list cuts moves 3 units inside the list's edge; sides it does not cut are left alone.
  Scrolled fully away, it lets go.
- **Two ways out**: `Clear` lingers 0.14 s then drifts out (the hand moving off); `Hide` is gone that frame (what it
  framed is no longer shown). A page switch is instant; from a vanished target to a new one it hides first and
  arrives fresh, never gliding from where the old page was.
- **It frames what the eye sees as the edge, halo included** (a face with a 2-texel hover halo is framed 2 texels
  out, its cut grown by `halo (2 - sqrt 2)`).
- **A thing it frames must not swell under the hand** into its brackets; slabs framed with room may.
- **Lost**: marks along a side (they read as arrows). Brackets go on corners.
- It draws every frame it breathes, so its draw makes no closures; marks are made the first time a shape needs them
  and hidden past the count in use.
- That game carried each gui's corner cut in an attribute; here tuning lives in code (CLAUDE.md: no attributes).

## 5n. The pack's screen in the game: opened out of a thing in his hands

A screen opened on a clip's beat (BeACastleLord's pack). What it took beyond the screen (§5l):

### How it comes up

The page is built inside one window that fades in (0.24 s), the panels rising onto it one after another (§5o); the
close fades the window (0.18 s) and takes the page down only once it has.

- **Cap a hand-driven clock's step at one frame.** Building the screen is a hitch, and the first frame handed all of
  it came out 59% open; capped at 1/60 it started at 19%.
- **A snapshot screen is rebuilt, the window is not**; a forced close drops both with no fade.

### The doll draws a BODY BUILT FOR IT, never the live character

A live character mid-hold is not a picture of him: a clone carried its `IKControl`s, bending the doll's arms round
nothing. Strip `IKControl` with scripts, or build a clean body: `Players:GetHumanoidDescriptionFromUserId`, falling
back to `Humanoid:GetAppliedDescription()` (a Studio test player), then
`Players:CreateHumanoidModelFromDescription`, built ahead so the screen never waits.

- **A body fresh from `CreateHumanoidModelFromDescription` is NOT ASSEMBLED**: measured, no joints between its limbs,
  the head 66 studs off; `BuildRigFromAttachments` does nothing out of a world. Joints appear once it is in a
  viewport's `WorldModel`, so the picture is right but a fit measured before is framed on a 69-stud box.
  **Assemble it before measuring**, as Roblox does: from joints (C0 and C1), from pairs of same-named
  `*RigAttachment`s on two parts, and each accessory handle's attachment matched to the body's.
- A doll that is not asked to turn does not turn (a drag to turn was the bench's idea, not the player's).
- **EVERY ViewportFrame needs a dark fringe colour**: a viewport blends a silhouette's edge pixels toward its own
  `BackgroundColor3`, transparent or not, and the default white drew a thin white line round the body.

### A picture of a tool with a FRONT is not laid corner to corner

Tools posed grip to tip corner to corner suit pointed things; a box came out on its side, back to the lens. Keep a
list of tools drawn upright and three-quarters on (a model faces -Z: yaw 180 + 30, 22 degrees down), and take every
picture's pose from one place.

### What he carries is on the doll before the pack has anything in it

What he holds fills its slots from the held tools' own data. **A screen given no server path for equipping changes
nothing on screen**: moving a thing that stays on him would be a lie.

### A button for a thing he cannot do is not on the screen

See §5l, "Things that come and go".

## 5o. Opening a whole screen: modern, staged, and in one piece

Eight round trips went into how two screens come on. Read this before giving any screen an entrance. Ours:
`UI/ScreenMotion` (every screen's open and shut), `UI/Motion` (`Decelerate`, `Accelerate`, `Fade`),
`BlurController.SetBlurred` and `SoundsCore.SetMuffled`, each held by a reason.

### Doing it again in two rounds, not eight

| # | What came back | What would have caught it first |
| --- | --- | --- |
| 1 | "Retro or cartoonish" (a window grown out of a point on a back curve, every tile bouncing) | the known taste: **no overshoot on an entrance** |
| 2 | "make more variants, look on the web" | **research references FIRST** (Fluent, Material 3, OS modals, game menus) and draw variants off them in round one |
| 3 | "They appear instantly and disappear instantly" | **a frame-by-frame lune table of every channel** (the fade was solid by frame 4 of 18) |
| 4 | "Rise first the inventory, then the equipment and description" | **"juicier" means SEQUENCE, not bounce** |
| 5 | "I didn't say glass shards" | **read the words literally**: "the screen shatters" is the screen breaking |
| 6 | "Use blur, make the sounds underwater" | **a screen that takes the eye takes the ear too**, from the start |
| 7 | "The change feels instant rather than gradual like the UI" | **ease what is PERCEIVED** (decibels and blur radius are not linear) |
| 8 | "Make the actual shards of the shard tool go where the UI shards are" | **ask whether the world already has the thing** before drawing a picture of it |

**The checklist for a new screen entrance:**

1. **What is the screen FOR?** That piece arrives first; context after it.
2. **Is there a real thing in the world this opening IS?** Use it before drawing a picture of it.
3. **Stage it**: pieces 60-100 ms apart, each rising or homing on the decelerate, never past its mark.
4. **Fade every piece on its own clock**, never tied to its move.
5. **Take the world back with it**: blur behind and muffle the Effects and Ambience buses, both eased over the
   entrance's own length on a sine in-out and held by a reason, the screen's own sounds on the UI bus.
6. **Table every channel in lune at 60 fps** before showing it (opacity, travel, blur, decibels). A channel done in
   the first quarter of its time reads as instant, whatever its duration says.
7. **Bench the variants on the real screen**, pick, delete the losers that day, write down what each lost to.
8. **Play it in a playtest with a probe that prints numbers**, open and shut, twice.
9. **Say what was NOT seen**: anything in 3D cannot be benched in a story.

What shipped there: the pack staggered its three panels up onto a fading backdrop (inventory, then equipment 90 ms
later, then the card; 48 px over 0.4 s on the decelerate); the skill tree's opening had the shard tool's own 48
plates close into a wall over the eye, the page fading in over them and building itself. On the way: a window grown
out of a point read as the old gesture with or without its bounce, and a fade up from 96% was liked, then each
screen staging its own arrival beat moving the page as a whole.

### What "modern" came down to

- **Nothing in an entrance passes its mark.** Not the window, a panel or a tile: everything grows onto its size on the
  decelerate. The one flourish left is a purchase (§5c), a different moment from an open.
- **Decelerate in, accelerate out, the exit 20-50% faster than the entrance** (Fluent and Material 3 both). The
  published tokens as cubic beziers (checked against CSS's `ease`: 0.8024 at the midpoint): Fluent's decelerate
  `(0, 0, 0, 1)` for anything arriving, Material 3's standard accelerate `(0.3, 0, 1, 1)` for anything leaving.
  Material's emphasized accelerate `(0.3, 0, 0.8, 0.15)` held the screen still for half its close.
- **A FADE RUNS ON THE CLOCK, NOT ON THE MOVE IT GOES WITH.** Fluent's decelerate is 45% in after a tenth of its time;
  a fade tied to it was solid by frame 4 of 18, and leaving on an accelerate it stood still then vanished in two
  frames. Ease move and fade apart off one linear clock: in, the fade on `1 - (1 - t)²` over 80% of the time; out,
  an even fade from the first frame (our `Motion.Fade`, `ScreenMotion`).
- **Stage the arrival and lead with what the screen is FOR.**
- **Juice without bounce is sequence and density**: things one after another, many small things at once, and a
  handover that lands on one frame.
- **Blur is not available on the screen itself**: a GuiObject cannot be blurred; Lighting's `BlurEffect` blurs the
  world behind (so the HUD a screen pays into stays sharp), which a widget bench cannot show.

### The world steps back: blurred, and heard under water

While a screen that covers the world is up, **the world behind is blurred** (`BlurController`: 20) and **heard as if
under water** (`SoundsCore.SetMuffled`: an `EqualizerSoundEffect` on the bus, `HighGain` -80, `MidGain` -15), on with
the screen and off as it closes.

- **EASE WHAT IS PERCEIVED, OVER THE WHOLE ENTRANCE.** A high cut sounds fully muffled by about -30 dB, so a 0.4 s
  ease-out onto -80 was at -19 dB in three frames. Ease one AMOUNT on a sine in-out (0.6 s in, 0.45 s out) and map
  it: 80% of the amount walks the cut to -30 dB, the last 20% sinks it to -80. The blur on a 0.24 s ease-out did 14
  of its 18 steps in six frames; it runs a sine in-out over 0.5 s, 0.35 s back. Anything on a perceptual scale
  (decibels, blur radius, brightness) has its curve checked frame by frame in lune.
- **Muffle Effects and Ambience, never UI**: the screen being read still sounds close. Every Sound is authored onto
  one of the three buses.
- **A screen's own sounds go on the UI bus**, whatever their template was authored onto.
- **Both are held by REASONS, not a flag**: two screens overlapping each hold their own, and the world comes back only
  when the last lets go. **Only let go of a blur you took.**

### Staging panels: a CanvasGroup only while it moves

Build each panel as a layer the size of the whole canvas (everything keeps its place) and **lift it into a
`CanvasGroup` only during its entrance**, so it fades as one picture (dozens of layers faded one by one disagree);
the frame it lands, put it back and destroy the group (a `CanvasGroup` resamples and re-renders whenever something
inside moves).

- Panels are stacked by layer, so ZIndex decides between whole panels.
- **The window under staged panels is a bare fade**: a moving window moves every panel twice.
- **The first build is the open and every later build a re-sort**: an entrance staggers, a re-sort lands at once.
- **An entrance clock must survive its screen being destroyed under it**: check the canvas's `Parent` before putting
  a panel back (`The Parent property of Equipment is locked`).

### The screen shattering: the SHARD'S OWN PLATES become the screen

"The screen itself being shattered" meant the screen, not glass drawn over it, and a UI pane of triangles lost to the
ask: **"make the actual shards of the shard go into the places where the UI shards would be, so the actual world
shards are the ones that cover the screen instead of a UI image."** The tool's 48 real plates, thrown off by its
burst, each home (eased off the throw: one flight) into a cell of a grid hung 3 studs before the eye; the page fades
in over them; the close stands the wall back up and they fly home. What carries over:

- **A thin piece's face normal is the axis its offset is furthest along** (no orientation stored);
  `CFrame.fromRotationBetweenVectors(normal, zAxis)` turns it face-on, a random spin keeps the wall off a grid.
- **A triangle fills half its box**: draw it well over two cells across (worked in lune).
- **Pair pieces with cells by DIRECTION** (both read round one point, matched in order) so nothing crosses the
  picture; nearest first.
- **Hang it off THIS frame's camera** (`RenderPriority.Camera + 1`, the FOV read every frame), the wall in the page's
  own colour; **the Lighting blur softens 3D pieces too**, so blur only while open.
- **A square with a hard step in a 45-degree `UIGradient` keeps one half on a true diagonal**: a grid of squares cut at
  random is a field of triangles with no art uploaded. A story opens before its frame has a size: cut against
  1920x1080 until it has one.

### A screen that builds itself

The screen drives the clock and the body hands back `Reveal(seconds)` (how far it has built, whether it is whole);
the order asked for was "the lines and stars coming first": fractures running out of their middles, then planes of
light, then dust speck by speck, then the content.

- **New rolls get their own `Random`**: one more roll in a seeded sequence shifts everything authored after it.
- **Write directly while a build runs; bind only what is already bound**: 593 specks with a binding each would be 593
  effect nodes kept all session to animate half a second.
- **A body nobody builds is whole from the start**, so every other user and bench is unchanged.

### Benching a screen a story cannot mount

When a screen cannot be required in a story (§10e), bench its open with everything judged being the game's own call
(the window, the ground, the curves, their order), a stand-in built from the real data, **every copied constant
named in the header** as the second place to retune, and **the header saying what it cannot show** (the world). A
turned frame turns about its MIDDLE whatever its AnchorPoint says (§3): place a turned line by its midpoint.

### Pitfalls this round hit

Most are above (a fade on the move, the emphasized accelerate, a pane cut before its parent had a size, the blur on
3D pieces, a turned frame about its middle, a clock outliving its screen). One more: **an error at line numbers that
match no line in the file** is Studio having synced the module mid-edit; the next sync loads.

### Checking it: a probe that plays every variant

UI Labs only runs in edit mode with no way in from outside, so variants are played in a PLAYTEST by a client probe
(§11) that mounts the story, flips its controls and prints what it finds.

- **Read the controls' defaults off the story**: `if type(c) == "table" and c.ControlValue ~= nil then c.ControlValue
  else c` builds every source a story needs.
- **Print counts and transparencies, not pictures**: two bugs and a crash showed as a wrong number, none in a
  screenshot of a moment.
- **Sample inside the gesture and well past it** (0.1 s and 1.7 s), open and shut, twice: the second pass is where
  leftover state shows.
- **Play the REAL flow** too, set up from the server, with a client probe logging parts by name (count, depth, spread
  on screen, size, colour).
- **Studio is shared** (CLAUDE.md): output showing probes you did not write means stop, delete yours, and say the
  check was not done.
- **Let the game settle before sampling** (`task.wait(10)`): a tween sampled in a playtest's first seconds read as
  not moving at all.

### What it costs, and what was cut

- **Move many parts with one `BulkMoveTo`** per group (reused lists), not one `CFrame` write each.
- Write sizes only when the cell size changes; work a piece's face-on rotation out once.
- **A build writes only what changed share this frame** (a few of 593 specks, not all).
- **A panel is a `CanvasGroup` only while it moves.**
- **A muffle is one `NumberValue` tweened**, mapped onto the buses' equalizers in its `Changed`.
- New top-level numbers in a file near 200 locals go in one frozen table.

## 5p. A screen's keys, its backdrop, and what a press falls through

What wiring a screen to real items cost (2026-10-09).

### A card that follows the hand needs KEYS, and wears them

On a mouse the road to a card's EQUIP button crosses other things, each taking the card as the hand passes, so the
button describes something else on arrival. **A key acts on what the hand is on without the hand leaving it.**

- **The key's cap is drawn ON the button** (left end, the word centred in what is left): that is how a player learns
  there is a key. A refusing button dims its cap with its word.
- **Ask the one input-type module for the key picture, never work the device out again**: a PlayStation pad answers
  with Xbox labels until its first button press, and only a `Changed` from that module catches it. Require it by the
  path the game registered (a second copy has its own state).
- **A touch screen gets no cap**: hide the label on an empty image.
- **Pick keys against what is already bound** (interact, a weapon's special, a pad button already taken by the HUD).
- **The key is heard where the thing is known**: EQUIP and DROP in the card, CLOSE in the controller owning the screen.

### Closing a modal: Tab, Escape, the menu, and the backdrop

- **Escape cannot be taken from Roblox**: it opens the engine's menu. `InputBegan` still fires for it (already
  processed, so check before the `gameProcessed` return), and `GuiService.MenuOpened` covers the same press and the
  touch menu button. Close on both; the close guards against running twice.
- **The backdrop is one invisible `ImageButton` behind everything** (`ZIndex = 0`, `Selectable = false`) whose
  `Activated` closes.
- **A PANEL NEEDS A BUTTON TO STOP A PRESS. `Active = true` on a Frame does not**: a click on the doll closed the
  screen. Lay a handler-less `ImageButton` over the whole panel (`ZIndex = 0` inside it, `Selectable = false`) under
  everything it holds. Non-button things drawn over a panel are covered by it too.
- Still open there: a light drawn outside a card's edge is not a panel, so a press on it closes the screen.

### A hold that makes sure it was seen: `UI/HoldButton` and the save's notice (2026-12-19, rendered in rur, played in the lobby's Studio)

`GlobalClient/UI/HoldButton` is the one way anything is held: its `Clock` fills while held (ticks on the way up through
`uiSounds.Count`, drains back once let go short, `OnDone` once full), `Pointer` is the finger's and the mouse's half,
`Face` the white wash and bar over the button's face, `Ring` the ring as it goes through, `Words` its sentence
(`UI/KeyWords`) and how wide it is. HOLD TO SKIP
(`CutsceneController`) and HOLD TO CLOSE draw from it; a new hold does too, never a copy.

The save's notice (`SaveNoticeController`, story `tools/uimatt/SaveNotice.story.luau`, Moments Rest, Held, Let) is the
user's design for something that must be seen: in the middle of the screen over everything (DisplayOrder 40,000), after
the loading screen, a panel with no line inset round it (`Panel`'s `HasInsetLine = false`), closed only by a hold
(Space, Return, a pad's A, or the slab under a finger or the mouse; no EXIT, no B, no press on the dim). The benchmark's
open shuts itself, there being no B.

### A hold on a destructive press was tried and taken out

A drop held 0.5 s against a slip was removed on request: the wait was felt on every drop that was meant. What makes
the instant drop safe is that a slip costs nothing (the thing lands six studs ahead). **Before adding a confirm or a
hold, ask what the mistake costs and make THAT cheap instead.**

### A screen that predicts a move needs one honest answer from the server

The screen moves a thing on the press; the server answers every request with the WHOLE state, and the client compares
one signature string against its prediction (made with the same rule functions the server ran). A match costs
nothing; a mismatch rebuilds from the answer.

- **Count the answers still owed**: with several requests out, an early answer describes a state already moved past.
  Pass over answers while more are out; the last is the truth.
- **Compare by what a thing IS, not by table**: things rebuilt from every packet never match by identity; give each a
  key.

## 6. The face

BeACastleLord's UI face was Sarpanch (flat, chamfered terminals: the same cut its panels had), replacing Press Start
2P. Our fonts are `Theme`'s. What carries over:

### The family string is in TEN files, not one

A comment claiming one module is the only place a font family is named was already false. **Grep the family string;
never trust that comment.**

### Sarpanch draws ~20% smaller at the same TextSize

Caps were 0.550 of TextSize in Press Start 2P and 0.445 in Sarpanch: a face swap changes every layout's text size
(x1.236 there). **Retune per screen and look**, never a blind multiply: tight layouts want re-tuning.

### Roblox's TextSize is NOT the em

Never work a font ratio out from the outline: at Size 100 Sarpanch's `0` is 50 wide, where a font library says
0.699. **Measure with `TextService:GetTextBoundsAsync`.**

### Verifying a family actually resolved

A missing family does not error: it falls back silently but warns (`Font family ... failed to load`). To be sure,
compare its advance ratio with a family you know is bad.

### A drop shadow in PIXELS is not one shadow

Two labels with the same 2 px shadow read differently: 2 px is 8.77% of a 22.8 px glyph and 3.98% of a 50 px one.
**Ink round a letter is a SHARE of the letter**: shadow 0.0625 ("2 at 32"), outline 0.07 (our `Theme.INK_SHARE`).

1. **Pin it** in design px when the label is one fixed size or **wraps** (a measure reads the whole block's height).
2. **Else the measured share**, `TextBounds.Y / AbsoluteSize.Y`, written as a Scale: a ratio survives zoom.
3. **Else the caller's own `TextSize`**; a `TextScaled` label draws no gap for its first frame rather than a wrong one.

No guard against re-measuring: a vide `source` drops a write equal to what it holds. **Before changing a component's
default, check whether every caller passes the value**: then the default is dead code. **A picture's drop shadow is
the same share of the picture**: a mark's shadow picked against other marks landed at 0.035 of itself and read as
less shadow than the letters' while larger in pixels. A share is only a share of the right thing (§8b).

## 7. Proportional text: what broke and what did not

Two components claimed to need a monospace face; one did. **Check each claim on its own.**

### `rollingCounter`: never needed it

It measures the advance at runtime (ten zeroes at Size 100 / 1000), cuts each slot to it and **centres the glyph in
it**, which is what a tabular figure is; non-tabular digits still read because `0` is the widest. Its seed advance
must be the face's real one (a seed of 1 drew every counter twice too wide until the async measure landed): seed it
with the measured number for the weight used.

### `typewriter`: genuinely needed it, and now does not

A grid of `M`-wide cells printed proportional text with holes. Measure **every** character once at load (one
`GetTextBoundsAsync` each, off the critical path) and give each glyph its own advance; wrap and centre in pixels.

- **A space is `width("M M") - width("MM")`**: the measure trims spaces off both ends.
- Until the table lands every glyph is `M` wide (loose, not overlapping) and relayouts once.

### The reading pace is ONE number, and it lives in the component

80 glyphs a second (0.0125 s a glyph). Two screens had each set their own pace by eye (0.95 s against 1.37 s for one
sentence: **a difference a player feels and cannot name**), and the default nobody took was a third place for the
value to be wrong. A spoken dialogue keeps its own slower pace, rightly. **The test for whether two numbers should be
one: can a player see both in the same session and expect them to match?**

## 8. Authoring new art

BeACastleLord's face art was written by Python (`../BeACastleLord/Assets/ui/authorart.py`, `authorshapes.py`); ours
is rendered by `Assets/ui/rendered/build.py` ("Icons"). What carries over to any art written by a script:

- **Regenerate the shipped art and diff it** whenever the script changes: a byte-for-byte match is the check that
  the pipeline is still the same pipeline.
- **Author at 3 source px per design px and supersample x4, then box down**, or a 45-degree cut comes out stepped.
- **A nine-slice's corner cell is the whole bevel** (plus a glow's whole reach), which keeps it absolute through a
  stretch.
- **`ImageColor3` multiplies, so it can only darken**: anything lighter than a face goes in another picture.
- **Every constant the code shares with the art moves with it** (cell, cut, scale); a changed image is a new upload.

**An upload's id is a Decal's and `Image` wants the Image inside it** (§3). Ways to the Image id:

1. **`InsertService:LoadAsset` in a throwaway server Script** in a playtest, printing each
   `FindFirstChildWhichIsA("Decal", true).Texture` (one `task.spawn` each, an `ALL` line at the end: sixteen in about
   four seconds, out of order). `get_instance_properties` does not return `Texture`: it has to be a print.
2. **A story resolves them**: a story runs at plugin identity in edit mode, where `LoadAsset` and `game:GetObjects`
   work, so a bench holding decal ids can open them once and print `decal -> rbxassetid://image` lines.
3. **The REST routes are dead ends**: `assets/v1/assets/{id}` links nothing, `assetdelivery` is 403 for a group's own
   assets.

**Uploading needs no Studio**: a multipart `POST` to `apis.roblox.com/assets/v1/assets` with the `.env` key, a
`request` part (`assetType: "Decal"`, the group) and a `fileContent` part returns an operation to poll.

## 8b. Authoring a MARK, the icon a square wears

BeACastleLord's skill marks (`../BeACastleLord/Assets/ui/authoricons.py`, benched on the real squares by
`iconbench.py`) replaced two capitals a square: a pair of letters is READ while a map is looked at, and letters
needed a dark stroke to hold them off the sheet. The style is Bills Must Be Paid's (one solid shape, no outline, no
shading). Our icon rules are "Icons" in this file; these hold for any flat mark set.

### 1. Corners are CUT, so every vertex goes through `chamfer`

Every vertex is cut along both its edges (0.045 of the box): no round joins, no needle points. A mark is drawn at one
size, so its cut is a share of itself. Round joins on a cut-stone UI read as a sticker laid on it.

### 2. It is a MASK, not a picture

White plus alpha, so `ImageColor3` is its whole colour and every dim and drain run over it, as over the rest.

### 3. ONE WEIGHT, and it is measured

Ink share of the box ran 24.9% to 43.7% across the set; a set spanning four to one reads as some things mattering
more. **Check a new mark lands in the set's band.**

### Separation is a GAP, and there is nothing else

With no ink, negative space separates parts (0.07 of the box). The thinnest feature decides the smallest size the set
works at.

### The box, and the sizes it has to survive

Every threshold is a share of the box. Bench the smallest zoom too, so breaking up there is a decision, not a
surprise: at a "where am I" zoom a mark only has to stay one solid thing.

### A mark's COORDINATES are not its silhouette

A mitred stroke runs past its vertex by `half / sin(angle / 2)`: a chevron written between x 0.06 and 0.78 spanned
-0.024 to 0.899 and was clipped. **Solve the box, do not author it**: fit the bounds of what the mark adds, centre
them, scale down only if needed. **Then check the rendered pixels** (print anything over a quarter design px off
centre): a right fit and a right picture are two claims.

### Making one: the loop

Write the shape, render the set and print ink share and margins, bench every mark on the real face **in every state
it is drawn in and at both zoom ends** (a mark judged white on grey is a mark nobody sees), then look (§10c).

### The shadow under it: `Components/imageShadow`

A picture's drop shadow is the picture drawn again under itself, dark and offset (not an outline, not a `UIShadow`).

- **The same share as the letters' (0.0625)**: measured side by side, a mark shadow at 0.035 of itself read as less
  than the letters' while larger in pixels. Past about 0.08 it fills the holes in an open shape.
- **Default its colour to BLACK**: an ImageLabel's `ImageColor3` defaults to white, so an unset shadow hangs a white
  copy under the picture (a TextLabel's text defaults black, so text gets away with it).
- A caller's `Name` goes on one half only, or both halves share it.

### A second set in this style: the wave title's END PIECES

End pieces of a title are **flush at their inner edge** (that edge is what is pinned), so their box is authored, not
fitted, and read back. **Bake the fade into the alpha**: a `UIGradient` over the element eats the ornament with the
tail. One file serves both sides at `Rotation = 180` (not nine-sliced, no baked light, a half turn samples on the
grid), **placed by its centre**.

### A third set: the pack's SORT MARKS and the tile SIGIL

- A mark drawn small (19 px at 720p) needs a wider gap (0.11 of the box) or it closes up; facet cuts running to a
  point read as a letter V at 16 px.
- **Rarity sigils by SHAPE** (a side more each step) at the same **AREA**, not the same circle or outline.
- **A rectangle laid inside a cut face shows square corners past the cut** (§3): a layer is the silhouette.
- Status icons: §5l. Where a corner's join stops round an icon is measured off the pictures by the script and pasted,
  re-run whenever an icon is redrawn.

### Measure text with `GetTextBoundsAsync` when something is placed after it

`TextBounds` read before a font loads measures the fallback face: take TextBounds first and correct it with
`TextService:GetTextBoundsAsync`, which waits for the font, on every change of text, size or font.

### Uploading a SET, and where the id goes

One playtest resolves a batch (§8, the `LoadAsset` script). One set is one file of ids: authored, uploaded and judged
together, a batch pasted into seven files is a batch with one missed. A record without its picture keeps its old
look, so a set can be wired while it is drawn.

### Recipe: a new set of icons, end to end

1. **Author** with shared geometry, white plus alpha, fitted; print ink share and margins.
2. **Bench offline** on the real art at its drawn size and at 720p; judge the sheet before uploading anything.
3. **Upload** each file (group creator, a distinct display name).
4. **Resolve** the Image ids in one playtest; delete the script, stop the playtest.
5. **Paste** the ids into one table per set, commented.
6. **Probe**: mount the story (§11), check each picture `IsLoaded`, measure positions in design px.
7. **Keep the script and the bench in step with the code**; re-run and re-paste any table the code takes from them.

**Read a shipped picture back** once after an upload: `AssetService:CreateEditableImageAsync` and `ReadPixelsBuffer`
give the real alpha, so size and margins are measured on what Roblox has.

### What the bench duplicates by hand, and will eventually lie about

A bench carrying its own copy of the palette arithmetic, the hues and the shadow share drifts from the code (twice
already there). **A sheet drawn from stale constants is worse than no sheet**: check them when either side moves.

## 9. Migrating a screen from `panel` to `facet`

BeACastleLord's own migration between two of its components; nothing here uses either.

## 10. What is not done

BeACastleLord's open items for its cut-face screens (the prompt, revives, badge and marks probed but not looked at in
a running game, a blurred glow left, text sizes not corrected on every screen). None are this game's.

## 10b. What this costs

- **One source, many readers**: a padding read by four `UIPadding` properties is one derived value, not four (asked
  four times it registered 275 entries across a tree doing the work of 110). Any run of design-px numbers on one
  axis is one scale multiplied at the point of use.
- **A component built per item in a list must be able to BORROW its scales**, its own measurements included (a badge
  minted seven entries holding one answer; a light minted two each, 212 across 106 lights, 3 once borrowed). A
  component built once may register what it likes.
- **A reactive helper that registers a cleanup cannot be hoisted to module scope**: vide refuses a cleanup outside a
  reactive scope and throws at require time.
- **Do not give every node a shadow** when a pool of light already says it (54 extra `UIShadow`s).
- **A ViewportFrame re-renders every frame it is visible**, costing its geometry; the only lever is `Visible`.
- **Guard a per-frame write** (`math.abs(want - shown) >= 1e-3`), above all on a value that settles and stays.
- **A prop that CAN be reactive should not be reactive when the caller handed a constant.** Handed a getter, every
  property is an effect node standing for the run (60 nodes over a source nothing wrote); handed a table, plain
  writes. Resolve once at build time (`type()` check) and branch: a closure only where something can change it.

## 10c. Dialling a look: build the bench, don't guess

A bloom took five rounds and four were avoidable: what worked was a different tool, not a better guess. Reach for this
whenever a number is a matter of appearance (a glow, a falloff, a pattern's strength, a damping).

### Build a slider page, publish it, and read the numbers off

An artifact page with sliders over a live render of the real thing, **the reference beside it**, handing back the
constants to paste. One pass settled what four rounds of measurement had not.

1. **Model the runtime exactly, including its scaling.** A bar-height slider over a fixed-size glow gave numbers
   tuned at 72 px that drew twice the glow at the game's 35. If the bench cannot scale as the game does, it must not
   offer the control.
2. **The reference in the page, scaled to a matched size**, not another window.
3. **Depend on nothing that can fail quietly**: canvas `filter: blur()` read back by `getImageData` returns empty in a
   sandboxed frame with no error. Compute it (three box passes) over a silhouette computed arithmetically.
4. **Give it a status line**: canvas size, brightest value, derived numbers.
5. **Emit the constants, not a screenshot** (`GLOW_SIGMA = 12, GLOW_ALPHA = 0.52`).

### Draw the thing OFFLINE first, in twenty lines, before touching the game

A Python render the way Roblox renders it (same distance field, compositing, colours) and a one-dimensional solver
replaced five round trips through Studio with five seconds. **This style is analytic** (a bloom is an `erfc` of a
signed distance, a fill a half-plane), so a frame is a lookup table. Before uploading art or starting a playtest to
answer a question about a shape, write the twenty lines. **Render the OPTIONS, not one guess**: a taste call shown as
four panels side by side is answered once.

### A slider page has to model the STATE as well as the numbers

A page drawing one variant in one state earned "that isn't what's in the game". The page takes the component's
inputs (which face, how charged, which moment of a breath), its "shipped" panel carries the constants in the file now,
and **it changes in the same commit as the file**, or the next session compares against a stale reference.

### The eye beats the measurement, and by a lot

Three rounds fitted a bloom to figures measured off the reference, landed within two points every time, and were
visibly too much every time; the chosen one is flatter than all of it (figures off a screenshot of a screenshot do not
keep their absolute levels; two pictures side by side do). **Measure to find the shape of a problem, not to decide the
answer**: measurement proved the tail was the culprit, a rotated gradient's step landing at 57% not 98%, a blur pass
deciding zero pixels. It should not pick a number a person will look at.

### If you must measure a glow, measure in bar-heights

Two pictures are at different scales; compare a glow's reach as a share of the thing it surrounds, never raw pixels
(three rounds of "close" against one nearly twice too big).

### Say what the change actually was

Write down every retreat with its reason (a lit leading edge, a two-pass bloom, an inset crystal): the next session
will otherwise have the same good idea.

## 10d. Five rounds of "still happening", and the habits that would have saved four of them

Every round found a real, partial bug, so every round ended "still happening". The methods that found them, in the
order to reach for them:

### The CONTROL is where the bug shows

A halo poking past the cut was invisible on the octagon it was blamed on and obvious on the plain square beside it
("just compare a normal square with one without corners"). **Draw the simplest shape you have beside the wrong one**;
the difference is the diagnosis. That is why every bench draws a row.

### Measure the screenshot; do not look harder at it

All five rounds were settled by sampling pixels: a scanline **perpendicular to an edge**, one **diagonally out from a
corner**, the same pair on the shape beside it. Print the numbers (one px out: edge 21, corner 8 proved a blur
starves corners). **A difference you cannot put a number on is one you cannot tell you have fixed.**

### Reproduce the pipeline offline BEFORE uploading

Roblox's nine-slice is about twenty lines of PIL: corners at their own size, edges stretched on one axis, the middle
on both, and **all four corners shrunk together when two will not fit**. With it, "art or renderer?" is one command.
Render, look and measure art locally before uploading: every upload is permanent and Studio is the slow part.

### "Still happening" means a SECOND cause, not a failed fix

After a fix, **re-measure the exact number that was wrong**. If it is right and the complaint stands, look for the
next cause; "the fix landed, here is the number" stops both sides re-arguing.

### Do not guess twice at a taste call

Guessed twice, rejected twice; the third time five rendered options beside the thing to match were answered in one
line. **Rendering the options is cheaper than one wrong guess**, and a taste call is the owner's.

### A bench opens on what you want JUDGED

Open on the candidate, the control one button away, when the control has a known artifact (six of seven specimens
wearing the same bug cannot be compared through it).

## 10e. The bench that lives in the repo: a UI Labs story with controls

A story (`*.story.luau`, mounted by the UI Labs plugin in Studio and rendered offline by rur; ours are in
`tools/uimatt/` and beside their screens) draws the **real component**. Reach for one when what is judged is the
component's own behaviour (a spring, an entrance, a state change, a layout against the rest of the screen). Two
reasons to write one: **does this piece read against the others**, and **which of these pieces is right**.

**A COMPOSITION BENCH AND A TAKE-IT-APART BENCH MUST NOT MERGE.** One draws the shipped piece among everything else on
screen; the other sweeps the piece's own settings. Growing either toward the other costs both. A bench that compared
variants shrinks to the winner when the round closes.

### There are two story formats, and only one of them can have controls

**Function stories** (`function(target) ... return cleanup end`, the Hoarcekat shape) can never have controls.
**Table stories** can:

```lua
return {
    summary = "One sentence, shown in the preview. Rich text is allowed.",
    vide = Vide,          -- required: the library UI Labs should mount with
    controls = CONTROLS,  -- optional
    story = function(props) ... end,
}
```

`name` is accepted and ignored (the module's name is used). The story function is called **once**, in a stable scope.

- **Two rounds on one object are two FIELDS, not one list**: two row sets, one `Visible`, in the same slots, and the
  set not being swept stays live (a name or a getter: the game pays for its pick, the bench for all).
- **A bench for MOTION wants one at a time and a TIME SCALE**: an arrival is 24 frames, too few to judge; at a tenth
  speed it is 240. **Slow the component's whole clock**, so it keeps its own elapsed time and never reads `os.clock`
  (ours: `UiClock`).
- **A gap between two LINE BOXES is not the gap you see**: a 58 px number sits in an 81 px line box, so a padding of 2
  put 30 px between two lines asked to touch. Cut the boxes the layout stacks to the ink; a `TextLabel` still clips
  its line to its own rect, so the label keeps its full line box.
- **When two lines sit wrong against a fixed thing, move the TYPE, not the thing.**
- **A setting that picks one of a set is a `Choose` built from the table it comes from**, never a string box (a typo
  silently draws the default) or a second copy of the names.

### Controls come in two families, and only one of them is free

**Primitive controls are literals**: a `string`, `number`, `boolean` or `Color3` is the declaration and the default.
**Advanced controls are constructors** from the UI Labs package (`UILabs = "pepeeltoro41/ui-labs@2.4.2"` in
`wally.toml`, `ReplicatedStorage.Packages.UILabs`; signatures read off 2.4.2, the docs are a version behind):

| Constructor | Story receives |
| --- | --- |
| `Slider(def, min, max, step?)` | a number in range; **errors if `max <= min`** |
| `RGBA(def, transparency?)` | `{ Color: Color3, Transparency: number }` |
| `Choose(list, def?)` | the selected entry; `def` is an INDEX, errors past the end |
| `EnumList(list, key)` | the value of the selected key; the key must exist |
| `Object(className?, def?, predicator?)` | an `Instance` or `nil` |

`Number(def, min, max, step, dragger, sens)` gives a number bounds; `Ordered(control, order)` takes a control or a bare
literal and stamps its order; `ControlGroup(controls)` nests a set under a heading.

- **Still clamp the reads**: a bench should not trust a widget to be the only guard on an index.
- **A slider wherever the number has a real ceiling**; an invented range is derived from the game and says so.
- **A range that could collapse needs a floor** (`math.max(n, 1)`): `Slider` and `Choose` throw at MODULE scope.
- **Never hand-build a control table**: it is a copy of an internal shape.

### A control arrives as a `Vide.Source`, so read it in an `effect`

`props.controls["X"]` is a getter and can be handed straight to a property (`Visible = props.controls.Visible`).
`props.target` is the frame to mount into; an instance returned from the story is parented there.

### EVERY EFFECT RUNS TWICE, so a "fire on change" effect has to remember

Vide's strict flag is on below `-O2` and **evaluates every effect twice per update**, so an effect that fires an
event (a sting, a sound) fires it twice unless it compares against what the first pass saw. `effect` hands the
callback **its own previous return value**:

```lua
effect(function(last: number): number
    local hp = math.clamp(health(), 0, untrack(ceiling))
    readout.SetCurrent(hp)
    if hp < last then readout.Sting() end
    return hp
end, startHp)
```

An upvalue works too, as long as the effect **writes** it.

### UNTRACK EVERY PUSH INTO A COMPONENT: its setter may READ its own sources

A component's setter may read the sources it owns (to size shards, or to pin its springs, §5g). Called while
tracking, it subscribes your effect to them, and **when one is a spring the effect re-runs every frame it ticks**,
pushing again, re-pinning, forever: on screen, a picked slot replaying its pick over and over. **Read the settings
tracked, push inside `untrack`, and remember the last value** (a setter can be an event, not idempotent):

```lua
local push = untrack -- `untrack` under a name that says why

effect(function(last: number): number
    local index = math.clamp(math.floor(pickedSlot()), 1, slotCount)
    if index == last then return index end
    push(function()
        local id = bar.GetIdAt(index)
        if id then bar.Select(id) end
    end)
    return index
end, -1)
```

Do it for every push, not only setters that read today. Writing your **own** sources needs none of it, and a read in
the story body or a click handler subscribes to nothing.

### A control is not a button, and that is usually an improvement

There is no button control. **Make the event fall out of the state** (dragging a health number down IS the blow; it
is then both the trigger and the resting value), or, for the truly momentary, **a boolean whose every flip fires
once**.

### A SETTING NEVER DRAWS ANYTHING; it calls what the controller calls

A control's effect ends in the same call the controller makes, never a property write of its own (a bench that sets
`Visible` to show a state tests the bench). A number that cannot be required is copied with the file it came from
named: invented numbers test a state the game cannot reach.

### THE TARGET IS A FRAME IN A PLUGIN WIDGET, so it cannot hold a `ScreenGui`

Lift each gui's children into one plain `Frame` and destroy the gui; the lift is free and **its order is the stacking
order** (guis at one `DisplayOrder` sort as siblings).

```lua
for _, gui in guis do
    for _, child in gui:GetChildren() do child.Parent = holder end
    gui:Destroy()
end
```

### Vide's root frees STATE, not INSTANCES

`vide.mount`'s unmount leaves what it built, and UI Labs destroys nothing: `cleanup(function() holder:Destroy() end)`,
or every re-run stands on the last.

### MODULE state outlives the story, so put it back

A leaf state module keeps what the bench wrote for the next story: clear it in `cleanup`. UI Labs caches a story's
requires per load, so a bench and the component it mounts share the leaf module, which is what makes writing to it
work.

### A module-level connection that is never disconnected leaks ONCE PER RE-RUN

A component mounted once in the game never shows a missing disconnect; a story, the only thing that unmounts, leaks
one per re-run. **A story is what exposes a missing `cleanup`**: wrap connections in `cleanup` when a component goes
into a bench (safe when it is only built inside a `Vide.mount`), or write the leak down.

### A story cannot require `DataCore`, and therefore cannot require most Cores

A Core whose require chain reaches for `Players.LocalPlayer` takes the whole bench down: there is no LocalPlayer in
the edit session a story runs in. Safe: the data modules themselves, `ReplicatedStorage.Models`, Cores that require
nothing heavy (check the chain). **Mirror a Core's ordering rather than borrowing it**, and note that the rule now
lives in two places.

### Two things about a widget that are not the game

- **Pixel sizes come off the real viewport**, not the widget: scale lands right at any size, but anything measured in
  design px against `CurrentCamera.ViewportSize` is full-screen sized in a small widget. **Maximise before judging
  spacing** (§11's "a playtest's ViewportSize lies", from the other side).
- **`UserInputService` does not work inside a plugin widget**: take the pointer off the GUI's own `MouseEnter` /
  `MouseMoved` / `InputBegan` (better anyway, §5f). The package's `Environment` gives a real `InputListener`, the
  `plugin`, the widget (the only place a `Sound` plays in edit mode), and `Unmount` / `Reload`.

### Seed off the settings, not off a constant

A bench seeded at a tidy default and then pushed the panel's value fires an event on frame one (it opened on a hit).
Read the controls in the story body, seed from them, and hand the same values to the effect as its first previous
value.

### Open on a state that STAYS

A component that takes itself off screen in some state (a full readout hides) is opened part way, a real state that
holds still (§10d).

### Control ORDER: `Ordered`, or the names carry it

A literal control has no `Order`, and UI Labs' default sort is by order, so the panel comes out in hash order. **Wrap
every control in `UILabs.Ordered`**, numbered so the panel opens on what the bench is for (or in the order the pieces
are built, so panel and picture are walked the same way). **Name them for it anyway** (`Core: HP`, `Hotbar: lit
slot`): the sort mode is the reader's setting.

### Small things that cost a run each

- **A story must not yield.**
- **A throw at MODULE scope hides the story from the LIST** (a throw in `story` at least says so in the Output).
  Everything above the story table runs while UI Labs lists the folder, `controls` included: `FindFirstChild` rather
  than a dot, `math.max(n, 1)` on a count bounding a slider, no `require` of a module that might be missing.
- **An error in the story is CAUGHT, not raised**: what was built before it stays parented with nothing to take it
  down. Read the Output window, not the widget. (A function story's error loses the cleanup entirely.)
- **From outside Studio only `stylua`, `selene` and a compile check can run against a story** in the plugin; rur and
  `tools/uimatt/sweep.py` render and run it offline. **Say which was done** rather than implying it was opened in
  Studio.

---

## 11. How this gets checked

No automated tests. What works:

- **Lint.** `stylua --check src` must pass; `selene` on the files you changed. **Read selene's WHOLE output**: it
  reports an undefined global as an **error**, and `grep '^warning'` is blind to it (a refactor deleted a constants
  block, left three undefined globals, passed its own check and failed at mount with `[table index is nil]`). Check
  the `Results:` line. Neither linter sees a scope's 200-local limit, a spring that never settles, or a local read
  inside its own initializer (§5g): those fail only when the thing runs.
- **A playtest probe**: a temporary client script that mounts the thing, reads properties back and prints them
  (Architecture.md, "Studio, playtests and probes", has the Studio MCP rules). Delete it afterwards. Offline first: rur renders a
  story, ree runs client Luau.

### Put a probe in `ReplicatedStorage` as a `Script` with `RunContext = Client`

A `LocalScript` in `StarterPlayerScripts` usually runs, but twice in one session it silently did not (the game printed,
the probe's first line never came). If a probe prints nothing, suspect where it is parented before what it measures;
a `Script` with `RunContext = Client` in `ReplicatedStorage` is the fallback.

**A font question needs no client.** `TextService:GetTextBoundsAsync` works on the server, so advance ratios, cap
heights and "which digit is widest" are one server `execute_luau` call.

### A probe can MOUNT A STORY, with plain sources for its controls

`require` the story and call `story.story({ controls = ..., target = frame })` inside `vide.mount`, each control a
`vide.source(value)` named as the story names it, the target in a ScreenGui of the probe's own; unmount and destroy at
the end. Flipping a source is pressing the control. **Build every source from the story's own list**: a UI Labs control
is a table whose default is `ControlValue` (a bare value is its own default), so
`if type(c) == "table" and c.ControlValue ~= nil then c.ControlValue else c` over `story.controls`; a missing one
indexes nil. §5o's probe caught three bugs no screenshot would.

**Measure in DESIGN px**: divide every `AbsolutePosition` / `AbsoluteSize` by the canvas's scale so the numbers
compare with the code's constants. Useful reads: `TextFits` (false on a visible label = cut text), `IsLoaded` on each
picture, a `UIScale.Scale` sampled every frame for a gesture's peak and rest, `GroupTransparency` once settled.

### Tripwire's simulated mouse CAN hover, in a probe's own ScreenGui

Found under Tripwire (recheck with the MCP's `user_mouse_input`): a mouse `move` fired `MouseEnter` on a tile in a
probe's own ScreenGui (`IgnoreGuiInset = true`, high `DisplayOrder`). **The coordinates are SCREEN px:
`AbsolutePosition` plus the top bar inset** (58 in Studio): print both first. If a hover still does not fire, drive
the state the hover would set (mount the component alone with that state as a source, flip it, sample every frame).

**Log motion by printing only on CHANGE**: a `Heartbeat` probe printing a piece's values only when the formatted line
differs gives a fade's whole curve in a dozen lines.

### To play a screen the SERVER drives, fire the wire from a server probe

A server script that requires the server Network module and calls an event's `FireAll` with the ids the client expects
drives the client's real path without touching game state. Do not require a game Service from it (that hung
silently). A down fired this way costs the server nothing, so the server's own path still needs a real down.

### Measure an ORDER in frames, off one thing each side writes

"Does A happen on the frame B does" is a frame counter in a client probe's `PreRender` and one observable per side
(the revive's `CameraOffset`, the blast's first light). The answer was frames 599 and 600, which timestamps at two
decimals would have hidden. The probe's `PreRender` runs after the game's (connected later), so whatever the game's
step writes is already visible to it that frame.

### A playtest stops SLOWLY

A stop returns before the teardown is done, and Studio does not answer for 15-20 s while it tears down. Wait, confirm
with `get_studio_state`, then delete the probe or start the next run.

### Settling a COORDINATE SPACE takes one probe, and it must print all the candidates

The two mouse spaces in §3 were settled by one script that printed, on one mouse move: the event's args,
`GetMouseLocation`, `Mouse.X/Y`, `GetGuiInset`, and one button's `AbsolutePosition` under two ScreenGuis (one ignoring
the inset, one not). **Printing only the two numbers you compare** shows they differ by 58 and not which is wrong.

### A probe that SAMPLES will catch the previous event; POLL

A probe that bought a square and read the ring 0.35 s later always caught the PREVIOUS purchase's ring (the map holds
a purchase until its chips land). Wait for the old one to die, then poll each frame for the new one. **The tell**:
answers inconsistent across identical cases (two "nothing", one wrong) are measuring the clock, not the code.

### After a BULK edit, check what else moved

Deleting a comment block by matching its first and last lines swallowed a table and two constants between them: it
linted (they became globals) and failed at mount. After any edit that removes a range rather than an exact string,
grep back for what should have survived, and read the linter's errors.

### A probe measures the LAYER and ASSUMES the picture, so measure the picture too

Every probe for a badge read the element (size, slice, transparency) and passed while the screen was wrong: none
asked what was inside the image. Read it: `AssetService:CreateEditableImageAsync(Content.fromAssetId(id))` opens an
asset the place's creator owns, and `image:ReadPixelsBuffer(Vector2.zero, image.Size)` returns **8-bit RGBA, four bytes
a pixel** (`buffer.readu8(buf, (y * width + x) * 4 + 3)` is the alpha, not a float32 read). A scanline through the
middle gives the peak and, at half of it, the silhouette's edge (it cleared a badge's light in one run: 360x360, peak
0.518, edge at 0.200 of the width). Do it once after any upload of a mark, before re-authoring anything.

### A playtest's ViewportSize lies, so never trust raw pixels

A playtest can report `CurrentCamera.ViewportSize` as **1x1**, which collapses every design-px value to 0, and a
module that captured `CurrentCamera` at load can see a different camera from a probe reading it fresh (a round was
lost chasing a bug that was not there). **Print `ViewportSize` with anything measured in px, and design the probe so
its answer is a ratio** (the four sides agree, `Offset / scale` lands on the design number): a ratio does not care
what the viewport lied about.

### When the Studio bridge is unavailable

Most of the loop still works offline: render the story with rur and measure it (§10d), upload through Open Cloud
(§8), have a bench print the ids it resolves (§8). Never kill a server another session's Studio is connected to.

### A LocalScript in StarterPlayerScripts ran fine this time

The probe-placement advice above is the fallback when a probe prints nothing, not a rule that `StarterPlayerScripts`
never works (it is where CLAUDE.md puts probes).

### A playtest can wedge, and only a human can clear it

Starting a playtest before the last one's teardown finished (three seconds after a stop) left every later start failing
for the rest of a session, and five rounds went unverified. Stop after every playtest, wait for the teardown, fix a
broken probe while stopped, and if two starts in a row fail, say so rather than retrying.

Say what was actually verified. "Not playtested" is a fine answer; leaving it out is not.

---

## Last Wave: the retro run UI (round 2, 2026-10-29)

> **From here to "shared inventory and reward backdrop" is Last Wave's (Ballarc's) pixel-look UI**, element by element.
> None of its files exist in this repo (`pixelSlab`, `pixelFx`, `pixelMotion`, `vitalBar`, `uiSound`, ...), and its
> look (Silkscreen, stepped glows, staircases, no rotation) is not this game's. The full rounds, files and numbers are
> in `../Ballarc/UI.md` under the same headings. What is kept here is what transfers: method, motion, cost, input,
> layout, and the user's eye.

This first round restyled the whole HUD at once and was rolled back. **One element per round**: a round that touches
every screen cannot be judged or kept piece by piece (the vitals, next, shipped in three passes).

The motion rules it carried (5c, 5f), still good for any UI:

- **A thing you TAKE rises and is lit from outside; a thing you OPERATE holds still and is lit from within**: a press
  goes IN (a 0.965 squeeze, ~0.09 s, no overshoot). The rise and the light are two springs at two speeds (~0.28 s
  critically damped, ~0.12 s). Press-in and pop are separate springs; only the pick earns an overshoot and a burst.
- **An entrance is a timed curve, not a spring**: a screen of overshooting pieces reads as a toy.
- **A refusal is one hard knock that stops dead. An alarm breathes** (1.15 s cosine), never strobes: a lub-dub outline
  flash was tried and taken out.
- **Depth is a lip baked into the body, never a shadow floating under the box**: the floating shadow's depth was a
  per-look setting and one bar came out with half again the shadow of another at the same size.
- **A per-event shove raises a spring's velocity to a value, never adds to it** (`Pop`, not `+=`), or a burst of
  events stacks. **Measure a punch**: the first tuning peaked at 3% where 22% was wanted.
- **Do not build a kit ahead of the element that needs it**: this round ended with a kit and no element anyone wanted.

Bench facts: a story sets its own canvas scale at the widget's size while it builds (in edit mode the camera viewport is
the 3D view, so the first bench's pixels came out tiny); a bench reproduces the neighbours' footprint (the minimap) so
placement can be judged; a plate sized by Scale under an auto-sized frame ran to the bottom of the screen, and a
UIScale over a px-sized plate scales it twice.

## Last Wave: the vitals (`vitalBar`, shipped 2026-10-29)

The health and shield bars, redone alone after the whole-HUD round. The reference for every later element.

### How the round ran

1. **Bench first, game second**: four candidates plus the shipped bar as the control, and a "Mix" of four dropdowns,
   all hit by one fake fight so one blow lands on every bar in the same frame.
2. **The user picked per bar**, not one look for both (Neon on the shield, "more of a shield look"). **Ask what a
   Mix was set to**: the bench cannot report its dropdowns, and "the Mix" was its unchanged default.
3. **Delete the losers**, collapse the look axes to one word, and shrink the bench to before / after plus one event a
   gameplay moment.
4. **Fire every way the number can change in the game**, listed from the controllers AND the server before building:
   the max going up, overshield granted / hit / broken and the shield break were found only on the second pass.

### Drawn in Frames, snapped to a pixel unit

- **No uploaded art**: nine-slices whose ids had to be resolved and pasted drew as squares until then; Frames draw on
  the first run in any story.
- **A diagonal is never a turned UIGradient on a square**: its band ran into the square's side before the bar's bottom
  and ended on a hard vertical cut (measured off the user's screenshot). Draw it as rows.
- **A text stroke is a share of its LETTERS** (0.1 of TextSize, at least 1 px, not rounded), never of a layout unit: a
  unit-sized stroke was twice the weight on the smaller number. Rounding brings the mismatch back.
- **Size text off the element, then cap it to what fits INSIDE its well** with air above and below: 0.7 of the bar
  was right for health and filled all 12 rows of the thin shield, touching the edges ("should be inside"). Check text
  against the well it sits in, on the smallest instance.

### Fluid applies STATIC properties on a `task.defer`

Fluid only (vide applies static properties when `create` runs): a component writing properties by hand right after
creating them was overwritten by its own static props a moment later.

### The motion: its own clock

Plain spring tables (semi-implicit Euler, 1/240 substeps) on ONE module-level `PreRender` connection that exists only
while something moves: each element's `tick` returns whether it is still busy and is dropped when not. One time scale
slows every element and the bench's fake fight together. Draw imperatively once a frame, not through dozens of
bindings. The measured springs are in "Motion vocabulary" below.

### What every hit, heal and change does

- **Under a floor (0.2% of the bar) a change is a tick, not an event**: nothing fires. Under 1.2% nothing is thrown.
- **Rate-limit gains** (0.35 s): regen and lifesteal heal many times a second.
- **Low health breathes; a shield has no alarm**: it refills on its own, so an alarm would be on more than off.
- **A tail after the fill (overshield) moves on a spring with the reading's own frequency and damping**: the system is
  linear, so the fill's end plus the tail's length stays constant while a grant rescales the bar (a snapped tail made
  the bar jump). While a rescale runs, the memory copies the reading, so no damage band opens. A grant tops up to its
  amount and does not stack.
- A max going down rescales with no gesture.

### The raise (the max going up)

The server raises the max and heals by the same amount, so a full bar went from full to full and nothing showed.

- **Walk the value AND the max by one share**, `(v0 + dv*s) / (m0 + dm*s)`, so the share only moves from old to new: a
  full bar stays full the whole way (checked offline: 100/100 to 120/120 reads 1.000 at every step). Re-basing first
  and filling after slides the fill BACKWARDS on the event that made it bigger. Read the value live: the heal lands a
  frame or two after the max over the network.
- Charge (0.12 s), sweep (0.5 s), strike (flash, throw, rings, a "+N" that overshoots in, holds 1.5 s, lifts out); two
  raises inside one roll show their sum. From a max of 0 the fill follows the light.
- **The first `SetMax` opens the bar full and lands at once**: a bar seeded at a default (100) showed 100/120 when the
  max moved before it existed. Any later `SetMax` above the max plays the raise, so a run reset re-adding passives would
  too: pass `instant`.

### The bench

A generic UI Labs story, one `Do:` flip per event (graze, heavy hit, break, regen tick, big heal, refill, overshield
grant / hit / break, upgrade max, drop to low, reset), the fake fight off by default so an event can be watched alone,
and a time scale.

### What was tried and lost, and why

Cells (lost cells knocked off as blocks: busier than a solid fill at a glance), Arcade (a 60-140 ms white hit-stop and a
standing band: not picked), Neon on health (read as a shield), a turned gradient sheen (the vertical cut above).

### Checked, and how

Linted, springs and the raise simulated in `lune`, the sheen rendered as text offline; judged by the user on the bench,
never played by the agent.

## Last Wave: carrying the vitals look to the rest of the UI

### The look in one paragraph

Last Wave's: pixel-hard shapes (Frames snapped to one unit, ink outline, lit top row, shaded bottom row, stepped glows,
square particles) with modern motion (springs that are shoved, a quick reading and a slow memory, punches measured to a
percentage, flashes that decay). Not this game's look; the motion half is (§5).

### What to copy, and from where

What still applies off the pixel kit:

- **A glow ring under an opaque outline is wasted**: start rings outside it. A glow hangs off what is FILLED, not the
  box, so the light shrinks as the bar drains.
- **Clip a sheen to what it shines on** (`ClipsDescendants` on the fill).
- **The spring's value IS the scale added** (`1 + thump.X`): never multiply it down again (`* 0.03` made an invisible
  thump). Size the shove instead.
- **One clock module, alive only while something moves.** Shared pieces are lifted into the kit when a second element
  needs them, never built ahead.

### Particles: the checklist (every element so far got this wrong on its first try)

Three elements in a row shipped particles that vanished and came back, or popped out of existence. A particle is right
only when ALL of these hold; go through them for every spawn before calling an element done.

1. **It crosses ONE background for its whole life.** A light mote over a light bezel or glow is invisible and shows
   again over the dark well, so a particle crossing outline, bezel, glow and well blinks however smoothly it fades.
   Work out every layer the element draws (every glow ring at its largest) and find the outermost edge on the side the
   particle leaves from.
2. **It is born a unit OUTSIDE that edge**, not on the border or in the well. Only a particle the design pulls INTO
   the thing is the exception, and it still fades smoothly.
3. **It moves AWAY and never comes back.** Gravity pulled thrown confetti 44 units back through the bar it left. Light
   gravity under drag (40-60 units/s^2, drag 1.6-3) so it slows and hangs.
4. **It fades smoothly, in AND out** (in over the first 15%, out over the last 30%). A blink or a two-step fade reads
   as flicker.
5. **It lives long enough to be seen**: 0.35 s at least for a spark, 0.5 s for confetti, 0.6 s for a drifting mote.
6. **It is born where the element IS this frame**: particles parented outside a shaking or swelling element compute
   their birth from its current edge.
7. **Check it with numbers**: paste the particle's step into `lune` and run the worst case (slowest launch, strongest
   gravity, longest life); print how far back toward the element it gets. That is how the 44 units were found.
8. **A puff thrown as something disappears** may start at its centre: the body is gone that frame, so there is nothing
   to cross. It still fades smoothly.

A screen-wide celebration (the win box's confetti) may cross everything on purpose; an element's own particles may not.

### Text rules

1. `TextSize`, never `TextScaled`, worked out from the box: ~0.7 of the element's height, then capped to fit inside
   its inner area with air above and below.
2. Outline: a miter `UIStroke`, 0.1 of the TextSize, at least 1 px, not rounded (a share of the letters).
3. A face that sits low in its line box is raised by a measured share (Silkscreen: 0.075 of its TextSize).
4. **Check every size on the smallest instance.** The shield bar broke every text rule first; health never did.

### Motion vocabulary (measured, keep these numbers)

| Gesture | Use for | Numbers |
| --- | --- | --- |
| Reading + memory | Any value that changes (a bar, a fill) | Quick 4.1 Hz / 0.72; slow 1.1 Hz / 1.0; memory shoved back 2.2 per share lost |
| Flash | The frame something is hit or lands | White at 0.75, decays 14/s |
| Punch | A number that changed | 3.6 Hz / 0.32; shove 8 = +22% (a loss), 3.6 = +10% (a gain) |
| Thump | The whole element on a big moment | 2.9 Hz / 0.4; 3.2 = +10% (break), 2.9 = +9% (reward), 1.4 = +4% (refill) |
| Shake | A loss | Jumps 30 times a second to whole-px positions, decays 9/s, sized by the bite |
| Roll | A number counting to its value | 3.2 Hz / 1.0, printed rounded |
| Breath | A lasting warning | 1.15 s cosine on rings and a warming outline. Never strobe |
| Raise | A ceiling going up, a reward | Charge 0.12 s, sweep 0.5 s, strike (flash, thump, rings, a "+N" in, held 1.5 s, out) |

### How to run a round on the next element

1. **One element.** List every way its state changes in the game first, from the controller AND the server.
2. **A story with the shipped element as the control** beside the candidates, one fake source driving all of them, a
   `Do:` flip per event, a time-scale slider. Choices as dropdowns, each control its own order number.
3. **Candidates differ only on the open question**; offer a Mix of axes and ASK what it was set to.
4. **On feedback with a screenshot, measure it** (print the rows as characters) before changing anything: every size
   fix here was found by counting pixels, not by eye.
5. **Check numbers offline in `lune`** (spring peaks, sizes at the bench's and 1080p's sizes). A size that only fails
   on the smaller bench widget is still a bug.
6. Wire it, delete the losers, update this file, and say it was not played if it was not.

### Pitfalls this round hit, so the next one does not

| Pitfall | Fix |
| --- | --- |
| A spring target set after the springs step: the tick returns idle and sleeps before the move starts (a hover lifted only sometimes) | Set every target BEFORE stepping |
| A reactive guard that returns before reading a source (`if not isReady then return end` ahead of `read(props.Visible)`): the effect never subscribes, buttons stayed white until hovered | Read every source an effect depends on at its TOP, before any guard |
| `derive` at a story's top level ("cannot call derive without a parent scope") | Derives only inside the mount |
| `for _, x in { a, b } do` in a per-frame step | Build the list once |
| A tab hanging over a card's edge under covers sized to the card: half covered, its ink dark while the outline went red | The hanging piece's ink IS the outline's colour; it sits above the covers with its own dim |
| A banish that rebuilds the whole hand: every card dropped and revealed again | Keep the OLD table for each option the hand already shows, so the list keeps that item; build only the swapped one |
| A per-item landing sound right after the moment's own sound: heard as the moment twice | Low tiers land silent; only rare ones get a flourish |
| A size change on a FREQUENT event (a bar swelling on every gem): disliked | Size gestures only for rare moments; frequent events move light and colour |
| Something on the screen's edge that swells or shakes both ways: a gap opens at the edge | Grow and shake only away from the edge |

## Last Wave: the level-up screen (`upgradeCard`, `actionButton`, shipped 2026-10-29)

Asked for: the juiciest card, rarity told apart at a glance (a player read Godly's white border as the grey "New" one
at half a second a pick), and a rarity climb like the run's chests, with their sounds.

### What it is

- **Rarity reads by SHAPE, not hue alone**: a count of glow rings per tier, then motion (sparkles, breath), then a
  signature effect per top tier. New is a plain slab with no ornament at all, which is what separates it from the top.
- **The climb**: Common upward, one tier a step, each held `0.07 + 0.012 * tier` s, ChestJump at `1 + 0.05 * tier`
  pitch, the stat's value rolling by the rarity multiplier; the landing sized by the tier. A tease (one tier too high,
  then back) only below the top; the top is never teased. Three cards stepping in lockstep play ONE jump.
- **Never make the player wait for the show**: a click mid-climb lands every card and does not pick.

### Open on the bench

Settled: the cards climb together (the Cascade option was never picked).

### Pitfalls this round

| Pitfall | Fix |
| --- | --- |
| A UIScale on a top-left anchored frame grows right and down | Anchor what thumps at its centre |
| A child placed at (p, p) inside a UIPadding of p | Padding already insets children |
| UI sounds silent on an edit-mode bench | `SoundService:PlayLocalSound` when `RunService:IsRunning()` is false |

### Round 2 (2026-10-29): Secret above Divine, the left panel, the buttons

- **The top of a ladder gets the most unusual treatment, not the most of the same.** Secret should read as "something
  that should not be possible": a void whose glow is BLACK and darkens the scene, light pulled in, a glitch, a climb
  that stalls and breaks before it lands. Divine's signature (shafts of light) and Secret's (the void) are different
  KINDS of effect, so they never compete. The user corrected a Godly that outshone Secret.
- **A display name changes without touching the enum**: Godly reads "Divine" on screen; the enum, sounds, saves and
  config keys keep Godly.
- **A dark panel down a whole side beats a dark box**: the icon's recess read as a square pasted on.
- **A button has four moments**: hover lifts, press SINKS onto its shadow, release thumps and throws with a per-action
  icon gesture, and a press it cannot do REFUSES (red flash, knock, a refuse sound) rather than doing nothing. A held
  mode stays sunk and breathes.
- **An edit-mode bench cannot load run modules** that touch the ECS or wait on `LocalPlayer`: draw a copy of the old
  look as the control and feed the new component made-up data.

### Round 3 (2026-10-29): Divine takes Secret's old look, steady motes, bigger counts

- **A slow mote that blinks out reads as flicker**: drifting motes fade smoothly (fast debris may blink).
- **A count chip is a square** (an aspect constraint), ~0.4 of the button, centred on its bottom edge, letters fitted
  by height AND width for the digits it holds: 0.36 off the corner was too small, 0.52 too big.

### Shipped (2026-10-29): what the game draws, and what was learned

The rounds above are the lessons. Wiring facts worth keeping: each card's reveal is timed off its own slot, not off
when the list's deferred build lands; the input lock is unchanged; the buttons play their own sounds.

## Last Wave: the augment / ability screen (`rewardCard`, shipped 2026-10-30)

"Just like the level up, only cards without rarities." The one thing the user disliked in the old screen: **the
augment card's animated rainbow border made augments look better than abilities** (a flat gold).

### How the rounds ran

Five rounds: the remake, centring and colour, motes reappearing, a banish re-animating the hand, the tab under the
banish frame. Each is a lesson below.

### What it is

An upright card, a full-width darker panel across the top holding the icon, text centred (the user did not want it
left-aligned). The reveal is a face-down deal turned over one card at a time with a rising tick, since there is no
rarity to climb. Idle: every card the same breath, motes and sheen; flipped one after another, the sheens cross the
hand as a wave.

### What was learned

1. **Tell kinds apart by hue, never by effect.** Players read extra motion as value. Rewards without rarity get one set
   of ornaments; the kind is a hue of equal weight and a word (augments Teal, abilities Amber).
2. **A colour with no rarity meaning** for things that have no rarity: every colour is read against the rarity ladder
   first.
3. **The reveal follows what the thing has**: a rarity climbs; no rarity is dealt and turned.
4. **The moment's sound plays once**: the flips are a light tick, not a landing flourish.
5. **Read the server's hand size**: a bench hand bigger than the game's tests an overflow that cannot happen.
6. **A corner badge sits as far in from the side as from the top** (the user sees a one-unit asymmetry in a
   screenshot; measure it before replying).
7. **Drifting motes cross ONE background** ("Particles: the checklist").
8. **A banish swaps ONE card**: the server resends the whole hand; keep the previous table for every option with the
   same key so the list keeps those cards as they are; only the new one drops in, at once.
9. **A piece that hangs off the frame is part of the frame**: the tab kept its ink while the outline turned red, and the
   covers sized to the card cut across it. Its ink follows the outline, it draws above the covers, with its own dim.

### Also changed on the level-up screen by these rounds

Every fix above went onto the level-up card too.

### For the next element

1. **Feedback on one element is usually feedback on its sibling**: check the sibling every time and say what changed.
2. **Watch the flow, not only the look**: two of five rounds were behaviour on a gameplay event. Bench the events the
   screen gets after it opens (banish, reroll, a resend) as flips that behave like the game.
3. **Read the server before wiring**: the hand size and the swap-one banish were both decided there.

## Last Wave: closing a moment (the pick hold, exits, button entrances; 2026-10-30)

"The UI disappears right away and the player cannot see what he picked."

- **The screen holds 0.4 s after a pick** (the user went 0.9, 0.6, 0.4) so the chosen card's thump plays out. Only a
  pick holds; skip and auto-pick close at once. The hold is real time, since a solo moment pauses the game clock.
- **When adding a delay to a flow, find every other path that ends it**: the server echoed the player's own pick and the
  echo ended the moment, cutting the hold short.
- **Things leave as they arrived**: the losers first, the picked one last. A new moment arriving mid-leave finishes the
  leave at once rather than overlapping it. Presses are ignored while a button enters or leaves, and a leaving button
  keeps its colours instead of greying.
- Bug: a one-card hand marked the pick as slot -1, which dimmed the card you picked. Mark the slot clicked.

## Last Wave: the XP bar (`levelBar`, 2026-10-30)

The run's XP strip along the bottom edge: a gain lights a band at once and the fill runs into it; close to a level the
bar charges; a level strikes and the old fill drains away while the next climbs in; a lock drops a cage over it.

1. **A frequent event never changes the element's size.** XP arrives many times a second; a one-unit swell on big gems
   read as twitching and the user disliked it. Light and colour answer a gain; size is for the level.
2. **Something on the screen's edge moves only away from it**: the swell grows up, the shake never goes down.
3. **Size an element in units, not screen shares**, so every row is whole at any resolution.
4. **Detect an event from the raw value, not the share.** A level is the value going DOWN; the share also drops when a
   player joins (more XP needed), which must move the bar quietly. A value that drops for another reason (a run reset)
   needs an `instant` flag, or it plays the celebration.
5. **Read what the controller suppresses**: XP is ignored during a moment, so the bar never saw the value before the
   level; the "level waiting" state turning on IS the level.
6. **A screen-wide element keeps its instance count fixed**: pooled bars at a fixed pitch, segments that march
   (positions stepped, colours re-indexed), never a gradient rebuilt each frame or a piece per pixel row.
7. **The moment owns the sound**: the bar plays none.

## Last Wave: the ability hotbar and the mobile controls (`abilitySlot`, `touchButton`, 2026-10-30)

- **A cooldown drawn twice, on purpose**: a shade over the icon says how much is left (read on the icon you look at), a
  fuse lighting the rim clockwise from twelve says it is cooling at all (read from the corner of the eye). Neither alone
  did both.
- **A cast is a stamina chip**: a quick light spring and a slow dark one chase the shade, so a cast drops a light band
  the dark then eats; a recharge moves both together, snapped, so the readout never lags the clock. A bar that only
  slides says where you are; the chip says what just happened.
- **Detect a cast from the state, not the press**: every input path ends in the same cooldown / charges / active state.
  The press itself only gets the sink or the refusal, shown before the server answers.
- **A HUD that is always up is still at rest.** Every gesture answers an event; the one idle motion is the ultimate
  saying "ready", the one thing a player should notice without looking.
- **Sparks off a slot in a row go UP and away**: off the sides they cross the next slot, off the bottom the XP bar.
- **Frequent presses move light and position, never size** (jump is pressed constantly).
- **A row opens from nothing**: each slot's cell grows from 0, so a new ability slides its neighbours apart instead of
  the row jumping half a slot.
- **Keep the Instance names and API other systems look up** when rebuilding a UI (the tutorial found slots by path).
- Mobile: opaque wells and big light icons so they read over any scene, a hit area 1.15x the art.

### Round 2 (2026-10-30): the chest buttons, the top bar, the thumbstick

1. **An exit animation makes every transient state visible.** A button whose icon swapped as the mode passed through
   an in-between value showed the wrong icon for its whole shrink, and a mode cleared before its prop flashed the
   "open chest" button. Freeze a leaving element's look, and order writes so the in-between never exists (clean up,
   THEN clear).
2. **Layers that fade together sit side by side, not on top of one another**: nested opaque frames darken where they
   overlap as they fade.
3. **A full-screen modal wants `ScreenInsets = CoreUISafeInsets`**; the HUD keeps `DeviceSafeInsets`, which clears the
   notch, not Roblox's top-left buttons.

## Last Wave: the status strip (`statusTile`, 2026-10-30)

1. **Removing a list entry instantly kills its exit**: the list destroys an item the moment its entry leaves the table,
   so mark it leaving, wait out the animation, then drop it; a re-add in between cancels the drop (a token per id).
2. **Read a fill's meaning off the kind, not the number**: a buff's 0-1 is time LEFT (lit runs down), a charging dial's
   is charge still to come (dark runs down). Same pieces, opposite reading.
3. A dial that fires every few seconds never changes size on the fire.

## Last Wave: what the hotbar, mobile and status rounds taught (2026-10-30)

### Cost: a HUD element is updated 30 times a second, so skip what did not change

- **Separate "the number moved" from "the look changed."** Controllers push cooldowns 30 times a second; the first
  build repainted ~20 properties and woke the clock on every push. Build a short look key from the states that pick
  colours (locked, active, usable, hovered, pressed) and repaint only when it changes; draw the moving parts directly.
  Every property write is a reflection call, the same value or not.
- **A recharge snaps, a spend springs**: snapping costs no clock frame; only an event that should be SEEN wakes it.
- **Idle means asleep**: for every new element, ask what keeps the clock awake when nothing happens.

### Readability: what is still not as clean as it should be

Four elements built their own copy of one body; past the lift rule. Lift a shared body on its second user, not its
fifth.

### Flow: what broke between elements, not inside one

- **A UI fed by the server or another controller must survive their order**: a strike queued until the slot has entered,
  a token cancelling a drop when an item is re-added mid-leave.
- **Mobile feedback comes as screenshots of the real device**: check the ScreenGui's insets against Roblox's buttons and
  read sizes off the screenshot before replying.

### Editing big files by script

A Python replace anchored on `"\tend)\n"` matched an INNER `end)` and left a stray one behind. Anchor scripted edits on
text that occurs once (assert the count), and compile straight after.

## Last Wave: the quest UI (2026-10-30)

"Most people don't even know that they have objectives, it's really tiny", and Color Dance players not knowing they
lost or that they must stay on the colour until it changes.

### What it does

The objective became a card with a tab and a pip per altar; a running quest a card with a big countdown that is stamped
with its own result; Color Dance a panel showing the colour, when it is checked (a bar running out) and whether you are
on it now.

### What was learned

1. **Ask what the player cannot SEE, not what the UI shows.** Color Dance showed the colour all along; what was missing
   was when the check happens (the server checks at the END of a round) and whether you are on it. Both were knowable
   on the client and neither was drawn.
2. **A result belongs on the thing it is the result of**: a card that vanishes and a banner elsewhere read as two
   events; the card stamping its own outcome reads as one and can say what to do next.
3. **A loss that does not end the activity is shown for as long as the activity runs**: a 2 s ELIMINATED left
   eliminated players dancing for nothing.
4. **An always-up element players MISS may move at rest, rarely**: a nudge every 14 s (a sheen, the next pip blinking)
   is the fix for "nobody knows it is there", with size. "Idle means asleep" is about cost and noise.
5. **Point a flight at the thing**: read the target's AbsolutePosition, never a screen share that drifts.
6. **A freshly mounted list item has no width on its first frame**: effects that need it wait for the first
   AbsoluteSize.
7. **A content-sized panel measures its content**: lay the text out at the well's width with AutomaticSize Y, read
   AbsoluteSize back on change, size the panel round it.

### Round 2 (2026-10-30): tabs on the outline, centred scaling, centred text

1. **Anything that scales gets `AnchorPoint` (0.5, 0.5).** A UIScale grows a frame from its AnchorPoint, so a punch on a
   (0, 0) frame grows from the top-left and reads as sliding. Make the body the box being scaled, anchor and place it
   by its middle, hang tabs and rings off it.
2. **A tab sits ON the outline** (its middle on the panel's top edge), and is big enough to read (letters ~7 units,
   21 px at 1080p): tabs 7-8 units tall floated above the card with unreadable letters.
3. **A hanging piece's clearance is worked out at its WORST size**: the element's thump and the piece's punch together,
   plus the neighbour's glow (`lune`: a charges chip over the shield bar at rest was fine, at worst 14 px into it).
4. Names and descriptions read better centred.

Rounds 3-5: under a tab the text starts clear of it (the space the user wanted was inside the card, between the tab and
the text, not between cards); a card with a panel each side makes both the same square so the text is centred on the
card; a bar against the bezel is drawn in another tone or it merges with the outline.

## Last Wave: altar reminder completion (2026-11-05)

A reminder banner kept firing after the team had finished the objective: its timer checked each player's contribution,
never the team's completion. **Guard the event's producer with the authoritative completion state** (an early return
before the player loop), reuse the existing state and limits, and check the boundary (below, at, above) and a restart.
Styling alone cannot tell whether a reminder is still valid.

## Last Wave: what the quest rounds taught (2026-10-30)

### Shape: what the user corrected, so the next card starts right

**"More space" can mean two places.** Say which gap you will change before changing it, or change the one INSIDE the
element first: that is the one a single element owns. The rest is in the rounds above.

### Cost: what keeps this cheap

Every per-frame push is guarded: a bar redraws when its whole-unit width changes, a number when its whole second
changes, a check returns at once when its answer did not change. The clock sleeps at rest except for a warning meant to
be seen.

### Readability: what was lifted, and what is still copied

**Re-read new files side by side before calling a round done**: three elements built in one round copy each other more
than three built in three rounds, because each is written from the last.

### Editing by script, again

A regex swapping a whole function with a lazy `.*?` up to the first indented `end` stopped at an inner loop's. **Never
match a block's end by pattern; match the whole block's exact text**, assert it occurs once, compile right after.

## Last Wave: the clock, kills and souls, and the toasts (2026-10-30)

- **The clock's colour is the phase** (grey, gold past half, red in the last minute, the pick's countdown green to
  red), and entering a phase strikes. **A change the player caused is quieter than one that happened to them**: coming
  back from a pick only flashes, since late in a run it happens every few seconds.
- **Smooth light stays smooth.** A screen-wide glow rebuilt as stepped frames was rejected ("I liked it more how it
  looked with editableimage"): baked to a PNG and animated on the ImageLabel's properties instead. The pixel rule was
  for things on the HUD, not light washing the screen.
- **Where a notice sits decides whether it is read.** The stat-change feed was invisible on a phone (the right side is
  buttons and a thumb): moved to the middle above the hotbar, where the eye is. Map what covers the screen on every
  device before placing anything that must be read.
- **A stack that grows needs a cap and a merge**: the same stat adds to its toast (a flash, the timer restarted), at
  most four show and the oldest leaves early.
- **A row that opens from nothing hangs its content from the side it grows from**, or it draws below the stack while
  the row opens.
- **Split the timing logic from its drawing**, so a story can mount the drawing with a fake run.
- **Kills and souls never change size on a kill**; every 100 kills is a moment.

Round 2: **under a tab, move the text, not the panels** (the whole card sank). Round 3: **a toast is read, so its text
never moves** ("wobbles too much... hurts readability"): a change is shown by light; the arrival and leave stay, since
they happen before and after the reading. Round 4: **colour matches the art** (souls' chip was magenta because the
altar is; the souls icon is blue), and the kill streak became a meter with a decay bar on game time.

**The chips' fire (rounds 4-5), lessons:**

1. **A shove cannot make a big overshoot on a damped spring**: a velocity pop peaked at 1.17x-1.65x the target however
   hard (simulated), because the damping that settles it eats the shove. For a burst, START the value high and let it
   fall onto the target.
2. **Two effects side by side share the gap between them**: two fires reaching past their boxes met in it. A fire read
   THROUGH stays clipped inside its box, behind the number (the user's final direction: inside the number wells, no
   embers outside).
3. **A per-frame effect that only has to look animated can step**: 24 Hz in whole units, writing only the columns whose
   height changed.
4. **Fire reads as fire when its columns are CONNECTED**: independent per-column sines looked like an equalizer; a few
   crests lifting runs of neighbouring columns, with hot layers curling under each, make tongues.
5. A pool sized from the well's real width, not a fixed maximum, and chrome redrawn only while a spring moves: steady
   burning went from 44 writes a frame to 0 (mock assignment counts, not frame time).

**Round 6 (2026-11-01): the overtime bonus.** Past 00:00 the clock becomes a multiplier the run really pays. It **grows
sideways, never down** (the quest column is right under it), **snaps between 00:00 and +00:01** (the user's correction:
it first unfolded after "+" numbers showed), and has no seam between its two panels (read as a stray black bar).

## Last Wave: what the clock, toast and streak rounds taught (2026-10-30)

### Shape and look: what the user corrected

See the section above: smooth light stays smooth, read text does not move, under a tab move the text, colour matches the
art, place notices where they are read.

### Cost

Everything pushed every frame returns early when nothing it draws changed; the clock sleeps except for warnings meant
to be seen; a fixed set of frames for an effect lives the whole run behind one `Visible`.

### Readability: what was lifted, and what is still copied

The arrival and leave gestures were copied into eight elements, differing only in their numbers and what the end does:
one small shared piece (`Arrive(from)`, `Leave(onDone)`, `Step(dt) -> scale, busy`) each element calls from its own
step.
(This game's equivalent is `UI/ScreenMotion`.)

### Process

- **Files change under you between turns** (the user, or another session): read the current file before describing or
  editing it; never write UI.md from memory of what you built.
- A scratch script can vanish between turns: recreate it rather than assume it is there.

## Last Wave: the inventory and stats screen (`infoScreen`, `inspectCard`, 2026-10-30)

The inventory and stats with a card giving each weapon's, item's and passive's own name, description and numbers (hover
on PC, tap on phones). Thirteen rounds of screenshots, all on size, spacing, input and hover styling; the motion was
never sent back.

### What it does

- **The card answers "what does this do for me"**: a weapon's own computed stats, a passive's total and what the next
  level adds, an item's rarity and count. A stat row is inspectable too: its total plus every owned weapon's value.
- **Links**: inspecting a thing lights the stat rows it scales with; inspecting a stat lights the slots that feed it.
- **What changed since the last look is shown changing**: on open, slots whose key changed strike one after another and
  stat rows roll from the value last seen; a first `MarkSeen` keeps the starting loadout from striking.

### What the rounds taught, as a checklist for the next card or panel

Run this BEFORE showing a screen. Other sections cite these rules by number.

| # | The user said | The rule |
| --- | --- | --- |
| 1 | "make it bigger, take more space, icons bigger, text more readable" | **Start big.** A full-screen menu uses a bigger unit than the HUD, capped so everything side by side fits the WIDTH, with a floor for phones; a column taller than the screen scrolls. Check 1920x1080, 1366x768 and an 844x390 phone in `lune` before sending |
| 2 | "it comes back to where I clicked when I don't hover anything" | **A click is not a hover.** On mouse and pad the card follows the hand only; only TOUCH picks (`GetLastInputType() == Touch` at `Activated`). A pick needs a way off on every surface: the thing again, the card, the panel's empty space (a catch button under the content) and the world (a full-screen catch shown ONLY while a pick exists, so it never eats the thumbstick) |
| 3 | "the little squares for levels are unnecessary, levels go to the hundreds" | **No pips for anything unbounded.** `LV 3/10`. Check the late-game range of every number before drawing it as marks |
| 4 | "why does the image have a line on top" | **No decoration that is not on every sibling** |
| 5 | "does it keep clear of Roblox's top-left bar" | **Full-screen menus use `ScreenInsets = CoreUISafeInsets`**; a dim Frame must then overhang the safe area (`Size = UDim2.new(1, 1000, 1, 1000)`, centred) or the top bar stays undimmed |
| 6 | "too much space at the top just for the tab", "a little space at the bottom" | **Clearance is computed from what it clears, never a fixed depth**: text under a tab starts a unit below the tab's bottom; what the tab is not over starts at the side padding; bottoms leave a unit under rows, more under pieces that lift. An empty section ends under its header |
| 7 | "no need for separations between categories, it reads as blank space" | **No blank gaps between groups in a list**: order carries the grouping, zebra rows the rhythm |
| 8 | "this x should be little, like in descriptions" | **Every `x` after a number is small** (rich text `<font size>` at 0.65 of the label's TextSize, computed from the TextSize, not the laid-out label). Pass counts as data and let the drawer format them |
| 9 | "the scrollbar doesn't go with the theme" | **Never the engine's ScrollingFrame bar**: `ScrollBarThickness = 0` and the project's own scrollbar (`GlobalClient/UI/Scrollbar`), styled with the screen |
| 10 | "the little number looks bad", then "I liked it removing the strokes and infusing the number there" | **A slot's number sits in a gap cut out of its corner**, painted the panel's background, never in a box of its own (a boxed badge was tried and rejected) |
| 11 | "the darker stats don't change on hover" | **A hover must not depend on a background a row may not have**: set colour AND transparency, restore both by the row's own parity |
| 12 | "a slot lit by a hovered stat should use the white stroke instead of another" | **Under the hand, or linked to it, is the slot's OWN outline turning white**, never a second ring round it. A hovered row only changes its background |

Also from this screen:

- **A screen meant to be hovered frees the mouse on open and restores it on close** (the run locks it to the centre),
  unless another screen opened on top owns the camera.
- **A selected GuiObject eats the DPad**, so the screen's own DPad toggle cannot close it under a pad: give it a B
  handler and push / pop focus round it.
- **Split drawing from data**, with entries carrying a `GetCard` closure: the card is built only when shown, always
  fresh, and a story feeds the same drawing with made-up data.
- When a session is cut off mid-build, finish the pieces that make the tree consistent first and say what is broken at
  which commit.

### Cost

Idle is asleep; in a per-frame row loop a row reformats only when its roll stepped and rescales only when its punch
stepped (the first build wrote all ~30 rows every frame); nothing is written that cannot change.

### Process: run every tool from the REPO ROOT

`stylua` and `selene` find their config by walking up from the CURRENT DIRECTORY, not the file. From a subfolder StyLua
silently used its defaults (every one-line guard expanded to three lines) and Selene reported Luau types as parse errors
or panicked while printing "0 errors". `cd` to the repo root before every lint, format or compile, and read a sudden
parse-error count as "wrong directory" first.

### Readability: what is still not as clean as it could be

Two modules kept one width in step by hand; expose it from the owner once a second user appears.

## Last Wave: the end screen (`finalScreen`, 2026-10-30)

The game over / win screen. The leaderboard's run card showed MORE about a run than the end screen, and the end
screen's buttons and banners covered it. **The first thing a player sees must be the ranking among the players.**

### What it does

The title, the run's facts as chips, then the RANKING board deals its rows and runs the scoring race (rows re-sort live
and slide past each other, an overtake flashing the row and ticking higher the higher it climbs); then a run card for
one player slides in beside it (BUILD, STATS, DAMAGE tabs), chosen by pressing a row. A hold runs the reveal fast.

### The open question on the bench (answered)

Tabs, not one scroll: the user built on Tabs for four rounds; the scroll layout was deleted.

### What was learned

1. **"Integrate everything" is a reading order, not one sheet**: what everyone wants first, then ONE player's detail at
   a time, picked from the ranking itself. A table of everyone's everything is what "clutter" means.
2. **Rows that are buttons make every press `processed`**: an `if processed then return end` would have stopped the
   hold-to-speed-up exactly where the eye is. Only a key typed into a box is skipped.
3. **Send what another surface already gathers**: the build was never on the client, but the leaderboard's snapshot had
   it on the server; send it as ids.
4. **Generated network files are committed raw**: never StyLua them.

### Not done / debt

A text button the lobby would want stayed inside the screen; lift it with its second user.

### Round 2 (2026-10-30): the slots, the size, the centring, the chips

| The user said | The fix |
| --- | --- |
| "fix the build window" (slots drawn half a slot up and left) | **A component that centres its body in its own button needs the button sized** |
| "plenty of space at the bottom middle, make it bigger" | Fit the unit to width AND height, not to a cap |
| "the ranking entries are not centred" | Children of a panel live in its well; centre on the well |
| "FINAL RESULTS inside RANKING is unnecessary" | A label that has said its piece goes |
| "BEST and TOP look relatively bad" | Badges are outlined plates in the row, one width, against the value; rows taller to fit them |
| "the panels have padding top and bottom that could be used" | Content starts a unit under the tab's bottom (inventory rule 6); empty sections are left out |

### Round 3 (2026-10-30): header, middle, footer; nothing that says nothing

Badges set into a row have no drop shadow ("they should be IN it"); **the middle band is a hard box** between header
and footer (the buttons covered the panels on a phone); a list's panel is as tall as its list; an unlabelled bar was
removed; **a bare number is a guess, every number carries its word** (the score was read as a level); no hover that
tells nothing new.

### Round 4 (2026-10-30): the inspect card under the ranking

An info card goes in a free ZONE (the column under the board), sitting on its bottom, growing up, never past the footer;
with five players it rises over the list only while shown, rather than shrinking the list for good. For OTHER players
it shows what the run knows for everyone (damage per weapon), not the local player's live stats.

### Round 5 (2026-10-30): pad, phone, and the inventory's brackets

Every selectable wears an empty `SelectionImageObject` and shows its own hover look on selection; one marker frames
what a pad selects; **a rebuild under a pad moves the selection** to the new first item before the old one is
destroyed; shoulders turn tabs; touch never hovers.

### Pad selection everywhere (2026-10-30)

One client-wide marker framing `GuiService.SelectedObject`; a screen with its own marker sets its own empty
`SelectionImageObject` and is skipped, so nothing is framed twice. (This game: `UI/PadMarker`, Architecture.md "The
controller".)

### Review round (2026-10-30): what was optimised, and what is left

- **The race wrote everything every frame**: a row now compares rounded numbers before building any string, and
  writes position, scale and flash only when that spring stepped or that flash is lit (one more write as it ends).
- **A snapped spring reports no movement**, so a layout or resize redraws every row in full, or rows stay where the
  old layout drew them.
- **Moving a call into a function above its definition is a runtime error**: Selene's `undefined_variable` caught it.
  Run Selene after every move.
- A ~2,150-line constructor wants splitting by its sub-card; do it as its own round with the bench open.

## Last Wave: what the end screen rounds taught (2026-10-30)

On top of the inventory's checklist; run both before showing a screen.

| # | The user said | The rule |
| --- | --- | --- |
| 1 | "the first impression should be a ranking", "integrate everything without clutter" | **Stage a screen that has to say everything**: what everyone wants first, then ONE detail at a time, picked from it |
| 2 | "fix the build window" | **A component that centres its body in its own button needs the button sized**: read how its first user places it |
| 3 | "plenty of space at the bottom, make it bigger" | **Fit the unit to the screen, not to a cap**; check five sizes in `lune` (1519x853, 1920x1080, 1366x768, 844x390, 2560x1440) |
| 4 | "on mobile the buttons are on top of the panels: header, middle, footer" | **The middle band is a hard box**: compute the header's bottom and footer's top first; content shrinks or scrolls, and a minimum height that wins over the room is the bug |
| 5 | "the ranking's space on top and bottom looks awful" | **A list's panel is as tall as its list**; only a scrolling panel fills the height |
| 6 | "the ranking entries are not centred" | **Children live in the panel's WELL**: centre on the well |
| 7 | "FINAL RESULTS inside RANKING is unnecessary" | **A label that has said its piece goes**: name the phase in the panel's own tab |
| 8 | "the little bar under the name, I don't know what it is" | **An unlabelled bar is noise** |
| 9 | "the level should say lvl" (it was the score) | **Every number carries its word**: the misreading is the screen's bug |
| 10 | "BEST and TOP look bad", "no shadows, they should be IN it" | **A badge in a row is an outlined plate in the row**, no drop shadow, all one width |
| 11 | "the damage panel has no stylised bars nor strokes round the images" | **Every image and bar wears the screen's look**: a flat frame beside styled ones reads unfinished |
| 12 | "the scrollbar doesn't go with the theme" | Inventory rule 9 |
| 13 | "hover effects are clipped and tell nothing" | **No hover that tells nothing new**; keep a unit of air inside a scroll frame so a lift is not clipped |
| 14 | "hover information in the free space at the bottom left, fine with 5 players" | **An info card goes in a ZONE** and rises over the list only while shown; say which trade was made |
| 15 | (cards for other players) | **Show what the run knows for everyone**, and say so when some cards are richer |
| 16 | "controller navigation, mobile presses, the selection arrows" | Empty `SelectionImageObject` everywhere, own hover look on selection, the selection moved before a rebuild, shoulders turn tabs, touch never hovers |

### What a screen like this is built from, now

Drawing only, fed by a wrapper: a story mounts the drawing with made-up data, the wrapper owns data, localisation,
avatars and pad focus.

### Process

- Check the five screen sizes in `lune` after any layout change, from the same formulas the layout uses (a phone overlap
  came from an estimate that no longer matched the layout).
- Look for the surface that already gathers the data before adding a gatherer.
- **Never `git stash` to compare lint counts** in a tree holding uncommitted work: diff the warning list of the changed
  files.

## Last Wave: the pings, the minimap's frame and legend, the keys and the debug readout (2026-10-30)

The key hints and the debug readout stay WITHOUT a panel so they do not take attention; the pings got the real work.

### What the pings do

An arrival (from a third of its size, a flash, rings and sparks once nearly full), then a sonar (two rings 0.9 s apart),
then the clock sleeps: nothing loops for a ping's whole life, so long-lived markers keep no frame running.

### What was learned

1. **A billboard's size changes every frame the camera moves**: draw its content ONCE at a fixed unit and scale it with
   one UIScale (`fit.Scale = AbsoluteSize.X / canvas`): one write a frame instead of rewriting every piece.
2. **No CanvasGroup on crisp art**: it renders at its own resolution and softens it. Leave with a scale, not a fade.
3. **A pointer that must face any of four ways is four placements of the same pieces, not a rotation** (in the pixel
   look).
4. **Callers that pin in raw px do not know the marker grows**: the marker clamps its own middle inside its ScreenGui,
   so it fits at any size without touching the callers.
5. **A frame round something other UI hangs off goes INSIDE its box**: the minimap's new frame filled its container and
   the map was inset into it, so nothing placed off the container moved.
6. **A line pushed every frame is rewritten only when what it SHOWS changes** (compare in tenths before formatting).
7. **Keep translation templates whole**: a coloured number goes in as the template's value.

### Not done / what else in the run is still the old style

Ballarc's list; not this game's.

### Review (2026-10-30): what was optimised, and what is left

A marker built new for every ping (one can fire every 0.25 s) makes its instance count a per-ping cost: size its pools
to the biggest burst it throws (28 particles to 16), and reuse one marker per player if pings ever show in a profile.

## Last Wave: the pause banner, the hold ring and the aim dot (2026-10-30)

### What they do

A pause card with a big pause mark; a hold ring that lights clockwise and bursts when full; an aim dot that answers the
fight (a hit ticks its arms out, a crit on the diagonals in the crit's colour, a kill warms it, a hurt flashes it red).

### Wiring

The dot's owner subscribes to a signal the enemies' controller fires, rather than the enemies' controller requiring it:
the dot's owner waited up to 5 s at load for a developer-only gui, and a require from a hot controller would have
connected every enemy listener up to 5 s late for every player. This is the one case a new signal with a single
listener was the right trade.

### What was learned

1. **A restyle keeps what the old one did well.** The user preferred the old banner: the pause mark big in the middle,
   no line between title and text, monochrome because the pause turns the world grey. Write down the old layout and
   what its colours MEANT before redrawing; change only the drawing.
2. **A finish and a release are two calls.** The ring's best moment needs to know the hold finished; a controller that
   zeroes and hides on both cannot say so. Add `Complete()` (the revive card and the prop prompt hit the same thing).
3. **A per-hit reaction on something that never leaves the screen** is rate-limited (0.1 s), never stacks, and is gone
   in a fifth of a second, so it is only a dot between bursts. Take only the local player's events.
4. **A new require between controllers can move the load order**: read what the required module yields on at load
   before adding it to a hot controller; subscribe from its side instead.
5. **A shape's meaning survives a restyle**: "remake the radial, but make sure it is still a radial".

### Not done / what else in the run is still the old style

Ballarc's list.

### Review (2026-10-30): what was optimised, and what is left

- **Review the shared kit, not only the new file.** The biggest saving was in the kit: its rings hid their edges every
  frame, live or not (4 writes a ring a frame for every element that throws rings). A ring now remembers whether it is
  drawn and writes only on a change.
- A fade over many cells steps (six recolours, not one a frame).
- A screen that sits for minutes writes nothing on an idle frame.

## Last Wave: what the pause, hold ring and aim dot rounds taught (2026-10-30)

| # | The user said | The rule |
| --- | --- | --- |
| 1 | "I liked the paused menu before" | **A restyle keeps what the old one did well**: its layout and what its colours meant; a new accent colour needs a reason the user agrees with |
| 2 | "Yes, make the dot react to combat" | **Something always on screen answers in ticks**: rate-limited, never stacking, gone in a fifth of a second |
| 3 | "Remake the radial, but make sure it is still a radial" | **A shape's meaning survives the style** |
| 4 | "I don't see a story of the cursor" | **One story per element, named after it**, with a flip per thing that happens to it and a "running" toggle when it reacts to a stream |
| 5 | "Is it the most optimized and readable it can be?" | **Review the shared kit too**: read what its calls do on the element's idle frame |

### Process

- **Run StyLua on the files you changed, not on `src`**, when the tree holds someone else's work: it reformats theirs.
  `stylua --check src` writes nothing.
- **StyLua does not wrap comments**: check the 120 columns yourself (`expand -t4 file | awk 'length > 120'`).
- **After a restyle, grep the file for the old look's words**: comments describing the old version go stale first.

## Last Wave: the other players' cards (`teammateCard`, 2026-10-30)

The column of other players: the bezel in the player's world colour, health and shield on the vitals' springs, a badge
on the top outline, down / revive echoing the world.

### What it does

- **Use the colour the world already gives a player** (their outline, minimap marker and ping) so a card is matched to a
  body without a name.
- **Echo the world on the card**: a downed character turns to stone in the world, so the face turns to stone and a crack
  seeded by the id runs down it.
- **Someone else's events are quieter than yours**: a teammate's hit moves light only (a shake only past 15%); their
  ultimate becoming ready punches its own badge and nothing else; no sounds. Size is for joining, going down and a
  revive.

### What the rounds taught

1. **`Snap` moves the target too**: snapping a pop to 0 after setting its target to 1 left it at nothing ("I don't see
   their ultimate"). Snap first, then set the target; grep every `Snap` in a new element.
2. **"Centred on the stroke" is the middle of the outline's thickness**, not the box's outer edge; pick sizes that land
   on whole pixels there.
3. **Two pieces that say "what this player is doing now" are ONE piece that changes shape**: a pip on the side read as
   stuck on, a tab on top was a second place to look. One badge morphing between the ultimate's square and a word
   keeps one place, and the morph is the juice: one spring drives width, hole, colour, and the word shows only once the
   box can hold it (70%), hiding at once on the way back.
4. **Simulate a morph's frames, not only its peak**: at 3 Hz the word was in after 0.1 s, too fast to see the shape
   change; 1.8 Hz / 0.7 puts the word at ~0.17 s and the landing at ~0.26 s.

### Cost: a lasting warning keeps the clock awake, so every write is guarded

The first build rewrote ~150 properties a card every awake frame, fine for a 0.3 s gesture and wrong for a downed
teammate whose breathing keeps the clock awake. Draw in sections, each behind what it last wrote:

- **Gate on EVERY input a section draws from** (a badge gated on width and morph kept the old colour when one word
  swapped for another of the same width).
- **Invalidate after a layout or a new palette**, forcing the cached value to one that makes the next draw write.
- **Quantize to what is drawn** before the gate (a fuse 28 units round, so a 1/64 feed redraws identical pixels).
- **One more draw as a gesture ends**, so its pieces are hidden.

### Readability

Keep references to the pieces you made, never look them up by name.

### Process

- **Another session can rewrite UI.md under you** (this section once vanished while a parallel session saved its copy):
  grep for your section before editing it and fix it back without touching theirs.
- A shared kit can change mid-round: re-check the functions you call before calling a round done.

### Sizes and open points

Check unit-sized elements on a phone: an 844x390 phone rounded the unit to 1 px and the card came out smaller than the
old one.

## Last Wave: what a teammate is doing (`activityTag`, 2026-11-05)

A tag on each teammate card saying in icons what that player is doing (choosing a reward, holding an altar, charging a
quest circle), and on the spectated player the LIVE plate.

### What it shows, and where it comes from

Each activity from an event the client already gets or one small relay. A moment (a pick) shows over a lasting state for
1.7 s, then the tag returns to it; a timed fill that completes bursts, waits 0.5 s for what follows and tucks away if
nothing does, so a hold the server ignored does not hang.

### Cost

A settled tag sleeps; a countdown's fuse writes when its run crosses a unit; sizes that depend only on the unit are set
in layout, not in the draw; **per-frame network packets get an early out before world queries** (a circle at rest with
nobody charging queried every character 60 times a second for nothing). None of it was profiled.

### What this element taught (keep these)

1. **"Like the other one" means its exact geometry**: asked for the prompt's charge, the first cut drew a thinner copy.
   Take the original's numbers and scale only by the unit.
2. **Centre a drawn glyph's ink, not its box**, and check the slack is whole units at every size.
3. **Idle motion on an icon reads as a layout bug**: a one-unit "thinking" bob looked off-centre in a still. A lasting
   state moves light and colour, not position.
4. **A fuse that means time is that time's clock**: the choosing fuse first lapped forever; it is the pick's real
   countdown, with the colours the rest of the game uses for it.
5. **A lasting state's clock runs whatever is shown**: a moment popped over a countdown pauses the drawing, not the
   time.
6. **Stop being busy when there is nothing left to draw** (a countdown at zero waiting on the server).
7. **One check, in one place**: the registry already dropped writes for ids with no card.
8. **A spectator UI pinned to a HUD element should be that element**, not a plate reading its position every frame.

### Process lessons

- **Mocks use the real kit's constants**: a mock with its own value failed a check for the mock's reason.
- **zsh does not split an unquoted variable**: `selene $F` with a list ran on one bad path. Use an array or `bash -c`.
- Network codegen: back up the outputs, diff against the backup (a new event renumbers every later id).

### Open points

Ballarc's; not this game's.

## Last Wave: the self-revive card (`reviveCard`, 2026-10-30)

### What it does

Tap rapidly to get up: the card presses a unit and flashes on each tap, the bar steps a colour a quarter, the last three
seconds tick, getting up strikes and says REVIVED!

### What was learned

1. **A success and a hide are two calls, again**: the old controller ended a revive the same way as a pause. Grep each
   `SetVisible(false)` for what it MEANS before restyling.
2. **The input itself is the most frequent event**: a mashing player presses ten times a second, so the answer is
   position and light (a unit's press, a flash, a pitch), rate-limited (0.06 s), never size (the old 1.12x bounce).
3. **Progress can be told in colour steps**: the old gradient's meaning (getting closer) kept as a step per quarter,
   only upward, so a server correction across a line does not fire it twice.
4. **A press spring is simulated for how long it SHOWS, not how high it goes**: at 6 Hz a one-unit press showed for
   0.06 s; 4 Hz / 0.55 holds it ~0.1 s.

### Cost

Shown for up to 30 s with the clock running: every section writes only on change (the fill by whole units, the number
by tenths), and nothing reads `TextBounds` per frame.

### Review (2026-10-30): what was fixed, and what is left

- **A cache reset with one sentinel value**: no field may ever legitimately draw that value (two fields used -1 as a
  real value). Write the rule on the table.
- **Do not wake the clock on every push** when it never sleeps while shown.
- Comments say "you" for the player, or a role, never a guessed pronoun.

### Open points

Ballarc's.

## Last Wave: the chest (`chestReveal`, 2026-10-30)

The run's chest reveal over the world, with a sword pull, a gift opening, seal openings and Megabonk's chest as
references.

### What the references gave, and what was taken

- **The readout of a reveal is a SHAPE that changes, not a flash per step**: every rarity step is a heave and the gap
  between the doors is the readout (five identical flashes say nothing about how far along it is).
- **One beat must go backward**: one slip that slams shut makes the other heaves feel earned. Only one.
- **The light comes a beat AFTER the doors**: the swell first, then the spend; both on one frame read as one event.
- **Something stands up within a tenth of a second of the press**: nothing empty in front of the player.
- Not taken: anything that moves the camera or the player (a chest opens mid-fight), and words over the item before it
  opens.

### What it is

- **A world billboard is drawn on a fixed stage under one UIScale**, not laid out per frame, with room round its old
  box for what flies.
- **Read the rarity look off the shipped card**, never copy it: a copy drifts on the next round.
- **No sounds in a component the world plays for everyone**: the world sound is the chest's, near it; a UI sound would
  play for every chest anyone opens.

### The beats

Ballarc's (heave, roll with the slip, doors thrown off, swell then light, the take).

### What was learned

An idle element redraws only what changed; an opening burst flown in `lune` from its worst launch to confirm it never
comes back near the slot.

### Open points

Ballarc's.

### Round 2 (2026-10-30): streams of light, and far fewer squares

- **A world billboard has no floor or frame for particles to belong to: they read as noise in the scene** (a take threw
  some 40 squares at once). Keep particles on a billboard to the one moment that earns them.
- **Streams of light** (Megabonk's chest): a bar of even width pivoted at the item (a taper reads as a spike), light
  full at the base and gone before the tip, born, opening by a third of its life, held, closed (0.85 s +- 0.35),
  turning 34 degrees a second, bearings a golden angle apart, faint alone (opacity 0.45 at most) so the fan is loud only
  where rays overlap. In UI a ray is one Frame twice its length, centred on the item, turned with `Rotation`, its near
  half clear through a UIGradient, so it turns about its base. None while the doors slip; a full fan on the opening,
  then the tier's level.

### Review (2026-10-30): what was optimised, and what is left

- **An element that idles on its clock must not redraw on it**: work out `isMoving` and only then rewrite (an open chest
  cost ~40 writes a frame for nothing).
- **When drawing is gated on "busy", the frame something SETTLES counts as busy**: a shake that reset to 0 and returned
  idle on the same frame left a gated draw one step off for good.
- **Nothing string-shaped per frame**: count a typewriter's letters once when the text is set.
- **A sub-component gets its own file when it has its own state and clock** (a held button inside the reveal).
- **Cutting blocks out of a file by script**: a line-range helper stopped one line short twice. Cut by exact text, or
  compile straight after.

## Last Wave: the prop prompt (`propPrompt`, 2026-10-30)

The prompt over the nearest chest, altar or box: the prop's icon, the key's glyph, the souls it costs, a fuse round the
rim for a hold, a strike when used.

### What it does

The souls look was benched four ways side by side and the user picked the bare one (the first build, a tab, was
disliked). **The key does not move by itself**: an idle "press me" dip every 1.4 s was tried and disliked.

### What was learned

1. **The key is the glyph the game already has**, on a keyboard too: a drawn keycap was the first build and the user
   wanted the same picture as on a pad. (This game: the key stickers, `GamepadController`.)
2. A finish and a release are two calls (see the pause banner).
3. **Particles flying INTO a target are the one kind allowed to cross what they fly into**; give each the speed its drag
   brings to rest at the target by the end of its life: `(1 - e^(-drag * life)) / drag` of the distance.
4. **A jump needs a softer spring than a press**: the press spring (6 Hz / 0.8) never showed a jump at all
   (simulated); 3.2 Hz / 0.6 shows it for 0.12 s.
5. **A box centred on a grid keeps an even number of units**, or it lands half a unit off.
6. **Something that never stops being shown does not move by itself**: a key that dips on its own reads as a press you
   did not make. Idle life is light; motion answers the hand.

### Review (2026-10-30): what was fixed, and what is left

When a component keeps its clock awake while shown, grep it for `Wake` and keep only the calls that can come while it is
hidden.

### Open points

Ballarc's.

## Last Wave: the world bars (`worldBar`, 2026-10-30)

Health bars hung in the world (an escort's, a dome's), moved onto the HUD's bar.

### What it does

It arrives by dropping in and charging up from EMPTY; it is hit as the HUD bar is (its tab flashes but never changes
size: hits are frequent); it leaves three ways (broken: shattered and falls; won: gold and lifts away; faded), and **the
leave owns the adornee's lifetime**: callers destroy it when the leave is done, so it plays where the thing stopped.

### What was learned

- **A billboard bar is sized in PX, not studs**, with a minimum scale for phones. **Take the unit off the same floored
  scale**: floored sizes with an unfloored unit gave a 1 px unit and ~6 px capitals on a small screen; a small screen
  gets a thinner unit, never a smaller word.
- **A CanvasGroup redraws its texture on any change**: what sits in one does not shake, and every write is guarded.
  BillboardGui text needs a CanvasGroup on some phones, and a group round the bar clips what it throws, so only the
  tab's word sits in one, with room round it for its pop.
- **No number on a world bar**; a far one is carried by its arrow and minimap marker (`MaxDistance` 250 studs).
- A light word on a light fill washes out: put the word on the shade.
- Particles that outlive the leave are cut off at unmount: the longest mote dies before the leave ends.

### Checked, and how

Simulated in `lune`; never played. First thing to look at in a playtest: whether `ClipsDescendants = false` lets thrown
pieces draw outside the billboard's box.

## Last Wave: the tutorial card (`tutorialPrompt`, 2026-10-30)

- **One component, two hosts**: the same card over the character (an OFFSET-sized billboard, so it is the same size on
  screen at any zoom) and in a ScreenGui at the side.
- **Every change is a beat**: arrival, a phase change, souls filling; **a finished step is stamped on the card**, then
  it pops away and the next drops in. Anything set while the stamp plays waits for the next arrival, and the controller
  holds a phase change briefly so a full bar is seen.
- **Width follows the text on a spring**, relaid only on whole-unit changes; the holder is sized to the wider of where
  the card is and where it is going, so a shrink is not clipped.

## Last Wave: the win box (`winBoxScreen`, `winBoxCard`, 2026-10-30)

The end-of-run box opened card by card.

### Two card styles, one switch

Both styles take the same props and answer the same calls, so switching is one constant: a look to go back to is kept
behind the same API.

### Round 2 (2026-10-30): what the user corrected

- **Each reveal gets its own gesture** ("its own thing", not the run chest's doors): a slot REEL that scrolls, slows
  over its last pictures, ticks each, lands with a bounce; the card held for last stops a picture SHORT and nudges
  onto its prize (a slot machine's near miss: its one beat that goes backward).
- **A restyle keeps what was liked**: the luck and NEW labels went back to diagonal ribbons across a corner, the one
  turned piece, by the user's choice.
- "The tickets were simplified too much": a detailed shape drawn smaller is still the shape; do not reduce it to a
  glyph.
- "There is no confetti nor anything to celebrate": a restyle that drops the old card's confetti, bounce and rarity
  sounds loses what made it a reward. Keep them.
- **A display name is changed on every display at once** (Godly reads Divine everywhere a player sees it), never on some
  screens; keys (sounds, config, analytics) keep the enum's name.

### Round 3 (2026-11-01): the reel runs the whole card

The reel's window is the whole card under the band, so pictures come out from under it and leave at the bottom stroke
("don't cut it off where the name is"); a picture squashes and darkens away from rest and stretches with the measured
speed, so it reads as a drum; the ribbons' corner is a parameter. A module that indexes `Players.LocalPlayer` at load
breaks a story in edit mode, where it is nil.

### Round 4 (2026-11-01): the ribbons wrap the card

At least a pixel of card between two ribbons; the small `x`; ribbons clipped a unit inside the outline, so the outline
stays whole (on a card with no glow the colour ran to the edge and the card looked bigger).

### Round 5 (2026-11-01)

With one ribbon it takes the outer place; paper confetti, the same as the level-up's.

### Round 6 (2026-11-01): the ribbon stays smooth

**Never patch a turned frame with straight ones**: folds of straight frames (a rectangle, then stepped columns) always
cut across its anti-aliased ink. Redrawing the band as pixel cells was rejected too ("it was better before, a modern
retro look"). The ribbons stay smooth turned frames; whatever wraps them has to live INSIDE the turned frame. (This
game's ribbons: `GlobalClient/UI/Ribbon`, which clips at the card's outer edge instead.)

### What the Reel card does, beat by beat

Thrown face down out of the box, turns over, the band climbs the tiers, the reel stops a whole picture on, lands; cards
open lowest rarity first, so the best is always last.

### Numbers checked in `lune`

The reel always ends centred on a whole picture holding the prize from any fractional start; flight arcs stay on
screen; a confetti pool big enough that the largest hand plus the finale never reuses a falling piece.

### Open points

Ballarc's.

### Round 5 (2026-11-02): the snap, and a hand that fits the screen

Opening 50 boxes, cards appeared off to the side and snapped into the box before flying out, and the title and buttons
were huge with one card and tiny with fifty though the screen had room.

| What was wrong | The fix |
| --- | --- |
| A body waited hidden at its slot and was made visible on the frame it was thrown: the engine drew the slot first (§3, "A frame turned `Visible`...") | Keep it visible and park it off-screen until its flight starts |
| The chrome's unit followed the hand's | **The chrome has its own unit**, capped by screen height, the same for every hand |
| The fit was floored to a whole px a unit (3.27 -> 3 is 9%) | Size from the exact fractional fit; round only the pixel |
| Gaps that cost a big hand a column | Three rows or more close their gaps |
| The hand centred on the screen, leaving a band under the title | Centre it in the room between the title and the buttons |

## Last Wave: original confetti retained (2026-10-31)

After rounds of shine, shade, facets and shape experiments, the user chose **Before**, with no further appearance
changes: keep the original palette, dimensions and motion. **When the user picks the original, every experiment comes
out**, and a polish that changes its weight or movement is outside the choice. What stayed: one Frame a piece, a pooled
round-robin with an active list (idle stepping reads no Instances), colour and size set once a burst, a piece below the
screen no longer drawn.

## Last Wave: the kick menu (`kickScreen`, 2026-10-31)

- **A first press selects, the second sends.** "SENT" means a request: the row stays until the roster actually loses
  the player, and can be retried after five seconds. The server has no reply, so the menu never claims a failure it
  cannot know.
- **A thumbnail never gates a row**: an initial shows until the image loads, and stays on a failed request. Rows are
  keyed by UserId and reused when thumbnails arrive (two writes, no relayout).
- Removing a player moves pad focus to the nearest surviving row (or CLOSE) before its row is destroyed.
- Retries and departures run on cancellable real-time tasks, independent of animation speed; a pending request keeps no
  render loop.

### Round 2 (2026-10-31): centred heading, footer Close and visible portraits

**Missing portraits were a sibling-layering mistake**: a container left at the default ZIndex 1 under a sibling outline
at 2. An ImageLabel's own high ZIndex cannot lift it past an opaque sibling of its ancestor in Sibling mode: raise the
container.

### Round 3 (2026-10-31): unframed player images

Tried plain portraits; reversed in round 4.

### Round 4 (2026-10-31): frames on Kick portraits and inspect-card icons

The user's call per screen: Kick's portraits framed with a shadow, the end screen's ranking portraits plain, the hover
card's icon framed. Two pieces meant to touch share one x coordinate (a one-unit gap showed in a screenshot), and a
label is centred across the whole visible colour, not only the inner well.

### Round 5 (2026-10-31): controller navigation, ownership and idle work

- An explicit selection group: up / down loop through the rows and Close, the scroll frame and its bar are skipped,
  focus scrolls the selected row into view (after a resize too), and closing disables selection before the exit ends.
- **A focus stack push returns an idempotent cleanup handle** that removes its own entry even beneath another overlay;
  a control disappearing under a modal updates the saved references. (This game: `GamepadController.Screen`.)
- Unchanged fields and rosters skip writes and layout.

## Last Wave: score, reward and sound feedback (2026-10-31)

The end screen needed audible satisfaction as points and currencies counted up. Sounds.md owns the audio rules; these
are the UI ones. This game's screens ask `uiSounds` for theirs, whose ticks, gaps and climbs are its own (Sounds.md 8,
"One thing happening, one sound"): the numbers below are Last Wave's.

### Where the behavior lives

Ballarc's files. The pattern: counter cadence and pitch chains in the screen's drawing, a shared UI sound module
(cached templates, bounded repeated voices, edit-mode playback), a small pitch-chain util.

### A counter should sound like progress, then stop

- **Sound follows the displayed increase on the local player's row only**, at most once per 75 ms, never once per point
  crossed: a slow frame skips many values and replaying them all is a backlog, not satisfaction.
- Two currencies share a 140 ms cadence, alternating, each with its own pitch chain. Reopening resets every chain;
  leaving or hidden phases start no more ticks. Test an interruption mid-count, not only a full reveal.
- **A pitch chain**: arrivals less than 0.45 s apart add 0.01 to the multiplier, capped at 14 steps (1.14); a gap resets
  it. Multiply the template's own PlaybackSpeed, never replace it. A subtle climb, not a squeakier reward.
- The same cue within 30 ms plays once, so synchronized cards do not stack it; a fast repeated tick reuses a few voices.
- **A tick is judged with the animation and the music**: a 49 ms menu-like clip was inaudible in review, a 131 ms coin
  blip read. Nonzero Volume and a successful load prove nothing.
- Same-frame pickup arrivals are batched, so a crowd of drops is not a stack of voices.

### Choose and mix for the meaning of the event

- Reward confirmations may be tonal; dashes, impacts and ultimates need their own material and force (a little song or
  boing is not right because it is retro).
- Match levels with gain on the Sound instances, never by editing the source files, and review beside the game's
  existing audio (the first balanced additions were still far too quiet).
- Keep a power hierarchy: small repeated ticks under completions and payoffs; a stronger event needs body and attack,
  not a longer tail. A visual's duration does not set the sound's.
- Sound goes with visible meaning (landings, completed reveals, confirmed claims). A sound in a callback that also runs
  on stop doubles an action: audit the whole lifecycle before adding a cue or replacing a voice the user likes.
- Every Sound template and clone has the right SoundGroup (UI, Effects, Music).

### Review without repeating the setup mistakes

1. Reproduce the exact count, claim or interruption in the real component or story: replay, large jumps, simultaneous
   currencies, another player's row, closing mid-count; cleanup stops new work.
2. Expected values come from the current source and manifest, never an old report or a scratch probe.
3. Distinguish offline layout and assignment checks from a renderer or mix test, and say which was done.
4. A Studio probe is temporary, deleted after its first output has appeared; never enable loadstring, change saved
   data or reconnect Rojo to make a presentation test work; say when one ran during a user's review.
5. Numerical matching and controlled playback do not replace the user's listening round.

## Last Wave: shared inventory and reward backdrop (2026-10-31)

Last Wave's lobby and run screens, rebuilt in its pixel Slab kit (`pixelSlab`, `pixelMotion` in `../Ballarc`). The
pixel look does not apply here; the engine facts, motion numbers and checklists do. Module names below are Ballarc's.

- **One dim shared by several screens.** Each owner requests it on its own (`SetBackdropActive(owner, on)`); the
  drawing reads the final request set on its next frame, so opening two never stacks darkness, closing one keeps the
  other lit, and a handoff between queued rewards never restarts the fade. Exponential fade (0.08 s time constant)
  both ways, reversing from the current opacity; settles in ~0.43 s at 60 Hz and sleeps when settled or hidden.
- **Layers are one named table** (`RunUILayers`), never per-screen guesses. Teammates' health stays above decision
  backdrops; spectating raises it again, and a reset to layer 0 hid it behind decisions.
- **Roblox still sends `MouseEnter` to buttons under a non-blocking dim.** Dimmed buttons turn off
  `GuiButton.Interactable`, clear hover / held press / description, and guard their callbacks from the first
  request until the last fade-out ends. New buttons inherit the blocked state.
- Pad across side panels and cards: native links self-loop at the edges so a mapped DPad action cannot also move
  focus; a toggle key reads its live binding even when GUI navigation marked the input processed.
- A tooltip anchored to a sliding panel follows it through its last settling frame: update only the anchor
  (`SetPosition`), never re-reveal.

## Last Wave: the settings menu (`settingsScreen`, built 2026-11-01, unjudged)

- **A screen drawn in both a SurfaceGui and a ScreenGui sizes everything from its own `AbsoluteSize`** (a SurfaceGui
  reports canvas pixels), never `TextScaled` (a line fits its box, not the design) or a viewport-based scale helper.
- **A drawing a story mounts must not require a controller that indexes `Players.LocalPlayer` at load** (nil in edit
  mode, so the story fails to load). Split drawing and wrapper; the wrapper passes callbacks in.
- Juice by event, worked out on the real spring solver in `lune`: open rises 4 units from 94.5% with the dim to 55%
  and rows staggered 0.03 s; a tab's plate stretches its leading edge on a quicker spring and snaps shut; a switch's
  knob stretches toward the far end and lands, on thumps +5.6%, off is smaller and lower; a slider ticks each step
  with pitch climbing 0.82 to 1.3 and thumps at either end. No particles where a spark would cross a row.
- Pad: one stop per row; held left / right steps after 0.32 s, then every 0.075 s, polled with `GetGamepadState`
  (an event-cached stick sticks on a phone's pad). The clock is awake only while the pad rests on such a row.
- Pitfalls: a spring `Snap` that also sets the target parks the part there (snap, then reset the target); a control
  holder left at ZIndex 1 draws under the row's opaque outline.

### Round 2 (2026-11-01): pad in the run, scrollbar, key glyphs

- Focus opened from the top bar did not land: push a focus layer and re-assert on every `SelectedObject` change
  while open.
- R1 is Jump at `High`: a tab cycle binds at `High + 1`. A full menu sinks `Thumbstick2` through
  ContextActionService at `High + 1` (the camera reads the stick through CAS; a list scroll polls
  `GetGamepadState` and still sees it). Another controller's DPad key fires even when GUI navigation processed it:
  gate the run's keys while a menu is open.
- Key glyphs sit centred on the top edge of what they act on; L1 / R1 at the ends of the tab row.

### Round 3 (2026-11-01): binding anything, one slot at a time

- A key listen must take processed input (every pad button is processed while a menu holds the selection); B and
  Escape cancel. One module-level listen ends the one before it.
- Mouse buttons and the wheel bind too. The wheel has no KeyCode (custom values) and a notch is a press with no
  release: held actions ignore it.
- While listening, a transparent shield covers the screen so the bound click does not press what is under it; no
  re-listen within 0.3 s (the pad's A is both a key and "select"); a bound DPad press puts the selection back.

### Round 4 (2026-11-01): the top bar, for real

**`IgnoreGuiInset = true` switches `ScreenInsets` to `DeviceSafeInsets`, and Vide applies properties in hash order**,
so a ScreenGui listing both lands either way. Set only `ScreenInsets`. A dim that must cover the strip behind the top
bar is its own full-screen `ScreenInsets = None` ScreenGui one DisplayOrder below the panel's.

### Music switch hover ownership (2026-11-06)

A row with several hit targets owns the SET of hovered targets: only the last target's `MouseLeave` releases the
row (a child's leave is not the row's; the parent sends no second `MouseEnter`). Mouse hover and pad focus are
tracked apart and keep each other alive; a late `SelectionLost` from another stop cannot clear the current one;
touch-generated mouse enters are ignored. No coordinate hit tests, no polling. Hover never changes a setting.

## Last Wave: the lobby's stash, top bar, tickets, dropdown and scrollbar (built 2026-11-01, unjudged)

The first page in the new kit, and the shared pieces every page uses. Each shared piece kept its old API, so a dozen
pages took the new look with no call-site change: restyle a shared part, not its callers.

**A payout, beat by beat** (the collect recipe: UI.md 5j). Press: the button sinks (no sound of its own: the payout
is the sound). Send: the counter holds its number. The server's answer: the slot crunches, the button strikes, 6 to
20 pieces (one per 25) are thrown round the slot against drag (k = 7), hang, and boomerang into the counter on placed
landings 0.42 s to 1.12 s, gaps closing from 193 ms to 38 ms. Each landing releases its slice of the number, swells
the counter (peak +5.5%, under 0.2 px a frame) and ticks up a pitch chain; the last strikes "+N" and the banked
sound. Pieces stolen by a newer burst pay out at 1.6 s; a hold nobody releases lets go at 2.5 s (a refused claim).
Pieces pop in white and leave a fading two-frame trail.

- A drawing the story mounts cannot require the focus controller: split it (as settings).
- A page whose `Visible` is written twice on one open (the lobby's, then its own appear) must ignore the repeat, or
  it deals twice and pushes its pad bindings twice. Reset selection on hide.
- `select` as a local shadows the builtin (Selene `must_use`).
- A dropdown takes its unit from the screen, not the row (a 48 px row in a big canvas gave padding that ate the
  words). **Strip rich-text tags before fitting text** (a fit counted tags as letters and drew dots).
- Touch: no hover; tap picks, a second tap within 0.35 s acts; a tap elsewhere closes the open menu.
- **Colours under a place's colour correction**: measure a screenshot's pixels against the source values with PIL
  and fit an inverse; a nearest-colour search stuck in local minima. The fit also tinted greys (olive, then blue):
  strip near-greys' tint before correcting, target R = G = B.

### Scrapping updates in place (2026-11-06)

A grid keeps its slot pool and diffs what it is given: a partial change updates one stack, an emptied stack makes
the survivors slide along their row and only row crossings pop into their new cell. Replaying every trailing slot's
entrance read as a rebuild. Full-grid entrances belong to opening and category changes. Snapshot changed input
cells (a story mutates its tables); a second change starts a slide from the survivor's current position.

### Round 2 (2026-11-01): the lobby's colour, the ticket, sizes for a thumb

Sizes for a thumb: tabs 0.85 of the bar with 8-unit words, the readout as tall as the tabs, bottom buttons 21 units
with 9-unit words, no cap on slot size (six columns fill the panel). A carousel's word is a full well-width swipe,
one word in and one out, the way the list moved.

### Round 3 (2026-11-01): one tickets readout for the whole lobby (`ticketsWallet`)

Reported: the balance looked different on every tab, because each page built its own copy at its own size. Now one
instance over the pages, placed from the screen (top right, level with the tabs), shown or hidden per page; tab rows
slide left just enough to keep clear of it. Every change plays on it wherever it came from: a gain strikes (flash,
+9% thump, rings, "+N", sparks, a glint across the number), a spend dips -7%, drops "-N" and sheds; a change while
hidden plays 0.22 s after it pops back in; a held payout is never doubled. Rules: the recipe below.

### Round 4 (2026-11-02): gold, glints, and the number printed on the face

Picked on the bench: the gold ticket; a gain throws square side sparks and pixel glints round a soft bloom; payouts
fly as glints. Rejected: a pill with a hopping icon, idle twinkles on a resting readout, ticket-shaped and cut-gem
pieces, and a dark well in the middle of the ticket ("a black box").

### Recipe: a readout every page shows, and the payout that flies into it

Four rounds of predictable corrections. Do them up front for any currency, counter or status more than one screen
shows.

**One of it:**
1. **Mount ONE instance above the pages** in one fixed spot; pages reach it through params (a box for tab bars to
   keep clear of, a `Counter` for a page that pays into it). A component each page sizes and places itself changes
   shape between tabs, and the user reads that as different things.
2. **The same drawing smaller is still the same component** (reward amounts). Grep every caller and look at each at
   its real size, including the odd one out (day 7's bigger cell).
3. **One flight for every payout.** Screens throw it; none keeps its own pieces. The caller `Hold`s the counter
   before the balance changes, or the number rolls in ahead of the pieces.

**A drawing that sizes itself from its box:**
4. **Fix the row count and take the columns from the box's proportions**, then the biggest whole unit that fits
   (`rows = 14; columns = round(rows * w / h); p = floor(min(h / rows, w / columns))`). Rounding the unit from the
   height and flooring the columns gave one 2:1 box anywhere from 21 to 40 columns. Check in `lune` that every box of
   one shape prints one grid.
5. A threshold on the grid (stubs, notches) is set so the shapes in use land on one side of it.

**The look:**
6. **No dark well in the middle of a coloured object.** Print the number on the object's own face, white with an
   outline. Dark wells are for slabs and slots, not a thing that is one colour.
7. Picked and rejected: see round 4 above.
8. "Shiny particles like BeACastleLord's" means 5j's collect pieces with that game's sprites (both games upload under
   the same group, so its ids work with no upload): the glint (`105849311096915`, `Assets/effects/runes/images.json`
   there) with the glow dot (`95624436217204`) behind it as a halo, a streak along its motion (a Frame with a
   `UIGradient` fading to its tail, turned to the heading), an `easeOutBack` pop-in over 0.08 s, a twinkle,
   shrinking to 45% and whitening over the pull, fading over the last 6%. That repo's UI.md, "The shape of a
   satisfying collect" to "Building it so it stays cheap", is the same recipe.

**The bench (one round, not three):**
9. One story with **every axis its own `Choose`** (look, palette, burst, idle, flight pieces) so they mix freely,
   `Do:` flips for gain, spend, refused and a payout, and a time scale. Show the readout where it sits **and** at
   every other size it is drawn.
10. A look change rebuilds the bench and keeps the state. Vide's unmount only releases the scope:
    `root:ClearAllChildren()` after it, or the old drawing stays under the new one.
11. Options go through one `Style` table on the component. Once the user picks, delete every losing branch, the type,
    its params and the story's style controls.

**Before reporting, answer "is this the most optimized and readable it can be?" yourself** (asked every round):
12. No forward declarations, no field written onto another module's table afterwards: pass hooks to the constructor.
13. Build effects lazily on first use (most counters never gain). Size every pool from the real worst case and say
    the number in a comment.
14. After trimming options, grep for comments naming what was removed and for locals now unused.

### Pixel fidelity: one bezel, and chrome derived from it (2026-11-02)

Last Wave's rule (this game's equivalent is `Components.Border` and "Lines and borders in whole pixels"): every
border in the game is one weight made of the same pixels. A two-unit border must look exactly like a one-unit one
drawn at double size.

1. **Every part reads the one border constant** (`pixelSlab.Bezel`), including parts that draw their own border in
   Frames. Never a literal or a module's own `Tune.Bezel`; `0` only for a chip with no band at all.
2. **The lit and shaded rows are the border's full thickness**, not one unit: at one unit on a two-unit border the
   shine reads as half a pixel (measured off a screenshot).
3. **Never write the chrome as a number.** Outside to well is one constant (`Edge`), both sides another (`Chrome`);
   lay out against the well size the layout returns. Every `4 * p` that meant "the chrome of a one-unit border"
   broke when the border changed (a panel short, words a unit off centre).
4. **A part with words or an icon in it grows; its well does not shrink.** Work out what the well held and add the
   difference to the part's height. Each part's size is a tuning value to re-check when the border changes.
5. What is not a border keeps one-unit rows (a fill's lit row, keycaps, corner marks, a scrollbar thumb).

**Checking**: grep layouts ending in a literal, `Bezel = ` in a `Tune`, and `4 * p` / `2 * p` beside a well. A
screenshot read pixel by pixel with PIL (one column down through the top edge, one row across the side) settles
whether a row is a whole pixel.

### A pressed part moves as one (2026-11-02)

A button's word and badge were siblings of its body, and the press moved only the body: the button sank and the word
stayed, in every tab bar. Hover looked right, so it showed only on a held click.

1. **One function places a part's pieces from its state** (`placeTab`): it reads the offset once and writes the body,
   the word and anything hung on it. Press, release, hover, pad focus, the lift's clock and layout all call it;
   nothing else writes those `Position`s. Or parent the word inside the body.
2. **Store measured values once** (the word's raise from the fit) and reuse them; a second formula elsewhere made
   the word jump a pixel on hover.
3. **Keep the move apart from the size.** A press writes positions only; text measuring and layout run on layout
   and content changes.

**Checking**: grep the part for `.Position =` outside its place and layout functions (there should be none), then
hold a click and look at the word, not the button.

## Last Wave: the rarity ladder everywhere (`rarityLook`, `rarityImpact`, built 2026-11-01, unjudged)

How a player learns that Mythic beats Legendary: one rarity look on every surface, the landing sounds as a scale, a
screen hit that grows a channel a tier, top finds told to others.

### One look, read everywhere (`Components/rarityLook`)

- One module holds each tier's name a player reads, its palette, its word colour on a dark panel (the near-black
  tiers' words get their own light), its note and sample, and its impact. **Three copies that re-derived a slab from a
  generic `FromColor` turned the white tier into the grey "new" slab again**, the exact report the card was rebuilt
  for: read the one table, never re-derive.
- A slot wears its rarity's glow as static stepped rings under it: dozens cost nothing a frame. Motes are born past
  the outermost ring. Where slots sit close, neighbours' rings overlap: judge it there.

### The scale (item 5)

Every climb steps its pitch up a MAJOR SCALE from 0.9 (lowest tier) to the octave at the top (a linear step of 5% a
tier spanned six semitones in no key). Tiers sharing a sample pitch it on the same scale. Over the top tiers a chord:
a fifth, a major chord and its octave, and for the tier that should not exist a LOW TRITONE. A chord's notes must not
be merged by the sound player's dedupe gap.

### The hit (`Components/rarityImpact`, item 7)

One new channel a tier, so the top differs in kind:

| Tier | Stage shake | Edge vignette | Other |
| --- | --- | --- | --- |
| Rare | 0.6 unit | | |
| Epic | 1 | 1 band, 0.5 s | |
| Legendary | 1.5 | 2 bands, 0.8 s | |
| Mythic | 2 | 3 bands, 1.2 s, breathes twice | |
| Divine | 2.5 | 3 white bands, 1.5 s | Columns of light up the screen; music dips 8 dB for 1.6 s |
| Secret | 3 | 3 BLACK bands | Blackout behind the card (0.62), red / cyan tears, music cut for 1.4 s |

- **No hit-stop** (see below). The vignette is stepped bands, never a gradient.
- **A frame writes only what moves**: colours and which bands show are set at the landing; a frame writes
  transparency. The first version rewrote ~190 properties a frame through a landing.
- The vignette keeps the landing it belongs to: a weaker one inside it shakes but does not redraw it. Landings within
  0.2 s are one landing at the best tier.
- **The caller owns the layer**: full screen, over the scene, UNDER what landed. A world billboard draws under every
  ScreenGui, so a billboard's impact has no blackout. Nothing moves the camera.
- The music's dip runs on its own equalizer, so it never fights the duck or the volume setting.

### Rarity landings keep moving (2026-11-06)

The user rejected the hit-stop on rarity landings: it reads as lag. Never freeze the shared UI clock to stress a
landing; keep the shake, vignette, columns, blackout, tears and music.

### The lobby opens boxes through the win box

One reveal screen serves the run's win box and the lobby's boxes. Rows: pick the columns giving the largest whole
unit, fewest rows on a tie, each row centred. Big hands share a time budget (the deal over at most 1.2 s, the climbs
started over at most 2.5 s). **Not measured: a 50-card hand is ~13,000 Instances built in one frame** (a card ~260):
watch for that hitch.

### Top finds are told (item 8)

Another player's Legendary or better gets a banner in the run, and a chat line in the lobby 3 s later (after the
opener's climb, so it does not spoil it).

### Small ones

Lists sort best first and read names and colours from the one rarity module.

### Open points

Never judged on the bench: the vignette's weight, the top tiers' columns, blackout and tears.

## Last Wave: cashing out at the boss altar (`cashOutPrompt`, `spectateBar`, built 2026-11-01, unjudged)

The first altar activation clears the run for everyone; each activation ends the run for that player only. (The "are
you sure" prompt was removed on 2026-11-04: completing the hold activates.)

### What was learned

1. **A screen that can come back opens settled.** The ranking race is the payoff the first time and a chore the
   third. Settled rows are drawn explicitly after snapping: a `Snap` changes the spring's state, `Step` then reports
   no movement, so a "draw when moving" tick never repairs the hidden scale the rows were built at.
2. **Say what the event means for the reader**, not only what happened ("X activated the altar" read as "the run is
   over"; the banner says the others have won and can stay or cash out).
3. **A number in a notice comes from the number already on screen**, so they never disagree.
4. **Fit the longest line with room to spare** (a line for translations), worked out in `lune`.

### Not done / open points

Switching the watched teammate snapped the camera (see the spectator contract below for what replaced it).

## Last Wave: the Codex (`codexScreen`, `codexDetail`, `codexButton`, `loadoutPrompt`, built 2026-11-02, unjudged)

A 3,359-line Vide page became a wrapper feeding a drawing (the stash's split). What carries over:

- **Marks are played from state, not from the click.** The drawing keeps the last cell per slot; the same key in the
  same place whose marks changed plays the change, anything else snaps. A click, a drag, a right click, a held pad
  key and a server push all take one path; a loadout switch ripples every changed mark (0.025 s a slot, capped at
  0.6 s). One sound per kind of change per refresh, however many slots.
- **A mote born above a scrolled grid's top row is clipped by the ScrollingFrame**: fly it on the unclipped surface,
  placed from the slot's `AbsolutePosition` over the surface's scale, born above the slot and rising.
- Siblings draw by ZIndex: a header's flash goes in a clipping frame above the words, or it draws under them.
- The page compares a signature and re-shows only when something on it changed.
- **What the user corrected:** an equip that thumped the whole surface and flashed the stage ("I don't like how the
  equip moves everything": now only the acted-on parts strike); a row typewriter at 260 graphemes/s and 0.035 s a row
  ("faster": now 900/s, 0.012 s a row); a new stage backdrop (the old one back, raw colours); panels under Roblox's
  phone buttons (start below `GuiService.TopbarInset`); greys tinted by the colour correction; corner marks drawn as
  a glyph on a cut-out that vanished on the dark panel (now small badges of their own); page text 5 units ("tiny":
  Silkscreen's capitals are half the TextSize).
- **Cost** (the user's "is this the most optimized?"): a refresh allocates nothing per slot (no tables, no closure
  capturing loop locals: one helper outside the loop, a hot path may take more than five parameters); carry the
  index instead of searching for it; a sheen or flash is written only while it moves, plus its last frame.
- Rounds 5 to 8 (the NEW ribbon, brackets only on the hand, kept across gaps, leaving with their window, the press
  moving the word) are rules 16 to 20 of the recipe below.

### Recipe: a lobby page in the pixel style, in one round

The Codex took four rounds and the stash four before it; almost every correction was predictable. The structure,
layout, motion and hover rules transfer to any page here; the look items are the pixel kit's.

**Structure:**
1. Split the page into a **drawing** (plain functions, takes words and callbacks, `Set…` / `Play…`) and a
   **wrapper** (data, rules, pad bindings, sources). The story mounts the drawing alone (the wrapper needs a
   LocalPlayer).
2. The wrapper has one `refresh()` called from every data signal; the drawing **diffs** what it is given (keyed per
   slot) and plays what changed. Never play feedback from the click handler.
3. Keep the page's API and the instance names other systems search for (the tutorial's), and ignore the repeated
   `Visible` write on open.
4. Reuse the shared slot, carousel, dropdown, scrollbar, key hint, corner selector, ribbon and button parts. A
   decoration that must ride a slot's lift goes on the slot's body.

**Layout:**
5. **One spacing rhythm: 6 units from every screen edge and 6 between every block.** The user notices 12 vs 7.
6. Panels start below the platform's top bar (`GuiService.TopbarInset`, re-laid out on change). On a phone Roblox's
   menu, chat and voice buttons cover the top-left fifth.
7. A canvas fitted to the screen's height has one unit on every device: a phone loses room to the bar, not unit.
8. Body text **7 units** (headers 8); 5 read as tiny.

**Look:**
9. Colours go through the place's correction; near-greys are plain grey. Something the user already approved keeps
   its raw colours.
10. A mark on a slot is a **small badge of its own** overhanging the corner by 2 units; a glyph on a cut-out vanishes
    on a dark panel.
11. Do not replace a backdrop or look the user already had unless asked.

**Motion:**
12. **Frequent actions never move the whole screen**: the element acted on strikes, the rest stays still.
13. Text reveals are fast: a row every 0.012 s at 900 graphemes/s.
14. A particle above a scrolled grid flies on the unclipped surface (from `AbsolutePosition` over the `UIScale`).
15. Per-refresh loops allocate nothing; a tick writes an effect only while it moves, plus the frame it ends on.

**Hover and focus:**
16. **The brackets go only on what the hand is on**: the mouse's slot, else the pad's. Never fall back to the picked
    slot when the mouse leaves (they dashed there and back on every move); the picked slot shows with its own outline.
17. **Keep the hover across the gaps between slots**: a slot's `MouseLeave` releases only the press; the hover stays
    until another slot's `MouseEnter` or the list's own `MouseLeave`. A callback that must know "over nothing" still
    gets 0 in a gap: keep the two as separate variables.
18. **"NEW" (any word across a corner) is a ribbon across the TOP RIGHT**, never a tab: a band ~0.22 of the slot,
    letters ~0.42 of the band, so fill shows above and below them. Build its CanvasGroup only on a slot's first NEW.
    Brackets leave in the same frame as the window they framed; a hand moving off something fades them.

**Data the drawing reads:**
19. A Vide function that reads state which is not a source re-runs only when a source it reads changes: give it a
    version source bumped from **every** signal that changes an input, load signals included. A menu built before the
    shop loaded opened empty, and the user reported it as "behind the descriptions". **On a "drawn behind" report,
    check that the thing has content before touching ZIndex.**
20. Size anything near the screen's top edge for its **highest** state (hovered, lifted, badge popped, outlined): a
    count badge's outline went off screen. Two pieces placed level by hand move together: change one, change both.

**From the Quests rounds:**
21. **A page of many similar things is a grid, and a family of tiers is ONE card** (45 achievements became 7 ladder
    cards with tier pips; a new tier adds a pip, not a row).
22. **A page of FEW things fills its panel**: let cards grow (up to 1.5x, full rows only, the biggest card AREA wins)
    and centre a short grid. "Biggest unit first" gave a phone three small cards in a row.
23. **Order is decided when a page or tab is dealt in, then kept while it is up**, so a claimed item stays under the
    eye. Deal in again only when the set is not the same items.
24. **A number about a bar goes INSIDE it, centred**, white with an outline. Beside it, each bar's length depended on
    its number's and no two bars matched.
25. **One deal spring for every page** (+3.7% overshoot); no page tunes its own. +13.9% was "a lot".
26. **A sibling of a root frame needs the root's ZIndex set**: a glow at z - 2 beside a root left at ZIndex 1 drew
    over the whole card. On a "tint I cannot read through" report, check the layer order before the alpha.
27. **No counter nobody asked for** ("11/45 DONE" was removed).
28. **Lay out from `root.AbsoluteSize` as it is**: check which frame a UIScale is parented to before dividing by it.
29. **A modal on a page**: see "The gift picker and the lobby pages' size".

**Checking, in order:** StyLua / Selene from the repo root, the `lune` compile, both builds, then the story. When the
user sends a screenshot, measure it with PIL before changing a colour (the olive greys were found that way).

## Last Wave: the scrollbar's skin, motion and touch reach (`scrollbar`, 2026-11-02, unjudged)

- **A Frame given a background keeps the engine's default `BorderSizePixel = 1`** (colour (27, 42, 53)): a 1 px blue
  line beside the track, found by measuring the screenshot with PIL. Set `BorderSizePixel = 0`.
- **A thin bar cannot be grabbed by a finger** (2 units was ~3 pt; a finger wants ~44 pt): a wider invisible grab area
  (`Gutter`) and a thumb that widens a unit each side under a touch grab; the drawn bar stays thin. The grab area stops
  at the list (or it steals its taps) and at the clipping well (input is clipped too). Phones scroll mainly by
  dragging the list; the bar is the backup.
- Motion (`Tune`, worked out in `lune`): the thumb follows on a spring (11 Hz, 0.82 damping; 18 Hz while dragged so
  it stays under the hand), smears along a fast move (0.008 px per px/s, capped at 2 units), squashes against an end
  it reaches with a white cap flash (pinned to that end), flashes and squashes a little on grab, carries a three-line
  grip on long thumbs. A bar that appears or resizes is placed, not slid.
- Sound: a soft hover; clicks on grab and release; ticks every 1/12 of the range while dragging, pitch 1.3 at the top
  to 0.82 at the bottom; **an end click only after a player's scroll** (a drag, or a wheel / touch pan in the last
  0.35 s), so a reset slides silently.
- Built for the next control like it: `layout()` once a resize, `place()` only when the thumb lands on another pixel,
  `paint()` only on a state change or while a flash fades; one stepper that sleeps when settled; drag maths on the
  true geometry, never the animated thumb; **a Vide binding and a stepper never write the same property**.

## Last Wave: the Quests page (`questsScreen`, `questCard`, built 2026-11-02, unjudged)

"A list showing one by one, that takes a LOT to see the quests" (45 achievements): a grid three to a row showing 12
where the list showed ~4, and every challenge sharing a `Metric` (or an optional `Group`) is one ladder card. A ladder
card shows its current tier (first ready, else first open, else last), a pip per tier (done, ready, open, an outline
on the shown one); the mouse over a pip previews that tier, a tap toggles it (a finger has no hover). Three states,
three looks: open, ready (green, glowing, a CLAIM plate where the bar was), done (muted, a tick badge).

- Claim: the plate sinks while the claim is out (3 s at most) with the counter held; the server's answer strikes the
  card, sparks rise INSIDE its well, the payout flies to the counter (its own chime, nothing played on top); 0.3 s
  later the ladder's next tier types in and its bar refills. An unfinished card shakes a unit; a done one does nothing.
  Idle: ready cards catch a sheen in turn every 2.6 s on a `task.delay` chain (the clock sleeps between).
- **A card's hit button sits UNDER its body**, so buttons in the body take their own presses; the card still hears
  `MouseEnter` over them (the engine sends it to every button under the cursor).
- A part built outside any Vide scope (from a refresh) cannot make its own scoped pieces: the screen makes one key
  hint and parents it to the focused card.
- **A once-a-second readout (the reset clock) has its own placement**, never the whole grid's layout.
- A slot reused across tabs drops its preview and pending claim when its key changes; the active tab resets on hide.
- **Never use a negative timer as both "waiting" and "off"**: a step delayed by starting its age at -0.3, advanced
  only `if age >= 0`, never ran. Give it its own flag.
- A card in a shared clock draws only while busy, plus its settle frame; a sheen writes its rows only while it sweeps
  and hides them once; a server push skips cards whose fields did not change.
- Stories match the real data's shape (the weekly count) before they are used to judge spacing.
- Wording: the game's own name for a thing ("quests"), never a new word ("events").

### Achievement hover gaps (2026-11-06)

A preview by hover keeps the last hovered pip across the gaps between pips and restores the default only on the
row's own `MouseLeave`; clearing on each pip's leave flashed the default between every pair.

## Last Wave: what the Quests rounds taught (2026-11-02)

The rules are recipe items 21 to 27 above. Also:
- "It takes a LOT to see" was about **how many things one screen shows**, not style: count what fits before drawing,
  and look for the data's own families before inventing categories.
- **Design the layout for the smallest and the largest count the page will ever hold**, checked in `lune` at 16:9,
  4:3 and a phone's canvas.
- **Read the screenshot for the CAUSE before answering the words**: "more transparent" was a glow layer drawn over
  the card (the whole well was green, not its edges); "bars differ" was the text beside them.
- A request to remove something also removes what fed it and updates the story.

## Last Wave: the shop (`shopScreen`, `shopCard`, `priceButton`, `shopBoxes`, `ticketsSpend`, built 2026-11-02, unjudged)

**A purchase, beat by beat.** Press: the price sinks. Not enough currency: checked on the client first, so the price
and card shake at once and the counter stings; the server has the last word. Sent: the wrapper remembers what it paid
with (6 s for currency, 120 s for a Robux prompt). The server confirms: the card is HELD, pieces fly from the counter
into the price (one per 120, 35 ms apart, each taking its slice off the number), and on the last the held change
plays (the bought level's pip pops, the price rolls to the next, OWNED arrives) with the strike, sparks rising inside
the well and the banked sound. Robux and gifts strike 0.05 s after the answer.

- **Hold / Release, because of signal order**: the controller fires the state signal BEFORE the success signal, so a
  refresh on the state signal popped the pip before the payment landed. Every refresh is deferred one frame; the
  success handler runs synchronously and holds the card first. Keep that order if the signals change.
- A hand onto a card lifts it, whitens its outline and sweeps a sheen once.
- **`TextBounds` / `TextFits` read 0 before a label is drawn**: descriptions sized from them sat too low and ran under
  the prices. Work the wrap out from the text with a generous advance (0.72 for Silkscreen), shrink to a floor, then
  end in an ellipsis rather than overlap.

## Last Wave: the shop's new shelves (BUNDLES, deals' extras, run boosts, VIP; built 2026-11-02, unjudged)

References were three top Roblox shops: banners listing their contents as coloured "+ ITEM" chips, a "-50%" /
"x4 VALUE" sticker across a corner, section titles inside one scroll, a currency grid whose biggest pack takes the
whole row, a free claim with a timer, a weekly stock. Chips are coloured by what they give. A claim is sent before
the server grants (so the wrapper holds the counter first), and two events on two networks have no guaranteed order.

### Weekly deal (2026-11-06)

- **Moving a guaranteed offer to a shelf some players never see** (paid random items off by policy) silently took
  it from them: it stays on DEALS. Buying an offer already revealed and paying to roll a new one are separate entry
  points under separate gates.
- A Robux checkout saves the revealed offer before the prompt; it stays pinned across a disconnect until paid or
  cancelled. A paid receipt for something already owned gets a **fixed, listed credit**, never an unseen random
  replacement. The new save field has a migration.
- Price fields are named as prices (`PriceTickets`, `PriceRobux`) so a shared reward-line builder never reads a
  cost as a reward. Build a card straight from its data: never build another kind first and overwrite it.
- The repeated "1/1" stock chip on a permanent unlock was removed: do not restore it. Two prices side by side when
  stacked is cramped.

### VIP: two rerolls a chest and a second free box (2026-11-08, unjudged)

- A free reroll is used before the paid one, never instead of it. The free one is tracked on the client: the server
  sends the rerolled hand before the extras carrying the new day, so reading the day back offered it twice.
- A FREE tag straddles the button's top edge inside its body (rides its motion), hops ~2 units every 1.6 s while
  up, and flies off in a puff on the free press.
- The VIP-only card is shown to everyone as an advert (a VIP ONLY sticker, the pass's price) but **never counts on a
  badge for non-owners** (shown, never nagging); policy-restricted players never see it and the server refuses it.
- **Pick a reward at claim time**, not when its clock comes up (among boxes that can still give something new):
  nothing is saved and nothing can go stale between.

### Round 2 (2026-11-02): what the user corrected

| Said | Rule |
| --- | --- |
| "The tickets shape and the robux shape for the buttons were something special; you changed them for something plain" | Keep a distinctive shape the user liked; put the juice on it |
| "Deals were a perfect 5 cards side by side" | A section whose cards all fit one row at a minimum width takes that row |
| "The shine on premium only goes midway" | A sheen's row unit grows with the card so it always crosses it |
| "Space on the top and bottom of the panel it doesn't occupy" | Share spare height out to the rows (capped), centre what is left |
| "The shine at the back is a circle... make it a proper shine" | Rays through the picture's middle, clear at the hub, falling off to the tips, turning under the hand |
| "Look at the stores with the most revenue... appealing to be bought" | The card's colour washes down its well, a bigger title, the picture up to 78% of the width, section titles between two rules |
| "The tickets flying should make the number go down until it is bought; they are too tiny" | Hold the counter on the press; each piece takes its slice off the number; bigger pieces |

A locally installed Blink can regenerate an unchanged network with different formatting (a 13k-line diff): restore
files you did not mean to change.

### Round 3 (2026-11-02): pixel shine, and the price buttons benched

- A dark shade row on a well's top edge drew over a colour wash: hide it where the wash runs to the border.
- **Centre a picture on the bounds of what it shows**, not on its first glyph's corner.
- "I don't think the x/x counter is needed": the pips say it.
- A turning pixel sunburst is re-rasterised into an EditableImage in 2-degree steps (Megabonk's `ShinePixel`).
  Fill a wedge a row at a time, one visit per texel (sampling along and across cost 6.4 ms a repaint in `lune` and
  left holes); free the image when nothing shows; a request the EditableImage budget refuses is skipped, not an error.
- **A face whose texture can be reused at a new unit still sets its size on every placement**, not only when its
  texture is made: the backgrounds stayed at the old scale while their text moved.
- Benched four price faces; the user picked one and the rest were deleted.
- **Never a fixed `<font size='N'>` inside rich text**: the "s" of seconds vanished wherever the text was drawn
  bigger. A symbol on a page is one size across the page (a 2-digit price wore a double glyph beside 3-digit ones).
- **"Random" by `seed * constant` walks a shape's outline in one fixed stride**: twinkles came back to the same spots.
  Pick from the shape's own outline texels through a scrambled hash. Twinkles drift (a 1.5 s round, the angle wandering
  at most 0.7 rad); jumping anywhere each round read as a fizz.
- Focus brackets take the framed thing's shape (a chamfer parallel to a cut corner at the bracket gap).

### What the shop rounds taught (2026-11-02), as rules for the next page

Layout and sizes:
- **Buttons in one bar are one height**; the face's aspect sets the width.
- **A symbol is one size across a page**; only the words grow.
- **A section title clears what stands over the next row** (cards wear tabs over their top edge): the title sits up in
  the gap, and every section after the first gets more air.
- **Too much text gives up words, not the picture**: a short form (stats without flavour) instead of shrinking.
- **Icons come with different empty margins: crop to the visible rect** (read once through an EditableImage, alpha 48
  and up, scanning in from each edge). An image the experience cannot read stays whole.
- **A picture whose size waits on a measure stays hidden until the measure is in**, and the measure is asked for
  early (warm every picture on open). The icons jumped in size a moment after the first visit only, because a cache
  was filling: **a "first time only" bug means a cache filling up**. Drop an answer for an image no longer shown.

Feel:
- **One thing, one celebration, at the moment it arrives**: confetti on the card's strike, after the payment has
  flown, not when the server answers.
- **Skip means fast**: a skipped reveal holds 0.1 s after the last card (not 0.45) and brings Continue 0.08 s later
  (not 0.47). Every wait on a skipped path is one the player asked to drop.
- **A premium shimmer is slow and stays close.**
- **Remake an old screen in the kit, keep its job** (API, filter, live joins, B cancels).

Code:
- **A clock writes only what moved**; its step returns true on the frame it snaps to rest, so the last frame is never
  missed. A bob writes when it reaches another whole pixel.
- **No closures made per frame**: helpers are module functions or factories taking parameters.
- **A question does not change anything**: a `WillCelebrate()` that spent a flag answered differently when asked twice.
- **One formula, one place**: a shape's chamfer feeds both its silhouette and its brackets.
- **A component made after its screen gets its own Vide root** (a tile made when a player joins), keeping the destroy.
- **zsh does not split `$files`**: `sed -i ... $files` got one long path. Pipe through `xargs`.

## Last Wave: the gift picker and the lobby pages' size (2026-11-02, linted, not playtested)

| Report | Cause | Rule |
| --- | --- | --- |
| Pages ran off the right of the screen | The size was divided by an open-grow `UIScale` that sat on a child, not on the frame measured; a layout mid-grow went ~6% wide and nothing re-laid it out at rest | **Check which frame a UIScale is parented to before dividing by it** |
| Every button dead after a popup closed | The popup's tick reported busy for its whole leave, so it never reached Hidden; its invisible full-screen `Active` dim sank every press | **Any "Hidden when nothing is busy" gate: make sure each busy source can end** |
| Hover went through the dim | A SurfaceGui's buttons under an `Active` dim still get `MouseEnter` | The page under a modal is set `Interactable = false` while covered |
| The page ignored presses ~0.5 s after the popup closed | The popup's dim and panel stayed Active for its leave | **A leaving popup is only a picture: turn its input off (`Interactable = false`) as the leave starts**, back on at open |
| A press inside the panel closed it | The dim cancels, and the panel was a plain Frame, so its empty parts fell through | A handler-less transparent `ImageButton` under the panel catches inside presses |

A simulated mouse did not reach the lobby's SurfaceGui. To drive a pad-closable modal from a probe, call its bound
action: `ContextActionService:CallFunction("<action>", Enum.UserInputState.Begin, nil)`.

## Last Wave: the lobby's notices (`noticeStack`, built 2026-11-02, linted, not playtested)

Toasts under the tab bar, newest at the bottom, at most three: good green, bad red, warning gold, a glyph panel on the
left. Words are wrapped, never shrunk. The words never move once landed; a bar drains over the toast's 5 s. The same
notice again merges (glyph punched again, timer restarted, an `xN` badge); the merge key is message, variant and
picture. Leaving shrinks, puffs and closes the row so the stack slides up. Notices are rare, so not pooled.

1. **A picture the player already knows beats a glyph**: a notice about a THING with its own icon (a gift) shows that
   icon; a glyph is for an outcome (joined, refused, warned).
2. **Outcome before subject on a failure**: a failed gift keeps the red cross, so red plus picture never reads as
   "you got a gift".
3. **A draw gate only saves something if the value moves slower than a step a frame.** Work out the value's fastest
   rate before choosing the step (a breath gated in hundredths still wrote every frame; in twentieths ~35 a second).
4. **Two offsets on one Frame share one gate** (shake and bob folded into one number), not two gates that each think
   the other's write is theirs.
5. **Wrap at the generous advance, then size to the longest line**: no label ever shrinks, short notices stay short.
6. **Read nothing back from an Instance per frame**: keep the measured value in a table.
7. **A clean-screen clear is instant**: a suppression for a ceremony plays no leaves or puffs.

Open: three tall notices take half the screen's height; cap the stack by height as well as count if it shows in play.

## Last Wave: the lobby home (`lobbyScreen`, built 2026-11-02, linted, not playtested)

- Every moment is played from state, never from the click (ready confirmed, a join, a teammate's gear change, a
  countdown second punching with a pitch climbing a whole tone a second, the owner's "everyone ready").
- A cancel is a small squash, no fanfare.
- A narrow screen shrinks the bottom row in sixteenths until the main button clears both sides by a gap.
- **Idle life is light only** (no idle motion on controls): palette cycles and sheens run on one `task.delay` chain
  every 0.2 s while the screen is up, so the clock sleeps between.
- Keep the names other systems find (the tutorial's pulse target, the pad's default focus).

## Last Wave: rarity effects at the screen borders (2026-11-04)

An effect meant for the screen's edges mounts on a full-screen GUI with `ScreenInsets = None` and
`ClipToDeviceSafeArea = false`, below the safe-area GUI of the cards it frames.

## Last Wave: boss altar activation and blocked reward buttons (2026-11-04)

Dead buttons after a confirm prompt closed were the gift picker's bug again: the prompt's tick reported busy on every
leaving frame, so it never reached Hidden and its transparent `Active` dim (DisplayOrder 40) sat over everything. For
any animated modal: each busy source can finish, input goes off as the leave starts, and the root is hidden or
destroyed when it ends.

## Last Wave: lobby controller navigation and Codex touch scrolling (2026-11-04)

Superseded by the contract below. Measured in stand-ins: snapshotting each control's geometry once per link pass took
a 40-control pass from 18,176 geometry property reads to 80, and skipping unchanged links an unchanged graph from 160
writes to 0 (operation counts, not frame time).

## Controller and touch contract for Last Wave

Consolidated 2026-11-04 from the controller corrections; read before changing navigation, selectable controls,
scrollbars, category tabs, animated overlays or touch actions. This game's own rules are "Kill All The Monsters:
controller support" (`GamepadController`); this is what Last Wave learned, in `../Ballarc/src`.

### Trace the whole input path before editing

A selectable button is one part of controller support. Trace the wrapper's category changes, rebuilds, focus effects
and deferred callbacks, the drawing's links, the visible marker, and the shared scroll owner. Making a control
reachable can expose a later callback that moves focus away: a navigation-only check misses it, a source-only check
misses clipping. Last Wave's owners: `GamepadFocusController` (focus, return targets, Back, cycles),
`Components/selectionLinks` (rows and links, header bridges), `tabBar`, `cornerSelector` (corners and the moving face),
`gamepadScroll` (stick polling and ownership), `scrollbar` (hint placement). Reuse owners; no parallel focus, gesture
or scroll systems. Require modules that pull controllers through the live tree (a `StarterPlayer` require makes a
second copy).

### Navigation must follow the drawn layout

- Wire explicit `NextSelection*` links: Roblox consumes the DPad while `GuiService.SelectedObject` is set, and a CAS
  DPad binding is not a substitute. Keep focus inside the active page or overlay, self-links at boundaries. Hidden,
  closing or unavailable controls are not selectable (unless they are still an action, such as gifting an owned item).
- A grid of cards has structure: controls in a card, cards in a drawn row, rows in sections. Up / down visits the
  current card's other band first, then the adjacent row with controls; alignment only breaks ties, and a far aligned
  button never bypasses a nearer row. Left / right stays in the drawn row. Test owned (centred) and unowned layouts
  apart.
- Rebuild links after layout, resize, ownership or content changes. Before destroying a focused target, repair the
  current and saved return targets. Empty pages need a valid target. Snapshot geometry once per pass and skip
  unchanged link writes.

### Category changes preserve the region being navigated

- Ask the engine where the selection is (`SelectedObject` inside the header?), not a remembered index.
- A tab activated by hand keeps focus in the header; never focus a grid item unconditionally after a category change,
  a rebuild or a load (audit every deferred `SetFocus` on the path). With focus in the header, the shoulder shortcuts
  move it to the new tab. Opening a page and changing a category are different focus events.
- The selected category and the tab being browsed are different states; write only the old and new active flags.
- Header bridges: Up from the first row into the header, Down back; restore temporary links on exit without
  overwriting a newer owner's. Dropdowns, key capture and prompts keep their own focus.
- **Deferred focus rechecks visibility, the current category and modal ownership before applying**: a stale callback
  from the last tab must not overwrite the latest selection.

### Reachable controls must have visible selection feedback

`Selectable = true` alone is incomplete. Every focusable control shows the shared corners
(`SelectionImageObject = cornerSelector.Image`; an empty Frame suppresses the engine image but also opts out). If the
hit area stays still while its face lifts, point the corners at the visible face. Check gained / lost and pressed
feedback and confirm it on the actual control.

### One stick action has one visible owner

- Poll live stick state (event-cached values can miss a release on phone controllers). Explicit handlers win, even
  while gated, so a fallback never bypasses a prompt or slider. One shared frame callback serves every scrollbar's
  fallback and targets the focused list. A manual scroll updates the focus controller's baseline, so the next move
  does not snap the canvas back.
- **A hint promises an action**: never show the same stick glyph on two bars while one responds.
- **The scroll glyph stays centred on its thumb, above the panel stroke**; moving it inward to dodge clipping was
  rejected. **ZIndex cannot escape an ancestor's `ClipsDescendants`**: draw the hint in an overlay above the clipping
  ancestors, inside the same page's hierarchy, placed with scale shares (never mixing a parent's open `UIScale` with
  raw pixel offsets). It hides with any hidden ancestor and is destroyed with its scrollbar; an ancestry change
  rebuilds its listeners, visibility changes reuse them; hidden hints skip placement and catch up when shown.

### Reveal focus follows visible phases, not guessed delays

1. Remember the actual opening control, kept across rerolls.
2. Hide the page's chrome and clear its focus; focus Skip from its own `Shown` callback (its entrance outlasted the
   focus controller's retry budget when asked at the reveal's start).
3. Focus Continue when it is available; hidden or scheduled buttons are not selectable.
4. Continue clears the selection at once while the reveal leaves.
5. Wait for the carousel's terminal resting state, restore the chrome, then the opening control (or a shown
   replacement). Cancel outdated waiters with a reveal token. A hidden page still finishes its return motion.

A transparent `Active` backdrop can intercept every button under it after its artwork has gone.

### Touch scrolling must never paint actions across entries

Mark-on-touch modes commit from a resolved tap on the intended entry. Track the originating `InputObject`, the
touch's start and the list's canvas position; cancel the tap for good once it is a pan (Last Wave: over 12 screen px
of travel or over 1 px of canvas movement), even if the finger comes back. Reject another finger. Keep mouse drag
painting and held pad marks; touch never inherits mouse hover.

### Regression review before reporting a controller fix as tested

Cases: card geometry (owned and unowned, steppers, centred rows, wide rows, short last rows, hidden controls, empty
rows), row order at one to four columns and after a resize, header entry and exit with manual and shortcut changes on
every affected page, scroll ownership (one bar responds, explicit handlers win, manual scroll survives the next move),
corners on every reachable control and at clipped list edges, hint placement at both thumb ends and on phone canvases,
the reveal lifecycle, touch taps versus pans, and lifecycle (Back, nested overlays, input switching, resize, rapid
changes, stale deferred work).

Earlier checks used simple aligned fixtures and passed while the player's failures remained: build checks on the
current layout and wrapper callbacks, with stories holding the state that actually failed. Offline stand-ins verify
modelled sequences and operation counts; Studio rendering, a physical pad, phone gestures and frame-time profiling are
separate evidence. Never call an offline check a playtest or claim "most optimized" from assignment counts; recorded
check counts are dated evidence, not a baseline. With no hardware or Studio, finish, say so, and leave the manual
cases.

## Last Wave: watched-player spectator view (2026-11-04, source checked; Studio proof pending)

History; the [current contract](#spectator-ui-and-replication-contract-for-last-wave) supersedes its layout and
camera format. Facts that still hold: the viewer is driven through read-only copies of the real drawings (not
screenshots, not the watched player's actions); a source with no viewers captures and sends nothing; and **a
generated Blink receive guard can reject valid large payloads** (the Meta network's 4 KiB guard dropped valid reward
hands before the handler ran). A win-chest reveal that zeroed the game clock for one player's cash-out froze everyone
who played on: the run-end path owns that freeze.

## Last Wave: spectator layout, hover, left controls and camera corrections (2026-11-04)

History; folded into the contract below. The user rejected a top spectator strip that displaced the clock and
announcements, quests drawn over reward hands, missing hover corners, gameplay key hints while spectating, and an
offset, jittery camera.

## Last Wave: spectator retention, cached focus and protocol cleanup (2026-11-05)

History; its rules are "Keep history bounded" in the contract below.

## Last Wave: loading, reward and map reliability (2026-11-05)

From a three-player Studio report (a repeated offer whose timer granted nothing; a client with no map icons or altar
highlights). Treat such reports as possible live failures, not a Studio quirk.

### Reward expiry must grant an actual offered reward

- The timeout picked only among augment ids, so an ability-only hand closed and granted nothing. **Never equate
  dismissing the hand with granting its reward**: expiry and a manual pick go through one apply path, and selection is
  recorded only after the grant is confirmed. Validate manual choices against the offered ids; a tier of 0 is a valid
  value (only a missing tier is absent).

### Opening choices must release each player independently

- The opening pick waited for the whole party before clearing anyone's state, so a fast player's later rewards queued
  behind it, and the final cleanup cleared the state without draining them: stuck. Release each player as they pick
  or time out and drain their own queue. **Never bulk-clear shared reward tables when the last picker finishes**: an
  earlier picker may already own a later hand. Rewards stay FIFO; deliberate holds (a quest, a downed player) are
  separate rules from an accidental wait on AFK teammates.

### Discovery and prop readiness cannot depend on image availability

- An icon fetch that failed made the map return before registering the marker, so its discovery callback (the altar
  highlight) never ran, and the swallowed error left no log. **Register the marker and its callbacks with no image**;
  a later image paints the existing dot.
- A shared image loader coalesces requests for one id, retries with a bound, warns when it gives up, and lets a failed
  id be asked again. **A late completion matches both the current object and its current image id** (never resurrect a
  removed marker or overwrite a newer image); destroy late editable images refused by a deadline.
- Wait for every piece a registration needs in either arrival order; a restart advances a generation that every
  queued callback checks, so nothing from the old map registers on the new one.

### Cosmetic loading has a budget; essential readiness has a failure path

- **`pcall` catches a returned error; it puts no deadline on a yielding request**, and a retry count does not help
  when the first request never returns. Give each yielding operation a wall-clock deadline and decide what happens
  after it (`awaitWithTimeout`: a timed-out call may still finish later; ignore it for readiness and clean up what it
  owns).
- **Keep completion as state, not a one-shot signal**: workers started before `OnCompleted:Wait()` could fire it before
  a waiter existed and strand the screen. Never assume an async API yields before returning; check empty, immediate,
  failed and slow cases. (This game's `GlobalFirstShared/preloadAssets` keeps the rule.)
- Last Wave's preloader: at most 8 workers, batches of 50, counting failed requests as returned, stopping scheduling
  on its deadline or a skip. Deadlines live in one module (`loadingTimeouts`): optional cosmetics continue without
  blocking, essential stages (the floor, the party, avatars, acknowledgements) fail the one affected player with a
  rejoin message. **A client's wait is never shorter than the server's recovery budget** (it would drop a healthy
  player while the server recovered another).
- **`PreloadAsync` processes failed assets too**, so a missing texture does not hang it, but a request left pending
  still needs the deadline. **`PreloadAsync` does not take a `SurfaceAppearance`'s textures**: they stream at runtime.

### Terrain and multiplayer handshakes must remain safe under failure

- Readiness is stored state with a failure message; a waiter checks it and its deadline, so a success before
  subscribing is not lost and a failure never passes as ready. An unrecoverable failure says so through Roblox's
  disconnect UI, never a silent drop into an incomplete run.
- Report the floor ready only after a successful build; a cosmetic failure cannot block it and a deadline cannot fake
  it. The start gate waits for every connected client, not just the expected count.
- Install the expected acknowledgement set **before** broadcasting; track real peers (a duplicate cannot fill another's
  slot); retry only the missing; a departed player ends its wait. A healthy player waiting for teammates is not failed.

### Regression cases and evidence from this change

Re-run with the production functions before editing these paths: every hand kind on expiry, tier 0, invalid picks,
three opening pickers (one fast, two AFK) with rewards queued meanwhile; missing, failed, delayed and late icons
across removal and restart; both arrival orders and exactly-once registration; empty, immediate, failed and stalled
preloads; terrain success, partial failure and retry; immediate, duplicate, missing and late acknowledgements. Offline
mocks and builds do not prove live replication timing.

## Spectator UI and replication contract for Last Wave

Consolidated 2026-11-05 from the user's spectator reviews (owners in `../Ballarc/src/Survivors`: `SpectatorService`,
`SpectatorController`, `Utils/spectatorCapture`, `UI/SpectatorUI`, `Utils/spectatorFocus`, `Shared/Utils/
spectatorCodec`, `tools/spectator/check.luau`). Settled; the rules carry to any mirrored HUD or UI replication.

### What the user means by spectating

The viewer sees what the watched player sees and decides: their camera, vitals, abilities, rewards and hands, hover,
inventory, map, clock and overlays, through the same drawings, read-only, in the viewer's own layout and preferences.
**Send the source's display data** (formatted stats, owned / new state, favourites, before / after gains): the viewer's
partial copy of a remote player's state cannot rebuild them. Never send functions, Instances or outcomes.

### Reuse the whole layout contract

The same drawing is not enough if a new wrapper changes its parent, inset policy, anchor, scale, clipping or
ScreenGui layer: share the container (extract it), or reuse the live instance. Spectator controls live with the
existing teammate column, each portrait selectable, on a layer above reward hands so a decision never hides the way
out; they never move the clock or quests. No orbit view toggle: the mirrored camera is the point. Local gameplay key
hints hide while spectating and are never sent. A correct child ZIndex cannot repair the wrong DisplayOrder or an
ancestor's clipping.

### Measure cross-GUI positions after mounting (2026-11-05)

A rebuilt HUD measured its position before its ScreenGui was parented: **`WaitForChild` returns at once for an
existing child, so it did not yield**, and an unmounted GUI's origin was (0, 0) where the mounted one's was (0, -58),
which put the counters 58 px above the map. Convert by subtracting the mounted parent's `AbsolutePosition`, measured
after mounting (a `task.defer` crosses the boundary when the caller parents synchronously). Never hard-code the 58.

### Hover, input ownership and feedback

- Mouse hover, pad selection and a confirmed choice are three states: capture mouse enter / leave with no
  `SelectedObject`; touch leaves no hover. Identify a control by path and layout order, and frame the hovered action
  itself (hovering Reroll must not light a card of the same order).
- Watched hover is a separate instance of the shared brackets on the visible face, scroll clip included; the viewer's
  own selector stays on the spectator controls.
- **Copies skip input bindings and callbacks; disabling native interaction alone does not stop every hover callback**,
  and an update can make a control selectable again: reassert inert after updates.
- A target change is one event (the player's colour, a thump, a ring, five sparks), never replayed on every vitals
  update. Motion derives from a fixed baseline: adding an offset to last frame's position drifts.

### Network and state ownership

All of it on Blink; never Attributes or CollectionService tags as a side channel (Lua tables for client bookkeeping).
The server owns eligibility and per-target viewer sets, checks generation, membership, size, rate and camera validity,
and sends only to subscribers. The first subscriber starts capture, the last stops it. New viewers get a targeted
snapshot, existing ones deltas; shared snapshot chunks are encoded once. A bounded schema can still be rejected by a
smaller outer guard: after a schema change regenerate both networks and test the real transport both ways.

### Keep history bounded; cache work without freezing presentation

- Keep current state for snapshots, not command history: a removal lives only until sent, never enters a late join's
  snapshot. The source once snapshotted 250 removals for an empty collection; test long churn, not a clean first hand.
- Repeated clears are transitions (Add, Clear, Add, Clear sends both). Decode a buffer once. Read a preference once a
  packet, not in each of its twelve reads.
- Cache the focused control's identity and path; keep visibility and geometry live every frame (cached geometry left
  moving corners wrong).

### Snapshot state, terminal feedback and reused screens (2026-11-05)

- **Classify a method by the state it leaves behind, not its name**: a "Complete" that ends the downed state shares
  the visibility key with `SetVisible` (as an event it was dropped from snapshots, and a late viewer saw "Tap to
  Revive" on a living player); one that leaves a prompt shown is feedback.
- **A new cycle invalidates every cached setter its drawing resets**: deduplicating unchanged arguments silently
  swallowed a pooled quest's second identical finish. Clear those keys at the reset boundary, after reading what
  `Show` / `Appear` really reset (setters made before the opening call included).
- **Values that seed or clamp one another are sent as one complete state** (max before current, overshield included):
  replaying the latest of each separately turned 50/200 into 200/200. Never fix it by replaying history, a per-frame
  correction or guessing from the viewer's state.
- Probe pitfalls: a playtest's start acknowledgement can come before the client copied StarterPlayerScripts (wait for
  a client-start marker before deleting the template), and a stop acknowledgement before teardown; **a probe that
  disables its ScreenGui leaves labels unlaid-out** (keep it enabled and park the drawing off screen).

### Camera and clock integration rules

Camera writers and samplers run at explicit render priorities, never unordered PreRender: the live shoulder and shake
at Camera + 1, watched playback at Camera + 2, capture at Camera + 3. Capture the final pose, the pre-shake pose, FOV,
focus and the character's origin; blend source-relative offsets while following the viewer's own rendered target
between 20 Hz samples, so replication timing is not added twice. Respect the viewer's shake setting; never invent a
focus point. Sequences reject reordered samples, generations stale uploads. Retained values that animate (a bonus
unfolding) stay separate from what coalesces, or the animation is lost.

### Start from these source owners

Listed at the top of this contract, in `../Ballarc`.

### Before reporting completion in a future session

Audit the integration (containers, input routes, read-only ownership, packet guards, retention on both ends,
lifecycle, late viewers), not only the drawing; keep the story on the real components in the state under review;
disclose a probe before it can appear on the user's screen; and report source checks, offline counts, Studio
assertions, visual review, physical input, multi-client latency and profiling separately. Recorded counts are not
acceptance thresholds.

## Last Wave: the daily rewards (`dailyScreen`, built 2026-11-05, linted, not playtested)

A modal on the gift picker's shape (dim, a catcher under the panel, input off as the leave starts) and the quests'
claim recipe. The counter is raised over the modal's dim so the claim has somewhere to land.

- **The refresh waits a frame**: the change signal fires before the claim result, so a refresh on it snapped the day
  to claimed before the claim played (the shop's Hold / Release rule).
- **One sheen and one particle pool for the seven tiles, lent to the active one**: seven of each was ~800 Frames,
  nearly all never drawn.
- A rainbow that moves 5 times a second repaints only the bezel and glow, never a whole texture.
- Sparks stay in the struck tile's emptied well (worked out in `lune`).
- Claim: the press charges (sinks, pulls in 4%, the light crosses); the answer strikes, the payout flies, the rewards
  wink out, then the tick stamps down from 2.4x (lands in 0.09 s, squashes to 84%) and 0.3 s later tomorrow winks. A
  locked tile shakes; a claimed one does nothing.

### One tick and one cross everywhere (2026-11-05)

The game drew four ticks and two crosses; the user picked one pair, "mostly because they have a little shadow" (a
shade a texel down-right). Every new tick or cross uses that pair. A texel is a whole number of units: never mix two
pixel sizes on one screen. **Size a shared drawing's Frame count against its most numerous user before swapping it
in** (~20 Frames a glyph, built for every grid slot up front, was ~40 a slot): build it on first use. A button icon
image the user likes stays an image ("better left as is").

### Round 2 (2026-11-05): the day above its tick, and weeks that go on

- A label sits at a fixed top pad on every tile, the content centred in the room under it (a label in a centred block
  moved with the block and landed inside the tick).
- **Retention: show that it keeps going.** After day 7 the days are numbered by the streak (8 to 14), the next week
  turns over in place while the panel is up (each day shrinks away and deals back in as next week's, then WEEK n
  strikes), a WEEK n tab sits over the panel from week 1, and a TOMORROW tab hangs under the next day whenever nothing
  is claimable.

### Review (2026-11-05): the day split out, and a day that only repaints

A 2,017-line screen holding two things became a tile module (a plain record and module functions shared by seven
days) and the screen. A tile lays out only when what it shows changed; the screen times later beats from the moment
the tile's stamp returns it lands, never from its own copy of the tile's delays.

## Last Wave: UI lifetime and cleanup (2026-11-05)

Applies to runtime UI, spectator copies and stories. `Vide.mount` / `Vide.root` teardown releases the reactive scope
and its registered cleanups; it does **not** destroy Instances made with `Vide.create`. The failure that taught it: a
world bar's scope was released and its anchor destroyed, but its BillboardGui stayed enabled in a teammate's
PlayerGui with `Adornee = nil`, drawn where nothing was. Moving the anchor would not have fixed a lifetime bug.

- **Name the owner before creating the UI.** Register root destruction with `Vide.cleanup`, or pair the scope's
  teardown with explicit destruction in the owner. A mount that returns an unmount handle destroys what it promised to
  remove. Destroy only owned roots, never a borrowed parent or a shared ScreenGui. No polling controller hunting orphan
  UI, no global patch making Vide destroy everything.
- **An anchor and its drawing are one lifetime.** Keep the anchor through the exit animation, destroy the billboard
  before the anchor. A temporary world bar left in PlayerGui with no `Adornee` after its leave is a failure even if
  hidden. Check the outer BillboardGui's class and `Adornee`: an inner Frame may share its name.
- **Finish callbacks safely.** A callback that unmounts its own panel releases the scope and defers destroying the
  panel it may still touch. No arbitrary waits. Cancel pending tasks or invalidate their generation tokens on teardown:
  stopping a scope does not cancel a `task.delay`.
- **Release everything**: stop motion, disconnect outside subscriptions, release each separately mounted root, clear
  cached handles. Teardown is safe to call twice. Capture the old handles before clearing module state, so a rebuild
  cannot destroy its replacement; snapshot a registry before calling teardowns that remove their own entries.
- **Reuse is deliberate**: persistent HUDs, shared prompts and pools keep their UI; hiding or pooling preserves it,
  removal destroys it. A list entry removed while its screen lives needs its own cleanup.
- **Fix at lifetime boundaries**: register at mount, release at removal. No per-frame scans or watchdogs.

Regression cases for any such change, on the owner and on another client: normal end, interruption, replacement, the
owner leaving, restart; repeated mount / remove and story rebuilds; same-turn mount and unmount; repeated teardown;
removal before an auto-dismiss timer fires; a callback unmounting its own panel; siblings and a supplied parent kept;
pooled views reusable after hiding.

## Automatic team pings (2026-11-05)

Last Wave code; the lessons: an automatic ping fires only on a real event (a deposit made, a cost still unpaid), once
per character per entry into a circle (each circle keeps the set it announced, checked before resolving the player,
so standing in it never re-pings each Heartbeat), and expiry, disconnect and restart release what it retained. A
marker hung over a prompt reserves camera-space clearance from the prompt's half height plus air plus half the
marker's **current spring size**, never a fixed world-Y offset (it overlaps at other angles and distances).

## Last Wave: the box chest's motion (`chestMotion`, 2026-11-05)

What carries over from making a reward chest "as satisfying as it can be" (reference: Megabonk's chest, a 0.42 s
squash to 0.79, a stretch to 1.25 on one 0.083 s frame, settled by 0.75 s, a 0.73 -> 1.25 -> 0.92 -> 1 bounce per item
thrown):

- **A body's motion is one module of channels** (Lift, X, Roll, Pitch, Scale, Squash) that draws nothing; every view
  (a 3D model, a sprite, a bench stand-in) reads the same channels. A model that cannot squash dollies along the
  camera's ray instead.
- **Beats, not jitter**: enter (falls in, lands with a thud), charge (crouch and lean back on a `t^0.8` draw, rattling
  on two sines a channel), a knock per rarity tier above Common (each harder, longer, looming toward the viewer, the
  pop after it bigger), open (released out of the crouch, stretched), deal (a recoil per card thrown, never closer
  than 0.08 s apart so fifty cards do not buzz), close, drop. A reroll's wind-up crouches from the lift it is at.
- **Kicks are written as the peak they reach** and turned into a launch speed from the spring's own response, so a
  number in `Tune` is what is seen (simulated: within 5% in under 0.55 s).
- **Idle life is silent** (a rattle and hop every 4.5-7.5 s while nothing else plays): an idle sound every few
  seconds wears. A buy button under the hand leans the chest toward it; held, it crouches; a purchase hands the lean
  into the wind-up instead of snapping it.
- **The best card lands in the middle, under the chest**, where the eye already is, and opens last; places are
  ranked nearest the middle first and the throw order follows.
- **A light that belongs to the front item rides it and hands over** on a turn (the leaving one stops emitting and
  lives out its rays), never stands still while items slide past and then snaps.
- **A silhouette shadow of a skinned, animated model in a ViewportFrame**: clone the model before any clip plays, take
  the AnimationController off the clone, then each frame at PreRender (after the frame's PivotTo, before the Animator
  steps) copy the pivot and every Bone / Motor6D `Transform` (paired by walking both `GetDescendants` in order) and
  the transparency, writing only what changed. It costs a second render of every model.
- A ViewportFrame blends its edge pixels toward its `BackgroundColor3` even when transparent: set it to the colour
  behind, or a light line rings the model. It has no bloom, so Neon draws as a flat plate: a glow there is an image.
- A pixel filter made by stretching a CanvasGroup past its texture cap is blurred, not chunky, and its size is the
  engine's choice. Not usable.
- **A story can play a model's clips outside play**: `Animator:StepAnimations(dt)` is plugin-only and a story runs as
  a plugin. Step only when `not RunService:IsRunning()` (in play the engine steps them too, twice as fast). Never in
  game code.

## Last Wave: the free tickets (`freeTicketsScreen`, built 2026-11-05)

A claim modal (one row a claim, the reward, CLAIM, claimed rows greyed with a tick). What carries over:

- **Every outcome plays on the server's answer, never on the click.** The click waits (the row pulls in, its light
  crosses every 0.35 s; a sent claim gives up after 4 s); a refusal lets go, shakes and releases the wallet at once.
- **The wallet is raised over the dim** while the modal is up, so a payout has somewhere to land.
- The last claim is the biggest beat (panel thump, rings, hit-stop, the subtitle turning to thanks). An idle sheen
  takes turns down the rows still to claim and stops when all are claimed.
- Rows that register Vide cleanups are built inside the caller's scope, never on a later push.
- A row's button repaints only when its state or words change (the wrapper pushes once a second). A row turning to
  CLAIM while the panel is up rings in (flash, hop, rings), so a timer finishing or a friend joining with the modal open
  is seen. With the modal shut, one toast says so.
- A row that never finishes (invite, paid again and again) is left out of "all claimed", and its reward comes back
  after a claim instead of a tick stamping down.
- Review rules: a hover writes the outline only, not the whole row; a text change re-fits only that text; a server
  push that changed nothing does not wake the clock; a shared button writes its flash and scale only while it moves
  and on the frame it settles.

## Last Wave: the skill tree (`skillTreeScreen`, `skillNode`, `skillWires`, `skillCard`, built 2026-11-05)

A constellation page rebuilt from another game's tree. The general lessons are in the next section; the rest:

- **Colour is what is bought**: an unbought node is grey, lit when affordable (a breathing light round it); it takes
  its branch's colour once bought. Nodes one link past the frontier are ghosts.
- **The cost is thrown** from the readout into the node and the level lands when it does; a purchase is a sequence
  (knock in, overshoot, rings, sparks from outside its edges, a receipt rising off it, light pulsing back through the
  owned links). **The map builds itself on every open**, ring by ring with a rising note.
- Three answers under the hand: affordable lifts 2 units, reachable 1, a ghost none; a refusal is one red jolt.
- A push that keeps a link's look leaves it alone, or points settling mid-purchase cut its run-in.
- Input: click buys, a hold repeats (0.38 s, then 0.16 s shrinking x0.85 to 0.06 s, the pitch climbing); a drag pans
  and cancels the hold; the wheel zooms by a share about the pointer; touch taps to pick and taps the picked one to
  buy.
- **A page that leaves mid-ceremony finishes it** (its Detonate and Done still run), or the "ascending" flag sticks
  and held syncs never apply.
- **A read-only tooltip lets input through**, fading too; a guard that rejected a node's MouseEnter while the card was
  over it ate the enter, and the still pointer never got a second one. Leaving the node starts the card's exit at
  once (a 0.12 s fade and 6% shrink, then parked), reversible from its current progress.
- **Never move opaque content out of a fading CanvasGroup in the frame it finishes**: the end of the fade flashed. One
  padded CanvasGroup for the single tooltip, its contents kept there, parked fully transparent.
- The pan and zoom limits are worked out on the rectangle clear of the readouts and controls, not the full page.
- Idle work: cache the last drawn UDim2 and scale and skip unchanged writes (invalidate on park); measure a line's
  characters once per Show; stop the typing clock once every row is shown. 120 settled calls went from 240 writes
  to 0 (mock checks, not a Studio profile).

### What the skill tree rounds taught: read before remaking any lobby page

Most of its rounds fixed one of these. Check each before showing a remake.

**Hover and input**
- Hover is MouseEnter / MouseLeave on each element, never distance maths against `InputObject.Position`: on a
  SurfaceGui canvas input and page are in different spaces, and a coordinate hover drops on the next mouse move. A
  point in the window comes from `GetMouseLocation()`, converted once.
- Nothing is hovered through interactive chrome: bars, readouts and menus over a map are `Active`, and enter / leave
  counters gate the map's hover. A menu folds away on a press anywhere else; a touch fires no MouseEnter, so a touch
  uses `GetGuiObjectsAtPosition`.
- A dismissal that starts at once still animates out before it parks.

**Sizes and centring**
- "Bigger" for a box means the inside (a bigger well and icon), never a thicker stroke. Ask which part if unclear.
- A square on a grid is centred only with no drop shadow (it darkens two sides), the icon's odd / even parity matching
  its well's, and the centre on a whole unit. Check centring in Python or `lune` on the real data before saying so.
- A link joining two boxes reaches under both (half way in), so it still meets a box drawn smaller (a press, a pop).
- The page's special object (the galaxy) is free, not boxed: no slab, a soft glow, its own motion.

**Style**
- Nothing big and round behind the content: soft nebulae pulled the eye off the skills.
- Particles take the page's theme (a star for a constellation, not square dust); run "Particles: the checklist" on
  every spawn.
- A shared idea wears its shared component (the run's XP strip, not a new bar).
- Keep the old page's layout and signature gestures (memory: restyle keeps what worked): the level in its corner, the
  actions centred, the old flights and swirls.
- A drained or disabled box keeps its outline in its own colour darkened (lerped 0.62 toward black), never black.
- Text never leaves on `Visible = false`: it fades, rises and swells. Any title or banner too.

**Sound**
- A looping clip is never played as a one-shot (it runs its whole length): clone the page's own copy, play it while
  the thing it voices moves, fade it on landing.

**Bulk actions and skip**
- A repeated purchase gets a count picker (1, 5, 10, 25, ALL): one request a press with a byte count; the server runs
  its single validated purchase that many times and stops at the first failure; the client predicts each step with
  the pending counts and streams the feedback in landing order (each landing at least 0.04 s after the last); the
  state is pushed once a press, not once a step. A burst of single requests is dropped by a 0.05 s buy guard.
- When a step changes what the next step is (an ascend opening more levels), the count runs across both kinds by the
  same rule on both sides.
- "Skip animations" skips the gates too (no hold to confirm, no ceremony wait). A pool or stream is sized for the
  largest buy, not a typical one (a full node is about 111 steps).

**Before calling a round done**
- Simulate timings and geometry in `lune` or Python on the real data.
- Read the source the user compared against in full for what it does beyond the obvious (depth-correct parallax,
  drifting layers, pointer lean, the building reveal, the vignette): "take everything you can" means every one.

## Last Wave: the codes modal (`codesScreen`, built 2026-11-05)

- **A TextBox on a SurfaceGui makes the phone's keyboard pan the view off screen**: a modal with a text field stays a
  ScreenGui. Colours tuned for a SurfaceGui drawn at Brightness 2 under colour correction read as mud on a ScreenGui
  (gold 255, 190, 40 came out 143, 120, 72): a ScreenGui takes its own palette.
- **A ScreenGui over a SurfaceGui does not stop the cursor**: its Active dim lets hover and presses through to the
  surface. Make everything under it not `Interactable` while it is up.
- The answer is shown in the panel (sealed reward sockets break open one by one, each count rolling up), not a close
  and a toast. The wait is shown for at least 0.35 s before the answer plays; none in 8 s gives up with a retry line.
  A refusal shakes the field red and types its reason; changing the code calms it.
- Typing: each key lights the field (light only, it is frequent), a paste lights it brighter, a delete ticks lower.
- A reward row whose count changes morphs (each card on X and Width springs: staying cards slide, new ones grow in
  where they will stand, extra ones shrink away), never snaps; the reveal waits for the slide.
- A lobby modal's heading icon bobs on whole pixels (1.5 units every 1.6 s); "idle life is light only" is about keys
  and controls, not that.

## Last Wave: the invite modal and the invitation card (`inviteScreen`, `invitationCard`, built 2026-11-05)

- **When the server sends no answer, say only what was done** (SENT, with the cooldown draining); the only confirmed
  success is the player turning up in the party, which plays JOINED. Thumbnails never gate a row or an invitation:
  the initial shows until the portrait loads.
- Rows that can arrive after the screen's scope are plain Instances keyed by UserId, made and destroyed by the list.
  **The list exists only while the modal is up**: a closed list re-sorted on every lobby change and kept ~1,500
  Instances for a 30-player server. A cooldown outlives its row, so SENT survives a quick reopen.
- **Decline puts the next invitation on the card the same frame** (strike, portrait punch, the buttons never stop
  answering); twenty declines in a row are each as loud as one.
- Particle pool faults that hit every element: a full pool stole a live particle (it jumped and vanished), and a
  steady particle drew opaque on its first frame. Take a free slot first and steal only the one nearest its end; a
  steady particle starts transparent.
- A leave puff goes on a clipped layer over the list, thrown the frame the row is gone; a row out of view leaves
  with no animation.
- A word fitted only once its row had a size came out tiny on a row painted before its first layout: fit on every
  paint and every layout.
- **A scrollbar never pops**: its track unrolls out of its middle and rolls up before `Visible = false`; a list that
  grows eases the thumb's length.
- **A list's bar reads its first row's way in, not only its panel's fade** (`Shown = shown() * firstDealt()`; the user,
  2027-01-01): a panel that stays up while its tab's contents change never fades, so CLASSES' bar drew out on the first
  open and stood there still on every way back from EQUIPMENT.
- **Never compare two engine `Absolute*` sizes under a moving UIScale** (an open or close): they do not shrink
  together, so a short list "overflowed" mid-close and a bar flashed. Read both from the offsets you wrote. A
  ScrollingFrame left at the engine's default 100 x 100 until its first layout overflowed too: create it at 0 x 0.
- An Active dim on a SurfaceGui does not stop `MouseEnter`: whatever is covered turns its own input off.
- Idle life never keeps the clock awake: a bob on whole-unit steps runs on a slow `task.delay` chain and only a ring
  or a sheen wakes the clock for its own half second.

## Last Wave round 3: marks that load, a star, air in the badges, tickets bought fast

Fixes on the invite and codes rounds that became kit rules:

- **A lazily built part must be built before it is shown**: a slot created already marked went straight to its rest
  state and never built its glyph. Every change goes through one setter that builds first.
- **What a layout creates, it paints**: pips made by the layout after `paint` kept their creation colour.
- Measure drawn titles and descriptions and lay out again on a miss (an estimate of one line drew two).
- **Centre the box, not the drawing**: a half-texel shift to centre a glyph put it off the unit grid.
- A badge reserves a unit of air round its glyph; a button that takes a glyph reserves chrome + glyph + air before
  choosing its pixel size. **Never clip an oversized idle glyph as the fix**; judge the whole drawing with its shade.
- **Purchases in quick succession**: a counter's hold stacks (each purchase holds and releases its own), each flight
  pays its own slice, "+N" adds up while on screen, a piece taken by a newer throw still lands, and presses queue per
  card (a repeat press prices the next level against the balance less what is in flight).
- A refused button's face was keyed on the refusal rounded to the nearest quarter, so its decay stopped repainting at
  ~0.12 and ~9% red stuck: a key rounds up, so only a fully faded state keys as 0.
- A favourite gets its own gesture (a hop and a shine), not the banish's crunch or the purchase's thump.
- **Size-dependent visibility is refreshed at layout**: a tile given its data before its first layout hid its picture
  until a hover repainted it. Never depend on a hover, a close or continuous repainting to reveal first content.
- A view cache's "unchanged" check compares every field it shows, or a currency-only refresh leaves a stale number. A
  pulse caches its last drawn scale and writes nothing at rest.
- Celebrate and bank only on the confirmed claim, never the optimistic press.

## Last Wave: the loading screen and the warning (`loadingScreen`, built 2026-11-06)

This game's loading screen and `TeleportCoverController` came from it; what still binds:

- **One piece a file**: `init` owns the clock, the order the pieces start in and the public API, and hands every
  piece one frame record a frame (`Clock`, `Dt`, `Leave`, `ExitAge`); each piece keeps copies of what it last wrote,
  so a settled screen writes only what is meant to move. A new element is a piece with `Layout` and `Step`.
- A bar with no progress reported creeps toward 92% of its phase so a long wait still moves; finishing pays off.
- **A teleport is one screen**: `Player.OnTeleport` puts the cover up, a still copy of it (no particles) goes to
  `SetTeleportGui`, and the next place's loading script parents `GetArrivingTeleportGui()` and opens under it until
  its own title is laid out. A flow that knows a teleport is coming calls `TeleportCoverController.Cover(words)` and
  its give-up path `Uncover`; it never draws its own black (two old covers went up first and hid the new one).
  Teleports cannot run in Studio: their timing is checked in a published test.
  Until a cover's title is up the teleport carries the join's own screen, its bar empty (`keepJoiningAsync`): a pad's
  launch holds its cover for the fall, and a phone gone before it showed the flat base alone for 14 s. A copy is taken by
  the clock the screen is drawn at (`WaitReady`): by the real one, a long frame gave a copy with nothing on it yet.
  The copy runs no code, and a phone's join is drawn upright before the app turns: it is laid out again at every change of
  the screen's size (`LoadingScreen.Fit`), or it stands as a narrow column for the whole trip (seen 2026-12-26, 9 s). Its text caps are laid
  out again with it (TextSizeController's: kept, the letters stood small, far apart), and its backdrop fills the box, not
  `ViewportSize`, which leaves the notch out. Compare a Fitted copy with a screen drawn at that size, fonts set.
- A logo assembled from letters is drawn in the logo's own block style, never morphed from a font (two drawing
  languages read as a swap, not an assembly).

## Last Wave: the AFK zone (`afkScreen`, built 2026-11-06)

- **A wait the server counts gets a bar**: it fills from the open and from each payout, reads PAYING OUT when full and
  waits for the server's grant to strike; one full 4 s past its length with no grant starts its next count, as the
  server has.
- Two currencies earned side by side are one tally piece drawn twice, so they read as the same kind of thing.
- A readout that changes (a new minute) lights and fades; it does not bounce. An hour gets a strike.
- Two payouts landing together are staggered (0.14 s) so their chimes do not stack.
- Idle work on one slow `task.delay` chain (the clock sleeps); strings built once a second, keyed on what they show;
  a font fitted only when its size changes; `Visible` written only on a change.

## Last Wave: the lobby tutorial's card and pointer (`dialogueCard`, `tutorialPulse`, 2026-11-06)

- **A finished step is stamped** (DONE!, a tick, a thump) and held before the next line types in, so progress reads.
- **A pointer lives on a layer of its own over the pages** and follows its target's absolute box on events (position,
  size, `Visible` up the ancestors, its list's window), written only when it moves; living inside its target, every
  sibling drawn later covered it. It hides while the target is hidden or scrolled out.
- A click catcher placed from the card's corner covers the card; one anchored at its middle with no Position sat on
  the card's corner. The selection brackets frame the visible card (a frame value pointing at its outline), not the
  taller hit area; the card stays unselectable so the pad's cursor is not pulled off what the tutorial points at.
- **The line is one label pair a letter** (ink under, fill over, each letter's advance measured once with
  `GetTextBoundsAsync`), wrapped at whole words by the card. Each letter pops in (TextSize 0 -> 1.25 -> 1 over 0.26 s,
  rising in whole units), highlighted words wave, a replaced line falls out letter by letter, punctuation holds (0.18 s
  after `.!?`, 0.08 s after `,;:`).
- A pool of letters grows before any letter is written into it (a new glyph laid out empty cut a line short).
- Two clocks (the controller's real seconds, the card's scaled time) can cross: a press during the stamp is held and
  applied with the line. A cancelled thread checks it is still alive after every wait.
- The first line waits for the loading screen to be gone (with a deadline), never under it.
- "CLOSE" on a press that goes on to the next line is wrong: the chip says NEXT.

## Last Wave: the run options page (`optionsScreen`, `optionsCard`, `runSummary`, built 2026-11-06)

- **One press target a card** unless it has two real actions: a price on an unbought card is a picture, not a button.
- **Say a state in a word before drawing a widget for it**: a slide toggle read as "knobs but not really knobs". Use
  the switch players already learned on the Settings page; one shared idea, one component.
- Threat pips on a difficulty card were noise and went.
- A gain flies chips and motes from the card into the summary's total, held at its old value until they land
  (smoothed pressure, then a roll and a strike); a cut rolls down with a sting and no flight. The flight is called
  before the summary carrying the new total arrives, so the hold is in place. An opening count-up is a reveal: no
  strike, no ticks. Only a changed total rolls (a tab change replayed it as a fake gain).
- Rows filled before their layout showed zeros: rows are made where the data arrives.
- A summary that draws the same returns at once; colours are worked out only when they change; a hover repaints only
  the outline.

## Last Wave: the Robux purchase receipt (`purchaseScreen`, `PurchaseUI`, built 2026-11-06)

This game's receipt (`ShopController/Receipt`) is its port; the rules from it:

- **Its own gesture**: the card drops onto a growing floor shadow, slams (hit-stop, squash, dust puffed sideways off
  its feet), stamps its title and name, then prints its lines out from under itself, each rolling its count and
  stamping on the next note of a scale; the gaps close (0.42 s x0.9 to a 0.2 s floor). The slam hits as the price's
  tier. CONTINUE comes last; any press hurries everything to its end, B hurries then closes.
- Roblox's purchase dialog is treated as up until its Finished event; the receipt waits for it (at most 10 s) while
  keeping the wallet's hold alive. A grant long after its prompt is not taken as Robux.
- While it plays, the lobby and shop under it are deaf, the card behind does not strike, and no toast or global
  confetti doubles it.
- **Words on the dim with no plate under them are lost** over the page behind: the one thank-you is the tab.
- Rays and light leave by fading their image; the screen hides only once the fade is done, never cutting light
  mid-life.
- A line placed this frame has a stale `AbsolutePosition`: work a flight's start from the screen's own numbers.
- Sparks from a piece that swells start past its swell; dust is thrown where it crosses nothing.
- The leave's falling confetti never holds input: the lobby gets its input back when the dim and card are gone.
- A UIStroke draws with its text's transparency: hide the outline with the text until the stamp.
- A donation shows a receipt too: its dialog closing is its answer.
- One module holds the catalog's looks and what a bundle gives (`shopLook`), so the shop's chips and the receipt's
  lines cannot drift apart.

## Last Wave: readable reset and availability timers (2026-11-06)

A countdown shows at most two adjacent units (`5d 9h`, `23h 29m`, `29m 30s`, `30s`), no leading zeros or trailing
zero unit, days instead of piled-up hours, seconds only below an hour; positive fractions round up so a timer never
reads `0s` before its deadline (this game: `formatCountdown`). Elapsed clocks keep their clock format. Captions say
what resets (RESETS IN, REFRESHES IN, NEXT REWARD IN, green READY TO CLAIM), say RESETTING... while waiting for new
data, and zero alone never marks a reset done or grants anything. Long-duration ticks stay quiet. Rich-text labels fit
on visible characters, never markup bytes.

## Last Wave: the leaderboards (`leaderboardScreen`, `leaderboardRow`, `leaderboardFilter`, `donateScreen`, built 2026-11-06)

- **A board loads as placeholder rows** (shimmering bars, written only on a step), not "LOADING...", then deals in.
- Only the player's own row is voiced; frequent actions (filters) never move the screen.
- **The player's row is pinned** under the board while out of view or off the board (their own best, rank "-");
  pressed, the list glides to it and strikes it. The canvas has the band's height of extra room.
- **An empty board says why and offers the next step** (invite friends; finish a run; retry).
- A friends board is built on the server (the friend list read there, the player always on it), never from a list
  the client sends.

## Last Wave: Stardust packs, and the readouts that open the shop (2026-11-07)

- A currency readout opens the shop onto its packs: the panel opens, then the list glides to the section (ease
  in-out, 0.34 s plus 0.22 s a well's height, capped at 0.85 s, a tick each row passing), the section's title flashes
  and its cards beckon in turn. Already there: no glide. A wheel or touch hands the scroll back at once.
- **No "+" badge on readouts**: built to show they are buttons and rejected on sight.
- A pack's art in the readout colour that vanished on its card was moved to a card colour it stands out on.

## Last Wave: the ascension point's pixel glyph (2026-11-07)

Pick a glyph from many benched candidates. A glyph with trails ("rising") reads wrong on something circling or flying:
on the move it drops the trails and is anchored on its own middle.

## Last Wave: the lobby's BUNDLES promo (`promoBadge`, 2026-11-08)

- A promo button gets rays turning slowly behind it, twinkles and a sheen at rest (light only), more under the hand,
  and a burst on release; the shop opens 0.16 s later so the burst is seen.
- **Never label a permanent offer LIMITED** (false urgency): the tag says LIMITED only while the shown offer ends and
  is on sale; an offer off sale is never picked.
- Glints are born outside the badge's glow and tab and skipped past the screen's edge.

## Last Wave: the lobby's boost rack (`lobbyScreen`, 2026-11-08)

- Every boost held is a tile, data-driven; the badge counts what it still covers. **Off** reads before colour does:
  a grey palette, the picture dimmed and hatching laid over it.
- A caption names the tile under the hand; a touch has no hover, so a toggle shows it for 2.5 s.
- The tile flips at once; the server's answer and the counts push are coalesced into one update so a join never plays
  a switch.
- When the run starts, every boost that is on strikes left to right: these go in with you.

## Last Wave: what a quest puts away, and what it refuses (`questStow`, 2026-11-08)

- Something taken away to be given back later is shown as kept, not lost: each card folds into a parcel that is
  thrown into the warning that explains it, one landing after another with the gaps closing.
- A refusal at a prompt stamps a cross, flushes red, shakes its head and says why once (struck again on a retry, never
  stacked).
- A notice goes only to the players who had something open, once per event, coalesced in the frame.

## Last Wave: the lobby home's organization (`lobbyScreen` layouts, `lobbyPanel`, 2026-11-08)

- "Organize it" wanted an impactful change, not pieces moved along the edges: variants that only moved things were all
  turned down.
- Research rules that held: one primary action in the thumb zone, what changes the run grouped beside it, the
  platform's corners free, notices off the primary action, every element saying in words what it is and what waits.
- Check overlaps in `lune` at every screen shape (1920x1080, 1440x1080, 2340x1080, 844x390, 733x392, 640x360,
  1280x1024): on a phone an EXIT placed over READY landed on a player's profile.
- Empty places are quiet (small, faint) until hovered: they were the loudest thing on an empty lobby.

## Last Wave: the style meter (`styleMeter`, `StyleUI`, built 2026-11-12, played once by the user)

A DMC / ULTRAKILL-style rank and feed of loud words for the moments the player **chose** (plain auto-attack kills,
regen and pickups earn nothing). The user's brief: beside the player, not in a corner ("the current streak is far from
the eyes"), a setting to fade it out completely, loud flavour words ("plain labels sounds boring"). Its cues:
Sounds.md, "Style meter: its own cues"; feedback beside the character: VFX.md section 26.

- A new line stamps in (word at 1.7x, 2x for a headline, 3.6 Hz, damping 0.6), slides in from the player's side and
  rolls its points; the same move again merges (count punch, "SICK! x3"). Headline moves throw sparks and thump the
  rank. A rank up slams the letter, flashes, throws rings, lands a screen hit of the matching rarity and kicks the
  camera (a quarter at D, full at SSS); a rank down sinks; a hit flashes red.
- **Numbers going up**: every award throws its "+points" on an arc into the score, which lands with a punch and a
  climbing tick; a repeat inside 0.12 s adds to the number in the air; with all in the air the oldest lands early,
  so no points are lost. From S the rank sheds embers.
- **Words of 10 characters or fewer**: longer words fitted down read smaller than ordinary ones.
- **A stamp's damping is 0.6**: at 0.42 the headline sank 30% under rest and read as a wobble.
- The word draws over its count and points; every line moves down for a new one, the leaving ones too, and gaps close
  only once a leaving line is gone.
- **Opacity**: a CanvasGroup only between 0 and 100% (with margin, as it clips sparks); at 0 both ScreenGuis are off
  and updates are dropped.
- **Left of the character by default, right as a setting.** The camera holds the character left of centre, so the
  near edge aims 120 units off the centre and never enters the screen's outer strip on its side; on a narrow screen it
  gives up offset, not the strip. Nothing in a line reaches its backing's slant.
- Harder difficulties climb slower (a per-difficulty gain on every point).
- **Its own sounds, never the reward chest's**: borrowing them "makes the actual things that come out of the chest have
  less value". The screen hit borrows the rarity look only.
- Embers are born above the meter and only rise, fading in and out (born inside it they flickered through the tab).
- Draw what changed, not every frame: the drain keeps the clock awake, so the rank redraws only when something on it
  moved.
- **A spring missing from its step list fails silently**: declare it before the list that steps it.

### Seeing a story offline with `rur-native` (rur 0.8.0, worked 2026-11-20)

`rur-native` mounts the Rojo project itself. Name the project with `--rojo` (there are several), run from the repo
root with `RUR_ROBLOX_CONTENT` set (rur does not read `ROR_ROBLOX_CONTENT`); rur reads the project as plain JSON and
ours are JSONC, so `tools/uimatt/compare.py`'s `plain_project` strips the comments into a scratch copy:

`rur-native render --headless --offline --rojo <plain project> --story tools/uimatt/<Name>.story.luau --viewport 1920x1080 --scale 1 --time 3.3 --dir <dir>`

The output folder is `--dir`. A story that indexes something only Studio holds fails with "X is not a valid member"
and needs a placeholder. `--time` runs the story's clock to that moment (about 0.2 s a render), so a loop over times
makes a video (`ffmpeg -framerate 30 -i %05d.png`). Judge layout, sizes, overlaps and motion there; group images and
private meshes do not load. **That includes the baked gloss faces' atlas** (`BakedLooks.Pages`): a story that does not
swap its pages for `Assets/ui/baked/BakedPage<n>.png` draws every baked card, plate and slab as nothing but its glow,
and only the looks missing from the bake (drawn live) look right. The market's cards were judged blank that way for a
round (2026-12-15): swap them in every story, as `TitleToast` and `Pause` do.

## Last Wave: the pixel keycaps (`../Ballarc/Assets/ui/keys/authorkeys.py`, 2026-11-16, in game as `KeyImages`)

Every key, button and stick authored as two layers of colour indices (body: outline, lip, hole; cap: face, bevels,
legend), so a press sinks the cap into the lip and lights it. Picked: **Chunky Square** (bevelled all round, two-texel
lip, square letter caps 15 x 15) and the **Full** push. This game's pad pictures are the group's uploads
(`Assets/ui/keys/upload.py`, `KeyImages.GetForPad`). What the rounds taught, for any drawn glyph set:

1. Centre inside the bevels, on the plain face, with one plain texel round every legend texel.
2. Exact centring is a parity rule (width and room share a parity, same for height); a circle stays round rather than
   stretched to fit.
3. One font, one width: every letter and digit 5 x 5, or "1", "L" and "M" keys come out three sizes.
4. A family looks alike: all face buttons one circle size, sticks one, shoulder pairs one. A legend that does not fit
   its family is an error, never a bigger button.
5. Draw circles by row widths, by eye (11 is `3 7 9 9 11 11 11 9 9 7 3`): a computed circle outlined reads as an
   octagon.
6. Centre a shape on its visual middle (a triangle sits half a texel high).
7. A light twin is the same drawing with other colours.
8. A composite (a controller guide) has real proportions from photos, and a check refuses parts leaving the shell or
   crowding each other. Shapes come from the hardware.
9. A picture taller than its row drops to the biggest whole scale that fits, never a fractional one.

## Kill All The Monsters: a gun drawn as its model, and the hotbar's one slot (`GunPicture`, `Hotbar`, 2026-11-21)

The hotbar slot and the weapon card draw the gun's own model over a black copy of it as its shadow.

- **Fit the leaned picture, not the flat one**: roll the camera to the lean and fit the leaned bounds
  (`GunPicture.stand`); `Rotation` is only for gestures on top (fitted flat then turned, the pistol came out 86 px
  tall in a 96 px slot and 10 px off centre).
- **The shadow is part of what is centred**: the fit takes the drop into the height (a 6 px drop left every gun 2 to
  5 px low). One fit, two ViewportFrames: the camera is worked out once and given to both.
- **Measure placement from the model files**: `lune` reads `Assets/models/Guns` and runs the picture's maths on the
  parts' boxes for every gun before any Studio round.
- **Derive a gesture's clock**: a gesture read straight off `state.Now` (which ticks for every coin landing) re-ran
  every binding in the slot; behind a `derive` it holds one value at rest.
- Do not build what cannot show (empty slots nothing can sit in).
- rur draws nothing for a Plastic part offline (the error is only in `manifest.json`): bench stand-ins are
  SmoothPlastic.

## Kill All The Monsters: a bought Gold pack on the HUD (`Hotbar`, `Upgrades`, 2026-11-21)

The stamp over the money block, its strike and the bought slab's flash (`HudController/Gold`; VFX.md 38 is the
world's half, `Assets/effects/items/README.md` the beats).

- The money block's pulse is restamped by every rise of the counter, so thirty landings a second hold it swollen
  (smoothed pressure, free). The pack adds one strike on the last landing, nothing per coin.
- **The amount is said once, where it lands**: "+$1,000" stamped over the block the frame the coins leave (its first
  frame is its white one), dropping into the plate on the last coin. No banner: a banner is for what changes the
  squad's run.
- **A piece timed to a sound reads the sound's clock from its owner** (`CoinFlight.Shower.LAST`, which the coins land
  by and the cue was baked to), never a second number in the HUD.
- A swelling button is anchored at its centre, so it grows from its middle. A gesture longer than `stamp`'s 1.6 s
  stirs its own end.

## Kill All The Monsters: the hotbar's bought abilities (`HudController/Charges`, 2026-12-19, rendered in rur, not playtested)

A slot an ability bought at the stall (three at most and no gun's slot since 2026-12-26), copies stacked with an `xN` tag; BeACastleLord's
hotbar (`../BeACastleLord/src/FeedTheCore/Client/UI/Components/hotbarSlot.luau`) carried over onto pictures and our
gloss cards.

- **A square slot draws every ability picture at one share** (`Layout.PICTURE`, content 0.78 of the slot): every
  picture's content reaches 0.9 of its half along its long side (`Assets/ui/rendered/abilities/zoom.py`).
  `AbilityPicture.Zoom` is the cards' (their room over the name band) and drew the Foam Cannon past the slot.
- **A slot is its ability, not an index** (`vide.values` on the list; a stack makes each ability one entry, and
  `AtLevel` caches its copies, so the record is a stable identity): a slot slides to its new place on a firm spring
  and leaves with its own exit, where index frames swapped pictures and showed the last ability twice as it left.
- The row is pushed, not re-laid out: every standing slot dips 4 px as the count changes
  (`Charges.Flinch`); a leaving slot is kicked up before it drops; a press is flash, dip, key pressed in, a 12 degree
  knock of the picture, the house sheen and a light from the slot's floor in its colour, all on the frame of the press.
- **The gap between casts is BeACastleLord's square cooldown wipe**: two halves of the face, each clipping a full copy
  whose stepped `UIGradient` turns about the middle. Mirrored (left `180 - clamp(deg, 0, 180)`, right
  `180 - clamp(deg, 180, 360)`) it covers counter-clockwise from twelve, so as it runs down its edge sweeps clockwise;
  a bright band under it trails the edge. Within 2 degrees of a half's end it is drawn whole or not at all (the
  gradient's edge on the clip's disagrees by a pixel). **On a coloured face the cover is near black at 0.22**: at 0.42
  it read as a grey wash, lighter than the face's own deep top.

## Kill All The Monsters: the weapons screen's skin strip (`WeaponsController/Stage`, 2026-11-29)

**Read the screen's own pieces before saying a control is missing**: the plate and swatch under the stage were
already the picker's place (memory: check existing UI before saying missing).

- A swatch a look, centred on the one swatch's place: the look on show wears the ring, the look held the tick, a look
  not owned the lock and its gun drawn dim. The row is built once for the gun with the most looks
  (`Parts.MAX_LOOKS`); a hidden swatch draws no gun.
- **A locked swatch is still a button**: it puts that look on the stage, and TRY takes it to the range owned or not.
  Only EQUIP asks for ownership (LOCKED / EQUIPPED / EQUIP). One button: no second "use skin" control. The screen
  opens a gun on the look it is held in (`Parts.HeldLook`).
- A look is a number on the screen and the wire (0 the gun's own), the skin's Name in the profile.
- On a pad L2 / R2 step the looks; their stickers show only for a gun with more than one (`When`).
- Story: `tools/uimatt/Weapons.story.luau`, moments `Skin`, `SkinOwned`. Open: nothing sells or gives a skin yet.

## Kill All The Monsters: the weapons screen's trait tags (`WeaponsController/Info`, 2026-11-30)

The word beside the rarity chip printed the gun's `Hold` (both shotguns read RIFLE); a kind word was tried and removed,
since the name says it (CLAUDE.md, "Data"). **In a horde shooter a tier's guns are told apart by what they do to a
crowd and to a boss**, so the panel says what the bullets do that its three numbers cannot.

- One outlined tag a trait in the rarity's accent (the index's attack tags' look): `8 PELLETS`, `PIERCES n`,
  `KNOCKBACK`, `EXPLODES`. Words a kid reads. A gun with none shows nothing. A new mechanic on `TGun` gets its entry
  in `Info`'s `TRAITS`.
- Centred in the band between the big slab and TRY / SHOW, padding 14; a fourth tag wraps, and two rows stay clear of
  both buttons' brackets under a press.
- Left out on purpose: the snipers' wide `HitRadius` (reads as nothing; offered as "BIG BULLETS" if wanted), range
  and fire rate (numbers, not traits).
- Story: `Weapons.story.luau`'s `Gun` control on Rest.

## Kill All The Monsters: the index's prizes (`IndexController/Prize`, `Claims`, 2026-12-22, rendered, not playtested)

Every discovery pays, and the screen had to say so without a piece more to look at ("don't feel crammed").

- **A prize takes the place of something that said nothing.** A locked card's Gems stand on its name plate, where "???" was:
  no card has a piece more than it had. A chip on every card was busier, and prizes in the details alone were never seen.
- **An amount is its currency's icon, then the number, never the word** ("+73 GEMS", "250 GOLD", "10,000 ROBUX"; the user,
  2026-12-26): `Lettered.Amount` (`Lead`, `Before` for the words ahead of it: FRIEND BOOST, ONLY), `TPlacement.SubLead` on a
  prompt, `Lead` on a `Reveal` line, `Icon` with `HasIcon` on a Tag, `Glyph` on `Heading.Info`. The icon is always on the left, as a
  `$` is. A word stays where the icon is drawn beside it already (GEMS under a pile), in a full sentence, and where nothing is counted
  (NO BONUS GEMS).
- **A prize never looks like a price** (the user, 2026-12-25: "it seems like something you can buy"): a Gem and a bare number under a
  padlock, or under a thing's name, is what a shop shows. PRIZE or PRIZES stands beside it where there is room (the page cards, the
  whole index's), and the amount is a gain everywhere (`PrizeParts.Row`'s `IsGain`: "+25"). Options:
  `Assets/ui/rendered/live/preview/index_prize_options.png`.
  The same on two other screens: Level Rewards' amounts are gains ("+420 GEMS", beside a padlock), and the results' DOUBLE YOUR GEMS
  shows the run's Gems, an arrow and what they become ("7.6K -> 15.1K", the user's), never the doubled total alone over the Robux button.
- **The details' tags take a second line** rather than shrink (a boss's five were drawn at 12 to 16 px): the stage gives up its foot for
  it, its picture moved up by half, and only past two lines (a phone's stage has one to give) do they shrink to fit. **A description
  has three lines and is cut without a word past them**: about 105 characters in English, 95 to hold in a longer language too (`tools/lune/index.luau` fails one over 114).
- **A page pays itself as it comes up** (the user: "just like the orders or the achievements"), never by a press on each
  card, which only picks it. Asked for at once, so a quick look pays as a long one does; played once the page has settled
  (1.05 s from an open, 0.75 from a pick): green glow till then, then the cards strike 0.09 s
  apart, their Gems flying out of the card itself with a tick in its corner, and nothing extra is left (the user, 2026-12-26: a
  "+25" in the corner was gone before it could be read). The Gems in the air are shared by the cards that throw together
  (`IN_AIR`; `GemPayout.Burst`'s `most`). **With the player's REWARD FLIGHTS off nothing flies**, here as anywhere: look at that
  setting in their save before looking for a fault (the user's own was off when they saw none).
- **NEW comes off by itself** 2.5 s after its card is in view and paid, or as its page is left (`Claims`' `readSeen`); one under
  the window's foot keeps it until it is scrolled to, and a press still takes it off at once.
- A card out of the scroll's window strikes with the last one in it; one still being revealed waits for its reveal.
- **CLAIM ALL is for the pages not on show**, in COMPLETION's place while any has something waiting, so the phone's panel,
  full to its foot, needs no room for it. Each page's card strikes for its whole page, a step higher each; the slab's Gems
  count down as the counter's climb, and it leaves on the last one. It never counts the page on show.
- **Cut short, nothing is lost or held**: a page left before it struck strikes once on its own card; the screen shut, what
  has not flown goes straight to the counter. `index.luau` plays 400 random visits against the real service.
- **The whole index's prize stands under COMPLETION's bar** (the user, 2026-12-25), until it is given: the Collector Aura's picture and
  name over its 5,000 Gems and its title, laid out as a page card is, and gone with COMPLETION while CLAIM ALL is up. A phone's
  panel had 44 px under the bar, so the page cards stand 14 apart (16 before) and COMPLETION 23 under them; render it with
  `--viewport 2411x1080 --topbar-inset 159`, since with no top bar the panel is 65 px taller than a phone's.
- A page's card says what the whole page gives at its right end, gone once given, and wears "!" while anything on it waits
  and it is not on show. Its NEW band stays off while those Gems are there: it lay over them.
- Story: `Index.story.luau`, moments `Claim...` (the real `Claims`, its server stood in for). Previews:
  `Assets/ui/index/preview/prizes/`.

## Kill All The Monsters: enemies drawn in their rigs (`IndexController`, 2026-11-22, playtested in the Lobby)

The index draws every enemy as its own skinned rig on its card, its page's head tile and the stage; an unknown one is a
flat silhouette that a discovery burns white.

- **Read the rig's front before placing a camera**: these rigs face **+Z** (Models.md 7); a camera at -Z showed every
  enemy from behind.
- **A skinned body in a viewport stands in a `WorldModel`**, or its bones do not deform and its Animator does not play.
  Load clips once the copy is in the DataModel.
- **A still body is a paused clip, not the rest pose** (arms straight out read as a T): every picture plays the Walk
  paused mid stride (`AdjustSpeed(0)` at a `TimePosition` set once the track has a `Length`), walking only under the
  hand or on the stage. Every enemy walks, bosses too.
- **A layer holds its copy only while drawn**: built as it fades in, destroyed as it fades out; a crossfade is two
  viewports, the incoming one taking the other's `TimePosition`.
- **A silhouette of any colour is one white body, tinted**: clear `TextureID`, white SmoothPlastic, white `Ambient`,
  black `LightColor`, and the viewport's `ImageColor3` is the silhouette.
- `vide.show` ends the scope but leaves the instances: destroy what the branch built in its `cleanup`, or a hidden
  screen's rigs go on animating. A gesture that is over stops reading the clock.
- **The Lobby needs the Game place's rigs and clips** (`Models.Enemies`, `Animations.Enemies`, Studio-owned in both):
  a new boss's clip folder goes into the Lobby too.
- **Draw the body as the game draws it**: solid once arrived (a rig saved at 0.75 transparency), a guard's glow as a
  flat copy at the Highlight fill's transparency (a viewport draws no Highlight).
- **A long body is framed by its measured outline, never its bounding box**: the T-Rex framed by its footprint's
  diagonal came out a third of a zombie's size ("feels less powerful than the zombies"). `FRAMINGS` holds its rest
  turn (-21 degrees, the user's pick), camera distance and look, measured over every frame of its walk
  (`Assets/models/Bosses/TRex/anim/index_fit.py`); it takes none of the stage's sway.
- **A picture that turns under the hand gets the whole card to turn in** (`Picture` `Room`): its viewports cover the
  card's face, clipped, and the field of view grows with their height (`tan(FOV / 2) * room.Y`).
- A hover turns the enemy to face you as a share of the way from its rest (`Face`), not in degrees.
- **Measure a framing on the rig's own .blend, headless** (`blender -b <.blend> --python <script>`, deformed vertices
  via `evaluated_get(...).to_mesh()`): Blender's (x, y, z) are Roblox's (-x, z, y) for a rig facing +Z; skinned `Size`
  is the rest box times its import scale (1.25), so work in ratios. A probe printing each viewport's absolute size,
  position and FOV checks numbers, not the look: say so.
- **The index's words describe, never coach** (`TEnemy.Description`, the user's, 2026-11-26): what it is and does, no
  "kill it before". About 110 letters at most (three lines at `DESCRIPTION_TEXT` 19 over 392 px). A tag is the
  player's word; a boss whose moves share one attack kind names them (`TEnemy.IndexTags`).

### The card's padlock: one lock that opens, no corner badges (2026-11-23)

Corner badges were sent back (a tick on a found card says nothing the enemy on it does not). An unknown card wears a
big padlock (80 px) over its dimmed silhouette; a found card wears nothing, its NEW ribbon in the freed top right.
A header count that counts nothing the player needs went too.

- **A picture that moves in parts is cut, not regenerated** (`Assets/ui/rendered/split_lock.py`: shackle and body in
  the Lock's own frame, stacked they are the Lock pixel for pixel).
- The unlock runs off the reveal's own clock before the burn (`Parts.Timing.REVEAL_UNLOCK`): the lock shakes, the
  shackle clicks up and swings open on its long leg (a picture turned about its middle and moved round the foot),
  the body jumps, all rises and fades as the silhouette burns. A locked card's padlock grows under the hand and
  rattles when pressed. Previews: `Assets/ui/index/preview/unlock`.

### The EVENTS page: marks, not models, and loot that spills (2026-12-11, rendered in rur, played in the Lobby)

Each run event was drawn by its rendered mark (the one its banners wear), since the lobby held none of the events'
models; since 2026-12-12 only the treasure bodies are (below). A picture in colour cannot burn white, so an unknown mark is tinted dark, burns to a pale lilac and comes
through in its own colours (`Parts.EventTint`). Unknown, nothing on the panel may give it away: the PAYS picture
stays a coin until the event is met.

- **On the stage the mark floats** (7 px over 2.6 s, 2.5 degrees over 3.7 s, two clocks so it never repeats a beat),
  pops on a click in its own sound (`TEvent.Sounds`) and on its reveal with its own jackpot. A burst of its Gold and
  Gems spilling on the stage was tried and sent back ("no need the gold and gems particles").
- **Its numbers are an enemy's four rows**: SEEN, COMPLETED (the times it paid this player as it ended in the run: the
  banners' "JACKPOT!" / "CURSE BROKEN" / "TREASURE FOUND!" / "CRYSTALS MINED!", never "NO HITS, NO LOOT"), PAYS and
  RARITY on a three-cell bar.
- **An offline story swaps images as they are set**, not only as instances are added: a pool built empty and given
  its picture later kept the group-owned id, which 403s offline and drew nothing (`Index.story.luau`'s `swap`).

### The EVENTS page: each event's own models (2026-12-12, rendered in rur, its code run in a Lobby playtest)

Later the same day the Index draws each event's render instead (`TEvent.Icon`, no ViewportFrame: "No live model where
a picture will do"); its turns and spins below are gone, the pose and light are the render's.

The user's call: an event is drawn by its own models in ViewportFrames, as a relic is, except the treasure bodies (a
treasure body will be any enemy, so no one body is its picture): those keep their marks (since 2026-12-12 the game's
pixel coin and Gem rendered, as the rule "An event's mark" says). `IndexController/EventPicture`
copies `TEvent.Picture`'s pieces from `ReplicatedStorage.Models.Events` into GunPicture's two frames; an event with no
picture, or in a place without its models, draws its mark as before. Previews: `Assets/ui/index/preview/event-models/`
(`stages.png`, `r3/cards.png`, `hover/`, `reveal/`, `stageclick/`).

- **Pose and light it as a run shows it, at the moment it pays**: the saved models are rests with their lights off
  (the pieces modules light them). A piece's `Glows` lights its named parts (EmissiveStrength, Color white, the
  pieces modules' own "on" values); `Pose` names one of EventPicture's poses: the chest thrown open on its gold
  (huntPieces' pop, settled), the meteor crystal's cluster and a meteor with its plates standing out (the generated
  `meteorLayouts` / `meteorShapes`, moved to GlobalClient for this). Several pieces make one picture (the shower: the
  crystal and a meteor coming down over it, `At`).
- **Framed level, in an unseen room as wide as its widest turn** (the horizontal diagonal) and as tall as its pitched
  view, then seen over by its pitch: every picture turns. The card's box is the card's picture room (184 x 150, not a
  square: a wide body was shrunk to the square's side). Flat light, as the relics: the pixel paint carries the
  shading, and the default light left them darker than the zombies' marks beside them.
- **Under the hand it lifts, leans and turns round on its own** (`EventPicture.Turntable`: 80 degrees a second, wound
  up at 5 a second; let go, it springs to the nearest whole turn, facing you). **A reveal whirls it one whole turn** as
  it comes through, and on the stage a click hops, pops and spins it one turn, a drag turns it.
- **A spin on a spring that homes to the nearest whole turn is a flick, not a moved target**: putting the yaw one turn
  back left it already home and nothing moved. Flick it past half a turn (above about `180 * omega / 0.55` at damping
  0.5: 3,000 degrees a second on the card's spring, 2,600 on the stage's) and the spring carries it on round.
- **Unknown, it is the model tinted dark** (`Parts.EventTint`, the relics' way) under the padlock: its glows show
  faintly through the dark, as a relic's do.
- **The models are Studio-owned in all three places** (the Game place's are the source); a changed model goes into the
  Lobby and AFK too: `python3 tools/studio_copy.py game lobby ReplicatedStorage.Models.Events.<Name>
  ReplicatedStorage.Models.Events` (and `afk`), then save both. Offline, `Index.story.luau` (moment `EventModels`, the
  stage's event by the `Event` control) draws them with each mapped to its `*_local.rbxmx` in a copy of the project.

## Kill All The Monsters: controller support (2026-11-29, linted, pad movement and lobby screens played by the user)

| Owner | Does |
| --- | --- |
| `GamepadController` (global) | The pad's selection (`SetFocus` / `PushFocus`), the B / LB-RB / per-button stacks, `PushMenu`, `PushCursor`, `Screen` (one registration a window), `Rumble`, the key stickers |
| `UI/PadMarker` | The one travelling marker on `GuiService.SelectedObject` |
| `UI/Pad` | `IsActive`, `Brand`, `IsDown(key)`, `RightStick` as vide sources |
| `Components.PadGlyph` / `KeyBadge(key, size, props, padKey)` | A pad button's picture in a view; a key badge that becomes it on a pad |
| `KeyImages.GetForPad` | The pad's picture in its brand (the group's own uploads: another owner's images do not load) |

### The map the user asked for

Game: D-pad Up / Down health / gun upgrade, X / B / Y ability 1 / ability 2 / ultimate, A jump, RT fire, LB / RB the
hotbar, R3 zoom steps (22, 12.5, first person), D-pad Right SKIP WAVE, Left AUTO-SKIP, Select the HUD cursor (onto
SQUAD; again to Settings; with either up it swaps; B lets go). The shoulder lock is always on with a pad in use.
Upgrade cards: the hand lands on the middle card, D-pad or stick walks, A takes, X rerolls; the selection under them is
put away and handed back (`PushFocus(nil)`).

**A pad only plugged in is not in use**: Roblox makes it the `PreferredInput` from the join until a key is pressed, so a
mouse player started shoulder-locked with the pad's pictures on the HUD. Whether the player is on a pad is asked of
`GlobalShared.Utils.padInUse` (through `GamepadController.IsGamepad` or `Pad.IsActive`), never of `PreferredInput`.

Lobby: each HUD button has its own pad button, worn as a sticker on its top right corner (a "!" notice takes the top
left): SHOP / ORDERS / INDEX / LAB on the d-pad, INVITE on X, WEAPONS / PLAY / CHARACTER on LB / Y / RB
(`Hud.PAD_KEYS`), quiet while a screen, the cursor or the range is up. Select brings a cursor onto PLAY, again to the
top bar.

### A window is one `GamepadController.Screen` call

`IsOpen`, `Close` (B), `First` (where the selection lands: a getter tried until it can take), `Prev` / `Next` (LB /
RB), `Root` (a `SelectionGroup` fence, every `SelectionBehavior` Stop, so the d-pad cannot leave onto the covered HUD),
`Refocus` (lands on `First` again when it changes), `KeepsRunKeys`, `Gui` with `Keys` (`{ Key, Press, Button }`: a pad
button doing a button's work from anywhere on the page) and `Tabs` (`{ First, Last }`). With `Gui` set the window wears
its stickers: B before EXIT, LB before the first tab, RB after the last, each key on its button's corner, dipping as
pressed. `Find` patterns: a name, `Start*`, `*End`, `Container>`. **The selection lands on the obvious target, not the
top-left one** (Daily on today's reward, SPIN on the spin button).

### What the rounds taught

- **The marker REPLACES the button's own brackets**: same bend (`BRACKET_RADIUS`) and leg, only the line thicker; the
  own set hides while the marker is on it. A halo, a rounder bend or longer legs read as a different, bigger thing
  ("they just needed to be thicker, not larger"). A closed set's corner window is half the frame: a leg is the own
  window less its slack only while that is under `CLOSED_SHARE` of the shorter side, or a picked card gets giant
  corners.
- **`AbsolutePosition` is one space for every layer; a `Position` is from its own layer's corner** (a top bar higher in
  a layer that ignores the inset). Copying the target layer's inset settings did not fix it, twice: place every piece
  off the marker's own root frame's `AbsolutePosition`.
- A top bar icon is selected by TopbarPlus's `ClickRegion`, wider than the skin's `Body`: frame the Body (found from
  `IconButton`). TopbarPlus's own pad feature is off in the vendored `Features/Gamepad.lua` (`GAME_OWNS_SELECTION`).
- **While anything is selected the engine moves the selection with the left stick and A**, and the body stops: only a
  window the player opened takes the selection (a down plate that grabbed it stopped walking and jumping).
- vide makes no effect inside another effect: a screen's page watcher sits beside its open effect.
- The engine presses the selected button on R2 too: a menu holds the triggers (`PushMenu`).
- **B backs out one step at a time and never casts**: the back stack is bound over the abilities while anything is
  pushed, and an ability's pad key refuses while a menu or selection is up (`isPadKeyBusy`).
- Pad movement dead while its input arrives = `StarterPlayer.CreateDefaultPlayerModule` on in the saved place
  (Architecture.md, "Studio, playtests and probes"); found by a client probe wrapping the ControlModule's `moveFunction`.
- Offline: `tools/uimatt/PadMarker.story.luau` renders the marker's travel, stretch, replace and EXIT frames
  (`Assets/ui/pad/preview/`); the story moves the marker's root into its own tree, as rur draws only that.

### Round 2 (2026-11-29, linted and partly rendered, not played: Studio was unreachable)

| `Screen` field | What it does | Why |
| --- | --- | --- |
| `ExitGui` | The ScreenGui EXIT stands in when it is not `Gui` | The party screens' EXIT wore no B |
| `Keys[].Place` | `Corner` (default), `CornerLeft`, `Before`, `After`, `Slot` | A key at a window's right edge goes on the top left; a carousel's keys stand beside its row |
| `Keys[].When` | The key works and shows only while it says so | The shop hero's L2 / R2, only while the selection is on that card |
| `List` | Only buttons inside these containers take the selection | Weapons, Classes, Equipment: every other button has a key, so the pad walks the cards alone |
| `OwnsStick` | The right stick scrolls no list under it | Those screens turn the gun or avatar with it |

- **Key pictures stay inside their panel**: a tab row near its panel's edge slides right on a pad
  (`Components.PadTabShift`); a row filling its panel draws in to 0.8 (`PadSqueeze` / `Squeezed`) with its L2 / R2 in
  `PadSlot*` frames beside it. "On the buttons" was sent back: a carousel's keys stand at its sides. A column of tabs
  wears no LB / RB.
- Every key picture grows in on its button, shrinks away as its screen shuts or `When` ends, and dips about its middle
  on a press (`PadGlyph` scales an inner face).
- **Selection rules**: no ScrollingFrame is a stop; a pager's pips and arrows are not stops when L2 / R2 turn it; a
  pad-only button that does nothing on a screen goes; walking onto a card picks it (`ItemCard.OnSelected`); a turned
  carousel keeps the selection on the same button of the new page. A panel's tab row the triggers turn is no stop
  either (the locker's ITEMS | COLORS | ADJUST, 2026-12-16): left out of `List`, its L2 / R2 stand in the `PadSlot*`
  frames `TabBar`'s `PadKeys` puts beside its first and last tab, and the new tab's first control takes the selection
  only if the turn hid what it was on. **A rail of sections is picked by A, never by walking onto it**, and the
  selection stays on the rail (the user's, 2026-12-16: walking down the locker's rail picked every section on the way
  and threw the selection into the panel).
- **A with a selection up never reaches ContextActionService** (the engine presses the selected button): a screen's
  own A is heard from `InputBegan`.
- The marker retries until it can frame its target (a first card growing in is too small in its first frame).
- **Scrolling**: the right stick scrolls the selection's list (or the biggest in its layer), and a selection is
  scrolled into view with room for the marker, a first or last row taking the list to its end, all through
  `Scrollbar.Units`: `CanvasPosition` is screen px under a UIScale.
- **Settings rows are the stops**: the d-pad walks rows, then RESET ALL (only while anything differs), EXIT, round to
  the top; left / right move a slider (held: again after 0.35 s, then every 0.06 s, saved on release) or set a switch;
  A flips a switch, Y resets the row.
- A held upgrade card keeps open thick corners over its frame (closed, they read as the frame).

### Every move lands where it is pushed (2026-12-28, every lobby screen walked in Studio with the emulated pad)

The user's test of a controller check: right selects what is at the right, left what is at the left, up, down and the
stick's diagonals too. `python3 tools/studio_pad_walk.py lobby` presses every way from every button of the screen that is up and
lists each move that went elsewhere. What the first walk found, all in `GamepadController` unless named:

| Fault | Why | Now |
| --- | --- | --- |
| The mission map took no selection: CREATE could not be pressed | A window opened for the first time in a visit is built after its `IsOpen` turns; the focus gave up after half a second | `First` is asked again until it answers (`Follow`), and until the player moves the selection |
| ORDERS and INDEX opened on EXIT, a turned tab left the marker on the old tab | The same: `First`'s last resort was there first, and the engine throws the selection anywhere as a page is hidden | `Exit` waits 0.6 s and is left for something better; a selection lost in the first 2 s is put back |
| The d-pad walked out of windows onto the HUD | `RootOf` gave the first frame (a dim, flying Gems), or nothing yet | The fence is on the whole ScreenGui, set as soon as it is there. **Every window gives a `Root`** |
| CLASSES opened on another class than the player's | The card was still growing in from nothing: the engine refused it for its neighbour, and walking onto a card picks it | What `First` gives is waited for until it is 4 px (`isReady`; never passed over for another: SETTINGS then opened half way down); `First` there is the class on show |
| Down from a list's last card went to a button on the other half of the screen | The engine takes the nearest at any angle | A move more than 2.2 times aside what it goes along is taken back (`judgeMove`), but for one inside its list or onto EXIT |
| The HUD's cursor walked onto the plaza's leaderboards | A SurfaceGui's px are read as the screen's | No button on a SurfaceGui is a stop |
| R3 did nothing (WEAPONS' COLORS) | While anything is selected the engine keeps R3, as it does A, from ContextActionService | Both are heard from `InputBegan` (`ENGINE_KEYS`) |
| After a buy at the black market the pad was on the shop's Gems + | Its cards are hidden for the show, and the engine puts the selection on any button of any window | A jump out of the window from a hidden button is undone, and the selection comes back to that button when it does (`judgeMove`, `hidden`) |
| The black market's cocoons for sale were jumped over; right of CLAIM was its own card | **A button inside a selectable button**: the d-pad skips the outer one or comes back to it | One stop a card (the inner button `Selectable = false`), its press doing the work |

- **A key is one thing at a time**: a prompt's button is L3 everywhere (`PromptController`; Roblox's own X opened the lobby's
  INVITE FRIENDS too), and in the range the HUD's key pictures the range uses are gone (`Hud.IsKeyTaken`).
- COLORS on the weapons screen walks its rows, swatches and gradient as the locker's does, from its first row.
- The match walked the same day (HUD, SQUAD, SETTINGS, the wipe and EXTRACTED cards, prompts, the stall, the pods, the
  tutorial's three button steps): the one fault was AUTO-SKIP turning on from a d-pad press under a scene, its switch out
  of sight (`HudController`: nothing while the HUD is hidden).
- The leaderboards' time tabs in the plaza are therefore for mouse and touch only; a pad still has their DONATE prompt.
- With two pads plugged in the one being pushed counts (`Pad.RightStick`): the first's stick at rest hid the other's.

## Kill All The Monsters: the shop's bundle shows (`ShopController/Stage/Show`, 2026-12-05, filmed in ror, live scene not playtested)

A class bundle's hero page plays a scene of the class against the match's zombies, the lens moving as a boss scene's
does, ending on a pose that plays on. The same beats play in the SHOP theatre's case (Maps.md 14). The tools' README is
`Assets/ui/shop/show/README.md`.

### One scene, two ways of showing it

- The scene is game code: `Show/Director` runs it (beats, zombies, hero, lens), a moves module a class (`Moves` the
  Minotaur's, `LichMoves`, `GargoyleMoves`, `BogMoves`, `WitchMoves`: one function a move through the game's own
  effects modules and numbers), `Hero`, `Zombies`, `Keys` (keyed motion on a cubic), `Flight`, and the scene data
  (`<Class>.luau` for the card, `<Class>Case.luau` for the theatre). `Parts.SHOWS` lists the bundles with one.
- **Live in the card** (`Parts.GAME_LOOKS.Hero = "Show"`): a ViewportFrame over the card's face, the player's own
  avatar wearing the class's pieces, the lobby's monster rigs and clip sets (the mummies' since 2026-12-14). A viewport draws no particles, Beams or lights
  but does draw parts, so the card draws every part an effect has: a `Silent` stand-in timing the effects' callbacks
  with each kind's exported part code (the Minotaur's), or for a class whose look is mostly parts fresh copies of its
  own effects modules pointed at the viewport (`LichCard`, `GargoyleCard`, `BogCard`, `WitchCard`: `SetWorld`,
  `CardCopies`, `CardBudget` standing in for `fxBudget`, laid far off at `Show.CARD_FAR`). A new family copied that way
  gets the same world hook, never a copy of its numbers. Free.
- **Filmed** (`render.sh`): the same Director in ree with the real effects, for a VideoFrame (`Parts.FILMS`,
  `Film.luau`), carrying the card's face (`face.sh`, `compose.py` crossfading the loop's end into its start). **Each
  video upload costs 2,000 Robux**, needs an ID-verified creator and is not refunded if refused: never the default.
- What the card shows differs from the live film only in the avatar and the ViewportFrame's lighting (its `Ambient`,
  `LightColor`, `LightDirection` in `Show/init`), which ror cannot film: tune those in a playtest.

### Order of work for a new bundle's show

1. **Two scene modules**, data only: `<Class>.luau` and `<Class>Case.luau`, with their `Parts.SHOWS` and
   `TheatreController` `SHOWS` lines and `Worn` sets. Card: studs on the floor, the lens from +Z toward -Z. Case: the
   stage's frame (+Z the glass), every body in through a hatch, a negative `CasterId` (`Routes`), everything under the
   case's ~16 stud ceiling (a giant drawn smaller). A scene's `Class` picks its moves and effects set (`Show/init`'s
   `gameFx`, `show.luau`, the Director's `classMoves`). A bundle whose pass is not made yet (0 in `EGamePasses`) shows
   only on the shop's bench, in Studio and in the test copies (`Parts.IsShown`).
2. **The moves** play the server's part as the kind's own preview harness does (`Assets/effects/<class>/preview_*.luau`:
   who is hit, what slides, what hunts what): copy that logic, never invent it. Effects find the show's bodies through
   their own callbacks, routed by each zombie's negative body id (`show.On`); a hook with no caster (sound, shake) is
   taken near the hero (`show.Hook`) and voiced only while the world show is heard (`show.IsHeard`). The weapon is
   posed by its hold's own motion module (`Hero`'s adapters); a gliding, winged or riding class moves on the game's own
   code (`Hero.Glide`, `Wingbeat`, `rideFx`, `toadRide.Drive`: the Mandrake rides its bundle's toad).
3. The card's live scene draws every part an effect has (above).
4. **Stage the crowds by when each blow lands** (rules below), climbing out on the floor picture's opaque middle
   (`show_floor.png`, opaque over its middle 65% each way: under its fade a body is seen below the floor). Every `At`
   stands inside the ellipse of 65% of the scene's `Floor.Size` round its `Middle`, with a body's reach to spare.
5. `PROBE=1` and read every line of `out/probe.txt`, then `staging.py` on it (every card and case); `QUICK=1` and read
   contact sheets (`sheet.sh`); `smooth.py` before and after any smoothing; the theatre with
   `Assets/models/Lobby/Theatre/film.sh SCENE=`. `LIVE=1` films what the card plays. The full film only last.
6. Lint, compile, `tools/uimatt/sweep.py Shop ShopStage`, and a Lobby playtest (the theatre's show, and a probe that
   mounts `Show.Bundle`, read for errors through `LogService`). Studio's capture shows neither a ViewportFrame nor the
   world in a playtest: the look is judged offline. The theatre plays only offers the player does not own.

### What the user asked for, round by round (the rules)

Settled over the Minotaur's eight rounds and the Lich's, Gargoyle's, Mandrake's and Witch's first passes (2026-12-05 to
12-09).

**The game's own pieces, measured**
- The game's effects modules and kits, the match's monster rigs and clip sets, its ragdoll, blasts and corpse numbers, its
  abilities' numbers, the boss scenes' camera path and shakes. Every piece written fresh came back.
- **Measure frame by frame before showing** ("it's like you didn't even measure"): the probe logs each zombie's root,
  state and flash, the hero's parts, the weapon against the body, every summon's prey and blows. What it may still
  print is listed in the README. Smoothness is measured (`smooth.py`: each part's change of speed frame to frame); a
  jump left is an impact (a landing, a weapon biting the floor), never a start or a stop.
- A blow deals what the game deals (a ray hurts everything on its line and marks only what lives); a weapon with a
  splash aims as the game aims it (smart aim, led a little); a blow's reach is measured before staging round it
  (`BoulderCore.Blow` printed in lune).

**Zombies: no zombie ever stands waiting** ("most of the zombies stay still and wait to be killed, I don't like that")
- They face their own +Z, come in near where they will stand as match spawns do (up out of the floor on their Spawn
  clip since 2026-12-14, started early so they stand when the old drop landed; walked in from off the floor's
  picture they read as floating), are thrown and tumble about their middle, and every one dies to some move.
- A body chases the hero from where it lands (`Zombies.Chase`: to `near`, a creep into reach, swings on its own beat,
  its goal kept on where the hero is now) on a velocity eased toward its goal, its walk clip at its speed over its
  data's `BaseMovementSpeed`, turned the way it goes.
- **A crowd meant for a blow is on its way through that blow when it comes**; a move aimed at a crowd follows it. A
  crowd always comes the hero's way: one that must not reach him comes in slowly and stops short (`Near`), or crosses
  toward his side, never marches off. A class with things standing in the field gives the crowds something to do
  (bodies stop to bite a statue, `TZombie.Prey`, arriving 1.5 s before the blow that ends them).
- **Each blow gets a crowd of its own**: a big area (a splash, the Cauldron's ring, the pods' 34 studs) eats the next
  move's crowd unless it drops in after; a move that bursts into more (the Death's Head's swarm) needs as many bodies
  of its own; a long blow (a ride) gets a trickle to its end; nothing targets a body still falling through its hatch.
- **Every summoned hunter has its own crowd for all its time** (a guard or statue moving for seconds with no blow is
  the fault; two statues on one spot read as a mistake). A hunter that cannot reach its prey (a guard behind its own
  ray) is never sent after it: each hunts its own side, and crowds come in where it can reach them. What a caster
  summoned never circles with nothing to do: it goes home.
- A world show's zombies are voiced as the match's are (`TheatreController`'s `struck`, `swung`, `groan`:
  `EnemyImpacts.PlayHit` / `PlayDeath`, the data's own sounds, one hit and one cry a frame).
- One hit-stop a blow, never one a body struck (a volley's read as stutter).

**Hero and motion**
- Motion as the R6 reference clips move (Animations.md 20: the torso leads, sides never mirrored, arms off the body),
  every pose angle on a spring so moves hand over without a jump; a move that takes the weapon over starts from what
  is held this frame (`Hero.Holding`), never a blend toward a pose ("the axe just slides where it should be"). A hold
  is searched numerically against both rigid arms, the torso, the round head, the class's pieces and the face as the
  lens sees it (`Assets/ui/shop/show/plan/shoulder_plan.py`); "resting on a shoulder" means lying on it, sloping back.
- A move into a blow starts the blow on its way up (a move can play the weapon's swing slower, `show.MotionRate`); a
  throw has a wind-up the size of its flight; a limb reaches its pose with the beat that puts the body there, never
  eased in after.
- **The hero is never idle while what it summoned works** (round 3, the user: the Gargoyle "stays still when the
  gargoyles do all the job and after that he moves way too robotic"; the Lich's breath "moves too much the head up and
  down ... it looks robotic"): it commands its statues, strains against its ray, keeps firing; no stretch of 2 s or more
  with the hero still (Animations.md 52 has the motion rules).
- **A move that carries the hero is a flight, never a slide** (`Flight`: no jerk at either end, rising and bowing
  over an arc, leaning into acceleration, banking, turning from early); a flight eases off and onto the floor; a ride's
  circle ends on the heading it started with. **A move that ends writes where the hero stops and faces** even when its
  last frame fell short.
- Anything that switches a hand on or off is blended, its reach too. A rider is seated by the broom's own code, the root
  placed before the broom reads it. A cast's hard wingstroke is followed on a short spring.
- R6 arms opened out leave a gap under the shoulder: a hero that opens its arms says `ArmsIn`.
- A giant stays the giant to the end ("being tiny doesn't sell much").

**Camera and framing**
- **Judge the framing on the whole card, words on, never on the bare film** (2026-12-16): `Assets/ui/shop/show/card.sh
  <bundle>` films the live show between the card's face and its words at the card's size today (1776 x 546), and
  `framing.py <bundle>/out_live 0.36` prints where the hero stands and for how long it is behind the words. Seen so, the
  Mandrake had spent 16 of its 18 fighting seconds behind its own list, the Witch 11 and the Gargoyle 7 (the Minotaur
  and the Lich none; all five none now): square on, what a hero casts at is half the card away, so a lens holding both loses one.
  **The lens goes round behind the hero's shoulder** (`Turn` -0.2 to -0.6, the cast's line running into the picture):
  the hero stands nearer and bigger, and the far crowd comes in beside it.
- Smooth as the boss intros (keys on `cameraPath`, never eased key to key); never pulled wide. **The card's words cover
  its left 45%**: subjects stand together on the picture's side (`FocusX` 0.563), the hero a little left of it, every
  crowd and throw to its right; a move's direction is mirrored to put its crowd there; what flanks the hero (Doomsday's
  guards) stands either side as the lens sees it. No orbit that reverses within a second.
- **The ending is close** (from mid-thigh up, as the shop's character cards show them; SAMM's Gunslinger is the user's
  reference), three-quarters where a held thing's slope must read, low and tilted a little; it frames what floats over
  the head. **An ending is turned to show the face and the weapon together** (the Witch: three quarters from her right,
  the flask raised as a toast). Render the hero's ending close up before judging the card's frame.

**The ending**
- **Animated, not a still pose** (SAMM's cards always move): a trick and an idle (the Minotaur's axe tossed and planted,
  a lean, breathing; the Mandrake's seed lobbed down beside it and the plant pulled up out of the floor by its hand in
  two pulls, `BogMoves.Raise`, 2026-12-16). For a film the idle is periodic (`Hero.TAIL_RATE`) and the lens still, the seam measured.
- **Nothing of the fight in the ending's close shot**: whatever still stands is thrown by the ending's blow; an
  ultimate ends before the ending as the game ends it; what a move leaves standing goes behind the hero; summons that
  outlive their caster's part run on until the last is done; a held-off crowd turns on the hero once its hunters are
  gone (`ChaseAt`).
- A weapon planted in the floor at the ending lands as a blow (`minotaurFx.Blow`, `lichFx.Blow`); each class's ending
  is checked against the others'.
- **An ending's breath is in the chest, the head held near level** (within about 6 degrees in the world), no jolt on a
  beat; both arms open, the free hand out and down.
- The floor is Roblox's own square stud (`Assets/ui/shop/backdrops/show.py`), never round discs; pixel-art pieces read
  crisp (ror smooths them: `crisp.luau`).

**The theatre's case**
- Its ending stands in the middle of the case, turned to the glass, as nearly identical to the card's as it can be.
- A crowd for the opening drops through the far hatch; what a move throws stays on the case's floor; a giant too tall
  is drawn smaller; a ray is drawn and dealt narrower in the small case (`Half`) rather than turned off its line.
- **A scene's offset vectors are listed with the ways** (`Show/init`'s `WAYS`): `Show.Placed` moves every other Vector3
  to the case's place, so a flight's `Bow` became a world position and threw the hero out and back. Offline films do
  not place a scene: check a new key in the theatre or by reading `Show.Placed`.
- **A show clears only the answers it gave** (`Routes.Off`, `Director.Clear`): clearing a caster id on every module took
  the next page's answers (the ghost axe landed with no `OnLanded`: nothing died).
- The theatre moves on 3 s after a class's ending (`TheatreController`'s `AFTER_ENDING`) and goes round its shows in
  order.

### Engine and tool facts this cost

- ree gives an animated rig's bones back their clip's pose every frame: where a body was placed is kept (`Zombies`
  `Placed`), never read back off the bone (a kill read the clip's root and threw a body 14 studs).
- A hit-stop leaves frames of a sliver of a second: a step that divides by the frame's time (the ragdoll's) runs on a
  fixed clock of its own, or it goes NaN.
- `sightCast` looks through Transparency 1: a floor drawn only by its Decal is 0.999. A floor that is only a picture
  shows what sinks under it: a sinking corpse fades.
- ror ignores `ResampleMode = Pixelated`: `crisp.luau` swaps each colour map for an 8x nearest copy in filmed models.
- `KeyframeSequenceProvider` clips are offline only; in game the clips are `ReplicatedStorage.Animations.Enemies` and
  the rigs `Models.Enemies`, which the lobby holds for the range.
- **Nothing in the shop may parent a Highlight** (the match's bodies have the 255): a show's zombies keep theirs
  unparented (`TKit.IsFlashed = false`).
- **Require GlobalClient Utils by `Players.LocalPlayer.PlayerScripts`**: a second copy of `GraphicsQualityController`
  (via `fxBudget`) stopped the whole Lobby client starting.
- **An emitter whose part is out of view stops ageing its particles** (Roblox's, and ror's): prints left by a pooled
  emitter moved away stayed frozen through the closing loop. A scene names a moment after the fight (`Clear`) when the
  Director clears every emitter. `CENSUS=<s> CENSUS_FROM=<s> sh render.sh <bundle>` lists what is still drawn then.
- **A rigid arm's fist goes round the shoulder, never across it**: a key every quarter turn, each at its reach
  (`axeMotion` `ARM_REACH` less `HAND_INSET`, 1.31 to 2.36 studs), a held weapon leaned out along its swing.
- **An effect's points are where the game puts them** (`axeFx.Slam`'s are world points from the feet; built from the
  origin every slam was 3.6 studs off).
- Shared for it: `GlobalClient/Utils/cameraPath`, `blasts.List()` (a scene's own blasts),
  `ReplicatedStorage.buildGunTool`.

Open: the live scene has not been playtested for its lighting or a phone's cost (~25 animated bodies in a
ViewportFrame); the game's own `axeMotion` puts the pommel 0.65 into the chest after a slam (reported, not fixed).

## Kill All The Monsters: the AFK world's panel and the keeper's prompt (`AfkController`, 2026-12-05, rendered in rur, played in the AFK place's Studio)

The AFK place runs the lobby's whole HUD, so its own UI is two pieces built from the shared parts only.

- **The panel** (`AfkController/Panel`): a glass `Panel` under the HUD's top row (`Hud.TOP_ROW_BOTTOM`, handed in by
  `LobbyController` with `Away` and `Landing`, so it slides with the HUD and steps aside under a screen): AFK WORLD,
  the session's clock as gold `Heading.Info`, the Gems and XP chips, a bar to the next payout with its countdown, LOBBY
  as a `DarkPlate` with no brackets of its own (inside a panel they stood on the panel's). The bar's fill is written
  only on a new whole px.
- **A payout**: the bar flashes, a sheen crosses the panel, `+2` and `+0.5%` lift just past each chip's word (placed
  over the title they read as clutter), and the Gems and XP fly into the HUD's counter and level plate, held back from
  both until each piece lands. The line under the panel: gold for the idle move coming, pink for a move refused.
- **The keeper's prompt** (`UI/WorldPrompt`, every Custom prompt's look): Roblox draws nothing for a Custom prompt, so
  its key, ActionText and ObjectText stand on a `DarkPlate` with a picture of what it gives off the far end
  (`PromptController.Draw(name, EIcons.Gem)`). **An amount on its second line is the currency's icon and the number,
  never the word** ("250 GOLD"; the user, 2026-12-26): `TPlacement.SubLead`, the ObjectText the number alone; the big
  picture and the layout stay. The weapon pad's (BUY over its Robux) hangs the weapon it sells there
  (`WorldPrompt.SetGun`, a source: the pad changes weapon under a plate that is up). **A ScreenGui placed under its thing each frame (after the camera's
  step), centred on the thing and kept inside the screen, never a BillboardGui**: always-on-top billboards are drawn nearest last, so a head tag between the camera and
  the keeper covered it (2026-12-06). A new prompt is a Custom-style ProximityPrompt in Studio and one
  `PromptController.Draw` from the system that answers it, with the thing's middle and half height
  (`WorldPrompt.TPlacement`) when the prompt's point is not the thing's foot: over its part, first person stood over the
  thing and the plate went off the top; a Siege turret's prompt at its seat drew the plate off to one side of the turret
  (2026-12-12). **Roblox decides when a prompt shows** (the character's
  distance); the plate only hides from a camera farther off than the player's own zoom can take it (a scene's), never
  at 3 times the prompt's reach: a zoomed-out camera drew no plate on the upgrade pod's 6.5-stud prompts (2026-12-11).
- **Its motion, the Plate look picked off a bench of five**: every frame a function of one timeline of stamps
  (`WorldPrompt.Timeline`: arrive, hold, release, trigger, leave), so `tools/uimatt/Prompt.story.luau` films the game's
  code from a script. It grows in from 0.6 (key from 0.4, words sliding 20 px), brackets landing with one echo; at rest
  a sheen every 4 s; a hold lights the key gold and runs two gold fronts along the edges (a hard step in the stroke's
  UIGradient moved by its Offset) to meet at the far end, pulsing on six ticks and trembling over the last 45%; let go
  short it drains in 0.3 s; gone through it flashes, thumps, echoes, bursts and drains a second later.
- Drawn through a CanvasGroup only while it fades (`Components.FadeGroup`), its clock running only while something
  moves (`UiClock.Motion`), every moving property off a `vide.derive` of it, its sparks skipping their loop once dead
  (reading `Visible` back is an engine call).
- **An echo off a wide piece grows by px on every side, on the piece's own corner**: scaled, the outline ran six times
  as far out at its ends, and a corner grown with it read rounder (both sent back).
- **On a touch screen a hand stands where the key does** (`EIcons.Tap`, 82 px tall, 2026-12-21; the space was left empty
  before): white, gold while held as the key's letter is, and pressed in with it. It has the open ring of Roblox's own
  (`textures/ui/Controls/TouchTapIcon`; without it the hand pointed, never tapped) and a flat, evenly lit finger
  (modelled round, it stood up at the viewer). `Prompt.story.luau` with `"Touch": true`.
- `Show` yields while it measures the words: `PromptController` marks a prompt as being drawn and takes the plate down
  at once if it was hidden meanwhile.

Stories: `tools/uimatt/Afk.story.luau` (renders `Assets/ui/afk/preview/`), `Prompt.story.luau`
(`Assets/ui/prompt/preview/`).

## Kill All The Monsters: The offer card (`ShopController/Popup`, 2026-12-06, rendered in rur, loaded in a Lobby playtest)

After Survive a Million Monkeys' weapons screen: a gun's price on its bottom slab, a bundle's gun opening that bundle's
card over the screen, a Plus gun opening a Plus card. Renders `Assets/ui/offer/preview/`
(`tools/uimatt/Offer.story.luau`, `Weapons.story.luau` with Gun FlareGun / DoubleAxe / Fireball and Plus No / Member).

- **The bottom slab gets the thing, then equips it**: a gun not owned reads how it is got
  (`WeaponsController/Parts.WayOf`): its Gems price in gold (Off while short, a press shakes it), DAY n for a daily
  prize, the bundle's name in green with the shop's bag (never the gift box, read as free: that is CLAIM FREE's only),
  GET ROBLOX PLUS in violet with Roblox's Plus mark (CLAIM FREE in green for a member). The upgrade is not drawn until
  the gun is owned. Pad: A the bottom slab, X the upgrade. **Classes and equipment the same way**; anything later sold
  for Gems goes on that slab, never a slab of its own.
- **The card is the shop's own** (`Cards.Bundle`, the Starter Pack's, the Arsenal's, each `IsBare`, the gift and
  price grown in under it, the saving slapped on the price). The Plus card (`Cards.Plus`) is a hero-sized card of the
  same parts with the gun's model big in a sunburst, swaying on `PopupClock` and turning to the hand. A pass opens its
  own card the same way (`Cards.Pass`, set at `PASS_CARD_TOP` so its price stands where a bundle's does; the COLORS
  pass from the painting's unlock).
- **No X**: EXIT stands where every screen's does, from the first frame, and goes back one step. A click on the dim
  shuts it; a click on the card never does (a `Catcher` under it).
- **Nothing else is up behind it**: the screen that opened it leaves as on a close and comes back on what it was left
  on (still counted as up, so the HUD stays away and the blur stays); the top row (level) stays; the Gems counter goes
  (the card sells for Robux) and comes back with the screen.
- **Juice**: the dim fades in, the card deals in as every card does (a drop and a fade, never a grow: its words would
  snap), title from the left, chips in a wave, price and gift growing in as it lands, a light across the selling
  button every 3.5 s. Becoming a member while it is up flashes, rings and turns GET PLUS into CLAIM FREE.
- **Particles in its theme over the whole screen** (`ShopController/Motes`, after SAMM's snow): square motes by a
  gun's first damage kind (embers, frost, poison, lightning) or the bundle's own; a burst off the card's edge as it
  lands, each spark born outside the card's glow and staggered up to 0.16 s (all at once they drew the card's outline
  as two lines).
- Its beats sound: a reveal as the card lands (by rarity), a deal as the buttons grow in.
- **A second UIScale on one frame is ignored**: the price and gift grow in holders of their own, or they stood whole
  and went in a snap.
- Roblox's own marks stay flat (Robux, Plus: U+E003 of Roblox's emoji font, `icons.py`'s `plus()`); `Components.Mark`
  draws a Picture or a flat mark.
- A daily reward's gun goes to its day: the DAY n slab swaps to the daily screen on that week and the day's card pings
  twice (`DailyRewardsController.Focus`).

## Kill All The Monsters: The Starter Pack's badge (`StarterPackController/Badge`, 2026-12-21, rendered in rur, played in the Lobby)

"The most satisfying and juicier it can be", liked whole in its first round ("I really like everything"). What made it:

- **A picture cut into its pieces moves as things, not as a picture**: `Assets/ui/rendered/starter/layers.py` draws each
  model of the shop's own picture alone at the whole picture's framing (a face, an outline with its block, a white
  silhouette), so the pieces at rest are that picture and each can fly, land and be pushed on its own. Outlines all lie
  under every face, so the heap reads as one outline.
- **The way in is one cause after another**: light pulled into a point, the spikes bursting out of it with one echo of their
  own shape, each thing thrown out on a bowed path and landing white, each landing knocking what is there already, the
  name slammed under it lifting the heap, the saving slapped on turning it, the time wound up last.
- **The thing does what it is**: the prize wheel spins under its pointer, which each wedge carries and lets go; under the hand
  GOOBER tips his head and the brew tips. The hand spreads the pieces, the front ones furthest; a press pulls them
  in and throws them out, and the card opens 0.16 s later so the throw is seen.
- **A piece hung on another is cut by it and moves with it** (2026-12-21, the hanger over the AK-47's barrel): laid flat on
  top its hook would ring the barrel's front, so `layers.py`'s `BEHIND` draws it without what the barrel hides, and it
  takes the rifle's `Depth`, or the hand would pull it off.
- **At rest only the light moves**, on a clock of its own (none on Low); every 7 s it calls.
- **Its sounds are laid from its own beats** (`Badge.AddArrival`, a score the controller steps while it is in sight; Sounds.md
  8): a beat moved in `Timing` moves its sound, but the burst, the wheel's turn, the time's roll and the
  ending are baked on theirs. Before the pack's clock starts it has its price there, with the bundles' price sound.
- **A row with ticking digits is laid out for its widest digits**, or it shivers every second.
- **A time running out is `UI/Timer`** (the user, 2026-12-21: this badge's and the mission map's "should be the same
  component"): stopwatch and words, gold then pink, each of the last 10 seconds landing both as one piece about their
  middle with the words white. The screen gives the seconds, the words and the place; it runs its own clock. Never a
  second one built by hand. Any other glyph beside words lands with them too: `Lettered.Slam` on the row, `IsHeld` on
  the words.
- A light across lettered words is a white copy of them and of their outline behind a moving band (`Lettered`'s `Shine` is
  near invisible).

### The bundles on the same badge (2026-12-21; films `Assets/ui/rendered/bundles/preview/`)

- **A bundle's picture is what it gives, in one heap out of painted spikes** (the user on the Starter Pack's: "looks sick"):
  a hero piece, the weapon across it, the small things and Gems at the foot, all the game's own models. The burst is
  never the colour of what stands before it, and shows round the heap, never past it: long spikes shrink the goods.
  A launcher is turned so its mouth comes at us; near-black guns are lifted, or four are one dark heap.
- **Each thing acts as what it is** on a call, the hand and a press (`Types.TAct`: the axe spins, the broom flies a loop,
  guns kick one after another), and rests between.
- **Robux's glyph by lettered words is lettered too** (`Lettered.Picture`), never a bare `Components.Mark` (the user's).
- **What gives several things is one picture of them all, never a row of icons** (the user, 2026-12-29, on day 7 of the daily rewards:
  "just pack everything that you get instead of being separated"): `rendered/bundles/daily.py`, drawn whole and without its gun at one
  framing, so the gun's reveal lifts it out of the heap and lands it back (`DailyRewardsController/Cards`' `PACKS`); how many of each
  is one line of words under the name.
- The saving goes on the corner that hides nothing (`Looks`' `Sticker`); under 5% there is none (the Witch's and the
  Mandrake's), as on the shop's card.

## Kill All The Monsters: the leaderboards (`LeaderboardController`, 2026-12-06, rendered in rur, played in the Lobby)

Two boards (MOST KILLS, HIGHEST WAVE) with ALL TIME, WEEKLY, DAILY, in the LEADERBOARDS room with each #1 as a statue,
after SAMM's room; not Ballarc's kind (backend, filters, run cards). Architecture.md, "The lobby", has the service.

| Piece | Where |
| --- | --- |
| Data / server | `LeaderboardsCore`, `LeaderboardService` |
| Screen | `LeaderboardController/Board`: glass panel, `TabBar`, rows in a `Scrollbar.Window`, the pinned own row |
| Sign | `Sign`: the board's title, lit over the bloom, on a SurfaceGui of its own; still, as DONATE is (the user, 2026-12-30: no pulse or animation while idle) |
| Statue | `Statue`, `Pose`, `Crown`; aura VFX.md 77, loop Animations.md 45 |
| Bench | `tools/uimatt/Leaderboard.story.luau`, renders `Assets/ui/leaderboards/preview` |

- **Built from the shared parts**, drawn on a SurfaceGui in PlayerGui so its tabs and pinned row take clicks and
  touches. `TabBar.Fill` spreads a bar's tabs over its width.
- **A board stands open, its rows settled; only a pick deals them in** (rows sliding in one after another, counting
  up, ticking for the first ten on the nearer board). Walking up to it plays nothing (the user, 2026-12-08: it "does
  its entrance animation every time I go around and it has sounds, it should not do that"). Within 75 studs only its
  clocks run; past 95 nothing on it is written, and a deal that landed meanwhile plays no ticks late.
- **A slide in is a decelerate with a fixed overshoot** (16 px): OutBack over 1100 px threw every row a tenth of the
  board past its place. A pop on a 960 px row is a few percent, never a card's 16%.
- A row that changes while watched is struck and counts from its old number; rows are slots.
- The pinned row: YOU, the rank (`#100+` past the rows read, `#-` with none), head, name, number; pressed, the list
  glides to their row (`Scrollbar.Follow`) and strikes it.
- **A board is read from across the room**: rows 58 px of a 733 px canvas (about a stud), names 32 px, numbers 34 px,
  dark words on light rows (the podium on gold, silver, bronze), about seven in view. Small light words on dark glass
  read as nothing at 20 studs.
- **The title is ours**: the board's mark either side of its name, white rimmed in the board's colour, a light
  crossing it, on the plaza's studded band. Never another game's piece restyled (a scrolling marquee off a black box
  was SAMM's copy).
- **The statue is the player's real R15 avatar**, layered clothing and all (never the match's R6 body), 1.25x
  life size, never colliding or queried, posed by each client on its board's keyed loop in its board's aura. A new #1:
  the old one sinks into the plinth, the new one falls on, lands with a square ring, pixels and a thud, and cheers.
- **Everything drawn is made inside a `vide.mount`**: a board built outside one fails at its first derive.
- **The donate screen sells by showing what is got** (2026-12-20, `LeaderboardController/Donate`; story
  `tools/uimatt/Donate.story.luau`, Rest, New, Top, Open; renders `Assets/ui/leaderboards/preview/donations/donate_*`):
  each pillar is named by the title it gives, drawn in that title's own animated look (shrunk to the pillar's width), a
  check on every tier reached; under the staircase the player's real head tag (`Tag.Build`) wearing the title and bill
  of the pillar under the hand, else the next tier up, so a hover stamps the title down and punches the bill in as the
  real tag will; the Donor Shades card (they come down onto it as it opens, inside the room the fading group leaves:
  dropped from further they slid in from a cut line) and the Money Aura's. **A panel taller than about 770 at 1080
  goes under Roblox's top bar on the phone** (159 px tall): the window's top is pinned at 172 (`Layout.TOP`), never
  centred.

## Kill All The Monsters: the Shark Launcher's card (`Cards.Shark`, `Stage/Shark`, 2026-12-08, rendered in rur, its stage run in a Lobby playtest)

The 799 R$ pass (the gun and 5,000 Gems) on its own card at the top of FEATURED, the same on its offer card and receipt.
Films in `Assets/ui/shop/preview/shark/`.

- The card (`Layout.FEATURED`) carries the hero's words (STORE EXCLUSIVE, GAMEPASS, TIER 4 WEAPON, MYTHIC, chips,
  WORTH over the price); drawn only once the pass exists (`Parts.IsShown`).
- **The launcher fires on the card** (`Stage/Shark`, a ViewportFrame over the face): the gun's own pieces on their own
  curves (`sharkAction.PoseAt`), a shot every 4.6 s, each shark on the game's own flight (`SharkCore.Run`, `At`,
  `Flown`, `SizeAt`) drawn as `sharkFx` draws it, ramming through the card's right side, on one steady clock (0.22 of
  real time: a ramp read as "slow and then fast"), every 6th the giant. **The lens stays on the gun**: one chasing the
  shark was a second thing moving and read as lag. Copies are anchored and placed from their rests (no weld moves a
  copy outside the Workspace; a hidden Tool would have fired its splash into the lobby).
- Every beat is drawn over it from where the stage says it is (a viewport's camera has no ViewportSize, so it is worked
  out from the lens): muzzle glow, lens jolt, the splash thrown back off the side it rams (its squares on unrelated
  starts: on one arc they drew a ring; no foam ring), the card's thump, water shed along the flank.
- **The looks** (`Parts.SHARK`; `GAME_LOOKS.Shark` Deep until the user picks): Deep, Surface, Jaws, each with its
  accent, Motes theme and light (`Assets/ui/shop/backdrops/sea.py`; **not uploaded** until one is picked).
- The offer card is the same card over the dim; the receipt lands as a Mythic (a featured weapon's takes its rarity).
- rur draws nothing inside a CanvasGroup holding a UIGradient'd child here: fade the pieces themselves. `GunPicture`
  hides a `<piece>Black` beside its `<piece>`.
- Benches: `Shop.story.luau`, `Offer.story.luau` (Shark, SharkEnter), the Receipt story, each with a `Shark` control.

## Kill All The Monsters: the cosmetics locker (`EquipmentController/Locker`, 2026-12-08, rendered in rur, played in a Lobby playtest)

The classes screen's COSMETICS tab, built from the approved mock (`tools/uimatt/Locker.story.luau`, PlanCosmetics.md
section 4) out of the shared parts (`ItemCard`s, `TabBar`, the settings rows, the gloss plates); its rects are the
mock's (`Locker/Bits.Layout`). Story of the built page: `tools/uimatt/Cosmetics.story.luau`, renders
`Assets/ui/equipment/preview/cosmetics/` (`render.sh [phone]`).

- **One rig, and the avatar slides**: a tab change never swaps the avatar; on COSMETICS the dressing room's camera
  eases so it stands at x 682 between the rail and the panel, turning to face the camera with the slide
  (`dressingRoom.FaceYaw`, about 11 degrees) so it is never seen side on. A new mount or wide movement is drawn on all three
  tabs first (`Assets/ui/classes_screen/stage/film.sh`), and gets a view in `classAvatar`'s `VIEWS` if its rider is hidden or cut. A page tab's own panels lift off and drop in,
  each in a CanvasGroup no bigger than itself (`Parts.ModeShown`, `Parts.FadeGroup`).
- **The bar under it** (`Locker/StageBar`): UNDO and REDO as 64 px square marks, RANDOM and RESET worded, FRONT a
  square mark always there and dim while the avatar faces front; 22 px apart in a group, 64 between groups (the user's
  pick: a row of five worded plates was "a lot and not really organized").
- The panel is never raised under the top bar (`panelTop.Lift`): it stands under the COSMETICS tab.
- **A gesture a change**: a look worn falls into its slot tile, the card's hanger is struck in, the piece drops onto the
  avatar and it cheers; taken off, the tile's picture flicks up and its + stamps in (the + outside the moving picture);
  a whole look changed puffs the room (`dressingRoom.Swap`); RANDOM's dice tumble while every tile flickers. **A drag's
  gestures wait for the release** (`TChange.IsDone`): the look repaints at once, the pops come as it is let go. A drag
  is shown every step and sent once; the history takes the look it started from.
- The worn hanger marks a look worn in any slot; the brackets mark the picked one. A double press on a slot tile takes
  off what it wears.
- Two colour slots a line (a look has four at most: chips 138 x 44); a chip shows a gradient's two colours. TabBar's
  `Fill` centres its tabs at their least width, never left-heavy.
- **A change costs 3 ms, not 118** (LibMP, `performance/scripts/locker-spike-probe.luau`): a server answer writes a
  source only when its bytes changed, and ADJUST moves a look in place (`equipmentPieces.Readjust`) instead of putting
  it on again every step of a drag.
- **The turn the player left is kept** (the user: "I want to see the back of the player ... to make better the fit, but
  it still goes back"): the cheer never flicks the body round (`IsTurnKept`), the turntable keeps its turn
  (`KeepsTurn`), the hand grabs anywhere between the rail and the panel (`GrabWidth` 880 px), and FRONT (lit only
  while turned) glides it back the shortest way, as leaving COSMETICS does.
- **One rig a look on a stage** (`EquipmentWearController.Stage(copy, lookId, pieces)`): one rig over every piece welded
  one look's parts into another's and restarted every idle on any change.
- An outfit's picture stands its copy in a WorldModel (in a bare viewport no weld is solved) and is framed on the body,
  never its bounds.
- A module the locker requires that reaches a controller is required by the `PlayerScripts` path ("already
  registered" otherwise).
- **Exact numbers, a reset each, recent colours, an outfit pressed twice** (2026-12-09, all to work on a phone and a
  pad; renders `Assets/ui/equipment/preview/locker/fields/`):
  - **A value is a field** (`Locker/Bits.NumberField`: ADJUST's rows, MIDDLE, BLEND): a number on a small dark plate
    with a TextBox over it; a click, a tap or the pad's A types it; Enter or leaving sets it, held to 0-100; non-digits
    refused as typed, an empty field keeps the value. No brackets (in a 56 px row they covered its edges).
  - On a pad the field is the row's stop (its own left / right step it: a beat, then 20 a second held,
    `GamepadController.HeldDirection`, shown every step, sent once let go); Y sends it home. GRADIENT's switch and
    TOP | BOTTOM are in the pad's list.
  - MIDDLE and BLEND have a reset, gold while off its default (`ColorsCore.DEFAULT_MIDDLE` / `DEFAULT_BLEND`).
  - **RECENT**: the last five colours picked, newest first; one picked again keeps its place (a chip never moves under
    the finger); before any pick it starts with the colours the owned looks are saved in. Kept for the visit, not
    saved.
  - **An outfit card pressed twice** (`Hand.Doubled`) wears its outfit, or on an empty one saves the look worn into it;
    it never saves over a saved one (only the foot's SAVE OVER does: "the wear has priority").

## Kill All The Monsters: the theatre's hologram and marquee (`TheatreController/Screens`, 2026-12-08)

The SHOP theatre's surfaces (Maps.md section 14), one vide mount of three SurfaceGuis in PlayerGui. The user: switching
and buying belong on the glass "like holographic", "more like the leaderboard", not prompts; a title on a black plate
was "underwhelming"; the show's sound is off until asked.

- **The hologram** (the middle pane's invisible `Hologram` part, 60 design px a stud): arrows either side switch shows
  (frosting the glass first), BUY with the Robux price (OWNED once it is), square dots for which show, the sound toggle
  in the top right (`EIcons.SoundOn` / `SoundOff`). Lit as a projection **in the house's shapes**: rounded panes and
  round dots were "too rounded"; square panes of the show's colour at 0.74 rimmed bright, each button in the UI's own
  corner brackets and the whole in a big set, a scan line, a CanvasGroup fading in from dark with each show (0.45 s; a
  tube's stutter on each change was disliked). Buttons press as the leaderboard's row does (`Hand.React("Operate")`,
  `Components.ButtonSounds`).
- **The marquee** takes the header's whole front: the offer's own shop card face (moving) under a shade, the offer's
  name alone at 0.7 of its height (no "BUNDLE", both words of a name alike), white rimmed in the show's colour with
  its mark either side and a light crossing it. NOW SHOWING and FEATURED were taken off.
- **The backdrop** in the back wall's niche is the same face dimmed (Brightness 0.7: at full light the show was lost
  against it).
- Drawn offline by `tools/uimatt/Theatre.story.luau` (renders `Assets/ui/theatre/preview/`): `Screens` takes the card
  faces as an argument (`TFaces`), so the story needs no shop controller.
- **Simulated input never reaches a SurfaceGui** (2026-12-08): the hologram's presses are checked by a player's hand.

## Kill All The Monsters: ORDERS (`OrdersController`, `HudController/OrderToast`, built 2026-12-10, rendered in rur, not playtested)

The orders (once quests, then missions) remade after Survive a Million Monkeys' bounties (clips in `samm/`): a reset is an event, each order is a
card, nothing shows in the match until one is done, then its notice slides in and a stamp slams on; prizes are paid
automatically; the first look at the board in the lobby replays it. The principles only, never their paper, tape,
lever or monkeys. Picked by the user over five rounds of mock-ups (2026-12-09/10); the mock-up is the visual spec:
`Assets/ui/missions/mockup/Missions.mockup.story.luau` (its picks rendered in `render/`: `Return_Segments`,
`Deliver_Deal`, `Notice`). The built story is `tools/uimatt/Orders.story.luau`, its renders
`Assets/ui/missions/preview/`; the numbers and beats are `OrdersController/Parts` (`Layout`, `Beat`).

- **The name is ORDERS** (the user's, 2026-12-17: QUESTS read as fantasy, and MISSIONS is the planet map's, PlanMissions.md;
  orders are what the commander gives), in code too (`OrdersCore`, `TProfile.Orders`, `ESystems.Orders`, the `order`
  command), the saved key moved by `DatabaseService`'s first migration.
- **Got by looking, no claim button**: CLAIM and CLAIM ALL are gone. The lobby replays from `TOrderBoard.Seen` (what the
  player last saw): bars fill from there, a finished card is stamped, its prizes flash one after another, the Gems fly
  into the HUD's counter and **the XP into the level plate, which stays up over ORDERS** (the user's: "on the missions
  tab should appear the xp / lvl bar so it can fly to it too"). **They are the player's only from this look on** (the user, 2026-12-26; Architecture.md, ORDERS): until
  then the counter, the level plate and LEVEL REWARDS all stand without them, the "!" says ORDERS has something, and LEVEL
  REWARDS says "OPEN ORDERS FOR 1,255 XP". As the look pays, the bar climbs through every level again. The HUD holds back only
  what is in the air.
- **The card** (`Components.Card`, Tall, the group's accent turning DONE green as it is stamped): picture, name, the goal
  in sentence case (a boss keeps its capitals), a short note, the bar, the count under it (a pop and a flash a tick),
  the prize band at its foot. **No difficulty meter.**
- **The prize band** (`UI/PrizeParts`): inside the card's face, square where it meets the card and round only at the
  card's own bottom corners (Card's `Band` trick), the settings rows' glass with a lit edge along its top and a pane
  of light, PRIZES centred over one centred row of picture + number + word (Gems gold, XP white, spins pink, brews
  green).
- **The bar is Segments** (`UI/SegmentBar`: the boss bar's language): the goal cut into parts (one a count up to 10,
  else 5), the house fill, a pale trail ahead of a gain, a white head block; a part that fills is struck (flash, one
  ring in its own shape, four chips); full, a light runs along the parts and they turn green.
- **The stamp** (`UI/Stamp`) is the daily rewards' CLAIMED tag reading COMPLETE, slanted -9 degrees (the daily CLAIMED
  took the same slant), slammed as the daily one is; the card dips and comes straight back. On the notice it hangs off
  its right end, over the last prize's words (accepted by the user).
- **The shine** across a card is the house's `Components.Sheen` inside the face: a band drawn outside the card was sent
  back ("looks really strange", "too stretched").
- **A new day's board is dealt** (each card rises and fades in, staggered: the screens' own open); a brick-building
  delivery was rejected ("doesn't go with this style"). A board never looked at is dealt once; every later open is the
  screens' own and replays only what moved since (Seen is mirrored on the client the moment it is sent, so a quick
  reopen does not deal again).
- **The match notice**: the picture in a framed tile, DAILY ORDER or WEEKLY ORDER in gold (never "COMPLETE": the
  stamp says it), the name, the prizes on a dark strip, no bar; each prize flashes after the slam. Its Gems are already
  paid.

## Kill All The Monsters: ACHIEVEMENTS (`AchievementsController`, `UI/Medal`, `HudController/AchievementToast`, built 2026-12-16, rendered in rur, not playtested, not seen by the user)

The third tab of ORDERS (the user's: "add a new tab on the missions as 'achievements'"). Stories: `Orders` (Wall... and
Finish... moments), `Hud` (Achievement...). Renders and films in `Assets/ui/achievements/preview/`; the look not built
(a list, two to a row) is `Assets/ui/achievements/mockup/`.

- **The medal is the thing** (`UI/Medal`): a hexagon of flat facets in the rarity's colour, the picture in its dish (the
  user's pick over a circle, an octagon and a shield, 2026-12-16: a smooth ring is the one shape the icons never use).
  Two pictures, one tinted with the rarity and one white laid over it, draw every rarity
  (`Assets/ui/achievements/badges/plate.py`, `Icons.MEDAL`); what it throws is its own shape (`Medal.Ring`). **It fills with its
  colour from the foot up as its goal is got**, so a wall of them says what is near at a glance with no bar on any. A
  Common one is silver: the rarity's grey beside a blank read as not earned. The badge on Roblox is the same medal.
- **The wall** (`Wall`): every one in a fixed order, easiest first, on the house's grid card (`ItemCard`), so it lights up
  from the top as a player goes on. Earned, the plate takes the rarity's colour and the corner the seal. The
  card beside it is an order's (`OrdersController/Card.Face`, shared), and opens on the one nearest its goal.
- **The card says how rare and since when**: the rarity's tag carries how many players have it ("RARE 4.2%") once enough
  badges were given, and a done one's count gives way to the day it was earned. The stage spells the share out.
- **A secret one** hangs as ? with no name and tells only a hint, its progress hidden (a medal filling would tell).
- **Nothing is stamped on its card** (the user, 2026-12-16: "a player that completed an achievement needs to go outside of
  the game to know what was that achievement"): the orders' COMPLETE lay over the words, and a done achievement is read
  as often as any. A done one wears the seal on its medal, the full green bar and the day it was earned.
- **The seal** (`Medal.Seal`) is the medal's own hexagon, small and green, with the tick on it. The house tick (a flat green
  square, `WeaponsController/Parts.Badge`) stood here first and did not go with the medals (the user, 2026-12-16): a mark
  laid on a faceted thing is cut as it is.
- **A name longer than its card** is drawn at the size that fits one line (`ItemCard.LineFit`), the card's words under it at
  their own: NOBODY LEFT BEHIND ran past both edges. `WallOff:<Name>` in the Orders story shows any one's card.
- **A finish has the screen to itself** (`Stage`), since an order's stamp on its card is what happens every day: the room
  goes dark, its medal comes off the wall still a blank, its colour rises while it shakes, it draws in and is struck:
  lit white, the whole room in its colour a moment, rays, one ring, square chips; the name falls, the prizes fly to the
  counters, the title it gives moves as it does over a head; then it flies home, its place flashes and the light runs
  out over every medal earned. Chips, shake and time grow with the rarity (`Parts`' `HOLD`, `SHAKES`, `CHIPS`).
- **Three at most, the rarest last**; the others are struck where they hang first, a tick a whole tone higher each, their
  prizes flying together. A press sends the one on the stage home as soon as its prizes have left.
- **One that gives a title has a second strike** (2026-12-16): its name falls in plain white, its prizes leave, then the name
  swells white and is struck into the title as it is worn (a jolt, a bar of light, chips in the title's own colours off
  the word), at least `FORGE_WIDE` wide, the lines round it making room; NEW TITLE after it. Before, the title stood
  small at the foot, saying the name above it a second time.
- **The six hardest** (`AchievementsCore.IsHardest`) charge three times as long while light is pulled in from all over the
  room and the medal goes white hot, and throw the most. In the match the notice says + TITLE.
- **What plays it is `Play`**, hooks handed in, so the story plays the game's own beats.
- **The match's notice** takes its turn in the orders' queue and corner, bigger, the medal breaking out of the card and
  struck in place of the stamp. On a touch screen it stands right of the thumbstick (an order's is under the thumb).
- **A difficulty opened is told on the same card** (`StruckCard`, which the achievement's and `DifficultyToast` are built on):
  its skull dark under a straining padlock, knocked off and lit by the strike, "UNLOCKED ON CRYSTALS" (each mission has
  its own) over its name, "PRIZES x1.5" on the strip
  (`Assets/ui/party/preview/difficulty_unlocked_2026-12-16.mp4`; `Hud` story, `DifficultyHard` and on). It comes after any
  achievement of the same kill, one card and then the other (the user's): it joins the queue `OrderToast.DIFFICULTY_WAIT`
  later, as the server judges achievements a little after the kill, and the first one stays less. A difficulty's picture and colour are `UI/DifficultyLook`'s.
- The strike has a sound of its own (`UI/Achievements/Strike`, the user's pick), the medal's way home its rarity's reward.
- vide: a child that depends on which thing is picked and builds reactive pieces is a `vide.switch`, never a function
  child ("cannot create a new reactive scope inside another reactive scope").

## Kill All The Monsters: the black market (`BlackMarketController/Screen`, built 2026-12-14, rendered in rur, not played by eye)

The Spider Queen's shop in her lair (PlanBlackMarket.md section 6). Story `tools/uimatt/BlackMarket.story.luau`
(Rest, Poor, Own, Refused, Sale, Restock, Last, Open, Close, All, Away, Switch, Robux), renders in `Assets/ui/blackmarket/preview`.

- **No dim: the world behind it is the show.** The camera is the shop's own shot (`LairCore.EYE`): the cocoons over
  their cards, she and the player in her legs behind them. So the screen is a row of six cards along the bottom (ending at 940, as every panel does), a header under the top bar and a shade
  that fades up from the bottom. The card picked is the cocoon lit.
- **A card** is the shared `Components.Card` in its weapon's rarity, 310 high: **its weapon breaking out over its top**
  (the standard box, below: "Guns in the standard box", with the rim in the rarity's colour), its name right under it,
  its rarity and tier as one `TagPair`, its price (a row a type of shards: the shard in the type's colour, the type's
  word, held/asked, green once held), and BUY, NOT ENOUGH or the OWNED plate. Counts past 999 are written 1.2K so the
  longest row fits. The user's pick of four layouts, 2026-12-15 (`Assets/ui/blackmarket/preview/picture_looks/`): a
  card with no picture, on the idea that the cocoon over it was its picture, read wrong ("like it's not supposed to be
  like this"), since only the middle two cocoons hang over their cards and the guns in them are small and dark.
- **A card's fade reaches over its top** (`PICTURE_ROOM`): the per-card `FadeGroup` is a CanvasGroup while it fades,
  and one the card's size cut the gun off its top whenever the cards faded (a sale, a deal).
- **A sale takes the whole screen away**: every card steps down and fades out, the sold one too, with the header, the
  tabs, EXIT and the shade behind the cards, for the lair's show (`Timing.SALE`); OWNED pops on as the cards come back
  (`Timing.SOLD`). The user, 2026-12-16: the lower UI "should disappear completely, not only partially" (the sold card
  had stayed readable, the rest at 18%). A refused BUY shakes its card.
- **A stock of fewer than six stands in the middle**: its cards centred on the six's middle, its weapons in the cocoons
  nearest the middle (`Lair`'s `Offset`: four in cocoons 2 to 5, one in cocoon 3); an empty cocoon has no line and
  stays up in the dark through a restock, unheard.
- **A restock deals the six again** (`DealtAt`), as the screen's open does, **once the old have left**: the old cards
  shrink and fade away as their cocoons go up (`LeftAt`, `Timing.REEL_GAP` apart), and the new six are dealt as hers
  come down (`Timing.SPIN - 0.9`). Swapped the moment she started (the user, 2026-12-16), the old vanished in a snap
  and the new waited 3.7 s at a UIScale of 0.001, which drew a speck of their strokes and baked edges, as every card
  waiting for its deal did on a tab change: **a card under 6% of its size is `Visible` false** (both pages).
- **The header**: the sign (below) with the time to the next six from the server's clock, red in its last minute; over a
  restock of the player's own it reads YOUR ROLL ENDS IN. RESTOCK with its price and, under it, each rarity's odds a
  cocoon (`BlackMarketCore.Odds` with what is owned left out), shown only where the server offers it.
- **The match's toast** is `HudController/Toast`'s card (kind "Market": NEW IN THE BLACK MARKET, the weapon, one
  line), held while a boss or an execution is up.
- **The ALL page** (`All`, 2026-12-15): two rows of six small cards in the cocoon cards' band, on their columns; the whole
  card buys. Tags stand down the left (rarity, tier, IN STOCK while it hangs in a cocoon), the weapon on the right, the
  Robux slab under its name. **Past 12 weapons it scrolls** (16 since 2026-12-31, `Scrollbar.Window`): two rows in view where they stood, the bar in the margin right of the
  last column, so no column moved. The window reaches 15 px past its rows: a pressed card's brackets whole, the next row's (8 out of a gap of 24) not in view. It comes in on its first rows,
  or on the one that holds the weapon it was opened for (moment AwayLast), and a row out of view then reads no clock.
  Each card says where the pad goes from it (`joinWays`): in a scroll the engine goes down from a card onto the gift inside it and stays there, never reaching EXIT. Its scroll keeps
  15 px round a card, not the usual 30 (`GamepadController.Screen`'s `ScrollRoom`), or a step back up shows a strip of the row above. Walked in Studio, from a slab and in the cave. In the cave it is a tab (`TabBar`, in the header's
  middle); from a weapon's slab it is all there is, that weapon's brackets closed, and EXIT goes back.
- **The odds are a list, not a line** (`GlobalClient/UI/OddsPanel`, 2026-12-15, after Last Wave's drop rates: a row a
  rarity, best first, its colour and name left, its chance right): a glass panel under RESTOCK, as wide as it, a row an
  outcome (its tag as the cards wear it, a bar as long as its chance, its percent), an outcome that cannot come kept,
  faded, saying why (ALL OWNED): left out, a missing RARE read as forgotten (the user, 2026-12-15). No words under it.
  **A paid random item shows every outcome's odds, adding up to 100%** (Roblox's rule): the percents are tenths that always
  do. Any screen that sells a random prize places this panel, never a list of its own.
- **A header stands on the edges of what is under it** (the user, 2026-12-15): the sign and the first card share the left
  edge (66), RESTOCK, its odds and the last card the right one (1854).
- **WEB OF FORTUNE is the name players read** (2026-12-15, the user asked for one that is the spider and the rolls; the
  code stays BlackMarket). Its sign (`BlackMarketController/Sign`) is a panel as wide and tall as RESTOCK and its odds
  across from it, since bare words lay unread on her bright web: the emblem (`EIcons.WebOfFortune`, a wheel of fortune spun
  of silk), the match's web in its corner, the time over a thread that burns away, the guaranteed rows with the odds' tags.
  The wheel ticks a notch a second, turns once as the screen opens and three times as new cocoons come; the last minute
  beats red. Both panels wear the corner brackets every panel does, and neither the line inset round its face (sent back
  as "the inner stroke").
- **The ALL page's weapon lies across the card** (the user's pick, 2026-12-15), in the standard box as tall as the square
  it had (198 x 104): a compact weapon as big as before, a long one about twice as long, as far right as the longest
  leaves room so it clears the rarity and tier tags; IN STOCK in the top right corner. Shrinking the compact ones to
  match the long ones in a half-size box was sent back ("not really good").
- **Owned is a level dark plate, never the slanted stamp** (`BlackMarketController/OwnedPlate`, the user, 2026-12-15): a green
  tick and OWNED, as big as the BUY slab it stands in for, so a row of cards keeps one line along its foot. It pops on as a
  sale lands. The stamp stays on the daily rewards and the missions.
- **An owned card goes dark** (`OwnedPlate.Face`, the user, 2026-12-15: "things already bought should look different"):
  its rarity's face gives way to the dark plate, its words in a layer of their own over whichever face it wears, the
  rarity tag kept, the price or picture faded, no glow. **The face swaps, never lies over the other**: the faces are
  glass, so a dark plate over the rarity's showed the rarity through. On STOCK and ALL alike. Rendered over the cave:
  `Assets/ui/blackmarket/preview/owned_r1`.
- **Everything on a screen is in one FadeGroup on `ScreenMotion.Shown`**: the cards and the tabs only grow in (`Piece` is 1
  while a screen shuts), so with no group round them they stood there whole until the screen was gone.
- **A screen whose header reaches the top right puts itself in `isTopbarShown`** (LobbyController), or Daily, Codes and
  Settings stay up over it.
- **The hand on a card moves its cocoon** (`Lair.Pick`, let go by `actions.Leave`): light runs down its thread (0.13 s), it
  is pulled 3.2 studs toward the shop's eye on a spring (peak 1.16 at 0.35 s, settled by 0.53), its window and its weapon's
  side turn to the camera over a dark pane, it burns in its rarity and throws its pixels, the others go dark. One owned
  answers too. **A hover drives a spring between two places, never a shove**: each pick added to the cocoon's swing, and
  hovered on and off it swung up to 17 studs, into her. Now never more than a stud nearer her than it hangs.
- **Called in from the weapons screen, her mist covers the screen** (`BlackMarketController/Veil`, 2026-12-15, played by
  probe in a Lobby playtest, not seen by eye): a dark ground under thirteen of the house puffs (the `puff` sheet's cells,
  in the door mist's own two tones), rushing in from the screen's edges and growing over 0.24 s (`1 - (1 - t)^3`, each
  12 ms after the last, the dark solid by 0.2 s); the server is asked only once it covers, so the body is never seen
  leave. Out over her shop's shot: the dark gone in 0.3 s, the puffs thrown outward, swelling 1.8x and thinning over
  0.55 s, so the shot is seen through them as if the camera came in through her door. It steps on `UiClock.Wake` while
  it moves and is switched off when clear.
- **Not done**: a phone in the hand, a pad played.

## Kill All The Monsters: guns in the standard box (`GunPicture.FIT`, 2026-12-15)

Picked on the Web of Fortune's cards, built there and on its ALL page. A weapon's picture (`TGun.Icon`, captured level in
a square) is drawn in a box by `GunPicture.Gun`; three things went wrong with guns side by side, and each has its fix:

- **Size.** In a square box every gun fills it by its longest side, so a revolver came out twice a rifle. In the
  standard box (`GunPicture.FIT`, 252 x 132, leaned `FIT_LEAN`) a long gun fills the width and a short one the height,
  and they read the same size. A box of another size keeps the shape (the ALL page's is 198 x 104). **Even them by
  growing the long ones, never by shrinking the short ones** (the user, 2026-12-15): give the box more width where the
  card has it, and where it has none (the weapons screen's 120 px cards) leave the guns as they were.
- **The shadow.** The capture bakes its shadow 8 px under the gun in the picture, so wherever guns are drawn at
  different scales it comes out 4 px under a revolver and 7.6 px under a rifle. `Even = true` draws the gun's
  `<Icon>Even` picture instead, its shadow placed 7 px (at a box 132 high) under it on screen whatever its scale.
- **Dark guns on a dark card.** `Rim = <colour>` rings the gun in its `<Icon>Rim` picture: an even stroke round the gun
  and its shadow (the user's: round corners, the shadow inside the rim with the rim's colour under it, the gun's holes
  open), as wide round every gun on screen. Picked over a halo, a square-spread rim ("not smooth"), bevelled and square
  corners, and the shadow drawn over the rim (`Assets/ui/blackmarket/preview/picture_looks/glow_r*`).

Both pictures are baked for the standard box's SHAPE by `Assets/ui/rendered/guns/even.py` from each gun's measured
scale there (`even.py measure`, `GunScales.story.luau`): drawn in a box of another shape or lean they are uneven again,
so a screen that wants them takes the standard box. A gun captured again (`live/capture.py`) or a new one needs
`even.py` and `build.py --upload` after it. **A gun whose MODEL changes shape needs all of it
again** (the Pistol's and Rocket Launcher's sights, 2026-12-26): its card model (`Assets/ui/classes/cards/localize.luau` on the new `.rbxm`,
its new maps downloaded into `Assets/models/Guns/meshes` first), `live/capture.py`, `even.py measure` (a taller gun is drawn smaller: the
launcher 1.76 -> 1.62), `even.py`, the gold ones (`GunSources/Gold/icons.py`, in a venv with DracoPy), then `build.py --upload` in the
background (over 2 minutes). For a look first, set `capture.RENDERED` and `even.RENDERED` to a folder of the preview's
(`guns/preview/sights/`), so nothing unseen can be packed. Tried on the weapons screen's list and tier tabs and put back: in cards about
120 px wide every gun came out small (a pistol 65 px high:
`Assets/ui/blackmarket/preview/picture_final/weapons_screen_standard_box_tryout.png`).

## Kill All The Monsters: the squad cards' kind marks and counts (`HudController/Relics`, 2026-12-19, rendered in rur, not playtested)

Every card on the squad screen says what it is by a small mark in its top left with nothing behind it: a gem for a
relic, chevrons for an upgrade, a bolt for a one-use ability (`itemKinds.LOOKS`: `Mark`, `MarkHot`, each kind's colour).
The count (`x2`) in the top right is lettered the same way. Both are lettered like the game's billboard words
(`UI/WorldWords`): a white face whose lower half turns to the kind's colour, a 1 px ink outline and a block of the deep
tone under it, leaning -4 degrees. The marks are pictures (`Assets/ui/item_kinds/corner.py` draws them into
`Assets/ui/rendered`, `build.py --upload` packs them); the count is a label with a `UIGradient` and a `UIStroke` over
a block label.

- **Rounds sent back**: a faint mark filling the card behind its picture went over the card's edge, rim and lit top,
  and smaller it was lost under the picture; a chip, a fold or a ribbon in a corner, a soft shadow or a heavy dark rim
  "differs too much" from the count beside it; **a ring round a mark is not this UI's** (no circle effects); 2 px of
  ink on a 24 px mark was too much stroke and took too much of the picture.
- **A mark sits by its drawn corner**: its ink starts `KIND_EDGE` px from the card's left and top, as the count's
  ends `COUNT_EDGE` px from the right (`MARK_EDGES`, printed by the generator), so a narrow mark is not left floating
  toward the middle.
- **Motion on the relic clock**: the card lands alone; a beat later the mark slams down from big and turned, its white
  twin fading off it, the card jolting, and the count slams in with it, white cooling to its colours. A copy joining
  hops the mark and slams the count again; under the hand the mark tilts up. Neither is drawn before its beat.
- **Bench**: `Hud.story.luau`'s `SquadKinds` (at rest) and `SquadKindsLand` (every card landing in turn, then a copy).
- **A picture in the atlas keeps clear air round it** (`Icons.PICTURE_SHARE`, 0.88 of its cell): drawn to its cell's
  edge, a mark drawn small took a black line of its neighbour's ink down its sides, the two cells sampled together.
  Size such a picture by what it shows through `Components.PictureBox`.
- **`build.py` keeps a page whose file did not change since the last build**: a dry build before `--upload` writes
  the new page first, and the upload then calls it unchanged and keeps the old image. Run `--upload` alone, or take
  the page out of `asset_ids.json` to send it again.

## Kill All The Monsters: lettered words across the game (`UI/Lettered`, 2026-12-19, rendered in rur, not playtested)

The squad count's lettering made a shared part and put on every word or number that stands on no plate: the world's
signs and plaques, head tags, pops and gains over the HUD, corner counts, the boss bar's loot, the Lab's counts, the
shop's faces. `Lettered.Words` is the count's build (two labels for the whole word: a block in the colour's deep tone
under a face whose lower half turns to the colour, both inked); `Lettered.Picture` letters a picture beside such words
as the chests' coin is, in two ImageLabels: its baked under-layer (one bevelled ink outline round the picture and its block, the block white, tinted the words' deep tone) and the picture. `WorldWords`
stays for words that come and go letter by letter. Before / after and lean films: `Assets/ui/world_words/preview/fits/`.

- **Lean only on what happens or lands** (`IsLeaning`; the user's picks over 38 pairs): spends, gains, loot, a count
  in a card's corner, the ultimate's ULT / READY, the upgrade pod's marker, HOT. Names, titles, signs, rows of stats,
  calls, YOU DIED, AUTO and the abilities' prices ("their prices go up") stand level, the default. A long leaning line
  climbs (30 px over the AFK failure line), which is one more reason titles stand level.
- **No idle** on a lettered label: it slams in from 1.6x and cools from white on its events (`Clock`, `SlamAt`). A
  sweep a piece already had is kept through `Shine` (the theatre marquee; the leaderboards' titles lost theirs, 2026-12-30); the band is the colour 0.2
  to white, since half to white vanished over a face already white.
- **A picture beside lettered words is lettered too**, in the words' colour and lean. A white picture tinted before
  (the flame by HOT, YOU DIED's skull) passes `IsLetter`, so its face takes the words' face as a letter's does;
  `ImageColor3` alone would leave it bone white.
- **A block must clear what sits under it**: the gem packs' amounts went 8 px up, their block touched GEMS and the
  +N% MORE tag. A piece that held its own ink keeps it (`Ink`: YOUR LOOT's 2 px, its coin too).
- **At 20 px and under the colour lives in the block**: the face's lower half is deeper there (0.3 / 0.1 to white,
  the count's), but a shard count still reads nearly white.
- **Nothing in a self-sizing frame is as wide as the frame** (2026-12-22, measured in Studio): with a child of `Size` 1
  across in an `AutomaticSize` frame, a `UIScale` above 1 over it makes the frame that many times too wide (1.33x at 1.33),
  and it stays so after shrinking back. `Lettered.Words`' copies were such children: a stamp falling from 1.9x pushed its
  tick off its word, and a screen over 1080 px tall spread every picture from its words. Each copy sizes itself now. rur
  draws it right either way, so only Studio tells: a frame's `AbsoluteSize` against its words' `TextBounds`.
  **One such child inside another is worse** (2026-12-27, measured in Studio at 0.566, 1 and 1.333): the frame takes all
  the width there is while the inner one shows. A tag's flash lay inside its baked picture, and every EXCLUSIVE tag of the
  shop went 162 -> 1,734 px for the 0.43 s it flashed, at every page turn. Beside the picture, straight in the frame, it
  keeps its width at all three.
- Benches added: `Plaque`, `PodNamePlate`, `TutorialCalls`, `UpgradeCardHot`, `MutationLabels`, `ShopFaces` (the
  shop story never places its scroll offline: `ToggledAt = -math.huge` is the Screen's own start, read as never
  opened; ShopFaces sets -1000), and `UpgradePodMarker` / `ExtractCard`, which copy their controllers' drawing (those
  controllers cannot load offline): change them with the code.
- **Round 3, the readouts** (the AFK panel's figures, the Gold counter, the boss bar's shares, the head tag's name, the
  Lab's shard names, the extraction rows whole, the lobby HUD's Gems / level / XP, the results' counts, the lobby
  results' XP): a lettered pop beside a plain number read as a mistake ("strange how in the afk place the +x is on the
  style but not the actual numbers"), so a number a lettered piece comes from is lettered too. The ultimate's charge
  stays in its tag (picked over lettered).
- **A lettered picture is bigger than its picture by its ink and block**: on a slab it must be drawn smaller and
  lifted by half its block to stay inside (the Gold counter's coin poked over the slab's lit top and its shadow:
  50 px in the old 60 px box).
- **On a plate of its own colour the face's lower half disappears** (gold on the gold slab, blue on the Gems card):
  the number reads by its outline. Rolling digits in clipped windows keep their punch (a slam is cut by the window),
  and the lobby HUD keeps its springs (its clock stops when a roll lands, which would freeze a slam's first frame).
- **A lettered picture is two ImageLabels, not 18 copies** (the user's ask, 2026-12-19): `Assets/ui/rendered/build.py`
  bakes each picture in `LETTERED` into `<Name>Under<w>` cells: the ink round the picture and its block, the block
  white, the picture drawn 0.8 as big and 8 px up in its cell to leave them room (`LETTER_SCALE`, `LETTER_LIFT`,
  mirrored in `Lettered`'s `Under`: change both). The game tints it the deep tone (ink stays black) and draws the
  picture over it, the under-layer's middle carried down the turned way. A picture with no bake at its weight falls
  back to the copies and Studio prints `[LETTER-MISS] <Name>Under<w>`: add the weight to `LETTERED`, then
  `build.py --upload` and stylua on Icons.luau.
- **The outline is the letters', so each place has its weight** (the first bake, one weight a picture, drew the Gold
  counter's coin a pixel heavier than the copies: "the stroke of the baked is bigger"). `w` is the place's letter ink
  (`Ink`, or round(0.07 x the letters)) over 0.07 x the picture's longer side, in steps of 5: the coin is 85 by the
  Gold counter, 75 by YOUR LOOT, 80 in the share rows. Compare a bake with the copies by counting dark pixels in
  renders of both (within a few percent).
- **The ink is one contour with bevelled corners round the picture and its block** (`build.py`'s `spread` and
  `swept`, 2026-12-20): every point within a filled octagon, sides straight and corners cut flat, and the block the
  picture swept down, showing under the face's outline as thin a band of the deep tone as the words show of theirs
  (`LETTER_BAND`, a third of the ink: about a pixel under 3 px). Eight offset copies (the game's fallback, and the bake
  until then) left steps at every corner and slant, and the block, one copy moved down, ran its outline beside the
  face's: "the strokes don't connect". Sent back on the way: a round spread (asked bevelled), the block closed in ink
  ("lost the second copy underneath, all black") and a band the block's whole depth ("too much of the lower part when
  the text only shows a little"). Judge a bake beside its words: a scratch copy of `src/Global/Client` whose
  `Icons.luau` points the changed pages at `file://` paths renders the real screens in rur before any upload.
  Previews: `Assets/ui/lettered_buttons/preview/`. The build names any bake whose ink runs off its cell.
- **A dry build before `--upload` leaves the late pages "unchanged"**: take their entries out of `asset_ids.json`
  first, or they keep the old upload.
- **Benches map every picture page through `Icons.PICTURE_PAGES`** (build.py writes the pages in order): a bench that
  listed pages by hand drew the late pages, the under-layers among them, as nothing.
- **Round 4, titles and the pods** (2026-12-20, the user: "look where should also have this style to match
  everything"): `Heading.Title` (every window, panel and section title, in the rule's lavender unless it names a colour)
  and `Heading.Info` (the gold counts and timers; one with `RichText` stays plain, lettered words take one colour), each
  with its glyph lettered; the pods' queue and the board over each pad (the mission's name in its colour, the prizes in
  the Gems' blue and the XP's gold, the countdown in its bar's pink then gold, the host's buttons in their slab's
  colour, FRIEND BOOST); the index's category rows and its picked name (its threat's, rarity's or own colour, the locked
  grey while unknown). **A lettered word swapped for a `Parts.Label` takes the label's ZIndex** (4): `Lettered.Words`
  defaults to 1, and the index's PASSIVES row drew its words under its own opaque face. The pictures' outlines asked
  for are found by `tools/uimatt/compare.py rest` (each story's `[LETTER-MISS]` lines) and baked as
  `build.py`'s `LETTERED_SCREENS`.
- **Round 5, everything else that names or presses** (2026-12-20): a details panel's slab words
  (`DetailParts.SlabWords`, now one spec with the slab's `Kind`, its colour from `Components.SlabColor`) and SHOW /
  HIDE; every panel's big name in its rarity's or kind's colour; every card's title (`ItemCard`, a lettered row a line,
  each with its own white top: one label over two lines split white and colour across the pair); the tab bars' words
  and gold info; a stat's number and the next level's (`StatParts`, a long one fitted by `ValueWidth`; captions and a
  bonus's words stay plain beside them); every spaced-out word on a slab across both places, in its slab's colour; the
  match's results (its title, its buttons through `caption`), SKIP WAVE and NEXT WAVE IN, PAUSED, the relic toast's
  name and the HUD cards' names. A word on a slab takes the slab's kind into a local both read, never a copy of its
  logic. Previews: `Assets/ui/lettered_buttons/preview/round5_*`.
- **Rounds 6 and 7, what is bought, won, counted and named** (2026-12-20, the user: "the 'x gems' and its icon ...
  the 'You died' ... the things you can get from the spins ... and more things", then "do all of the 12 groups"): the
  cost block's gem and price, the class list, spin prizes, HEAL / NUKE, the Gold packs, the down plate and the spectated
  name; then the daily cards (day plates, amounts, GEMS, CLAIM NOW, day 7's name, the WEEK tabs), every stamp's tick and
  word (`UI/Stamp`: CLAIMED, COMPLETE; a header stamp keeps the tag's own word, which sizes it), the level road (titles,
  plaques, LV nodes, the XP count), the order cards and their toast, every prize row (`UI/PrizeParts`: a row has one
  size, a three-prize band is scaled down, its words still 20 px), both results screens (captions, numbers, the
  countdown, votes, BEST lines, LOBBY), the black market cards (names, shard types and counts, BUY, RESTOCK), the
  mission map's choices (a picked one in its slab's colour), free rewards, the invite cards' names and slab words, the
  HUD's AUTO-SKIP, vote count, countdown and column headings, the locker's buttons (`Bits.GlyphWord`) and slot words,
  the lab's counts (`countPicker`), the leaderboards' rows and the player list. Left plain: tags (a stamp's plate is
  one, its word is not), sentences, captions under a name, settings rows, key letters, admin, loading and debug. **A
  lettered name in a narrow column is cut short, never fitted** (the player list's: fitted to its 102 px it drew 13 px
  letters). Roblox's own marks (Robux) are always the copies: build.py cannot bake a glyph. Previews:
  `Assets/ui/lettered_buttons/preview/round7_sheet*`.
- **Round 8, the rest and the lobby's world** (2026-12-20, the user: "the 'Web of fortune' title", "the wave counter",
  "'AFK World Free gems' and 'Free Rewards'", "the 'Play' too in the lobby"): the market's sign, the HUD's WAVE and
  WAITING FOR SQUAD, EXTRACTED (its light a `Shine`), a boss drop's name, the receipts' names, the shop's big Gems words,
  prices and OWNED, the theatre's BUY, a weapon's skin, the admin banner's title, the save notice's title, the house
  prompt's action (`WorldPrompt`, pink; its line under stays plain) and the stall tip's name. **A sign saved with the
  lobby's map is lettered in the map** (`tools/lobby/lettered_signs.luau`, run in Edit on the Lobby and the AFK place,
  their `AfkWorldSource` too): a block label and a face label, scaled with the billboard (TextScaled), **their ink a share of the letters' size**
  (`UIStroke.StrokeSizingMode` ScaledSize, 0.06: a stroke in px stayed as thick far off, "the stroke is really thick"). Drawn
  by code at run time first, it was "not changed in the lobby": what stands in the map is changed in the map.
  **The PLAY marquee is a picture**, four wrapping Beams: `Assets/ui/lettered_buttons/play_marquee/make.py` draws it
  lettered, turned a quarter clockwise: **a Beam lays a picture's height along its length** (unturned, the words drew
  as streaks; ror shows a Beam's texture as the game does, so check one there first). The old settings are in its
  header. **A lettered word with a fit (`MaxWidth`) never takes a UIScale of its
  own**: its holder does, or the two fight. Previews: `Assets/ui/lettered_buttons/preview/round8_*`.
- **Round 9, glyphs and icons** (2026-12-20, the user: "these icons should have the style", "some icons have too much
  stroke", "these texts should be bigger"): every glyph beside lettered words is a `Lettered.Picture` at
  **`Lettered.GLYPH_WEIGHT` (80)**, given as `Weight` (its outline a share of the picture), never the letters' ink: a
  title's 2 px ink round its 23 px glyph was 125 and swamped a thin rifle (TIER 1). One weight also means one bake a
  picture, whatever its size. Done in the shared parts (`Heading.Title`, `TabBar`, `StatParts.Meter`, the locker's
  `Bits.GlyphWord`) and on the after-run cards, the level badges and plates, the player list, the level rewards'
  tiles, the index's category tiles, the invite gift, the shop's gift and TRY FREE, the lab's slabs, the down plate's
  arrows and heart, the settings' reset arrows and the locker's rail and filters. **A white glyph takes the words'
  face** (`IsLetter`): on a dark plate a near-black outline round a picture barely reads, and the face is what reads
  as lettered. `Tint` dims a face (a reward out of reach). **A picture whose name is a source falls back to the copies
  while what it names has no bake** (`vide.switch` on the lookup): it drew no outline at all before, and the index's
  titles drew bare. Still bake every picture it can show: the copies are 18 labels. The tab bars' white twins are unworn (kept in build.py so no cell moves). The lobby's rail cards' names are
  `ItemCard`'s `TitleSize` 28 (21 read as small). Left plain: card art (the rail's pictures, shop goods, gun and ability
  cards), tags, the theatre's hologram and kill feed chips.
- **A lettered word is never white** (the user's, 2026-12-20: "the 'Yours' label on the boss chest doesn't have the
  middle color"): white leaves the face's lower half and the block without a colour. A name takes the boss bar's
  share colours (yours green, others' steel), a count gold, a stat number its bar's accent, XP `Theme.Color.Xp`.
  White passes only as a flash or a slam's cooling. To find any: a scratch copy of `src` whose `faceColors` (Lettered,
  WorldWords' `Accent`, TypedLine, LetterRows) logs a near-white colour as an error, run through `tools/uimatt/sweep.py`
  (the chest tag, out of every story, was found by reading `Accent(` calls).
- **A long lettered word fits with `MaxWidth`** (`Lettered.Words`): measured by `GetTextBoundsAsync` at the size less
  the Text Size boost, apart from the screen's UIScale (a label's TextBounds comes back under it on a phone), shrunk
  about the frame's AnchorPoint. Never a fit of a screen's own: the statue's plaque, the shop's titles and the pod's
  name plate each had one (a hidden label, a second measure, TypedLine's estimate) before it.

## Kill All The Monsters: the name card (`UI/NameCard`, 2026-12-19, rendered in rur and played in Studio)

The name a boss's intro and the tutorial's station present (BossIntroController, StationController/Overlay), lettered
as the billboards are, each letter a piece of its own, stepped by its owner from the scene's clock (`Step(age, out)`).
Picked over the old card (a TextScaled name fading in under a sweep) and four looks
(`Assets/ui/name_card/preview`, before: `Shipped_*`): **Impact** for every boss and the commander, **Split** for the
Spider Queen alone (`TStyle.Card`), with Stomp's two lettered bars growing out of the line under the name on both.

- **Impact**: the name falls at the screen from 1.8x and hits in 0.16 s, white hot; its block drops out under it as
  it hits (none while it falls: at that size the ink runs together into a black slab), the card shakes, two white
  echoes and pixels go out. **Split**: the faces' white tops and coloured lower halves slide in from either side in
  their own colours (white hot as they slide, the two halves did not read), lock, then go white and cool.
- A look that splits draws the faces in two clipped halves and never turns a letter (ClipsDescendants does not clip
  a turned piece). Its ScreenGui is `ZIndexBehavior = Sibling`: the card's layers are ordered among their own.
- The intro sends it off as its black comes in (or a skip cuts), the station as the pod launches.
- **An echo is drawn in a CanvasGroup**: the letters' white shapes merge there and the group fades as one. Fading each
  letter's echo alone doubled up where neighbours overlap, a halo of bubbles (seen in Studio, faint in rur).
- Bench: `tools/uimatt/NameCard.story.luau` (Look, Who), filmed by `Assets/ui/name_card/film.sh [Who] [Look ...]`.

## Kill All The Monsters: the game's title over the landing (`UI/GameTitle`, 2026-12-19, rendered in rur and played in Studio)

KILL ALL / THE / MONSTERS stacked and centred over the tutorial's landing, lettered as the name card is: both are built
from `UI/LetterRows` (rows of per-letter lettered pieces, their echoes, shine and pixels). KILL ALL falls from 1.9x and
hits on the first title sound and the landing's flash; THE and MONSTERS fall from 2.2x and hit together on the second,
knocking KILL ALL up and warming it again; a light crosses each word once all are down; it goes word by word, growing at
the screen. The landing starts it `GameTitle.FALL` before its first sound and reads `GameTitle.GAP`, so the hits stay on
their sounds. Bench: `tools/uimatt/GameTitle.story.luau` (New, Shipped), films by `Assets/ui/game_title/film.sh`.

- **Picked over two lines** (the user's, 2026-12-19): THE small between the two words that matter, never beside
  MONSTERS; THE lands with MONSTERS, one phrase on one sound.
- **The engine draws text no bigger than 100 px**: a bigger lettered letter is drawn at 100 and scaled up on its own
  UIScale (`LetterRows`' `TextScale`), its box and ink divided by it. Laid out at 120 and drawn at 100, the name card's
  letters stood apart; at 236 the title's were tiny in wide gaps.
- **Big letters keep a thin ink** (`INK_MAX`, 5 px): the ink's share of the letter grew to 17 px on MONSTERS and
  swallowed the block under it, "all stroke". The block shows as it does under every lettered word.
- **The ink stops at 4 px** (`Lettered`'s `INK_MAX`): the results' 100 px wave and 94 px Gems, YOU DIED and the
  extraction drew 5 to 7 px and read "too much stroke". The big places' baked weights fell with it (appended to
  `LETTERED`; the old cells stay where they are). WorldWords' billboards keep their own.
- **Words lettered a label each draw every block under every face** (`Part = "Block" | "Face"`): the Gold counter's
  rolling digits are two rows of windows on one state, or a digit's ink painted over its neighbour's face ("too close
  to others and overlap"), and each digit advances its width plus the ink, so faces stand an outline apart (at their
  own width the `0` sat inside the `6`; a single label of this font touches too, and a TextLabel has no tracking).


## Kill All The Monsters: what can be used now, by the crosshair (`HudController/ReadyTag`, 2026-12-26, played in the Game place)

A tester had the Double Barrel's Gold for over 30 s and never saw it: its card turned green in the left column, silently. The
user: "not as big as the tutorial", but where the player looks, with a sound. The ultimate got the same, in gold.

- **A thin tag under the crosshair** (picture, name, key; no key on touch) for 1.75 s, then **its picture flies into its own
  card**, which answers: the eye learns where the thing is. Looks and films: `Assets/ui/gun_ready`.
- **It is a kind of the toast** (`toasts` in `HudController`): it waits for a relic, an upgrade or the market's card, and they
  wait for it. Anything else to tell under the crosshair joins that queue, never a second one.
- **It waits, letting others by, while it would not be seen** (down, a screen, a scene, an execution, its card not taught yet), is
  dropped if the thing is bought or cast meanwhile, and folds up at once if that happens while it is up.
- A gun is told once, once more 15 s later, then never; the levels past the ladder's top and the tutorial never.
- After a change to the queue: `lune run Assets/ui/gun_ready/queue.luau "$PWD"`.

## Kill All The Monsters: GOOBER's loaners on the HUD (`HudController/Loaner`, 2026-12-28, rendered in rur, not playtested)

The weapon he lends every five waves (PlanLoaner.md) has two pieces, on a root of their own (`HudLoaner`), read off
`LoanerController` alone. Films and the sheet: `Assets/ui/items_on_demand/loaner/preview`.

- **The mystery weapon stands left of the wave plate**, level with it: what it says is a wave. It is the real next weapon's
  picture tinted to ink, ringed (`GunPicture.Gun`'s `Rim`), with a question mark **beside** it (over it, every weapon was the same dark spot). Two waves off it is grey and still;
  the wave before it lights in GOOBER's blue and says NEXT WAVE; its wave come and something else on, it says INCOMING and
  knocks every 1.8 s. No other idle. Where the top bar's icons take that place (a 16:9 phone) it stands beside the weapon card.
- **The charge is one card that says all of it**: the picture slams in with the weapon's slam into the hands
  (`At` = `HeldAt` less the fall), the name beside it, the bar under it. **It takes the boss strip's place**: `Loaner` is in
  `EventPanels` with an `At` and an `EndedAt`, so `BossBar` tucks the strip away as for an event's panel, and banners and
  ENEMIES LEFT stand under it through `middleBottom`. Never in the lower middle nor by the crosshair (first person). **With an event on it stands
  under that event's panel** (`eventBottom`, 2026-12-29: neither waits for the other; Moment `LoanerHunt`, seen on the phone).
- It comes 1.24x big and settles after 1.15 s, and **its rays go with that**: 15 s of them over the wave plate held the eye there.
  Blue is power, pink is the last 4 s (each struck, with a shake), and dry it goes white and breaks. The pieces
  fall down and never up: up, they crossed WAVE 8.
- **What waits for it**: toasts until its name has been read (a weapon just bought does not wait), the ready tag of a gun to
  buy and the first run's line until it is over. GOOBER's first line comes over whatever he was saying; what he says of its end waits 5 s
  at most for quiet, then is dropped. A line with a number is a template, so `DialogueController.Goober` takes the English words
  its voice is named by beside it.
- Only looks already baked: `DarkPlate`, and `Card` in (89, 191, 255) and in pink (`IsStepped`).
- Bench: `Hud.story.luau`'s `Loaner...` moments (`Loaner` is the whole cycle), `LoanerGun` and `LoanerNext` the weapons;
  `run/loaner ...` and `run/loaners of a squad` in the benchmark.

## Kill All The Monsters: GOOBER's line lettered and over the Gold counter (`DialogueController`, `TypedLine`, 2026-12-20, rendered in rur, not playtested)

The radio line's words and speaker's name are lettered as the billboards are (`UI/TypedLine`, four labels a letter in
four layers: block ink, block, face ink, a face white over its lower half in the colour), and a line said out of a scene
stands between the Gold counter and the toast under the crosshair (the user's ask). Films:
`Assets/ui/dialogue/preview/echo_over_hud.mp4`, `echo_in_scene.mp4`; before: `before_scene_line.png`.

- **Each letter stamps down** from over its place at 1.5x its size (1.7 in a lit word, 2 for a `!` or `?`), its face
  lifted off its block and white hot, landing and cooling; the name's letters stamp in 35 ms apart and hop when the
  same speaker goes on; lit words bob and rock; once the line is whole **a light of its own colour crosses it**
  (Lettered's Shine: warming to white did not show on letters already near white); it falls out tipping.
- **Plain words take the billboards' pale lower half, lit words and the name the deep one** (Lettered's at a card's
  size), so the gold words stand out of the speaker's colour. Display face, 40 px (30 until 2026-12-21), rows 1.3 of it for the block.
- **Over the HUD** the line's lowest edge stands `hudLine.OVER_GOLD` over `Gold.Top()`, GOOBER's face at 3 px a pixel
  (4 in a scene), and **the toast rises out of its way** while it is up (`Utils/hudLine`: the line's top, eased as
  room over 0.14 s, about the face's slam, so the two meet for two frames at most at 60 fps). Easing the line's top
  instead held the toast still for 0.1 s, while the top climbed to the toast's bottom.
- **First person keeps the screen's middle clear** (the user's, 2026-12-26: "there is a lot on the center ... and
  doesn't look immersive"; this replaces 2026-12-23's bar over the Gold). The health bar lies along the bottom left
  corner on every device, as Rivals' (`Hotbar`'s `Health`: 16 over the edge, under a phone's stick at rest); there is no
  gun slot; the Gold rests at the bottom edge at its full size and **only while bought abilities are held steps up over
  them as a slim strip** (`Gold`'s `Slim`), in third person too. What stands over the counter asks `Gold.Top()`,
  `Gold.Right()` and `Gold.CountTop()` as it is drawn, never a constant: they move. Whoever stood clear of the old stack
  came down into the room it left (the user asked for it by name): GOOBER's line, the potions' card and the toast end
  18, 36 and 20 over `Gold.Top()`, the spectate card has its foot on the Gold's (REVIVE over it, or on that foot itself
  with nobody to watch), an order's card on a touch screen ends 224 left of the middle (the row reaches 200), edge marks
  keep a fifth of the screen's bottom clear (a quarter on touch). The tag under the crosshair (`ReadyTag`) stays there:
  it is placed by the crosshair, not by the Gold. Rounds and mock-ups: `Assets/ui/phone/preview/first_person_health/`;
  Hud.story's `BoughtFirst`, `BoughtLast`.
- **A scene that hands back lets its line go** (`DialogueController.End`), never leaves it where its bar was.
- **A story that draws the line warms `Theme.Font.Display`** as DialogueController does as it starts, or the line is
  laid out from the stand-in advance and its letters stand apart. Bench: `Hud.story.luau`'s `Goober` control (with
  `Market` for the toast), `Dialogue.story.luau`'s moments.

## Kill All The Monsters: the players' health bar (`HudController/PlayerBar`, 2026-12-26)

One bar over your head, over a squadmate's and in first person's corner, in the look of the gloss buttons
(`Components.GLOSS`): picked over bricks, a liquid, a heart and a cut crystal because it goes with the rest of the UI.
The drill's, the siege's and the missions' bars are `HealthBar`'s, in their own colours. Rounds:
`Assets/ui/health_bar/preview`; bench: `Health.story.luau`.

- **It tells how far it is upgraded**: a part for every bought HEALTH (20), each with the bar's own corners at its top and foot
  and a line as thick as the rim between two (one screen px was too thin, the user's). What worn pieces leave over (25, 30) is a part of its own from 10 up. Never
  a smooth bar (the user: "it needs lines or something to see clearly that its getting upgraded"), and no corner rounder
  than the bar's.
- **Everything inside is a plain rectangle under the rim, whose own corners cut it.** In the mock-ups each piece rounded itself,
  and the new part, which did not, stood square over the bar's end (the user saw it at once). The health still ends
  square at its cut.
- A blow leaves the bite white, cooling to an ember, with sparks along it; a heal from 4% up runs a light and sends plus
  signs (`BarJuice.Step`'s second answer); a bought part lands white, gold, then health, with no outline round it (the user's), through lime (gold mixed straight
  into green is olive), on a squadmate's bar too; under a third it breathes on `state.Breath`.
- First person's stands in a root of its own (`HudHealth`): it is written all through a fight.
- **Out of sight it works nothing out** (`TBar.IsShown`, `BarJuice.WhileShown`): the bar of the view you are not in, and a
  squadmate's off the screen (`viewEdges`) or past 250 studs. The engine draws no billboard there, but a script goes on
  writing it. Back in sight it stands at the truth, with no blow. Slow fades go in steps (`stepped`): five hits and a
  heal write 4,000 on a squadmate's, 5,600 on your own, 8,300 on the bar before it. Count without `Absolute...` changes,
  or a growing UIScale reads as thousands of writes.
- Offline, a picture just uploaded is drawn as nothing: swap its id for the local file in a copy of the client, or the seams look
  square.

## Kill All The Monsters: words in every language (`UI/Translate`, 2026-12-20)

Roblox translates the game from one cloud table (Creator Hub, Localization): its text capture fills the table with
the words players see and its automatic translation fills each language. A label's fixed words need nothing from us
(AutoLocalize, on by default). What capture cannot reach goes through `UI/Translate`, read from the same table:

| What the label shows | How | AutoLocalize |
| --- | --- | --- |
| Fixed words, a data record's name or line set as it is | nothing: the engine translates it | on |
| A sentence with a count, a name or a value in it | `Translate.F("WAVE {wave}", { wave = n })`, the template whole | off |
| Words the code measures, fits, places by, or cuts into letters | `Translate.T(words)` first, measuring that | off |
| A number, price, time or percentage alone (a damage number, the Gold counter) | as it is (cost: performance/optimization-2026-11-26 RESULTS) | off |
| A player's name, a code, what a player typed, a key's name (E, SHIFT) | as it is (`IsVerbatim` on a lettered piece) | off |
| A tool only staff see (admin panel, console, debug info, benches) | as it is: off on its ScreenGui turns off all under it | off |

- **One sentence, one template.** Never `"WAVE " .. n` or a sentence cut across labels: a language puts its gap
  elsewhere, and capture would store every count as its own string (the table fills, the quota goes). A count that
  changes the word is two templates (`"1 ENEMY LEFT"`, `"{count} ENEMIES LEFT"`). A coloured number goes in as the
  value (`{ count = "<font color='#ff5'>3</font>" }`), the tags of the sentence stay in the template.
- **Everything shared translates for you**: `Lettered` (Words, Tracked), `WorldWords`, `LetterRows` (NameCard; the
  game's title is verbatim), `TypedLine`, `TitleText`, `TabBar`'s measure, `WorldPrompt`, `Components.Tracked`. Pass
  them the source words; a text with no letter skips the lookup. A name or code given to them says `IsVerbatim`.
- **A data line with a number is a template too**: Upgrades' and Relics' `Description` hold `{n}`, and
  `UpgradesCore.Describe`, `RelicsCore.Describe` and `PotionsCore.Describe` take the client's `Translate.T` to translate
  the line before the number goes in.
- **Write T and F's text in the call** (`Translate.T("CLAIM")`, never a variable holding it): the extractor
  (`python3 tools/localization/extract.py`) lists the literals for the table. A word kept in a table and translated
  later is written `Translate.Mark("EASY")` there. Data names and lines are listed from `src/Global/Data`.
- **Never `string.upper` a translated text** (Luau's upper is ASCII only: an é stays small). Upper-case the source.
- **Inside a vide scope it redraws by itself** when the translator arrives (a second or so after joining) or the player
  changes language; a piece that builds once from T (a word cut into letters) is a function child reading T.
- Names that read the same in every language are `Translate`'s `KEPT` (GOOBER).

### Every word must hold a longer one

A German or Portuguese line runs about 40% longer than the English, a short word up to twice (OWNED, IM BESITZ), and
Chinese, Japanese, Korean, Thai and Arabic draw in Roblox's fallback font (our faces have none of their letters).

- **`python3 tools/uimatt/textfit.py [Story ...]`** renders every story's every Moment in English and in the
  pseudo-language (every letter accented, every text 40% longer: "[ŠĤÖP]"), and lists what spills its own box, runs
  past what clips it, leaves its plate or panel, or shrinks under 18 px, only in the second; and what stays English
  (never translated: a name or code is right to). The pseudo run rewrites the labels the engine would translate, as it
  would, so fixed words grow too. Run it after any UI change.
- **How a word makes room, in order**: the layout grows with it (AutomaticSize, a list with room in its panel); a
  lettered piece's `MaxWidth` shrinks it into its space; a box with height wraps to a second line; a fixed box fits it
  (`TextSize = TextFit.Fit(words, size, room)`, `UI/TextFit`: measured in the player's language, never under 18 px at
  1080; not `TextScaled`, whose cap counts after the UIScales and so grows a phone's words); "..." only for a name.
- **In Studio**, the console's `pseudo` (Commands.md) shows the pseudo-language on every screen, and Studio's own
  Player Emulator (Test, Language) shows a real one once the table has it.

### Setting it up, and each release

The Creator Hub's Localization holds the settings (text capture, translated text in the experience, the languages; set
2026-12-20: 18 languages). Each release, `python3 tools/localization/upload.py` says what the table lacks and
`--upload` adds it through Open Cloud (`ROBLOX_OPEN_CLOUD_KEY`, scope legacy-universe:manage; .env before the shell's
own, which is an older key), then reads the table back. It only adds: a row already there, and every translation in it,
stays. Measured on the first upload (2,020 rows): automatic translation fills an uploaded row within a minute or two,
templates with their {gaps} kept whole; a request takes at most 50 rows though the limits call says 300.
`extract.py` alone still writes the same list as a CSV (`tools/localization/out/sources.csv`) for the hub's Update via
CSV.
