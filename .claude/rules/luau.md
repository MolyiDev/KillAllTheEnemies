---
paths:
  - "src/**/*.luau"
  - "tools/lune/**/*.luau"
---

# Luau code: performance, syntax, module layout, systems, naming

## Performance Rules

Measured in this engine, not assumed. Harness, full tables, and where these rules disagree with
[luau.org/performance](https://luau.org/performance): [performance/15-luau-idioms.md](performance/15-luau-idioms.md).
Read it before changing a rule here.

### Loops and tables

- Prefer `for _, v in t do` (8-35% faster than `for i = 1, #t do`; `pairs` / `ipairs` within noise). Numeric loops
  only when the index is needed for more than reading `t[i]`, or for a range. Don't hoist `#t` into a local: the bound
  is evaluated once anyway.
- Known count: `local t = table.create(n)` then `t[i] = v` (1.6-2.3x faster than `t[#t + 1] = v`). Unknown count:
  carry a counter (`c += 1; t[c] = v`) instead of recomputing `#t`. `t[#t + 1] = v` vs `table.insert` is 1-9%.
- `table.create(n)` or `table.clear(t)` reuse both beat a fresh `{}` by 1.3-1.9x; prefer reuse when a table is at hand.
- Use early returns to minimize nesting.
- Never loop over a table literal that may hold a nil (`for _, x in { a, b, c } do`): a nil cuts the array short and
  the entries after it are skipped (the Cauldron's fire and steam were never let go once its fall's rider was nil).

### Calls

- No helper from **another ModuleScript** inside a hot loop: ~15ns a call the compiler cannot optimize past a
  `require` (10k calls a frame = 0.15ms). A **same**-module helper costs nothing measurable. Move the helper into the
  module, or hoist it to a local outside the loop (`local lerp = Tools.Lerp`, 20-25% on its own).
- Call builtins directly, not as methods: `string.byte(s, i)` is 2.2-4.1x faster than `s:byte(i)` (the method form
  loses the fastcall). Localizing the builtin makes no difference.
- Hoist Instance property reads out of loops: `workspace.Gravity` ~40ns a read vs ~3ns cached. Every property read is a
  C++ reflection call, an order of magnitude over any Luau table or global access.
- Localize Roblox mutable globals (`game`, `workspace`, `script`, `plugin`, `shared`) only when a loop reads them tens
  of thousands of times (~0.7ns a read). Never localize non-mutable globals (`math`, `table`, `string`, `Vector3`):
  `GETIMPORT` resolves them at load, so localizing only adds a `MOVE`.
- Never use `getfenv`, `setfenv` or `loadstring`: they destroy the safe flag for the whole script, disable `GETIMPORT`
  for all globals and switch off inlining for the whole module.

### Objects and closures

- Constructors: `table.clone(STUB)` of a **metatable-free** module-level stub instead of a fresh table (1.4-2.6x
  faster, far steadier under GC); needing a metatable, `setmetatable(table.clone(STUB), MT)` (a stub carrying the
  metatable clones 1.5-2.4x slower).
- Metatable OOP over closure OOP for objects made many times (e.g. ECS entities): closures copy methods into every
  instance, metatables share one table.
- `__index` straight at a table, one level deep, ideally the metatable itself: a three-deep chain costs ~2x, an
  `__index` **function** ~2-3x. Call `obj:Method()`, not `obj.Method(obj)` (1.1-1.5x). Read static fields off the class
  (`Class.Static`), not an instance (~3x through `__index`).
- Never capture a local declared **inside** a hot loop, above all a mutable one (3.0-3.5x and 4.9-6.8x a plain call).
  A closure capturing nothing or only immutable module-scope locals is cached by the compiler: no need to avoid it. In
  factories pass captured values as parameters (`self`) so Luau emits `DUPCLOSURE` (one shared function) instead of
  `NEWCLOSURE` (one per call).
- Pre-bind a table field to a local before a loop only when the loop reads it **multiple times**
  (`local originX = grid.OriginX`); a single read gains nothing.

### Math and directives

- Keep positions and directions as `Vector3`, not three numbers: one vector op beats three scalar ops by 2.1-3.3x, and
  building a `Vector3` in a loop is free (values, not heap allocations).
- `--!native` on parallel Actor scripts and math-heavy utility modules: 1.4-4.2x on code that stays in Luau, nothing on
  allocation-bound code, and **slower** Instance property reads and cross-module calls, so keep it off services whose
  hot loop is mostly engine calls.
- `--!optimize 2` does nothing here (already level 2). `task.wait()` over `wait()`.
- **Work too long for a frame is cut into slices, one a frame however many jobs wait** (a slice a job is no limit); an
  Actor never takes it off the frame, which waits for its parallel work. Several only make a cut job finish sooner, and
  only when little is handed back (performance/19-actors.md, how one is built: `Utils/paintWorker`).

## Logic & Syntax

- Assign with `if then else` expressions, not `and or`: `local value = if condition then a else b`, never
  `condition and a or b` (fails if `a` is false or nil).
- Test truthiness directly (`if isRunning then`); never `== true` / `== false` **in a condition**. `x ~= nil` where nil
  is the actual question (an optional value, or one that may legitimately be `false`); `x ~= false` for a default-true
  field (`if data.HasFoliage ~= false then`). As a *value*, `params.Centered == true` is fine: the normal way to get a
  real boolean from a maybe-nil field.
- Invert and leave early: guard clauses at the top, one line each (`if not entity then return end`), so the body sits
  at one indent level (StyLua `collapse_simple_statement = "ConditionalOnly"`, Selene `one_line_if = "allow"`).
- Whole seconds left are `math.max(0, math.ceil(left))`, the 0 first: `math.ceil(-0.3)` is -0, which `math.max(-0, 0)`
  keeps, and it is written "-0s" (`math.round` the same).
- A time's age is `math.min(now - at, seconds)`, never `(at + seconds) - at`: that rounds under `seconds` for most times,
  and `age < seconds` then stays true for good (a faded banner stood all match).
- Constant keys with a dot: `ESoundsIds.ClickHud`, not `ESoundsIds["ClickHud"]`. Brackets for variable keys.
- Never use Instance attributes (`SetAttribute`, `GetAttribute`, `GetAttributeChangedSignal`). Tuning lives in code,
  keyed by name where it must be per-instance (`MapsCore.MAPS`).
- `type()` for Luau types (`"string"`, `"table"`), `typeof()` for Roblox ones (`"Vector3"`, `"Instance"`).
- A `Name` enum's value that is saved (a profile key) is a saved key: changing it renames it in every save, so it needs
  a `DatabaseService` migration; renaming the enum's key breaks every require (never do that).

## Module Layout

Every file opens in the same order, so anything can be found by where it sits:

1. The file header comment: what the module owns, in a line or two (rules below).
2. Services via `game:GetService("...")`; never `game.Workspace` and friends.
3. Packages (`ReplicatedStorage.Packages.*`), then project modules (Network, sibling Services/Controllers, Cores, ECS,
   Utils), then Types. One `require` per line, all at the top. **`Network`, `NetworkMeta` and `NetworkClasses` are required by the
   `StarterPlayer` path everywhere**: by `PlayerScripts` it is a second copy, Blink throws, and the whole client never starts (2026-12-30, seen only in Studio). Only two stay in the body: the dynamic one
   (`require(data.Module)`) and the lazy one behind `RunService:IsStudio()`, which must not load in production.
4. Derived locals off the above (`Network.Server.Gifts`, `Players.LocalPlayer`, `Workspace.CurrentCamera`).
5. The module table, then its constants and module-level state (`Tune`, caches, connections).
6. The functions in three bands, then the `return`:
   1. **Public API** (`function Module.X`): what other systems call, what a reader opens the file for.
   2. **Internals** (`local function`): each above its first user, which Lua requires anyway (above its definition the
      name is a nil global that fails only when that line runs; `selene src` reports it as `undefined_variable`, so run
      it after moving a function). A helper a public function needs sits just above it; one only the lifecycles use
      goes last, just above them.
   3. **Wiring**: Ignis lifecycles (`OnStart`, `OnPlayerConnected`, `OnCharacterAdded`, ...), network listeners
      (`.On(...)`) and signal connections, which can call anything above.

   No forward declarations to get the API above its helpers (`local foo` at the top, defined below): a second list of
   names to keep in sync, and a missed `local` makes a global without an error. State built out of local functions (a
   table of callbacks) is an internal, not state. A big file in banner sections (`EnemiesController`) keeps them inside
   the bands. Class modules (`SpatialHash`, `Grid`) have no wiring and are sectioned per table. A `.client` / `.server`
   script is not reordered: its top-level statements run in file order.

Functions repeat that shape: guard clauses, argument defaults, locals, main logic. Return only when there is something
to return.

- A function reads in steps: one blank line between steps (load, rebuild a table, connect), none inside one. Never two
  blank lines, and not between every line: the guard clauses are one block, and so is a run of locals read together.
- A loop is a step of its own: its inputs and accumulators are the paragraph above it (a single setup line, the
  `table.clear` of the table it refills, stays attached); what comes after is the next step, except what closes the loop
  (`table.clear` of what it emptied, `debug.profileend`, releasing its lists). A `return` after any block has a blank
  line before it.
- No blank line between a local and the `if` that tests or builds it, nor between a get-or-create `if` and the line
  using what it made, nor inside a small block or a tight loop body whose filters and work are one step.
- Past four or five parameters, take one table. Except hot paths (`Grid`, `SpatialHash`, packers), where the allocation
  costs more than the risk.
- Comments say **why**, not what, next to the code they explain. One earns its place by stopping a mistake: an engine
  quirk, a rule a future edit could break, or a fact the code cannot show. Delete what the code already says: a stale
  comment is worse than none.
- **The file header is short**: what the module owns, plus only the rules binding the whole file and facts from outside
  it. No implementation walkthrough, no list of what the file does not do, no design rationale.
- **Comments do not name the reference games** (Anime Zombie Survival, Ballarc, BeACastleLord): write the reason itself,
  cite a measurement by its file under `performance/`. Name one only where the reader has to go there (an asset it owns
  or holds, a model to insert from its place, a vendored file).
- **A module's main chunk holds at most 200 locals** (Luau's register limit). Past it the file fails to load ("Out of
  local registers") and so does every module requiring it. Near the limit, group tuning constants into frozen tables
  (`Tune`); never merge two unrelated locals into one.

## Systems

A system is a Service (server) or a Controller (client), registered with Ignis. **Services decide, Controllers
show.** A Service owns state and rules; a Controller owns input, camera, UI and presentation, asks a Service for
changes and never decides an outcome.

### Where new code goes

A module sits in the folder of what it **is** (Services, Controllers, Core, Utils), not the feature it serves. Then
take the first that fits:

1. **Part of a feature that already has a system:** add it there. Grep for whoever owns the data or the lifecycle (a
   global Service in `src/Global/Server/Services/` often does) before adding a peer.
2. **Tuning numbers:** constants in the owning module (`Tune`), or a frozen table in `Shared/Utils` if both sides read
   them. A number to change without a release goes in `MainConfig.json` behind an `EConfigKeys` key.
3. **Stateless helper:** a plain module beside its one user, or `Shared/Utils` once two systems need it.
4. **A new system**, only with all three: state others change only through its functions, its own lifetime
   (per-player setup and cleanup, timers, connections), and its own client requests.

A system whose functions are about two unrelated things, or whose tables other systems keep reaching into, is two
systems.

### Splitting a system across files

A system that grows a second concern gets a folder: `FooService/init.luau` is still one ModuleScript to Rojo, so no
`require` changes. Split by responsibility (lookup, validation and mutation, networking, presentation), not line count.

- `init.luau` is the only file Ignis sees: lifecycles, Blink listeners and state; it routes each request to a child.
- Children are plain modules: no lifecycles, connections or module-level state; they take what they need as
  arguments. They may require pure siblings and a shared `Types.luau`, never `init.luau`, never in a cycle.

**A kind module is the one exception** (`AbilityService/Kinds`, `AbilityController/Kinds`, `WeaponService/Spells`,
`EventsService/Kinds`, `EventsController/Kinds`): the code behind one value of a data field (`TAbility.Kind`,
`TGun.Spell`) or one member of a family (each of the run's events), picked by `init.luau` from a table of them
and answering a contract in the folder's `Types.luau`. It owns its own state and listens to its own network events and
the signals only it needs; `init.luau` still owns every Ignis lifecycle and the frame step, and hands them on through
the contract (`Step`, `Clear`, `PlayerLeft`). A kind never requires `init.luau` or another kind; what kinds share goes
in a leaf beside them (`AbilityController/Local`, `Cues`, `EventsService/Shares`). **A family of things is kinds under
one system, never a Service or Controller each**: the Services and Controllers folders hold only systems (Architecture.md,
"Where a kind lives").

This is the rule for new splits. The 1000-line Controllers already in the tree (`EnemiesController`) are not a bug to
fix in passing.

### Dependencies

- Point one way. If B requires A, A never requires B, at the top or lazily. Shared **state** goes in a leaf module both
  require; a **trigger** becomes a signal on A that B subscribes to (reuse an existing one first; never a signal with a
  single subscriber).
- Per-player and per-character setup and cleanup go through the Ignis lifecycles, not hand-wired `Players` connections.

### Trusting the client

Blink checks the **types** a client sends, not the **claim**. Every server `.On` handler starts from the sender's own
character entity and guards, one line each, that the request is possible now: has a character, holds the weapon, is
not downed, is in range, owns the thing, can pay. A handler that checks nothing says why in a comment (a cosmetic
relay, like `PlayerSync.CameraSync`).

- Never take a player, a currency amount, a damage figure or a result from the client. Take the intent (`slot`,
  `abilityId`, `choice`) and work the rest out on the server.
- **A point from a client goes through `Utils/isRealPoint` first** (an infinite aim stopped the crowd for a whole run, a
  far one froze the server). A wait or a pause a client asks for has a limit when anybody else is held by it.
- Where a body is, is its client's word: `bodyWatch` (Game place) puts back one flying or out of the crowd's reach and
  takes its run off the boards. A new move that flies over 14 studs for more than 3 s, or runs over 60 studs a second,
  has to be let through there.
- Check a document's cache for nil in every handler, and never hold one across a yield: the player may have left and
  the document closed meanwhile.

## Naming Conventions

- **Folders/Modules/Classes/Functions:** `PascalCase`. **Variables:** `camelCase`. **Constants:** `CONSTANT_CASE`.
- **Types:** `TPascalCase` (`TBulletState`). **Enums:** `EPascalCase` (`EGameState`).
- **Booleans:** prefix `is`, `has`, `can` or `should`. **Async:** suffix `Async`.
- **Acronyms** as words (`HttpService`, not `HTTPService`). **Units** in the name (`speedStuds`, `timeoutMs`, `yawDeg`).
- Name things for what they are, not how they are used: `Catalog`, not `ShopHelper`.
- No abbreviations beyond the universal ones (`id`, `ui`, `dt`, `vfx`, `hrp`).
- **Files:** components/classes `PascalCase.luau`; utils `kebab-case.luau` or `camelCase.luau`.
