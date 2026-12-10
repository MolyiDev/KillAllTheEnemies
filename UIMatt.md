# UI Matt: UI design catalogue

Source: `UI Matt.rbxl`, the designer's place file (2026-11). Extracted with lune 0.10.4 `@lune/roblox`, which cannot
read the file as saved (its rbx-dom expects `Tags` as SharedString), so `tools/uimatt/strip.py` first writes
`clean.rbxl` with every `Tags` PROP chunk dropped (all were empty: no GUI instance has tags or attributes); then
`dump.luau`, `format.py` and `models.luau` beside it, run from a scratch working directory.

**How it is built here (decided 2026-11-20): every screen is ported to vide, in code.** The file is the visual spec,
not a source of instances or images: panels, corners, strokes, gradients, shadows and button states are drawn with
`UICorner` / `UIStroke` / `UIGradient` and layouts, labels are live text (none baked into art), and hover / press are
designed in code. An image is used only for what code cannot draw (an icon, an illustration); it is made, saved under
`Assets/ui/` and uploaded to group 34796361. Never reference the designer's image ids: they are private to another
account and will not load in this game. Where a screen has since been built differently (the quests are MISSIONS,
paid and never claimed), the code and `UI.md` decide; this file is what he drew.

## 1. Where the UI lives

- **All UI is in `StarterGui`**: 19 ScreenGuis, 2,307 instances. Every other service is empty (Workspace has only the
  default Baseplate and SpawnLocation); no SurfaceGuis or BillboardGuis.
- **Every ScreenGui:** `ResetOnSpawn=false`, `ScreenInsets=DeviceSafeInsets`, `ZIndexBehavior=Sibling`,
  `DisplayOrder=0`; all `Enabled=false` but `Lobby HUD`.
- **Each ScreenGui is one mock-up state of a screen, not a component library.** `In-Game HUD - Squad Open` is the HUD
  plus the squad overlay, `Settings - Reset Confirm` is Settings plus a modal, `Quests - Daily` / `Weekly` are two
  tabs of one screen.
- **Design resolution 1920x1080.** Every container's `UIAspectRatioConstraint` matches its scale size at 1080p; the
  `px[...]` rects were measured there with rur.

| ScreenGui | Place | What it shows |
| --- | --- | --- |
| Lobby HUD | Lobby | Top left level / XP bar ("LV 9", "6,200 / 10,000"). Top right currency bar (coins 48,250, energy "85 / 100", +). Left rail: Daily Rewards, Shop, Daily Spins, Invite Friends. Bottom: Weapons / Menu / Classes. |
| Weapons Shop | Lobby | "WEAPONS · UPGRADE YOUR ARSENAL". Tier 1-4 tabs, owned / not owned list with prices, 3D stage, skin selector, info panel (rarity, type, name, 3 stats with bonuses, upgrade cost, Upgrade / Try / Show / Equipped). |
| Robux Shop | Lobby | "SHOP · DEALS REFRESH DAILY". Tabs (Featured, Bundles, Gamepasses, Credits, Gems), 2 featured cards (limited weapon, bundle) with countdowns, 4 gem packs. |
| Index | Lobby | "INDEX · DISCOVER EVERY ENEMY". Categories (Monsters, Bosses) with found counts, completion and a reward title, enemy grid with locked "???", enemy info (description, defeated, location, health, threat). |
| Classes | Lobby | "CLASSES · PICK YOUR PLAYSTYLE". Classes / Equipment tabs, list of 7 (rarity, price, equipped), stage, class info with 3 ability cards and a stat-upgrade preview. |
| Equipment | Lobby | "EQUIPMENT · GEAR UP FOR THE HORDE". Slot filter (All, Head, Torso, Legs), 9-item grid, stage, worn slots, item info (+10 MAX HP, description, "Show on character"). |
| Settings | Both | Modal. Audio sliders (Music, SFX, Menu sounds), camera toggles (reduce shake, drag fire to aim), display name; a reset per row and Reset All. |
| Settings - Reset Confirm | Both | Settings plus a second dim and "RESET ALL SETTINGS?" (Cancel / Confirm). |
| Quests - Daily | Lobby | Board, Daily tab: 5 quest rows (name, description, progress, gem reward, claim), Claim All. |
| Quests - Weekly | Lobby | The same board on the Weekly tab. |
| Daily Rewards | Lobby | 28-day calendar paged by week (Week 1-4); day cards claimed, claim-now, locked; day 7 a big weapon ("RPG · LEGENDARY WEAPON"). |
| Daily Spins | Lobby | Daily / Spin tabbed modal on Spin: a horizontal reel (not a wheel) of 7 prize cards, "2 free spins left today", spin button, next-free timer, token balance. |
| Player Head Tag | Game (and lobby) | 3 sample nameplates (name, class tag, LV, two stat chips), laid out as ScreenGui frames; in code, BillboardGuis. |
| Upgrade Selection | Game | Pick one of 3 after a wave ("WAVE 5 CLEARED · CHOOSE ONE"): number, NEW tag, name, description, rarity; Reroll; "AUTO-PICK IN 8". |
| In-Game HUD | Game | Wave and next boss, next-wave countdown, skip vote and auto-skip, Squad and Settings, Heal All / Nuke All, buyable upgrades (left), Robux money products, abilities with keybinds and ult charge (right), round money, 5-slot hotbar. |
| In-Game HUD - Squad Open | Game | HUD plus a dim and the squad scoreboard (player, class, kills, deaths, cash, contraband). |
| Monster Mutation | Lobby | "MUTATION LAB · COMBINE MONSTER ENERGY INTO POTIONS". Mutate / Potions tabs, energy inventory, potion result, pick-2 energy grid, brew cost. |
| Lobby Entering | Lobby | Post-match summary on return: level-up bar, XP breakdown (waves, kills, new best, bosses, bounties), 2 player cards (MVP), match stats. |
| Round Results | Game | "SQUAD WIPED", returning in 20. Wave reached, squad kills, time, gems earned, double-gems offer (Robux or ad), Return to Lobby / Play Again / vote count / Revive, "UPGRADES AVAILABLE". |

## 2. Construction conventions (apply to every screen)

The file is a Figma-style export:

- **All styling is baked into PNGs.** No `UICorner`, `UIStroke`, `UIGradient`, `UIPadding`, `UIListLayout`,
  `UIGridLayout`, `UISizeConstraint`, `ScrollingFrame`, `TextBox` or `TextButton` in any screen (the only ones in the
  file are Roblox's chat-bubble defaults). Radii, strokes, gradients, fills and shadows exist only in the images.
- **Element pattern.** A Frame or ImageButton is the hit box; its `Art` ImageLabel child draws it, usually bigger than
  the box, because each PNG carries a drop shadow or glow that bleeds more below than above. TextLabels are siblings of
  `Art` at a higher ZIndex. Example: the 230x67 px coin pill's art bleeds 16 px left and right, 11 above, 21 below: a
  shadow of about 16 px blur, +5 px y.
- **The common bleeds**, named in the trees (`art:<name>`), as the Art's P / S relative to its box:

| Name | Art P / S | Used by |
| --- | --- | --- |
| `pill` | `P(-0.0694, -0.1667) S(1.1389, 1.4762)` | currency pills, lobby menu buttons (x21 counting copies) |
| `round` | `P(-0.6, -0.45) S(2.2, 2.2)` | small round buttons (x12) |
| `card` | `P(-0.1578, -0.1182) S(1.315, 1.3371)` | HUD upgrade and ability cards (x10) |
| `panel` | `P(-0.0549, -0.0205) S(1.11, 1.0576)` | the 448x858 side panels |
| `action` | `P(-0.0646, -0.2106) S(1.1292, 1.6019)` | full-width panel buttons (Upgrade, Equip, Track) |
| `row` | `P(-0.0265, -0.2295) S(1.0529, 1.6546)` | settings rows |
| `close` | `P(-0.4875, -0.3656) S(1.975, 1.975)` | modal close buttons |
| `arrow` | `P(-0.5143, -0.3857) S(2.0286, 2.0286)` | week arrows, the HUD's Settings button |

- **ImageButtons have no image of their own**: all `AutoButtonColor=false` and transparent, no HoverImage or
  PressedImage, so hover and press are designed in code.
- **94 of 197 ImageButtons have their label baked into the PNG** (Upgrade, Equip, Claim, Spin, Brew, Play Again,
  Revive, Watch Ad, Exit, Reset, the Robux Shop `Price Button` with its R$ price): a code version needs text-free art
  and a live label.
- **All 572 text elements are TextLabels**: `TextScaled`, `TextWrapped`, `TextYAlignment=Top`, `TextXAlignment=Left`
  but 5 (`align=Center`), each with a `UITextSizeConstraint` (`max=N`, no MinTextSize). Boxes are cut tight to each
  string, so a scaled label is sized by its box and `max` is only a cap: **size fixed text from box height x 1080, not
  from `max`.**
- **Font:** Montserrat (`rbxasset://fonts/families/Montserrat.json`), Heavy (503 labels) and Bold (69) only; no italic.
- **No layout objects.** Every position is absolute scale; repeated rows and cards are hand-placed copies with hand-set
  ZIndex, their text boxes differing by thousandths. Lists need `UIListLayout` / `UIGridLayout` in code.
- **Other uniform properties:** the only visible backgrounds are the `Dim Overlay UI` frames, `#000000` at transparency
  0.7 on lobby modals, 0.6 on Upgrade Selection, 0.5 on Squad and Results, 0.4 for the stacked confirm dim.
  `BorderSizePixel=0`, ImageLabels `Interactable=false`, aspect constraints `DominantAxis=Height`, `ScaleType` Stretch
  (no 9-slice), no `ImageColor3`, `ImageTransparency`, `Visible=false`, `LayoutOrder` or `ClipsDescendants`.
- **Only 4 TextLabels set anything unusual:** `Rotation=-8` on the "✓ CLAIMED" stamp and `Rotation=4` on the
  "PERMANENT" tag (Daily Rewards); `TextTransparency=0.7` on the claimed day's value and `0.1` on the squad's "HOVER
  YOURS TO DROP" hint.
- **Placeholders:** `Stage Container › Image`, `Player Container › Image` and `Skin Container › Image` are flat
  screenshots standing in for 3D or ViewportFrame content (weapon, class and character previews).

### Legend for the trees

`Name [Class]` then only the non-default properties:

| Notation | Meaning |
| --- | --- |
| `P(x, y)` / `S(w, h)` | Position / Size as UDim2 scale (no offsets are set anywhere). |
| `A(x, y)` | AnchorPoint. |
| `zN` | ZIndex (Sibling behaviour, so relative to siblings; omitted = 1). |
| `Name ... "text"` | A TextLabel: its Text, then `Bold` where it is not Heavy, TextColor3, `align=Center` where not Left, `max=` MaxTextSize. |
| `art` | A child `Art` ImageLabel filling the box (`S(1, 1)`); `art=P() S()` one that bleeds, `art:<name>` a common bleed (table above). |
| `AR=` | A child `UIAspectRatioConstraint` (DominantAxis Height). |
| `bg=` / `bgT=` | BackgroundColor3 / BackgroundTransparency, only where visible. |
| `px[x,y wxh]` | Absolute rect at 1920x1080, top-level containers only. |
| `[ScreenGui] Enabled=True` | The one ScreenGui on; the uniform settings above are left out of each. |

Collapsing:

- `⤷ ×N siblings like "X":` the siblings share X's tree (same classes, names apart from digits, fonts and
  constraints). Each copy lists what differs, grouped by path: P, S, text and colour. Left out of the copies: z (each
  copy's runs on from the template's), the Art's bleed (within a px of the template's), and a label's own S (its box is
  cut to its string; the template's height holds).
- `= identical to Screen › Node`: the subtree matches one printed earlier exactly.
- `≈ Screen › Node, differs: …`: the same structure, with the listed differences.

The image ids are left out of the trees (section 5).

## 3. Screens

### Lobby HUD (49 instances)

```
Lobby HUD [ScreenGui] Enabled=True
  Level Container [Frame] P(0.0193, 0.0398) S(0.2512, 0.0835) AR=5.347 art=P(-0.051, -0.1951) S(1.1022, 1.5477)  px[37,43 482x90]
    Objective Label P(0.4856, 0.2217) S(0.0649, 0.2661) z2 "XP" Bold #FFC13B max=40
    Round State Container [Frame] P(0.0464, 0.2106) S(0.9077, 0.5854) z3 art
      Round Info Container [Frame] P(0.1042, 0) S(0.8958, 1) z2
        Round Timer P(0, 0.0758) S(0.2423, 0.8333) z2 "LV 9" Bold #FFC13B max=72
        Objective Progress Container [Frame] P(0.3391, 0) S(0.6609, 1) z3 art
          Objective Count P(0.4222, 0.0189) S(0.6, 0.4545) z2 "6,200 / 10,000" Bold #FFFFFF align=Center max=40
  Currency Container [Frame] P(0.986, 0.0528) S(0.288, 0.0622) A(1, 0) z2 AR=8.2292  px[1340,57 553x67]
    Coins Container [Frame] S(0.4166, 1) z2 art:pill
      Price Container 01 [Frame] P(0.1745, 0.2842) S(0.651, 0.4315) z2 art
        Button Label P(0.36, 0) S(0.6912, 1) z2 "48,250" #FFFFFF max=48
    Add Currency Button [ImageButton] P(0.8767, 0) S(0.1233, 1) z3 art
    Energy Container [Frame] P(0.4383, 0) S(0.4166, 1) z4 art:pill
      Price Container 01 [Frame] P(0.151, 0.2634) S(0.707, 0.4836) z2 art
        Button Label P(0.3186, 0.0431) S(0.7359, 0.8923) z2 "85 / 100" #FFFFFF max=48
  Left Menu Container [Frame] P(0.0127, 0.497) S(0.0865, 0.631) A(0, 0.5) z3 AR=0.2436  px[24,196 166x681]
    Daily Rewards Button [ImageButton] P(0, 0.2568) S(1, 0.2296) z2 art=P(-0.0554, -0.1214) S(1.1102, 1.1776)
    Shop Button [ImageButton] P(0.1, 0) S(0.7994, 0.2296) z3 art=P(-0.1944, -0.1214) S(1.3888, 1.1776)
    Daily Spins Button [ImageButton] P(0.1, 0.5136) S(0.7994, 0.2296) z4 art=P(-0.1944, -0.1214) S(1.3888, 1.1776)
    Invite Friends Button [ImageButton] P(0.0301, 0.7704) S(0.9398, 0.2296) z5 art=P(-0.091, -0.1214) S(1.1814, 1.1776)
  Bottom Menu Container [Frame] P(0.4959, 0.9391) S(0.6137, 0.1011) A(0.5, 1) z4 AR=10.7912  px[363,905 1178x109]
    Menu Button [ImageButton] P(0.3381, 0) S(0.3177, 1) z2 art:pill
    Weapons Button [ImageButton] S(0.3177, 1) z3 art:pill
    Classes Button [ImageButton] P(0.6823, 0) S(0.3177, 1) z4 art:pill
```

### Weapons Shop (173 instances)

```
Weapons Shop [ScreenGui]
  Title Container [Frame] P(0.0232, 0.037) S(0.1643, 0.0731) AR=3.9937 art  px[44,40 315x79]
    Title Label P(0.1632, 0) S(0.9037, 0.7089) z2 "WEAPONS" #FFFFFF max=92
    Subtitle Label P(0.2393, 0.7722) S(0.7702, 0.2278) z3 "UPGRADE YOUR ARSENAL" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Tier Container [Frame] P(0.5, 0.0315) S(0.3518, 0.1148) A(0.5, 0) z3 AR=5.4476 art  px[622,34 676x124]
    Tier Card 01 [ImageButton] S(0.2272, 1) z2 art=P(-0.1681, -0.1484) S(1.3355, 1.4274)
      Item Label P(0.3466, 0.746) S(0.3307, 0.1371) z2 "TIER 1" #FFFFFF max=28
      ⤷ ×4 siblings like "Tier Card 01":
        · Tier Card 02: P(0.2576, 0.0048); S(0.2272, 0.9903); Item Label P(0.3401, 0.7484) "TIER 2"
        · Tier Card 03: P(0.5152, 0.0048); S(0.2272, 0.9903); Item Label #B9A9D9 P(0.3401, 0.7484) "TIER 3"
        · Tier Card 04: P(0.7728, 0.0048); S(0.2272, 0.9903); Item Label #B9A9D9 P(0.3336, 0.7484) "TIER 4"
  Weapon List Container [Frame] P(0.0186, 0.5695) S(0.2335, 0.7946) A(0, 0.5) z4 AR=0.5224 art:panel  px[36,186 448x858]
    Tier 1 Header [Frame] P(0.0629, 0.0332) S(0.8744, 0.0474) z2 art
      Tier 1 Label P(0.0816, 0) S(0.2094, 0.7125) z2 "TIER 1" #FFFFFF max=48
      4  8 Owned Label P(0.7372, 0.1351) S(0.2838, 0.4423) z3 "4 / 8 OWNED" Bold #FFC13B max=30
    Owned Label P(0.0629, 0.1025) S(0.1686, 0.021) z3 "OWNED" #B9A9D9 max=30
    Owned Count UI [Frame] P(0.2458, 0.0979) S(0.058, 0.0303) z4 art
      4 Label P(0.3077, 0.1923) S(0.4154, 0.6154) z2 "4" #0D0A1C max=27
    Weapon Card 01 [ImageButton] P(0.0477, 0.1335) S(0.2978, 0.1874) z5 art=P(-0.1933, -0.1182) S(1.3858, 1.3371)
      Item Label P(0.2562, 0.8141) S(0.5258, 0.0933) z2 "BAYONET" #FFFFFF max=24
      ⤷ ×4 siblings like "Weapon Card 01":
        · Weapon Card 02: P(0.3511, 0.1335); Item Label P(0.3198, 0.8141) "PISTOL"
        · Weapon Card 03: P(0.6545, 0.1335); Item Label P(0.2262, 0.8141) "POW POW"
        · Weapon Card 04: P(0.0477, 0.3263); Item Label P(0.23, 0.8117) "REVOLVER"
    Not Owned Label P(0.0629, 0.543) S(0.2746, 0.021) z9 "NOT OWNED" #B9A9D9 max=30
    Not Owned Count UI [Frame] P(0.344, 0.5383) S(0.058, 0.0303) z10 art
      4 Label P(0.3077, 0.1923) S(0.4154, 0.6154) z2 "4" #FFFFFF max=27
    Weapon Card 05 [ImageButton] P(0.0477, 0.574) S(0.2978, 0.1874) z11 art=P(-0.1933, -0.1182) S(1.3858, 1.3371)
      Item Label P(0.2936, 0.8141) S(0.4449, 0.0933) z2 "SHORTY" #B9A9D9 max=24
      Price Label P(0.3049, 0.1175) S(0.2912, 0.0933) z3 "5,000" #FFC13B max=24
      ⤷ ×4 siblings like "Weapon Card 05":
        · Weapon Card 06: P(0.3511, 0.574); Item Label "DEAGLE"; Price Label "45,000"
        · Weapon Card 07: P(0.6545, 0.574); Item Label P(0.2674, 0.8141) "PHOENIX"; Price Label "120,000"
        · Weapon Card 08: P(0.0477, 0.7674); Item Label P(0.2712, 0.8141) "OUTLAW"; Price Label "250,000"
  Weapon Info Container [Frame] P(0.9813, 0.5695) S(0.2335, 0.7946) A(1, 0.5) z5 AR=0.5224 art:panel  px[1436,186 448x858]
    Rarity Label P(0.1109, 0.0414) S(0.1084, 0.0198) z2 "RARE" #FFFFFF max=28
    Type Label P(0.2949, 0.0408) S(0.1542, 0.021) z3 "PISTOL" #8B5CFF max=30
    Weapon Name P(0.0629, 0.0816) S(0.6408, 0.0653) z4 "REVOLVER" #FFFFFF max=92
    Stat Container 01 [Frame] P(0.0629, 0.2097) S(0.2737, 0.1025) z5 art
      Stat Label P(0.1141, 0.1591) S(0.6425, 0.1705) z2 "DMG / SEC" Bold #B9A9D9 max=24
      Stat Value P(0.1141, 0.4091) S(0.3345, 0.4205) z3 "75" #FFFFFF max=60
      Stat Bonus P(0.4727, 0.5455) S(0.3433, 0.2045) z4 "+19.5" #33D980 max=30
      ⤷ ×2 siblings like "Stat Container 01":
        · Stat Container 02: P(0.3632, 0.2097); Stat Label "DAMAGE"; Stat Value "50"; Stat Bonus P(0.489, 0.5455) "+13"
    Stat Container 03 [Frame] P(0.6636, 0.2097) S(0.2737, 0.1025) z7 art
      Stat Label P(0.1141, 0.1591) S(0.6249, 0.1705) z2 "FIRE RATE" Bold #B9A9D9 max=24
      Stat Value P(0.1141, 0.4091) S(0.3609, 0.4205) z3 "90" #FFFFFF max=60
    Upgrade Header [Frame] P(0.0629, 0.3408) S(0.8744, 0.0474) z8 art
      Upgrade Label P(0.0816, 0) S(0.3554, 0.7125) z2 "UPGRADE" #FFC13B max=48
      Lv 1    2 Label P(0.8342, 0.1351) S(0.1791, 0.4423) z3 "LV 1  →  2" Bold #FFFFFF max=30
    Cost Value P(0.286, 0.4195) S(0.1614, 0.0478) z9 "750" #FFC13B max=68
    Cost Currency P(0.4533, 0.4381) S(0.1229, 0.0198) z10 "COINS" #FFC13B max=28
    Balance Label P(0.286, 0.4777) S(0.2939, 0.0175) z11 "YOU HAVE 48,250" Bold #B9A9D9 max=24
    Upgrade Button [ImageButton] P(0.0513, 0.5393) S(0.8976, 0.1007) z12 art:action
    Try Button [ImageButton] P(0.0535, 0.776) S(0.4379, 0.0841) z13 art=P(-0.1253, -0.2438) S(1.2511, 1.6842)
    Show Button [ImageButton] P(0.5086, 0.776) S(0.4379, 0.0841) z14 art=P(-0.1253, -0.2438) S(1.2511, 1.6842)
    Equipped Button [ImageButton] P(0.0513, 0.8725) S(0.8976, 0.1007) z15 art:action
  Stage Container [Frame] P(0.5, 0.463) S(0.3125, 0.5556) A(0.5, 0.5) z6 AR=1  px[660,200 600x600]
    Image [ImageLabel] S(1, 1)
  Skin Plate Container [Frame] P(0.5, 0.8039) S(0.2335, 0.0669) A(0.5, 1) z7 AR=6.2091 art=P(-0.0549, -0.2438) S(1.11, 1.6842)  px[736,796 448x72]
    Skin Title P(0.0629, 0.3878) S(0.0891, 0.2216) z2 "SKIN" #B9A9D9 max=26
    Skin Name P(0.1878, 0.2978) S(0.2843, 0.4017) z3 "DEFAULT" #FFFFFF max=48
    Skin Count P(0.8481, 0.3463) S(0.0964, 0.3047) z4 "1 / 4" #FFFFFF max=36
  Skin Container [Frame] P(0.5, 0.8833) S(0.1706, 0.0741) A(0.5, 1) z8 AR=4.0938  px[796,874 327x80]
    Image [ImageLabel] P(-0.0788, -0.23) S(1.1576, 1.6625)
  Exit Button [ImageButton] P(0.5, 0.9678) S(0.1617, 0.0744) A(0.5, 1) z9 AR=3.8607 art=P(-0.0838, -0.2264) S(1.1675, 1.6468)  px[805,965 310x80]
```

### Robux Shop (132 instances)

```
Robux Shop [ScreenGui]
  Title Container [Frame] P(0.0217, 0.037) S(0.144, 0.0731) AR=3.4987 art  px[42,40 276x79]
    Title Label P(0.1968, 0) S(0.5509, 0.7089) z2 "SHOP" #FFFFFF max=92
    Subtitle Label P(0.2836, 0.7722) S(0.7737, 0.2278) z3 "DEALS REFRESH DAILY" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Shop Container [Frame] P(0.5, 0.5094) S(0.9627, 0.7298) A(0.5, 0.5) z3 AR=2.345 art=P(-0.0133, -0.0223) S(1.0267, 1.0627)  px[36,156 1848x788]
    Category Tab Container [Frame] P(0.1607, 0.0315) S(0.6781, 0.0893) z2
      Category Tab 01 [Frame] S(0.1966, 1) z2 art=P(-0.1055, -0.2585) S(1.211, 1.7386)
        Button Label P(0.3174, 0.3295) S(0.5435, 0.3409) z2 "FEATURED" #FFFFFF max=40
        ⤷ ×5 siblings like "Category Tab 01":
          · Category Tab 02: P(0.2019, 0.017); S(0.1949, 0.9688); Button Label #B9A9D9 P(0.3447, 0.3226) "BUNDLES"
          · Category Tab 03: P(0.4029, 0.017); S(0.1949, 0.9688); Button Label #B9A9D9 P(0.2464, 0.3226) "GAMEPASSES"
          · Category Tab 04: P(0.604, 0.017); S(0.1949, 0.9688); Button Label #B9A9D9 P(0.3631, 0.3226) "CREDITS"
          · Category Tab 05: P(0.805, 0.017); S(0.1949, 0.9688); Button Label #B9A9D9 P(0.4368, 0.3226) "GEMS"
    Featured Header [Frame] P(0.0153, 0.1478) S(0.9695, 0.0516) z3 art
      Section Title P(0.0179, 0) S(0.0838, 0.7125) z2 "FEATURED" #FFFFFF max=48
      Section Info P(0.9308, 0.1351) S(0.0747, 0.4423) z3 "ENDS IN 2D 14H" Bold #FFC13B max=30
    Featured Card 01 [ImageButton] P(0.0116, 0.219) S(0.4856, 0.4704) z4 art=P(-0.0287, -0.0512) S(1.0574, 1.1462)
      Tag Label P(0.0543, 0.1022) S(0.1456, 0.0458) z2 "NEW WEAPON" #FFFFFF max=28
        ⤷ ×5 siblings like "Tag Label":
          · Tag Label: #0D0A1C; P(0.0543, 0.5715); "LEGENDARY"
          · Tag Label: #FFC13B; P(0.2058, 0.5715); "MELEE WEAPON"
          · Tag Label: #FF2E8B; P(0.0543, 0.6901); "+ SINGULARITY TITLE"
          · Tag Label: #FF2E8B; P(0.0543, 0.798); "+ 250,000 GEMS"
      Featured Title 01 P(0.0387, 0.198) S(0.2972, 0.1699) z3 "GRAVITY" #FFFFFF max=100
        ⤷ ×2 siblings like "Featured Title 01":
          · Featured Title 02: #FF2E8B; P(0.0387, 0.349); "HAMMER"
      Price Button [ImageButton] P(0.6657, 0.7287) S(0.2968, 0.2006) z9 art=P(-0.0976, -0.2446) S(1.1952, 1.6989)
      ⤷ ×2 siblings like "Featured Card 01":
        · Featured Card 02: P(0.5028, 0.219); Tag Label #0D0A1C "LIMITED BUNDLE"; Featured Title 01 "GUNSLINGER"; Featured Title 02 #FFC13B "BUNDLE"; Tag Label#2 #FFFFFF "EPIC"; Tag Label#3 P(0.1367, 0.5715) "3 ITEMS"; Tag Label#4 #FFC13B "+ OUTLAW CLASS"; Tag Label#5 #FFC13B "+ 100,000 GEMS"
    Gems Header [Frame] P(0.0153, 0.7137) S(0.9695, 0.0516) z6 art
      Section Title P(0.0179, 0) S(0.0446, 0.7125) z2 "GEMS" #FFFFFF max=48
      Section Info P(0.918, 0.1351) S(0.0886, 0.4423) z3 "BEST VALUE  +20%" Bold #FFC13B max=30
    Gem Pack Container [Frame] P(0.0116, 0.7798) S(0.9768, 0.1913) z7
      Gem Pack Card 01 [ImageButton] S(0.2456, 1) z2 art=P(-0.0582, -0.126) S(1.1161, 1.3594)
        Gem Amount P(0.2902, 0.2845) S(0.2046, 0.2454) z2 "1,000" #FFFFFF max=60
        Gem Label P(0.2902, 0.563) S(0.1145, 0.1127) z3 "GEMS" #9EBAD9 max=28
        Price Button [ImageButton] P(0.6302, 0.2798) S(0.3211, 0.4403) z4 art=P(-0.1826, -0.2741) S(1.3652, 1.7831)
        ⤷ ×4 siblings like "Gem Pack Card 01":
          · Gem Pack Card 02: P(0.2515, 0); Gem Amount "5,500"; Gem Label #33D980
          · Gem Pack Card 03: P(0.5029, 0); Gem Amount "12,000"; Gem Label #8B5CFF
          · Gem Pack Card 04: P(0.7544, 0); Gem Amount "30,000"; Gem Label #FFC13B
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z4
```

### Index (158 instances)

```
Index [ScreenGui]
  Title Container [Frame] P(0.0273, 0.037) S(0.1477, 0.0731) AR=3.5899 art  px[52,40 284x79]
    Title Label P(0.1537, 0) S(0.5979, 0.7089) z2 "INDEX" #FFFFFF max=92
    Subtitle Label P(0.2384, 0.7722) S(0.8226, 0.2278) z3 "DISCOVER EVERY ENEMY" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Category List Container [Frame] P(0.0186, 0.5695) S(0.2335, 0.7946) A(0, 0.5) z3 AR=0.5224 art:panel  px[36,186 448x858]
    Categories Header [Frame] P(0.0629, 0.0332) S(0.8744, 0.0474) z2 art
      Section Title P(0.0816, 0) S(0.4546, 0.7125) z2 "CATEGORIES" #FFFFFF max=48
      Section Info P(0.8393, 0.1351) S(0.1736, 0.4423) z3 "2 TYPES" Bold #FFC13B max=30
    Category Card 01 [ImageButton] P(0.0477, 0.1025) S(0.9045, 0.1352) z3 art=P(-0.0636, -0.1586) S(1.127, 1.4569)
      Category Name P(0.2779, 0.2586) S(0.4155, 0.2759) z2 "MONSTERS" #FFFFFF max=52
      Category Count P(0.2779, 0.5991) S(0.293, 0.1466) z3 "4 / 13  FOUND" Bold #33D980 max=28
      ⤷ ×2 siblings like "Category Card 01":
        · Category Card 02: P(0.0477, 0.2477); Category Name P(0.2779, 0.2561) "BOSSES"; Category Count #FF2E8B "1 / 4  FOUND"
    Completion Header [Frame] P(0.0629, 0.4247) S(0.8744, 0.0474) z5 art
      Section Title P(0.0816, 0) S(0.4766, 0.7125) z2 "COMPLETION" #FFC13B max=48
      Section Info P(0.8903, 0.1351) S(0.1185, 0.4423) z3 "5 / 67" Bold #FFFFFF max=30
    Reward Card [ImageButton] P(0.0477, 0.5344) S(0.9045, 0.199) z6 art=P(-0.0636, -0.1112) S(1.127, 1.3173)
      Reward Label P(0.0757, 0.1604) S(0.1864, 0.0937) z2 "REWARD" #FFC13B max=26
      Reward Name P(0.0757, 0.2892) S(0.7537, 0.1991) z3 "MONSTER HUNTER" #FFFFFF max=56
      Reward Desc P(0.0757, 0.5468) S(0.9162, 0.0995) z4 "Discover all 67 monsters to unlock this title." Bold #B9A9D9 max=28
      Reward Value P(0.1546, 0.7635) S(0.2184, 0.1288) z5 "+ 25,000" #FFC13B max=36
  Enemy Grid Container [Frame] P(0.5, 0.5232) S(0.4793, 0.702) A(0.5, 0.5) z4 AR=1.2138 art=P(-0.0267, -0.0232) S(1.0536, 1.0652)  px[500,186 920x758]
    Monsters Header [Frame] P(0.0306, 0.0376) S(0.9388, 0.0537) z2 art
      Section Title P(0.037, 0) S(0.18, 0.7125) z2 "MONSTERS" #FFFFFF max=48
      Section Info P(0.8229, 0.1351) S(0.1912, 0.4423) z3 "DISCOVERED  4 / 13" Bold #FFC13B max=30
    Enemy Card 01 [ImageButton] P(0.0233, 0.1142) S(0.2363, 0.2728) z3 art=P(-0.1186, -0.0919) S(1.2368, 1.2621)
      Enemy Label P(0.3641, 0.853) S(0.293, 0.0774) z2 "ZOMBIE" #FFFFFF max=26
      ⤷ ×12 siblings like "Enemy Card 01":
        · Enemy Card 02: P(0.2623, 0.1142); Enemy Label P(0.3411, 0.853) "VAMPIRE"
        · Enemy Card 03: P(0.5014, 0.1142); Enemy Label P(0.3205, 0.853) "SKELETON"
        · Enemy Card 04: P(0.7404, 0.1134); S(0.2363, 0.2743); Enemy Label P(0.3067, 0.851) "SKULLKING"
        · Enemy Card 05: P(0.0233, 0.3938); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 06: P(0.2623, 0.3938); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 07: P(0.5014, 0.3938); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 08: P(0.7404, 0.3938); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 09: P(0.0233, 0.6734); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 10: P(0.2623, 0.6734); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 11: P(0.5014, 0.6734); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
        · Enemy Card 12: P(0.7404, 0.6734); Enemy Label #B9A9D9 P(0.4423, 0.853) "???"
  Enemy Info Container [Frame] P(0.9813, 0.5695) S(0.2335, 0.7946) A(1, 0.5) z5 AR=0.5224 art:panel  px[1436,186 448x858]
    Tag Label P(0.0941, 0.4177) S(0.1084, 0.0198) z2 "ELITE" #FFFFFF max=28
      ⤷ ×2 siblings like "Tag Label":
        · Tag Label: #33D980; P(0.2904, 0.4177); "MONSTER"
    Enemy Name P(0.0629, 0.4591) S(0.6794, 0.0653) z4 "SKULLKING" #FFFFFF max=92
    Enemy Description P(0.0629, 0.5337) S(0.9444, 0.0734) z5 "Rules the monster hordes from the old cemetery and summons skeletons and vampires when its health drops low." Bold #B9A9D9 max=30
    Stat Container 01 [Frame] P(0.0629, 0.6455) S(0.4238, 0.0979) z6 art
      Stat Label P(0.0842, 0.1667) S(0.4149, 0.1786) z2 "DEFEATED" Bold #B9A9D9 max=24
      Stat Value P(0.0842, 0.4286) S(0.1648, 0.4048) z3 "12" #FFFFFF max=56
      ⤷ ×3 siblings like "Stat Container 01":
        · Stat Container 03: P(0.0629, 0.7574); Stat Label "HEALTH"; Stat Value #FF2E8B "4,500"
        · Stat Container 04: P(0.5135, 0.7574); Stat Label "THREAT"; Stat Value #FFC13B "HIGH"
    Stat Container 02 [Frame] P(0.5135, 0.6455) S(0.4238, 0.0979) z7 art
      Stat Label P(0.0842, 0.1667) S(0.3922, 0.1786) z2 "FOUND IN" Bold #B9A9D9 max=24
      Stat Value P(0.0842, 0.4286) S(0.7958, 0.3452) z3 "CEMETERY" #FFFFFF max=48
    Track Button [ImageButton] P(0.0513, 0.8725) S(0.8976, 0.1007) z10 art:action
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z6
```

### Classes (168 instances)

```
Classes [ScreenGui]
  Title Container [Frame] P(0.0251, 0.037) S(0.1406, 0.0731) AR=3.4165 art  px[48,40 270x79]
    Title Label P(0.1775, 0) S(0.8883, 0.7089) z2 "CLASSES" #FFFFFF max=92
    Subtitle Label P(0.2664, 0.7722) S(0.7843, 0.2278) z3 "PICK YOUR PLAYSTYLE" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Top Menu Container [Frame] P(0.4997, 0.0433) S(0.2632, 0.0689) A(0.5, 0) z3 AR=6.793  px[707,47 505x74]
    Top Menu Tab 01 [Frame] S(0.4954, 1) z2 art=P(-0.1038, -0.2446) S(1.2077, 1.6989)
      Button Label P(0.3442, 0.3185) S(0.4917, 0.3629) z2 "CLASSES" #FFFFFF max=44
      ⤷ ×2 siblings like "Top Menu Tab 01":
        · Top Menu Tab 02: P(0.5085, 0.0161); S(0.4913, 0.9704); Button Label #B9A9D9 P(0.1921, 0.3116) "EQUIPMENT"
  Class List Container [Frame] P(0.0186, 0.5695) S(0.2335, 0.7946) A(0, 0.5) z4 AR=0.5224 art:panel  px[36,186 448x858]
    All Classes Header [Frame] P(0.0629, 0.0332) S(0.8744, 0.0474) z2 art
      Section Title P(0.0816, 0) S(0.4739, 0.7125) z2 "ALL CLASSES" #FFFFFF max=48
      Section Info P(0.75, 0.1351) S(0.27, 0.4423) z3 "1 / 7 OWNED" Bold #FFC13B max=30
    Class Card 01 [ImageButton] P(0.0477, 0.0955) S(0.9045, 0.1165) z3 art=P(-0.0636, -0.184) S(1.127, 1.53)
      Rarity Label P(0.2434, 0.265) S(0.1838, 0.15) z2 "COMMON" #9999AD max=24
      Class Name P(0.2434, 0.51) S(0.3169, 0.26) z3 "SURVIVOR" #FFFFFF max=42
      Tag Label P(0.7539, 0.215) S(0.1784, 0.13) z4 "EQUIPPED" #0D0A1C max=22
    Class Card 02 [ImageButton] P(0.0477, 0.2104) S(0.9045, 0.1151) z4 art=P(-0.0636, -0.1923) S(1.127, 1.5486)
      Rarity Label P(0.2434, 0.2621) S(0.2424, 0.1518) z2 "UNCOMMON" #33D980 max=24
      Class Name P(0.2434, 0.5101) S(0.1998, 0.2632) z3 "MEDIC" #B9A9D9 max=42
      Price Label P(0.7588, 0.5304) S(0.1944, 0.2227) z4 "$15,000" #FFFFFF max=36
      ⤷ ×6 siblings like "Class Card 02":
        · Class Card 03: P(0.0477, 0.3246); Rarity Label #9EBAD9 "RARE"; Class Name "ENGINEER"; Price Label P(0.7465, 0.5304) "$30,000"
        · Class Card 04: P(0.0477, 0.4388); Rarity Label #9EBAD9 "RARE"; Class Name "JUGGERNAUT"; Price Label P(0.749, 0.5304) "$75,000"
        · Class Card 05: P(0.0477, 0.553); Rarity Label #FF2E8B "EPIC"; Class Name "BOMBER"; Price Label P(0.7292, 0.5304) "$120,000"
        · Class Card 06: P(0.0477, 0.6672); Rarity Label #FF2E8B "EPIC"; Class Name "PYROMANIAC"; Price Label P(0.7144, 0.5304) "$300,000"
        · Class Card 07: P(0.0477, 0.7814); Rarity Label #FFC13B "LEGENDARY"; Class Name "OUTLAW"; Price Label P(0.7144, 0.5304) "$500,000"
  Stage Container [Frame] P(0.5, 0.5035) S(0.2708, 0.6079) A(0.5, 0.5) z5 AR=0.7921 art  px[700,216 520x656]
    Class Name P(0.0865, 0) S(0.8931, 0.1417) z2 "SURVIVOR" #FFFFFF max=100
    Tag Label P(0.4115, 0.1592) S(0.1911, 0.0274) z3 "COMMON" #0D0A1C max=30
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z6
  Class Info Container [Frame] P(0.9813, 0.5695) S(0.2335, 0.7946) A(1, 0.5) z7 AR=0.5224 art:panel  px[1436,186 448x858]
    Abilities Header [Frame] P(0.0629, 0.0332) S(0.8744, 0.0474) z2 art
      Section Title P(0.0816, 0) S(0.3471, 0.7125) z2 "ABILITIES" #FFFFFF max=48
      Section Info P(0.8291, 0.1351) S(0.1846, 0.4423) z3 "3 SKILLS" Bold #FFC13B max=30
    Ability Card 01 [ImageButton] P(0.0477, 0.1002) S(0.3036, 0.1631) z3 art=P(-0.1896, -0.1314) S(1.3791, 1.3786)
      Ability Label P(0.2542, 0.775) S(0.5317, 0.1071) z2 "GRENADE" #FFFFFF max=24
      Tag Label P(0.2109, 0.1321) S(0.1825, 0.0929) z3 "$50" #33D980 max=22
      ⤷ ×3 siblings like "Ability Card 01":
        · Ability Card 02: P(0.3482, 0.1009); Ability Label P(0.302, 0.7774) "MEDKIT"; Tag Label P(0.2109, 0.129) "$40"
        · Ability Card 03: P(0.6487, 0.1009); Ability Label P(0.2322, 0.7774) "AIRSTRIKE"; Tag Label #0D0A1C P(0.2109, 0.129) "ULT"
    Ability Name P(0.0629, 0.2843) S(0.5107, 0.0571) z6 "GRENADE" #FFFFFF max=80
    Help Button [ImageButton] P(0.8481, 0.289) S(0.0892, 0.0466) z7 art
    Help Label P(0.8771, 0.2966) S(0.0337, 0.0315) z8 "?" #33D980 max=44
    Stat Container 01 [Frame] P(0.0629, 0.4032) S(0.8744, 0.0746) z9 art
      Stat Label P(0.0459, 0.3594) S(0.2094, 0.2813) z2 "DAMAGE" Bold #B9A9D9 max=30
      Stat Next P(0.8393, 0.25) S(0.124, 0.5) z3 "120" #33D980 max=52
      Stat Arrow P(0.7883, 0.3125) S(0.0331, 0.375) z4 "→" #33D980 max=40
      Stat Value P(0.6658, 0.25) S(0.1102, 0.5) z5 "110" #FFFFFF max=52
      ⤷ ×2 siblings like "Stat Container 01":
        · Stat Container 02: P(0.0629, 0.4917); Stat Label "RADIUS"; Stat Next P(0.8801, 0.25) "10"; Stat Arrow P(0.8291, 0.3125); Stat Value P(0.7628, 0.25) "8"
    Cost Value P(0.4878, 0.6024) S(0.118, 0.0396) z11 "150" #FFC13B max=56
    Upgrade Button [ImageButton] P(0.0513, 0.6581) S(0.8976, 0.1007) z12 art:action
    Equip Button [ImageButton] P(0.0513, 0.8725) S(0.8976, 0.1007) z13 art:action
```

### Equipment (157 instances)

```
Equipment [ScreenGui]
  Title Container [Frame] P(0.0223, 0.037) S(0.1829, 0.0731) AR=4.4443 art  px[43,40 351x79]
    Title Label P(0.1512, 0) S(0.9167, 0.7089) z2 "EQUIPMENT" #FFFFFF max=92
    Subtitle Label P(0.2196, 0.7722) S(0.6921, 0.2278) z3 "GEAR UP FOR THE HORDE" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Top Menu Container [Frame] ≈ Classes › Top Menu Container  px[708,47 505x74], differs: Top Menu Tab 01 P(0, 0.0161) S(0.4913, 0.9704); Top Menu Tab 01.Button Label #B9A9D9 P(0.2706, 0.3116); Top Menu Tab 02 P(0.5046, 0) S(0.4954, 1); Top Menu Tab 02.Button Label #FFFFFF P(0.2664, 0.3185)
  Item Grid Container [Frame] P(0.0186, 0.5695) S(0.2335, 0.7946) A(0, 0.5) z4 AR=0.5224 art:panel  px[36,186 448x858]
    Sub Tab Container [Frame] P(0.0513, 0.0266) S(0.8954, 0.068) z2
      Sub Tab 01 [Frame] S(0.2551, 1) z2 art=P(-0.2539, -0.3116) S(1.5078, 1.8904)
        Button Label P(0.3389, 0.3459) S(0.348, 0.3082) z2 "ALL" #FFFFFF max=30
        ⤷ ×4 siblings like "Sub Tab 01":
          · Sub Tab 02: P(0.2516, 0.0205); S(0.2499, 0.9623); Button Label #B9A9D9 P(0.2512, 0.3381) "HEAD"
          · Sub Tab 03: P(0.5007, 0.0205); S(0.2499, 0.9623); Button Label #B9A9D9 P(0.2014, 0.3381) "TORSO"
          · Sub Tab 04: P(0.7499, 0.0205); S(0.2499, 0.9623); Button Label #B9A9D9 P(0.2812, 0.3381) "LEGS"
    Items Header [Frame] P(0.0629, 0.1171) S(0.8744, 0.0474) z3 art
      Section Title P(0.0816, 0) S(0.2177, 0.7125) z2 "ITEMS" #FFFFFF max=48
      Section Info P(0.7474, 0.1351) S(0.2728, 0.4423) z3 "1 / 9 OWNED" Bold #FFC13B max=30
    Item Card 01 [ImageButton] P(0.0477, 0.1841) S(0.2978, 0.2191) z4 art=P(-0.1933, -0.0979) S(1.3858, 1.2819)
      Item Label P(0.0914, 0.8431) S(0.8818, 0.0691) z2 "STANDARD ISSUE" #FFFFFF max=22
      ⤷ ×9 siblings like "Item Card 01":
        · Item Card 02: P(0.3511, 0.1848); Item Label #B9A9D9 P(0.2674, 0.8453) "HOTHEAD"
        · Item Card 03: P(0.6545, 0.1848); Item Label #B9A9D9 P(0.2562, 0.8453) "TIKI SKIRT"
        · Item Card 04: P(0.0477, 0.4085); Item Label #B9A9D9 P(0.215, 0.8453) "COVE BLING"
        · Item Card 05: P(0.3511, 0.4085); Item Label #B9A9D9 P(0.1363, 0.8453) "MUTAGEN VEST"
        · Item Card 06: P(0.6545, 0.4085); Item Label #B9A9D9 P(0.1476, 0.8453) "BARON'S CAPE"
        · Item Card 07: P(0.0477, 0.6323); Item Label #B9A9D9 P(0.1438, 0.8453) "NIGHT GUARDS"
        · Item Card 08: P(0.3511, 0.6323); Item Label #B9A9D9 P(0.1064, 0.8453) "GOOD OLD DAYS"
        · Item Card 09: P(0.6545, 0.6323); Item Label #B9A9D9 P(0.1476, 0.8453) "GRAVE WRAPS"
  Stage Container [Frame] P(0.5, 0.4259) S(0.2604, 0.4815) A(0.5, 0.5) z5 AR=0.9615  px[710,200 500x520]
    Image [ImageLabel] S(1, 1)
  Wearing Container [Frame] P(0.5, 0.8846) S(0.2664, 0.2018) A(0.5, 1) z6 AR=2.3474  px[704,738 511x218]
    Wearing Title P(0.3631, 0) S(0.2956, 0.1331) z2 "WEARING" #FFFFFF max=48
    Wearing Slot 01 [Frame] P(0, 0.1703) S(0.3196, 0.8297) z3 art=P(-0.1578, -0.1051) S(1.315, 1.2998)
      Slot Label P(0.3346, 0.1073) S(0.3567, 0.1106) z2 "HEAD" #FFFFFF max=32
      Slot Item Label P(0.1664, 0.8236) S(0.72, 0.0719) z3 "STANDARD ISSUE" #FFFFFF max=22
      ⤷ ×3 siblings like "Wearing Slot 01":
        · Wearing Slot 02: P(0.3402, 0.1703); Slot Label #B9A9D9 P(0.3009, 0.1073) "TORSO"; Slot Item Label #B9A9D9 P(0.3713, 0.8236) "EMPTY"
        · Wearing Slot 03: P(0.6804, 0.1703); Slot Label #B9A9D9 P(0.3529, 0.1073) "LEGS"; Slot Item Label #B9A9D9 P(0.3713, 0.8236) "EMPTY"
  Item Info Container [Frame] P(0.9813, 0.5695) S(0.2335, 0.7946) A(1, 0.5) z7 AR=0.5224 art:panel  px[1436,186 448x858]
    Head Header [Frame] P(0.0629, 0.0332) S(0.8744, 0.0474) z2 art
      Section Title P(0.0816, 0) S(0.2066, 0.7125) z2 "HEAD" #FFFFFF max=48
      Section Info P(0.8112, 0.1351) S(0.2039, 0.4423) z3 "SLOT 1 / 3" Bold #FFC13B max=30
    Preview Card [ImageButton] P(0.0477, 0.1009) S(0.9045, 0.2922) z3 art=P(-0.0636, -0.0758) S(1.127, 1.2161)
      Tag Label P(0.0806, 0.8389) S(0.2051, 0.0638) z2 "COMMON" #0D0A1C max=26
    Item Name P(0.0629, 0.4125) S(0.7781, 0.0478) z4 "STANDARD ISSUE" #FFFFFF max=68
    Help Button [ImageButton] P(0.8481, 0.4148) S(0.0892, 0.0466) z5 art
    Help Label P(0.8771, 0.4224) S(0.0337, 0.0315) z6 "?" #33D980 max=44
    Stat Container 01 [Frame] P(0.0629, 0.4824) S(0.8744, 0.0746) z7 art
      Stat Value P(0.0459, 0.25) S(0.124, 0.5) z2 "+10" #33D980 max=52
      Stat Label P(0.2092, 0.3281) S(0.2204, 0.3438) z3 "MAX HP" Bold #FFFFFF max=36
    Item Description P(0.0629, 0.5803) S(0.9444, 0.0489) z8 "Standard-issue army helmet. Not pretty, but it keeps your head on your shoulders." Bold #B9A9D9 max=30
    Show Toggle [Frame] P(0.0629, 0.7691) S(0.8744, 0.0839) z9 art
      Toggle Label P(0.0459, 0.3611) S(0.5923, 0.2778) z2 "SHOW ON CHARACTER" #FFFFFF max=32
    Equip Button [ImageButton] P(0.0513, 0.8725) S(0.8976, 0.1007) z10 art:action
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z8
```

### Settings (85 instances)

```
Settings [ScreenGui]
  Dim Overlay UI [Frame] S(1, 1) bg=#000000 bgT=0.7  px[0,0 1920x1080]
  Settings Container [Frame] P(0.5, 0.5001) S(0.546, 0.8594) A(0.5, 0.5) z2 AR=1.1294 art=P(-0.0235, -0.019) S(1.047, 1.0532)  px[436,76 1048x928]
    Header Container [Frame] P(0.0345, 0.0215) S(0.9387, 0.0875) z2 art
      Title Label P(0.0508, 0.1232) S(0.2074, 0.5419) z2 "SETTINGS" #FFFFFF max=72
      Close Button [ImageButton] P(0.935, 0) S(0.065, 0.7882) z3 art:close
    Audio Header [Frame] P(0.0422, 0.1325) S(0.9158, 0.0412) z3 art
      Section Title P(0.0333, 0) S(0.081, 0.6283) z2 "AUDIO" #FFFFFF max=40
    Music Setting [Frame] P(0.0357, 0.1838) S(0.9286, 0.0892) z4 art:row
      Setting Label P(0.0315, 0.337) S(0.0854, 0.3261) z2 "MUSIC" #FFFFFF max=44
      Music Slider [Frame] P(0.5246, 0.2585) S(0.3657, 0.4831) z3 art
        Slider Value P(0.8961, 0.2) S(0.1122, 0.6) z2 "100" #FFFFFF max=40
      Music Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z4 art:round
    Sound Effects Setting [Frame] P(0.0357, 0.2721) S(0.9286, 0.0892) z5 art:row
      Setting Label P(0.0315, 0.337) S(0.2174, 0.3261) z2 "SOUND EFFECTS" #FFFFFF max=44
      Sound Effects Slider [Frame] P(0.5246, 0.2585) S(0.3657, 0.4831) z3 art
        Slider Value P(0.9298, 0.2) S(0.0758, 0.6) z2 "75" #FFFFFF max=40
      Sound Effects Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z4 art:round
    Menu Sounds Setting [Frame] P(0.0357, 0.3605) S(0.9286, 0.0892) z6 art:row
      Setting Label P(0.0315, 0.337) S(0.1975, 0.3261) z2 "MENU SOUNDS" #FFFFFF max=44
      Menu Sounds Slider [Frame] P(0.5112, 0.2585) S(0.379, 0.4831) z3 art
        Slider Value P(0.9621, 0.2) S(0.041, 0.6) z2 "0" #FFFFFF max=40
      Menu Sounds Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z4 art:round
    Camera Header [Frame] P(0.0422, 0.4665) S(0.9158, 0.0412) z7 art
      Section Title P(0.0333, 0) S(0.1069, 0.6283) z2 "CAMERA" #FFFFFF max=40
    Reduce Camera Shake Setting [Frame] P(0.0357, 0.5178) S(0.9286, 0.0892) z8 art:row
      Setting Label P(0.0315, 0.2162) S(0.3284, 0.3261) z2 "REDUCE CAMERA SHAKE" #FFFFFF max=44
      Setting Description P(0.0315, 0.5966) S(0.2774, 0.1932) z3 "No camera shake; weapon kick stays" Bold #B9A9D9 max=26
      Reduce Camera Shake Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z4 art:round
    Drag Fire To Aim Setting [Frame] P(0.0357, 0.6061) S(0.9286, 0.0892) z9 art:row
      Setting Label P(0.0315, 0.2162) S(0.2463, 0.3261) z2 "DRAG FIRE TO AIM" #FFFFFF max=44
      Setting Description P(0.0315, 0.5966) S(0.2663, 0.1932) z3 "Drag the fire button to look around" Bold #B9A9D9 max=26
      Drag Fire To Aim Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z4 art:round
    Profile Header [Frame] P(0.0422, 0.7121) S(0.9158, 0.0412) z10 art
      Section Title P(0.0333, 0) S(0.1046, 0.6283) z2 "PROFILE" #FFFFFF max=40
    Display Name Setting [Frame] P(0.0357, 0.7634) S(0.9286, 0.0892) z11 art:row
      Setting Label P(0.0315, 0.2162) S(0.2008, 0.3261) z2 "DISPLAY NAME" #FFFFFF max=44
      Setting Description P(0.0315, 0.5966) S(0.1853, 0.1932) z3 "Shown on your head tag" Bold #B9A9D9 max=26
      Display Name Input [Frame] P(0.541, 0.2101) S(0.3493, 0.5797) z4 art
        Input Value P(0.0471, 0.2708) S(0.3653, 0.4583) z2 "RenKaMens" #FFFFFF max=36
      Display Name Reset Button [ImageButton] P(0.9191, 0.2101) S(0.0493, 0.5797) z5 art:round
    Footer Hint P(0.0422, 0.9174) S(0.273, 0.0183) z12 "CHANGES SAVE AUTOMATICALLY" Bold #B9A9D9 max=28
    Reset All Button [ImageButton] P(0.6668, 0.8864) S(0.2961, 0.0802) z13 art=P(-0.0838, -0.2446) S(1.1675, 1.6989)
```

### Settings - Reset Confirm (97 instances)

```
Settings - Reset Confirm [ScreenGui]
  Dim Overlay UI [Frame] = identical to Settings › Dim Overlay UI (1 instances)  px[0,0 1920x1080]
  Settings Container [Frame] = identical to Settings › Settings Container (83 instances)  px[436,76 1048x928]
  Dim Overlay UI [Frame] S(1, 1) z3 bg=#000000 bgT=0.4  px[0,0 1920x1080]
  Confirm Modal Container [Frame] P(0.5, 0.5001) S(0.3377, 0.3965) A(0.5, 0.5) z4 AR=1.514 art=P(-0.0379, -0.0411) S(1.076, 1.1154)  px[636,326 648x428]
    Confirm Title P(0.1885, 0.3585) S(0.673, 0.0957) z2 "RESET ALL SETTINGS?" #FFFFFF max=68
    Confirm Description P(0.0836, 0.4811) S(0.8329, 0.1028) z3 "Audio, camera and profile settings will go back to their default values. This can't be undone." Bold #B9A9D9 align=Center max=32
    Cancel Button [ImageButton] P(0.0617, 0.7473) S(0.4262, 0.1873) z4 art=P(-0.089, -0.2195) S(1.1784, 1.616)
    Confirm Reset Button [ImageButton] P(0.5106, 0.7445) S(0.4294, 0.1924) z5 art=P(-0.0934, -0.2209) S(1.1868, 1.6311)
```

### Quests - Daily (113 instances)

```
Quests - Daily [ScreenGui]
  Title Container [Frame] P(0.0223, 0.037) S(0.1902, 0.0731) AR=4.6215 art  px[43,40 365x79]
    Title Label P(0.1454, 0) S(0.5827, 0.7089) z2 "QUESTS" #FFFFFF max=92
    Subtitle Label P(0.2112, 0.7722) S(0.8519, 0.2278) z3 "COMPLETE TASKS FOR REWARDS" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z3
  Quest Container [Frame] P(0.5, 0.514) S(0.6918, 0.7206) A(0.5, 0.5) z4 AR=1.7069 art=P(-0.0185, -0.0226) S(1.0371, 1.0635)  px[296,166 1328x778]
    Category Tab Container [Frame] P(0.0203, 0.0293) S(0.379, 0.0905) z2
      Category Tab 01 [Frame] S(0.4974, 1) z2 art=P(-0.1038, -0.2585) S(1.2077, 1.7386)
        Button Label P(0.4181, 0.3082) S(0.3321, 0.3835) z2 "DAILY" #FFFFFF max=44
        ⤷ ×2 siblings like "Category Tab 01":
          · Category Tab 02: P(0.5066, 0.017); S(0.4932, 0.9688); Button Label #B9A9D9 P(0.3572, 0.3006) "WEEKLY"
    Reset Timer P(0.8252, 0.0604) S(0.1626, 0.0283) z3 "RESETS IN 13:24:58" #FFC13B max=36
    Quest Card 01 [ImageButton] P(0.0191, 0.1653) S(0.9617, 0.1372) z4 art=P(-0.0202, -0.1779) S(1.0404, 1.5075)
      Quest Name P(0.0882, 0.2051) S(0.1632, 0.2528) z2 "ZOMBIE SLAYER" #FFFFFF max=44
      Quest Description P(0.0882, 0.4953) S(0.0938, 0.1592) z3 "Kill 50 zombies" Bold #B9A9D9 max=28
      Progress Count P(0.5317, 0.6404) S(0.0465, 0.1685) z4 "50 / 50" #FFFFFF max=30
      Reward Container [Frame] P(0.7255, 0.3876) S(0.0712, 0.2247) z5 art
        Reward Value P(0.3736, 0) S(0.6765, 1) z2 "+ 250" #FFC13B max=40
      Claim Button [ImageButton] P(0.8419, 0.1891) S(0.1428, 0.6217) z6 art=P(-0.1425, -0.2741) S(1.2851, 1.7831)
      ⤷ ×5 siblings like "Quest Card 01":
        · Quest Card 02: P(0.0191, 0.304); Quest Name "SHARPSHOOTER"; Quest Description "Land 25 headshots"; Progress Count "25 / 25"; Reward Container S(0.0728, 0.2247); Reward Container.Reward Value P(0.3656, 0) "+ 300"
        · Quest Card 03: P(0.0191, 0.4428); Quest Name "SURVIVOR"; Quest Description "Clear wave 10"; Progress Count P(0.5364, 0.6404) "6 / 10"; Reward Container S(0.0728, 0.2247); Reward Container.Reward Value P(0.3656, 0) "+ 500"; Claim Button P(0.8427, 0.2004) S(0.1411, 0.6011)
        · Quest Card 04: P(0.0191, 0.5816); Quest Name "MONSTER MASHER"; Quest Description "Defeat 15 vampires or skeletons"; Progress Count P(0.5368, 0.6404) "9 / 15"; Reward Container S(0.0744, 0.2247); Reward Container.Reward Value P(0.3579, 0) "+ 400"; Claim Button P(0.8427, 0.2004) S(0.1411, 0.6011)
        · Quest Card 05: P(0.0191, 0.7204); Quest Name "TEAM PLAYER"; Quest Description "Revive 3 squad mates"; Progress Count P(0.5395, 0.6404) "3 / 3"; Reward Container S(0.0681, 0.2247); Reward Container.Reward Value P(0.3908, 0) "+ 150"; Claim Button P(0.8427, 0.2004) S(0.1411, 0.6011)
    Claim All Button [ImageButton] P(0.0203, 0.8671) S(0.9594, 0.1033) z9 art=P(-0.0204, -0.2264) S(1.0408, 1.6468)
```

### Quests - Weekly (113 instances)

```
Quests - Weekly [ScreenGui]
  Title Container [Frame] = identical to Quests - Daily › Title Container (7 instances)  px[43,40 365x79]
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z3
  Quest Container [Frame] ≈ Quests - Daily › Quest Container  px[296,166 1328x778], differs: Category Tab Container.Category Tab 01 P(0, 0.017) S(0.4932, 0.9688); Category Tab Container.Category Tab 01.Button Label #B9A9D9 P(0.4176, 0.3006); Category Tab Container.Category Tab 02 P(0.5026, 0) S(0.4974, 1); Category Tab Container.Category Tab 02.Button Label #FFFFFF P(0.3582, 0.3082); Reset Timer P(0.835, 0.0604) "RESETS IN 4D 13H"; Quest Card 01.Quest Name "BOSS HUNTER"; Quest Card 01.Quest Description "Defeat the Cove King 3 times"; Quest Card 01.Progress Count P(0.5407, 0.6404) "1 / 3"; Quest Card 01.Reward Container S(0.0846, 0.2247); Quest Card 01.Reward Container.Reward Value #59BFFF P(0.3062, 0) "+ 1,000"; Quest Card 01.Claim Button P(0.8427, 0.2004) S(0.1411, 0.6011); Quest Card 02.Quest Name "GRENADIER"; Quest Card 02.Quest Description "Get 100 grenade kills"; Quest Card 02.Progress Count P(0.5258, 0.6404) "100 / 100"; Quest Card 02.Reward Container S(0.0713, 0.2247); Quest Card 02.Reward Container.Reward Value #59BFFF P(0.3633, 0) "+ 750"; Quest Card 03.Quest Name "MARATHON"; Quest Card 03.Quest Description "Play 20 matches"; Quest Card 03.Progress Count P(0.5324, 0.6404) "14 / 20"; Quest Card 03.Reward Container.Reward Value #59BFFF P(0.3555, 0) "+ 600"; Quest Card 04.Quest Name "COLLECTOR"; Quest Card 04.Quest Description "Discover 10 new monsters"; Quest Card 04.Progress Count "4 / 10"; Quest Card 04.Reward Container.Reward Value #59BFFF P(0.3555, 0) "+ 800"; Quest Card 05.Quest Name "BIG SPENDER"; Quest Card 05.Quest Description "Spend 50,000 coins"; Quest Card 05.Progress Count P(0.5039, 0.6404) "50,000 / 50,000"; Quest Card 05.Reward Container S(0.0721, 0.2247); Quest Card 05.Reward Container.Reward Value #59BFFF P(0.3594, 0) "+ 500"
```

### Daily Rewards (116 instances)

```
Daily Rewards [ScreenGui]
  Dim Overlay UI [Frame] = identical to Settings › Dim Overlay UI (1 instances)  px[0,0 1920x1080]
  Daily Rewards Container [Frame] P(0.5, 0.5001) S(0.6918, 0.8224) A(0.5, 0.5) z2 AR=1.4955 art=P(-0.0185, -0.0198) S(1.0371, 1.0556)  px[296,96 1328x888]
    Header Container [Frame] P(0.0273, 0.0225) S(0.9516, 0.0914) z2 art
      Title Label P(0.0396, 0.1232) S(0.2811, 0.5419) z2 "DAILY REWARDS" #FFFFFF max=72
      Header Info P(0.8362, 0.2833) S(0.1051, 0.2217) z3 "DAY 2 STREAK" Bold #FFC13B max=30
      Close Button [ImageButton] P(0.9494, 0) S(0.0506, 0.7882) z4 art:close
    Week Navigation Container [Frame] P(0.1613, 0.1293) S(0.6776, 0.0748) z3
      Previous Week Button [ImageButton] P(0, 0.0783) S(0.0622, 0.8434) z2 art:arrow
      Week Tab 01 [Frame] P(0.0742, 0) S(0.2116, 1) z3 art=P(-0.1366, -0.2741) S(1.2731, 1.7831)
        Button Label P(0.2952, 0.3343) S(0.4424, 0.3313) z2 "WEEK 1" #FFFFFF max=36
        ⤷ ×4 siblings like "Week Tab 01":
          · Week Tab 02: P(0.2887, 0.0181); S(0.2092, 0.9669); Button Label #B9A9D9 P(0.2825, 0.3271) "WEEK 2"
          · Week Tab 03: P(0.502, 0.0181); S(0.2092, 0.9669); Button Label #B9A9D9 P(0.3569, 0.3271) "WEEK 3"
          · Week Tab 04: P(0.7153, 0.0181); S(0.2092, 0.9669); Button Label #B9A9D9 P(0.3516, 0.3271) "WEEK 4"
      Next Week Button [ImageButton] P(0.9378, 0.0783) S(0.0622, 0.8434) z7 art:arrow
    Day Card 01 [ImageButton] P(0.0349, 0.2236) S(0.2029, 0.2936) z4 art=P(-0.0957, -0.0729) S(1.1911, 1.2078)
      Day Label P(0.3792, 0.0744) S(0.2605, 0.092) z2 "DAY 1" #FFFFFF max=40
      Reward Value P(0.3792, 0.6208) S(0.2605, 0.1495) z3 "500" #FFFFFF max=64 TextTransparency=0.7
      Currency Tag UI [Frame] P(0.3755, 0.8029) S(0.2486, 0.0997) z4 art
        Tag Label P(0.209, 0.2115) S(0.6287, 0.5769) z2 "GEMS" #59BFFF max=24
      Claimed Tag UI [Frame] P(0.2122, 0.3597) S(0.5922, 0.2496) z5 art
        Tag Label P(0.0959, 0.172) S(0.9074, 0.6467) z2 "✓ CLAIMED" #0D0A1C max=40 Rotation=-8
    Day Card 02 [ImageButton] P(0.2412, 0.2229) S(0.2029, 0.295) z5 art=P(-0.0957, -0.0702) S(1.1911, 1.2023)
      Day Label P(0.3718, 0.0763) S(0.2765, 0.0916) z2 "DAY 2" #FFFFFF max=40
      Reward Value P(0.3328, 0.6202) S(0.3607, 0.1489) z3 "1,000" #FFFFFF max=64
      Claim Tag UI [Frame] P(0.2753, 0.7939) S(0.449, 0.1145) z4 art
        Tag Label P(0.1157, 0.2333) S(0.8301, 0.5333) z2 "CLAIM NOW" #0D0A1C max=26
    Day Card 03 [ImageButton] P(0.4475, 0.2236) S(0.2029, 0.2936) z6 art=P(-0.0957, -0.0729) S(1.1911, 1.2078)
      Day Label P(0.3718, 0.0744) S(0.2765, 0.092) z2 "DAY 3" #FFFFFF max=40
      Reward Value P(0.3254, 0.6208) S(0.3767, 0.1495) z3 "2,500" #FFFFFF max=64
      Currency Tag UI [Frame] P(0.3755, 0.8029) S(0.2486, 0.0997) z4 art
        Tag Label P(0.209, 0.2115) S(0.6287, 0.5769) z2 "GEMS" #59BFFF max=24
      ⤷ ×4 siblings like "Day Card 03":
        · Day Card 04: P(0.0349, 0.5253); Day Label P(0.3681, 0.0744) "DAY 4"; Reward Value P(0.3217, 0.6208) "5,000"
        · Day Card 05: P(0.2412, 0.5253); Day Label "DAY 5"; Reward Value P(0.2939, 0.6208) "10,000"
        · Day Card 06: P(0.4475, 0.5253); Day Label P(0.3699, 0.0744) "DAY 6"; Reward Value P(0.2976, 0.6208) "15,000"
    Day Card 07 [ImageButton] P(0.6538, 0.2236) S(0.3113, 0.5954) z10 art=P(-0.0624, -0.0359) S(1.1245, 1.1025)
      Day Label P(0.3898, 0.0367) S(0.2377, 0.0605) z2 "DAY 7" #FFFFFF max=52
      Permanent Tag UI [Frame] P(0.281, 0.1615) S(0.4295, 0.1061) z3 art
        Tag Label P(0.0828, 0.1961) S(0.9018, 0.6096) z2 "PERMANENT" #FFFFFF max=40 Rotation=4
      Reward Name P(0.3028, 0.7288) S(0.4257, 0.1664) z4 "RPG" #FFFFFF max=100
      Rarity Tag UI [Frame] P(0.2472, 0.8952) S(0.5054, 0.0605) z5 art
        Tag Label P(0.067, 0.2344) S(0.9353, 0.5313) z2 "LEGENDARY WEAPON" #0D0A1C max=28
    Next Reward Timer [Frame] P(0.3011, 0.8467) S(0.3977, 0.0813) z11 art=P(-0.0466, -0.2438) S(1.0933, 1.6842)
      Button Label P(0.2323, 0.3324) S(0.648, 0.3324) z2 "NEXT REWARD IN  13:24:58" #B9A9D9 max=40
```

### Daily Spins (69 instances)

```
Daily Spins [ScreenGui]
  Dim Overlay UI [Frame] = identical to Settings › Dim Overlay UI (1 instances)  px[0,0 1920x1080]
  Daily Spins Container [Frame] P(0.5, 0.4908) S(0.6814, 0.5261) A(0.5, 0.5) z2 AR=2.3025 art=P(-0.0188, -0.031) S(1.0377, 1.0869)  px[306,246 1308x568]
    Top Menu Container [Frame] P(0.0306, 0.0542) S(0.2915, 0.1169) z2
      Top Menu Tab 01 [Frame] P(0, 0.0181) S(0.4937, 0.9669) z2 art=P(-0.1306, -0.2741) S(1.2618, 1.7695)
        Button Label P(0.3144, 0.3115) S(0.4015, 0.3738) z2 "DAILY" #B9A9D9 max=40
        ⤷ ×2 siblings like "Top Menu Tab 01":
          · Top Menu Tab 02: P(0.5008, 0); S(0.4992, 1); Button Label #FFFFFF P(0.4449, 0.3193) "SPIN"
    Header Info P(0.7301, 0.095) S(0.1923, 0.0352) z3 "2 FREE SPINS EVERY DAY" Bold #FFC13B max=32
    Close Button [ImageButton] P(0.9234, 0.0563) S(0.0489, 0.1126) z4 art:close
    Reel Container [Frame] P(0.0569, 0.3097) S(0.8863, 0.3097) z5
      Reward Card 01 [ImageButton] P(0, 0.0034) S(0.141, 0.9932) z2 art=P(-0.1578, -0.1087) S(1.315, 1.3101)
        Reward Value P(0.3651, 0.4457) S(0.2906, 0.2231) z2 "X2" #8B5CFF max=64
        Reward Label P(0.2214, 0.6859) S(0.6011, 0.0858) z3 "COINS 15 MIN" #FFFFFF max=24
        ⤷ ×7 siblings like "Reward Card 01":
          · Reward Card 02: P(0.1432, 0.0034); Reward Value #FFC13B P(0.2979, 0.4457) "600"; Reward Label P(0.3682, 0.6859) "COINS"
          · Reward Card 03: P(0.2863, 0.0034); Reward Value #FFC13B P(0.2245, 0.4457) "1,000"; Reward Label P(0.3682, 0.6859) "COINS"
          · Reward Card 04: P(0.4295, 0); S(0.141, 1); Reward Value #59BFFF P(0.3896, 0.446) "10"; Reward Label P(0.3284, 0.6847) "TOKENS"
          · Reward Card 05: P(0.5727, 0.0034); Reward Value #FFC13B P(0.2306, 0.4457) "1,500"; Reward Label P(0.3682, 0.6859) "COINS"
          · Reward Card 06: P(0.7158, 0.0034); Reward Value #FFC13B P(0.3101, 0.4457) "250"; Reward Label P(0.3682, 0.6859) "COINS"
          · Reward Card 07: P(0.859, 0.0034); Reward Value #59BFFF P(0.4385, 0.4457) "5"; Reward Label P(0.3284, 0.6859) "TOKENS"
    Spins Left Label P(0.3938, 0.6917) S(0.2295, 0.0387) z6 "2 FREE SPINS LEFT TODAY" #B9A9D9 max=36
    Spin Button [ImageButton] P(0.3508, 0.7582) S(0.2984, 0.1591) z7 art=P(-0.0666, -0.2013) S(1.1332, 1.5752)
    Next Spin Label P(0.0598, 0.8201) S(0.1923, 0.0352) z8 "NEXT FREE SPIN  13:24:58" #B9A9D9 max=32
    Token Balance P(0.8646, 0.814) S(0.1098, 0.0475) z9 "70 TOKENS" #59BFFF max=44
```

### Player Head Tag (64 instances)

```
Player Head Tag [ScreenGui]
  Player Head Tag [Frame] P(0.0811, 0.2741) S(0.2335, 0.165) AR=2.5157 art=P(-0.0549, -0.0988) S(1.11, 1.2772)  px[156,296 448x178]
    Username Label P(0.3038, 0.1655) S(0.4963, 0.2076) z2 "RENKAMENS" #FFFFFF max=60
    Class Tag UI [Frame] P(0.3038, 0.4265) S(0.2476, 0.1571) z3 art
      Tag Label P(0.1261, 0.2143) S(0.8076, 0.5714) z2 "SURVIVOR" #0D0A1C max=26
    Rank Container [Frame] P(0.0495, 0.7183) S(0.2855, 0.1908) z4 art
      Rank Value P(0.3281, 0.1765) S(0.3544, 0.6471) z2 "LV 9" #FFC13B max=36
    Victories Container [Frame] P(0.3529, 0.7183) S(0.2855, 0.1908) z5 art
      Victories Value P(0.3281, 0.1765) S(0.1603, 0.6471) z2 "21" #FFC13B max=36
    Deaths Container [Frame] P(0.6563, 0.7183) S(0.2855, 0.1908) z6 art
      Deaths Value P(0.3281, 0.1765) S(0.1013, 0.6471) z2 "7" #FFFFFF max=36
  Player Head Tag [Frame] P(0.5, 0.2741) S(0.2335, 0.165) A(0.5, 0) z2 AR=2.5157 art=P(-0.0549, -0.0988) S(1.11, 1.2772)  px[736,296 448x178]
    Username Label P(0.3038, 0.1655) S(0.489, 0.2076) z2 "TURBOTACO" #FFFFFF max=60
    Class Tag UI [Frame] P(0.3038, 0.4265) S(0.1785, 0.1571) z3 art
      Tag Label P(0.175, 0.2143) S(0.702, 0.5714) z2 "MEDIC" #0D0A1C max=26
    Rank Container [Frame] P(0.0495, 0.7183) S(0.2855, 0.1908) z4 art
      Rank Value P(0.3281, 0.1765) S(0.4556, 0.6471) z2 "LV 24" #FFC13B max=36
    Victories Container [Frame] P(0.3529, 0.7183) S(0.2855, 0.1908) z5 art
      Victories Value P(0.3281, 0.1765) S(0.2109, 0.6471) z2 "88" #FFC13B max=36
    Deaths Container [Frame] P(0.6563, 0.7183) S(0.2855, 0.1908) z6 art
      Deaths Value P(0.3281, 0.1765) S(0.1603, 0.6471) z2 "31" #FFFFFF max=36
  Player Head Tag [Frame] P(0.9188, 0.2741) S(0.2335, 0.165) A(1, 0) z3 AR=2.5157 art=P(-0.0549, -0.0988) S(1.11, 1.2772)  px[1316,296 448x178]
    Username Label P(0.3038, 0.1655) S(0.4794, 0.2076) z2 "NITRONANA" #FFFFFF max=60
    Class Tag UI [Frame] P(0.3038, 0.4265) S(0.2186, 0.1571) z3 art
      Tag Label P(0.1429, 0.2143) S(0.7714, 0.5714) z2 "OUTLAW" #0D0A1C max=26
    Rank Container [Frame] P(0.0495, 0.7183) S(0.2855, 0.1908) z4 art
      Rank Value P(0.3281, 0.1765) S(0.4472, 0.6471) z2 "LV 57" #FFC13B max=36
    Victories Container [Frame] P(0.3529, 0.7183) S(0.2855, 0.1908) z5 art
      Victories Value P(0.3281, 0.1765) S(0.3122, 0.6471) z2 "240" #FFC13B max=36
    Deaths Container [Frame] P(0.6563, 0.7183) S(0.2855, 0.1908) z6 art
      Deaths Value P(0.3281, 0.1765) S(0.2109, 0.6471) z2 "64" #FFFFFF max=36
```

### Upgrade Selection (68 instances)

```
Upgrade Selection [ScreenGui]
  Dim Overlay UI [Frame] S(1, 1) bg=#000000 bgT=0.6  px[0,0 1920x1080]
  Title Label P(0.5, 0.1884) S(0.3172, 0.0676) A(0.5, 0) z2 "PICK AN UPGRADE" #FFFFFF max=100  px[655,204 609x73]
  Subtitle Label P(0.5, 0.2639) S(0.1953, 0.0204) A(0.5, 0) z3 "WAVE 5 CLEARED  ·  CHOOSE ONE" Bold #FFC13B max=36  px[773,285 375x22]
  Upgrade Card 01 [ImageButton] P(0.1965, 0.5278) S(0.1945, 0.4185) A(0, 0.5) z4 AR=0.8263 art=P(-0.0691, -0.0407) S(1.1379, 1.1173)  px[377,344 373x452]
    Keybind Slot UI [Frame] P(0.0661, 0.0531) S(0.1178, 0.0973) z2 art
      Badge Label P(0.3864, 0.1932) S(0.2455, 0.6136) z2 "1" #FFFFFF max=44
    New Tag UI [Frame] P(0.7596, 0.0664) S(0.174, 0.0664) z3 art
      Tag Label P(0.2154, 0.2333) S(0.6148, 0.5333) z2 "NEW" #FFFFFF max=26
    Upgrade Name P(0.2415, 0.6007) S(0.5581, 0.0642) z4 "NEW WEAPON" #FFFFFF max=48
    Upgrade Description P(0.0806, 0.6903) S(0.8386, 0.0487) z5 "The next gun of your loadout" Bold #B9A9D9 align=Center max=32
    Rarity Tag UI [Frame] P(0.4035, 0.8628) S(0.1928, 0.0664) z6 art
      Tag Label P(0.1944, 0.2333) S(0.66, 0.5333) z2 "RARE" #FFFFFF max=26
  Upgrade Card 02 [ImageButton] P(0.5, 0.5278) S(0.1945, 0.4174) A(0.5, 0.5) z5 AR=0.8285 art=P(-0.0691, -0.0421) S(1.1379, 1.1202)  px[773,345 373x451]
    Keybind Slot UI [Frame] P(0.0661, 0.0519) S(0.1178, 0.0976) z2 art
      Badge Label P(0.3409, 0.1932) S(0.3436, 0.6136) z2 "2" #FFFFFF max=44
    New Tag UI [Frame] P(0.7596, 0.0652) S(0.174, 0.0665) z3 art
      Tag Label P(0.2154, 0.2333) S(0.6148, 0.5333) z2 "NEW" #FFFFFF max=26
    Upgrade Name P(0.0795, 0.6009) S(0.908, 0.0643) z4 "EXPLOSIVE HEADSHOTS" #FFFFFF max=48
    Upgrade Description P(0.0806, 0.6908) S(0.8386, 0.0976) z5 "A headshot blows up the zombies around it" Bold #B9A9D9 align=Center max=32
    Rarity Tag UI [Frame] P(0.4115, 0.8638) S(0.1767, 0.0665) z6 art
      Tag Label P(0.2121, 0.2333) S(0.6218, 0.5333) z2 "EPIC" #FFFFFF max=26
  Upgrade Card 03 [ImageButton] P(0.8035, 0.5278) S(0.1945, 0.4174) A(1, 0.5) z6 AR=0.8285 art=P(-0.0691, -0.0421) S(1.1379, 1.1202)  px[1169,345 373x451]
    Keybind Slot UI [Frame] P(0.0661, 0.0519) S(0.1178, 0.0976) z2 art
      Badge Label P(0.3409, 0.1932) S(0.3436, 0.6136) z2 "3" #FFFFFF max=44
    New Tag UI [Frame] P(0.7596, 0.0652) S(0.174, 0.0665) z3 art
      Tag Label P(0.2154, 0.2333) S(0.6148, 0.5333) z2 "NEW" #0D0A1C max=26
    Upgrade Name P(0.3473, 0.6009) S(0.3296, 0.0643) z4 "BIG MAG" #FFFFFF max=48
    Upgrade Description P(0.0806, 0.6908) S(0.8386, 0.0488) z5 "+50% rounds in every magazine" Bold #B9A9D9 align=Center max=32
    Rarity Tag UI [Frame] P(0.362, 0.8638) S(0.2758, 0.0665) z6 art
      Tag Label P(0.1359, 0.2333) S(0.7864, 0.5333) z2 "COMMON" #0D0A1C max=26
  Reroll Button [ImageButton] P(0.5, 0.8372) S(0.1606, 0.0669) A(0.5, 1) z7 AR=4.2701 art=P(-0.0798, -0.2438) S(1.1599, 1.6842)  px[806,832 308x72]
  Auto Pick Label P(0.5, 0.8759) S(0.0792, 0.0185) A(0.5, 1) z8 "AUTO-PICK IN 8" #B9A9D9 max=32  px[884,926 152x20]
```

### In-Game HUD (174 instances)

```
In-Game HUD [ScreenGui]
  Squad Button [ImageButton] P(0.1186, 0.0111) S(0.1033, 0.0594) AR=3.0888 art=P(-0.1241, -0.2741) S(1.2486, 1.7695)  px[228,12 198x64]
  Wave Info Container [Frame] P(0.5, 0.0111) S(0.2439, 0.1706) A(0.5, 0) z2 AR=2.5423  px[726,12 468x184]
    Wave Container [Frame] P(0.0854, 0) S(0.8292, 0.5223) z2 art=P(-0.0634, -0.183) S(1.127, 1.5135)
      Wave Label P(0.213, 0.1715) S(0.6202, 0.6549) z2 "WAVE 2" #FFFFFF max=100
    Boss Container [Frame] P(0, 0.5429) S(1, 0.4571) z3 art=P(-0.0525, -0.209) S(1.1053, 1.5867)
      Boss Tag UI [Frame] P(0.1841, 0.19) S(0.2157, 0.285) z2 art
        Tag Label P(0.1386, 0.2292) S(0.7806, 0.5417) z2 "NEXT BOSS" #FFFFFF max=22
      Boss Name P(0.4147, 0.1722) S(0.4266, 0.3207) z3 "THE COVE KING" #FFFFFF max=44
  Next Wave Announcement [Frame] P(0.5, 0.2111) S(0.1918, 0.1593) A(0.5, 0) z3 AR=2.1413  px[776,228 368x172]
    Announcement Plate [Frame] S(1, 0.3733) z2 art=P(-0.0668, -0.2741) S(1.1339, 1.7695)
      Announcement Label P(0.2028, 0.2726) S(0.6422, 0.4517) z2 "NEXT WAVE IN" #FFFFFF max=48
    Countdown UI [Frame] P(0.3698, 0.4419) S(0.2607, 0.5581) z3 art=P(-0.325, -0.2438) S(1.65, 1.65)
      Button Label P(0.3177, 0.1458) S(0.3938, 0.7083) z2 "3" #FFFFFF max=100
  Skip Wave Container [Frame] P(0.925, 0.01) S(0.211, 0.1289) A(1, 0) z4 AR=2.9109  px[1371,11 405x139]
    Skip Wave Button [ImageButton] S(0.766, 0.592) z2 art=P(-0.0838, -0.2209) S(1.1675, 1.6311)
    Skip Vote UI [Frame] P(0.773, 0.0374) S(0.227, 0.5172) z3 art
      Badge Label P(0.2935, 0.2986) S(0.4461, 0.4028) z2 "0/1" #FFFFFF max=48
    Auto Skip Container [Frame] P(0.0128, 0.6264) S(0.9378, 0.3736) z4 art=P(-0.0758, -0.4154) S(1.1516, 2.1077)
      Auto Skip Label P(0.0526, 0.3077) S(0.3013, 0.3846) z2 "AUTO-SKIP" #B9A9D9 max=32
  Settings Button [ImageButton] P(0.9792, 0.0148) S(0.0292, 0.0519) A(1, 0) z5 AR=1 art:arrow  px[1824,16 56x56]
  Usable Items Container [Frame] P(0.9827, 0.1556) S(0.1133, 0.1013) A(1, 0) z6 AR=1.9881  px[1669,168 217x109]
    Heal All Button [ImageButton] S(0.5034, 1) z2 art=P(-0.2356, -0.1499) S(1.4703, 1.4717)
    Nuke All Button [ImageButton] P(0.4966, 0) S(0.5034, 1) z3 art=P(-0.2356, -0.1499) S(1.4703, 1.4717)
  Upgrades Container [Frame] P(0.0173, 0.4442) S(0.0852, 0.3291) A(0, 0.5) z7 AR=0.46  px[33,302 163x355]
    Upgrades Title P(0.041, 0) S(0.7134, 0.0563) z2 "UPGRADES" #B9A9D9 max=32
    Upgrade Card 01 [ImageButton] P(0, 0.0805) S(1, 0.4524) z3 art:card
      Keybind Slot UI [Frame] P(0.726, 0.0833) S(0.1835, 0.1866) z2 art
        Badge Label P(0.3, 0.1667) S(0.432, 0.6667) z2 "C" #FFFFFF max=32
      Price Label P(0.1144, 0.5404) S(0.284, 0.1803) z3 "$10" #FFC13B max=48
      Card Label P(0.1144, 0.7799) S(0.4558, 0.1244) z4 "HEALTH" #FFFFFF max=32
      ⤷ ×2 siblings like "Upgrade Card 01":
        · Upgrade Card 02: P(0, 0.5476); Keybind Slot UI.Badge Label P(0.2833, 0.1667) "V"; Price Label "$150"; Card Label "SHOTGUN"
  Money Products Container [Frame] P(0.0181, 0.7993) S(0.1304, 0.1696) A(0, 1) z8 AR=1.3668  px[35,680 250x183]
    Money Product Button 01 [Frame] S(1, 0.4978) z2 art=P(-0.1038, -0.1469) S(1.2077, 1.5175)
      Product Value P(0.2604, 0.3509) S(0.5478, 0.3509) z2 "+$99,999" #FFFFFF max=52
      Price Tag UI [Frame] P(0.7396, 0) S(0.2556, 0.2632) z3 art
        Tag Label P(0.2188, 0.2292) S(0.6075, 0.5417) z2 "R$ 99" #FFFFFF max=22
      ⤷ ×2 siblings like "Money Product Button 01":
        · Money Product Button 02: P(0, 0.5022); Product Value "+$1,000"; Price Tag UI S(0.2236, 0.2632); Price Tag UI.Tag Label P(0.25, 0.2292) "R$ 9"
  Ult Charge Container [Frame] P(0.8979, 0.7574) S(0.0198, 0.1389) A(1, 1) z9 AR=0.2533 art  px[1686,668 38x150]
    Ult Charge UI [Frame] S(1, 0.1733) z2 art
      Badge Label P(0.2632, 0.1731) S(0.5116, 0.6538) z2 "29" #0D0A1C max=28
  Abilities Container [Frame] P(0.9827, 0.521) S(0.0852, 0.4828) A(1, 0.5) z10 AR=0.3136  px[1723,302 163x521]
    Abilities Title P(0.3651, 0) S(0.6407, 0.0384) z2 "ABILITIES" #B9A9D9 max=32
    Ability Card 01 [ImageButton] P(0, 0.0549) S(1, 0.3084) z3 art:card
      Keybind Slot UI [Frame] P(0.726, 0.0833) S(0.1835, 0.1866) z2 art
        Badge Label P(0.2833, 0.1667) S(0.468, 0.6667) z2 "G" #FFFFFF max=32
      Price Label P(0.1144, 0.5404) S(0.3171, 0.1803) z3 "$50" #FFC13B max=48
      Card Label P(0.1144, 0.7799) S(0.5615, 0.1244) z4 "GRENADE" #FFFFFF max=32
      ⤷ ×3 siblings like "Ability Card 01":
        · Ability Card 02: P(0, 0.3732); Keybind Slot UI.Badge Label "X"; Price Label "$40"; Card Label "BARRICADE"
        · Ability Card 03: P(0, 0.6916); Keybind Slot UI.Badge Label P(0.2667, 0.1667) "Q"; Price Label "ULT"; Card Label "AIRSTRIKE"
  Player Container [Frame] P(0.7089, 0.5759) S(0.125, 0.237) A(1, 0.5) z11 AR=0.9375  px[1121,494 240x256]
    Image [ImageLabel] S(1, 1)
  Round Money Container [Frame] P(0.5, 0.8741) S(0.1427, 0.0778) A(0.5, 1) z12 AR=3.2619 art  px[823,860 274x84]
    Money Plate [Frame] P(0.3066, 0) S(0.6934, 1) z2 art=P(-0.1516, -0.2571) S(1.3032, 1.6857)
      Round Money Value P(0.2658, 0.1786) S(0.5059, 0.6429) z2 "$60" #FFC13B max=88
  Hotbar Container [Frame] P(0.5, 0.9833) S(0.282, 0.1) A(0.5, 1) z13 AR=5.0139  px[689,954 541x108]
    Hotbar Slot 01 [Frame] S(0.2022, 1) z2 art=P(-0.2356, -0.1704) S(1.4703, 1.4907)
      Keybind Slot UI [Frame] P(0.0977, 0.0926) S(0.2192, 0.2222) z2 art
        Badge Label P(0.375, 0.1667) S(0.27, 0.6667) z2 "1" #FFFFFF max=26
      ⤷ ×5 siblings like "Hotbar Slot 01":
        · Hotbar Slot 02: P(0.1994, 0.0056); S(0.2022, 0.9889); Keybind Slot UI P(0.0977, 0.088) S(0.2192, 0.2247); Keybind Slot UI.Badge Label P(0.3333, 0.1667) "2"
        · Hotbar Slot 03: P(0.3989, 0.0056); S(0.2022, 0.9889); Keybind Slot UI P(0.0977, 0.088) S(0.2192, 0.2247); Keybind Slot UI.Badge Label P(0.3333, 0.1667) "3"
        · Hotbar Slot 04: P(0.5983, 0.0056); S(0.2022, 0.9889); Keybind Slot UI P(0.0977, 0.088) S(0.2192, 0.2247); Keybind Slot UI.Badge Label P(0.2917, 0.1667) "4"
        · Hotbar Slot 05: P(0.7978, 0.0056); S(0.2022, 0.9889); Keybind Slot UI P(0.0977, 0.088) S(0.2192, 0.2247); Keybind Slot UI.Badge Label P(0.3125, 0.1667) "5"
```

### In-Game HUD - Squad Open (260 instances)

```
In-Game HUD - Squad Open [ScreenGui]
  Squad Button [ImageButton] = identical to In-Game HUD › Squad Button (3 instances)  px[228,12 198x64]
  Wave Info Container [Frame] = identical to In-Game HUD › Wave Info Container (14 instances)  px[726,12 468x184]
  Next Wave Announcement [Frame] = identical to In-Game HUD › Next Wave Announcement (10 instances)  px[776,228 368x172]
  Skip Wave Container [Frame] = identical to In-Game HUD › Skip Wave Container (12 instances)  px[1371,11 405x139]
  Settings Button [ImageButton] = identical to In-Game HUD › Settings Button (3 instances)  px[1824,16 56x56]
  Usable Items Container [Frame] = identical to In-Game HUD › Usable Items Container (6 instances)  px[1669,168 217x109]
  Upgrades Container [Frame] = identical to In-Game HUD › Upgrades Container (24 instances)  px[33,302 163x355]
  Money Products Container [Frame] = identical to In-Game HUD › Money Products Container (18 instances)  px[35,680 250x183]
  Ult Charge Container [Frame] = identical to In-Game HUD › Ult Charge Container (7 instances)  px[1686,668 38x150]
  Abilities Container [Frame] = identical to In-Game HUD › Abilities Container (34 instances)  px[1723,302 163x521]
  Player Container [Frame] P(0.5, 0.5167) S(0.125, 0.237) A(0.5, 0.5) z11 AR=0.9375  px[840,430 240x256]
    Image [ImageLabel] S(1, 1)
  Round Money Container [Frame] = identical to In-Game HUD › Round Money Container (7 instances)  px[823,860 274x84]
  Hotbar Container [Frame] = identical to In-Game HUD › Hotbar Container (32 instances)  px[689,954 541x108]
  Dim Overlay UI [Frame] S(1, 1) z14 bg=#000000 bgT=0.5  px[0,0 1920x1080]
  Squad Container [Frame] P(0.5, 0.4168) S(0.6502, 0.5261) A(0.5, 0.5) z15 AR=2.1969 art=P(-0.0197, -0.031) S(1.0395, 1.0869)  px[336,166 1248x568]
    Squad Title P(0.0803, 0.0766) S(0.1151, 0.0722) z2 "SQUAD" #FFFFFF max=68
    Squad Info P(0.1988, 0.0986) S(0.1255, 0.0352) z3 "WAVE 2  ·  0:19" #FFFFFF max=32
    Close Button [ImageButton] P(0.9229, 0.0563) S(0.0513, 0.1126) z4 art:close
    Column Label P(0.0354, 0.2147) S(0.0536, 0.0282) z5 "PLAYER" #B9A9D9 max=26
      ⤷ ×5 siblings like "Column Label":
        · Column Label: P(0.5321, 0.2147); "KILLS"
        · Column Label: P(0.6202, 0.2147); "DEATHS"
        · Column Label: P(0.7243, 0.2147); "CASH"
        · Column Label: P(0.8284, 0.2147); "CONTRABAND"
    Drop Hint P(0.7492, 0.1021) S(0.1601, 0.0282) z10 "HOVER YOURS TO DROP" #FFFFFF max=26 TextTransparency=0.1
    Player Row 01 [Frame] P(0.0171, 0.2615) S(0.9656, 0.1668) z11 art=P(-0.0214, -0.2004) S(1.0428, 1.5717)
      Player Name P(0.0819, 0.231) S(0.121, 0.2848) z2 "USERNAME" #FFFFFF max=44
      Class Tag UI [Frame] P(0.0819, 0.5633) S(0.0805, 0.2321) z3 art
        Tag Label P(0.1443, 0.2045) S(0.7682, 0.5909) z2 "SURVIVOR" #0D0A1C max=22
      Kills Value P(0.5332, 0.3207) S(0.0332, 0.3586) z4 "42" #FFFFFF max=56
      Deaths Value P(0.6244, 0.3207) S(0.0161, 0.3586) z5 "3" #FF2E8B max=56
      Cash Value P(0.7323, 0.3312) S(0.0771, 0.3376) z6 "$1,250" #FFC13B max=52
      Contraband Value P(0.8401, 0.4051) S(0.0779, 0.1899) z7 "NONE YET" #B9A9D9 max=30
      ⤷ ×4 siblings like "Player Row 01":
        · Player Row 02: P(0.0171, 0.4305); Class Tag UI S(0.0589, 0.2321); Class Tag UI.Tag Label P(0.1972, 0.2045) "MEDIC"; Kills Value "35"; Deaths Value "5"; Cash Value "$980"; Contraband Value #33D980 "1x MED KIT"
        · Player Row 03: P(0.0171, 0.5994); Class Tag UI S(0.0713, 0.2321); Class Tag UI.Tag Label P(0.1628, 0.2045) "OUTLAW"; Kills Value "61"; Deaths Value "2"; Cash Value "$2,400"; Contraband Value #33D980 "1x NUKE"
        · Player Row 04: P(0.0171, 0.7684); Class Tag UI S(0.0788, 0.2321); Class Tag UI.Tag Label P(0.1474, 0.2045) "ENGINEER"; Kills Value "18"; Deaths Value "7"; Cash Value "$420"
```

### Monster Mutation (120 instances)

```
Monster Mutation [ScreenGui]
  Title Container [Frame] P(0.0253, 0.037) S(0.2346, 0.0731) AR=5.7013 art  px[49,40 450x79]
    Title Label P(0.1052, 0) S(0.9136, 0.7089) z2 "MUTATION LAB" #FFFFFF max=92
    Subtitle Label P(0.1585, 0.7722) S(0.9088, 0.2278) z3 "COMBINE MONSTER ENERGY INTO POTIONS" Bold #FFC13B max=30
  Currency Container [Frame] ≈ Lobby HUD › Currency Container  px[1327,52 553x67], differs: P(0.9792, 0.0481)
  Mutation Container [Frame] P(0.5, 0.514) S(0.6918, 0.7206) A(0.5, 0.5) z3 AR=1.7069 art=P(-0.0185, -0.0226) S(1.0371, 1.0635)  px[296,166 1328x778]
    Category Tab Container [Frame] P(0.0203, 0.0293) S(0.379, 0.0905) z2
      Category Tab 01 [Frame] S(0.4974, 1) z2 art=P(-0.1038, -0.2585) S(1.2077, 1.7386)
        Button Label P(0.3622, 0.3082) S(0.4529, 0.3835) z2 "MUTATE" #FFFFFF max=44
        ⤷ ×2 siblings like "Category Tab 01":
          · Category Tab 02: P(0.5066, 0.017); S(0.4932, 0.9688); Button Label #B9A9D9 P(0.3391, 0.3006) "POTIONS"
    Brew Limit Label P(0.8004, 0.0604) S(0.1894, 0.0283) z3 "2 BREWS LEFT TODAY" #FFC13B max=36
    Ingredient Slot 01 [Frame] P(0.0191, 0.173) S(0.1833, 0.3094) z4 art=P(-0.106, -0.0789) S(1.2115, 1.2251)
      Energy Name P(0.1897, 0.8322) S(0.6697, 0.0831) z2 "ZOMBIE ENERGY" #FFFFFF max=32
      Energy Cost Tag UI [Frame] P(0.0768, 0.0723) S(0.2177, 0.1163) z3 art
        Tag Label P(0.2642, 0.2143) S(0.5094, 0.5714) z2 "x10" #0D0A1C max=26
      ⤷ ×2 siblings like "Ingredient Slot 01":
        · Ingredient Slot 02: P(0.2525, 0.173); Energy Name P(0.163, 0.8322) "VAMPIRE ENERGY"; Energy Cost Tag UI S(0.1889, 0.1163); Energy Cost Tag UI.Tag Label P(0.3043, 0.2143) "x5"
    Result Card [ImageButton] P(0.4889, 0.173) S(0.492, 0.3094) z6 art=P(-0.0395, -0.0789) S(1.0788, 1.2251)
      New Tag UI [Frame] P(0.4112, 0.1636) S(0.1852, 0.108) z2 art
        Tag Label P(0.1157, 0.2115) S(0.8301, 0.5769) z2 "NEW POTION" #0D0A1C max=24
      Potion Name P(0.4112, 0.3131) S(0.466, 0.1537) z3 "IRON HIDE TONIC" #FFFFFF max=60
      Potion Effect 01 P(0.4112, 0.5125) S(0.276, 0.0914) z4 "+50% max health" #FFFFFF max=36
      Potion Effect 02 P(0.4112, 0.6287) S(0.3157, 0.0831) z5 "Lasts the whole match" Bold #B9A9D9 max=32
      Rarity Tag UI [Frame] P(0.4112, 0.7782) S(0.0964, 0.108) z6 art
        Tag Label P(0.2222, 0.2115) S(0.6, 0.5769) z2 "EPIC" #FFFFFF max=24
    Select Energy Header [Frame] P(0.0242, 0.5095) S(0.9516, 0.0523) z7 art
      Section Title P(0.0253, 0) S(0.1786, 0.7125) z2 "SELECT ENERGY" #FFFFFF max=48
      Section Info P(0.9597, 0.1351) S(0.0436, 0.4423) z3 "PICK 2" Bold #FFC13B max=30
    Energy Container [Frame] P(0.0824, 0.5842) S(0.8353, 0.2323) z8
      Energy Card 01 [ImageButton] S(0.1924, 1) z2 art=P(-0.1208, -0.1051) S(1.2412, 1.2998)
        Energy Name P(0.3405, 0.6217) S(0.344, 0.0996) z2 "ZOMBIE" #FFFFFF max=30
        Energy Count P(0.3991, 0.7765) S(0.2175, 0.1217) z3 "x120" #33D980 max=36
        ⤷ ×5 siblings like "Energy Card 01":
          · Energy Card 02: P(0.2019, 0); Energy Name P(0.3148, 0.6217) "VAMPIRE"; Energy Count #FF2E8B P(0.4178, 0.7765) "x45"
          · Energy Card 03: P(0.4038, 0); Energy Name P(0.289, 0.6217) "SKELETON"; Energy Count #9EBAD9 P(0.4131, 0.7765) "x80"
          · Energy Card 04: P(0.6057, 0); Energy Name P(0.392, 0.6217) "BOSS"; Energy Count #FFC13B P(0.4459, 0.7765) "x3"
          · Energy Card 05: P(0.8076, 0); Energy Name #B9A9D9 P(0.4318, 0.6217) "???"; Energy Count #B9A9D9 P(0.3101, 0.7765) "LOCKED"
    Brew Cost Container [Frame] P(0.0211, 0.8687) S(0.2321, 0.1005) z9 art=P(-0.0798, -0.2251) S(1.1599, 1.6317)
      Brew Cost Value P(0.325, 0.2494) S(0.2978, 0.4987) z2 "1,250" #FFC13B max=64
    Brew Button [ImageButton] P(0.2612, 0.8671) S(0.7185, 0.1033) z10 art=P(-0.0272, -0.2264) S(1.0545, 1.6468)
    Potion Count Badge UI [Frame] P(0.3811, 0.0206) S(0.0226, 0.0386) z11 art
      Badge Label P(0.3333, 0.1667) S(0.36, 0.6667) z2 "3" #FFFFFF max=32
  Exit Button [ImageButton] ≈ Weapons Shop › Exit Button  px[805,965 310x80], differs: z4
```

### Lobby Entering (112 instances)

```
Lobby Entering [ScreenGui]
  Dim Overlay UI [Frame] = identical to Settings › Dim Overlay UI (1 instances)  px[0,0 1920x1080]
  Level Up Container [Frame] P(0.4993, 0.0293) S(0.4223, 0.1304) A(0.5, 0) z2 AR=5.7592 art=P(-0.0318, -0.1349) S(1.0318, 1.3849)  px[553,32 811x141]
    XP Panel [Frame] P(0.1833, 0.0099) S(0.8167, 0.9815) z2 art=P(-0.0371, -0.1274) S(1.0744, 1.3575)
      Level Value P(0.0426, 0.152) S(0.168, 0.3907) z2 "LV 8" #FFFFFF max=88
      Rank Name P(0.2238, 0.2822) S(0.1549, 0.1592) z3 "PRIVATE" #FFC13B max=36
      XP Gained Value P(0.6707, 0.1809) S(0.3098, 0.3329) z4 "+5,351 XP" #33D980 max=76
      XP Bar Label P(0.4155, 0.6476) S(0.1826, 0.123) z5 "1,120 / 1,300 XP" #FFFFFF max=28
  XP Breakdown Container [Frame] P(0.5, 0.1731) S(0.45, 0.0333) A(0.5, 0) z3 AR=24  px[528,187 864x36]
    Waves XP Tag UI [Frame] S(0.1875, 1) z2 art
      Tag Label P(0.0864, 0.25) S(0.8933, 0.5) z2 "WAVES   +1,725" #33D980 max=30
    Kills XP Tag UI [Frame] P(0.1991, 0) S(0.1516, 1) z3 art
      Tag Label P(0.1069, 0.25) S(0.8492, 0.5) z2 "KILLS   +551" #33D980 max=30
    New best XP Tag UI [Frame] P(0.3623, 0) S(0.2153, 1) z4 art
      Tag Label P(0.0753, 0.25) S(0.9174, 0.5) z2 "NEW BEST   +1,155" #33D980 max=30
    Bosses XP Tag UI [Frame] P(0.5891, 0) S(0.1933, 1) z5 art
      Tag Label P(0.0838, 0.25) S(0.8989, 0.5) z2 "BOSSES   +1,320" #33D980 max=30
    Bounties XP Tag UI [Frame] P(0.794, 0) S(0.206, 1) z6 art
      Tag Label P(0.0787, 0.25) S(0.9101, 0.5) z2 "BOUNTIES   +600" #33D980 max=30
  Player Container 02 [Frame] P(0.1599, 0.5035) S(0.1172, 0.1505) A(0, 0.5) z4 AR=1.3846 art  px[307,462 225x163]
    Player Head Tag [Frame] P(0.1067, 0) S(0.7067, 0.5538) z2 art
      Username Label S(1.08, 0.3556) z2 "USERNAME" #FFFFFF max=52
      Class Label P(0.2987, 0.4333) S(0.5638, 0.1778) z3 "SURVIVOR" #9999AD max=26
      Kills Value P(0.5, 0.7333) S(0.3328, 0.2667) z4 "1,012" #FF2E8B max=40
  Player Container 01 [Frame] P(0.4083, 0.4306) S(0.1563, 0.1574) A(0.5, 0.5) z5 AR=1.7647 art  px[634,380 300x170]
    Player Head Tag [Frame] P(0.05, 0) S(0.8267, 0.5294) z2 art
      MVP Tag UI [Frame] P(0, 0.0111) S(0.3185, 0.3333) z2 art
        Tag Label P(0.1772, 0.2167) S(0.7656, 0.5667) z2 "★ MVP" #0D0A1C max=28
      Username Label P(0.3589, 0) S(0.6924, 0.3556) z3 "USERNAME" #FFFFFF max=52
      Class Label P(0.3871, 0.4333) S(0.3048, 0.1778) z4 "OUTLAW" #FFC13B max=26
      Kills Value P(0.4879, 0.7333) S(0.2177, 0.2667) z5 "1,001" #FF2E8B max=40
  Match Stats Container [Frame] P(0.9827, 0.5009) S(0.2154, 0.6027) A(1, 0.5) z6 AR=0.6353  px[1473,216 413x651]
    Match Stats Header [Frame] P(0.0162, 0) S(0.9674, 0.0625) z2 art
      Section Title P(0.08, 0) S(0.4914, 0.7125) z2 "MATCH STATS" #FFFFFF max=48
    Gems Earned Card [ImageButton] P(0, 0.0862) S(1, 0.2225) z3 art=P(-0.0624, -0.1312) S(1.1245, 1.3743)
      Stat Label P(0.0694, 0.1616) S(0.3552, 0.1381) z2 "GEMS EARNED" #FF2E8B max=32
      Stat Value P(0.0694, 0.3273) S(0.397, 0.3729) z3 "+7,505" #FFFFFF max=88
      Stat Sub Label P(0.0694, 0.7279) S(0.2664, 0.1105) z4 "TOTAL: 16,365" Bold #B9A9D9 max=26
    Squad Kills Card [ImageButton] P(0, 0.3166) S(1, 0.2225) z4 art=P(-0.0624, -0.1312) S(1.1245, 1.3743)
      Stat Label P(0.0694, 0.1616) S(0.3265, 0.1381) z2 "SQUAD KILLS" #FF8026 max=32
      Stat Value P(0.0694, 0.3273) S(0.303, 0.3729) z3 "2,013" #FFFFFF max=88
      Stat Sub Label P(0.0694, 0.7279) S(0.1959, 0.1105) z4 "YOU: 1,001" Bold #B9A9D9 max=26
    Wave Reached Card [ImageButton] P(0, 0.5369) S(1, 0.2326) z5 art=P(-0.0624, -0.0819) S(1.1245, 1.3144)
      Stat Label P(0.0694, 0.1982) S(0.4022, 0.1321) z2 "WAVE REACHED" #59BFFF max=32
      Stat Value P(0.0694, 0.3567) S(0.1201, 0.3567) z3 "21" #FFFFFF max=88
      Stat Sub Label P(0.0694, 0.7398) S(0.1593, 0.1057) z4 "BEST: 21" Bold #B9A9D9 max=26
      New Best Tag UI [Frame] P(0.6933, 0) S(0.2467, 0.1717) z5 art
        Tag Label P(0.1373, 0.2115) S(0.7835, 0.5769) z2 "NEW BEST" #0D0A1C max=24
    Time Survived Card [ImageButton] P(0, 0.7674) S(1, 0.2326) z6 art=P(-0.0624, -0.0819) S(1.1245, 1.3144)
      Stat Label P(0.0694, 0.1982) S(0.3866, 0.1321) z2 "TIME SURVIVED" #FFC13B max=32
      Stat Value P(0.0694, 0.3567) S(0.316, 0.3567) z3 "13:40" #FFFFFF max=88
      Stat Sub Label P(0.0694, 0.7398) S(0.2194, 0.1057) z4 "BEST: 13:40" Bold #B9A9D9 max=26
      New Best Tag UI [Frame] P(0.6933, 0) S(0.2467, 0.1717) z5 art
        Tag Label P(0.1373, 0.2115) S(0.7835, 0.5769) z2 "NEW BEST" #0D0A1C max=24
  Lobby Button [ImageButton] P(0.9819, 0.9502) S(0.2138, 0.1207) A(1, 1) z7 AR=3.1472 art=P(-0.0634, -0.1396) S(1.1267, 1.3988)  px[1475,896 410x130]
```

### Round Results (79 instances)

```
Round Results [ScreenGui]
  Dim Overlay UI [Frame] ≈ In-Game HUD - Squad Open › Dim Overlay UI  px[0,0 1920x1080], differs: ZIndex=<default>
  Results Container [Frame] P(0.5, 0.4908) S(0.6502, 0.6743) A(0.5, 0.5) z2 AR=1.7142 art=P(-0.0197, -0.0242) S(1.0395, 1.0678)  px[336,166 1248x728]
    Header Container [Frame] P(0.0306, 0.0275) S(0.9405, 0.0879) z2 art
      Header Title P(0.0562, 0.0625) S(0.3385, 0.875) z2 "SQUAD WIPED" #FFFFFF max=92
      Return Label P(0.8356, 0.1563) S(0.1279, 0.3125) z3 "RETURNING IN" #B9A9D9 max=32
      Return Timer UI [Frame] P(0.9659, 0) S(0.0341, 0.625) z4 art
        Badge Label P(0.1625, 0.2) S(0.729, 0.6) z2 "20" #0D0A1C max=40
    Wave Card [ImageButton] P(0.0236, 0.1711) S(0.4274, 0.5916) z3 art=P(-0.0484, -0.0441) S(1.0965, 1.1258)
      Wave Label P(0.3078, 0.0775) S(0.415, 0.0557) z2 "WAVE REACHED" #FF2E8B max=40
      Wave Value P(0.3162, 0.1263) S(0.3968, 0.5385) z3 "21" #FFFFFF max=100
      New Best Tag UI [Frame] P(0.3931, 0.6207) S(0.2137, 0.0743) z4 art
        Tag Label P(0.1228, 0.2344) S(0.8147, 0.5313) z2 "NEW BEST" #0D0A1C max=28
      Squad Kills Container [Frame] P(0.0575, 0.7461) S(0.4274, 0.1857) z5 art
        Stat Label P(0.2719, 0.2) S(0.4216, 0.1625) z2 "SQUAD KILLS" #B9A9D9 max=22
        Stat Value P(0.2719, 0.425) S(0.3505, 0.425) z3 "2,013" #FFFFFF max=56
      Time Survived Container [Frame] P(0.5149, 0.7461) S(0.4274, 0.1857) z6 art
        Stat Label P(0.2719, 0.2) S(0.4926, 0.1625) z2 "TIME SURVIVED" #B9A9D9 max=22
        Stat Value P(0.2719, 0.425) S(0.3647, 0.425) z3 "13:40" #FFFFFF max=56
    Gems Card [ImageButton] P(0.4593, 0.1711) S(0.5171, 0.2757) z4 art=P(-0.04, -0.0946) S(1.0798, 1.2699)
      Gems Label P(0.0538, 0.1464) S(0.2677, 0.1096) z2 "GEMS EARNED" #59BFFF max=36
      Gems Value P(0.1994, 0.3282) S(0.3028, 0.4731) z3 "7.6K" #FFFFFF max=100
      Total Label P(0.8655, 0.3655) S(0.087, 0.0797) z4 "TOTAL" #B9A9D9 max=26
      Total Value P(0.7927, 0.4726) S(0.1656, 0.1843) z5 "16,365" #FFFFFF max=60
    Double Gems Card [ImageButton] P(0.4593, 0.4595) S(0.5171, 0.3032) z5 art=P(-0.04, -0.0861) S(1.0798, 1.2455)
      Bonus Tag UI [Frame] P(0.0538, 0.115) S(0.1208, 0.1178) z2 art
        Tag Label P(0.1795, 0.2115) S(0.6923, 0.5769) z2 "BONUS" #FFFFFF max=24
      Double Label P(0.0538, 0.2781) S(0.5638, 0.1676) z3 "DOUBLE YOUR GEMS" #FFFFFF max=60
      Double Value P(0.7896, 0.2577) S(0.169, 0.2219) z4 "15.1K" #FFFFFF max=80
      Robux Double Button [ImageButton] P(0.0457, 0.5353) S(0.4499, 0.3641) z5 art=P(-0.0895, -0.2264) S(1.1791, 1.6468)
      Watch Ad Button [ImageButton] P(0.5043, 0.5353) S(0.4499, 0.3641) z6 art=P(-0.0895, -0.2264) S(1.1791, 1.6468)
    Action Container [Frame] P(0.0256, 0.7893) S(0.9496, 0.1681) z6
      Return To Lobby Button [ImageButton] P(0, 0.0098) S(0.2516, 0.982) z2 art=P(-0.0825, -0.1464) S(1.1653, 1.411)
      Play Again Button [ImageButton] P(0.2573, 0) S(0.3293, 1) z3 art=P(-0.0666, -0.1487) S(1.1332, 1.4248)
      Vote Count Container [Frame] P(0.5855, 0.0098) S(0.0998, 0.982) z4 art=P(-0.2079, -0.1464) S(1.4167, 1.411)
        Vote Value P(0.2806, 0.2621) S(0.4747, 0.3078) z2 "0/2" #FFFFFF max=60
        Vote Label P(0.306, 0.6281) S(0.4199, 0.1082) z3 "VOTED" #B9A9D9 max=22
      Revive Button [ImageButton] P(0.6909, 0) S(0.3091, 1) z5 art=P(-0.071, -0.1487) S(1.1419, 1.4248)
  Upgrades Available Tag UI [Frame] P(0.2057, 0.887) S(0.1271, 0.0389) A(0, 1) z3 AR=5.8095 art  px[395,916 244x42]
    Tag Label P(0.0574, 0.2619) S(0.9561, 0.4762) z2 "UPGRADES AVAILABLE" #0D0A1C max=32
```


## 4. Design tokens

Only text colours and the dim overlays are live properties. Every surface colour, corner radius, stroke and gradient
is in the PNGs: measure them off the renders (section 7).

### Palette (TextColor3: every distinct value)

| Hex | Uses | Role |
| --- | --- | --- |
| `#FFFFFF` | 281 | Primary text: titles, values, button and badge labels, names. |
| `#B9A9D9` | 115 | Muted lavender: section labels ("OWNED", "UPGRADES"), stat captions, descriptions, column headers, unselected tabs, not-owned names. |
| `#FFC13B` | 81 | Gold, currency and highlight: prices, coin amounts, "$60" round money, subtitles under titles, "XP" / "LV 9", "UPGRADE", owned counts. |
| `#0D0A1C` | 30 | Near-black ink on bright tag pills: rarity tags, "EQUIPPED", "NEW BEST", "UPGRADES AVAILABLE", the ult charge "29", class tags in rows, "✓ CLAIMED". |
| `#33D980` | 24 | Green, positive: stat bonuses ("+19.5"), "UNCOMMON", "MONSTER", found counts, "GEMS", contraband held. |
| `#FF2E8B` | 16 | Pink, danger or epic: deaths, "EPIC", boss counts, "WAVE REACHED", health stat, featured title line 2. |
| `#59BFFF` | 15 | Blue, gems: gem reward values ("+ 1,000"), "GEMS EARNED", token balance. |
| `#9EBAD9` | 4 | Steel blue: "RARE", small gem labels. |
| `#8B5CFF` | 3 | Violet: weapon type ("PISTOL"), "X2", a gem label. |
| `#9999AD` | 2 | Grey: "COMMON" and the default "SURVIVOR" class label. |
| `#FF8026` | 1 | Orange: "SQUAD KILLS" (Lobby Entering). |
| `#000000` | 9 frames | Dim overlays (transparencies in section 2). |

Rarity text: COMMON `#9999AD`, UNCOMMON `#33D980`, RARE `#9EBAD9`, EPIC `#FF2E8B`, LEGENDARY on a tag (`#0D0A1C`
ink). He is not consistent ("RARE" is `#FFFFFF` on the weapon info panel): check the art before fixing a rarity
palette.

### Typography

- **Family:** Montserrat only (`Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy | Bold)`).
- **Heavy (503):** everything by default.
- **Bold (69):** subtitles under screen titles, descriptions (quest, setting, upgrade), stat captions on the weapon
  panel, section info lines, footer hints, the Lobby HUD level block.
- **ALL CAPS** except descriptions and the display name.
- **MaxTextSize caps**, which approximate the design sizes at 1080p:

| max | Role |
| --- | --- |
| 100 | Hero numbers, featured titles. |
| 92 | Screen titles, big item names. |
| 88 | Results stat values, round money. |
| 76 / 80 | XP gained, ability name. |
| 72 | Modal titles. |
| 68 | Confirm / squad titles, cost. |
| 64 | Reward values. |
| 60 | Stat values. |
| 56 / 52 | Medium values. |
| 48 | Currency pill values, section headers. |
| 44 / 42 / 40 | Tab and card labels. |
| 36 / 32 | Sub-headers, keybind letters, descriptions. |
| 30 / 28 | Subtitles, captions, tier tabs. |
| 26 / 24 / 22 | Small captions, grid item names, tag pills. |

The commonest are 30 (59), 26 (56), 48 (51), 32 (48), 24 (47), 40 (46), 44 (44) and 28 (43).

### Geometry and spacing (1920x1080, from the px rects)

- **Screen margin:** about 40 px. Title block at x 43-52, y 40. Currency bar right edge 1880, top 52. Settings button
  40 px from the right. HUD side columns at x 33 and right edge 1886 (34 px).
- **Side panels** (Weapons, Classes, Equipment): 448 px wide, inset 36 px, y 186 to 1044 (858 px).
- **Centre modals:** 1248 px wide (`S.X=0.6502`) at x 336, y 166: Results 1248x728, Squad 1248x568; Quests 1328x778,
  Settings 1048x928.
- **Exit button** of full-screen pages: 310x80 bottom centre at y 965 (8 screens). Modals close with a small round
  icon top right.
- **Currency bar:** 553x67, two 230x67 pills and a 68 px "+".
- **Title block:** 79 px tall; title 70.9% of it (Heavy, cap 92), subtitle 22.8% (Bold gold, cap 30).
- **HUD cards:** upgrade and ability columns 163 px wide, cards about 160 px tall. Hotbar 541x108, 5 slots of about
  109 px. Keybind badge about 0.18 of the card width, top right.

## 5. Asset ids

351 distinct `rbxassetid` images, 497 references, all `ImageLabel.ImageContent`: no ImageButton images, sounds,
meshes or decals. All belong to the designer's account (user 2354147156) and are private, so none may be referenced in
this game (see the top). Each render's `scene.json` and `manifest.json` (section 7) list every id with its node, and
the PNGs downloaded for the renders are beside them.

## 6. Scripts

None in the file: no logic, animation or tween code. Every state is a separate static ScreenGui (section 1).

## 7. Renders

`Assets/ui/UIMatt/renders/<NN_Name>.png` (gitignored with all of `Assets/`), one a ScreenGui in the order of section 1
(`01_Lobby_HUD` to `19_Round_Results`), each with a folder `<NN_Name>/` holding `scene.json` (the absolute rect of
every node at 1080p), `manifest.json` and the downloaded images. Made with `rur-native 0.8.0 render --model …
--viewport 1920x1080 --scale 1 --margin 0`, `RUR_ROBLOX_CONTENT` at Vinegar's Studio `content` folder (or Montserrat
draws nothing) and `ROBLOX_ASSET_DELIVERY_API_KEY` set to `.env`'s `ROBLOX_CONFIGS_API_KEY_PROD` (without it asset
delivery answers 401). Every image draws except `87986228259949` (Settings Container › Header Container, in Settings
and Settings - Reset Confirm), refused with 403. The `#28283C` behind each screen was added; it is not the design.
