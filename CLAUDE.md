# Blood in the Water

## What this is

WoW AddOn (Retail `## Interface: 120105` + WoW Forever `16001`, see "WoW Forever" below). Druid-only, Cat Form-only energy
bar with combo points, target-debuff/player-buff/cooldown-buff icon rows.
Everything is an addon-owned frame or Blizzard's `AuraContainer`/`AuraButton`
API — never Blizzard's own Cooldown Manager (CDM) frames. Config via `/bitw`.

No build system, no tests, no lint config. Validation is entirely in-game
(`/reload`, watch for red error text).

## Files

- `BloodInTheWater.toc` — metadata, load order (`Libs\embeds.xml`, then `UI\Widgets.lua`, then `BloodInTheWater.lua`, then `Options.lua`)
- `UI/Widgets.lua` — internal UI library for the options window (see "Options window" below)
- `BloodInTheWater.lua` — addon logic: lifecycle, frame creation, aura rows, events
- `Options.lua` — the options window built with `UI/Widgets.lua` (`Addon:SetupOptions()`, `Addon:OpenConfig()`, `Addon:RefreshOptions()`)
- `Libs/embeds.xml` — include list for the embedded libraries (see Framework); the libs themselves are not checked in
- `Media/` — bundled font (`Cabin.ttf`), statusbar texture (`Smooth.tga`), energy bar border (`PlainBorder.tga`), addon icon (`bitw_logo.png`)
- `.pkgmeta` — packager config (BigWigsMods/packager, used by `.github/workflows/`); fetches the `Libs/` externals, excludes `CLAUDE.md`/`README.md` from release zips
- `BloodInTheWater_Changes.log` — full changelog history; `CHANGELOG.md` — packager-facing mirror of only the current unreleased entry block (see Changelog Workflow below)

Options.lua is a separate Lua chunk — it has no access to BloodInTheWater.lua's
`local`s. It re-fetches the addon via `LibStub("AceAddon-3.0"):GetAddon(...)`
and re-declares `LSM`. Anything BloodInTheWater.lua needs Options.lua to read
or call must be a field/method on `Addon` (e.g. `Addon.previewModeActive`,
`Addon:RefreshComboPoints()`), never a bare `local`. The one exception is the
UI library: `UI/Widgets.lua` puts it on the addon's private namespace table
(`local _, ns = ...; ns.UI`), which Options.lua reads the same way.

## Framework

Ace3 (`AceAddon-3.0`, `AceEvent-3.0`, `AceConsole-3.0`, `AceDB-3.0`) and
`LibSharedMedia-3.0`, plus their dependencies `LibStub` and `CallbackHandler-1.0`, are **embedded** via `Libs/embeds.xml` (loaded first in
the `.toc`). The options UI no longer uses Ace3 (`AceConfig-3.0`, `AceConfigDialog-3.0`, `AceDBOptions-3.0`,
`AceGUI-3.0` were dropped) — see "Options window". No `RequiredDeps`/`OptionalDeps` — a missing standalone Ace3
addon once disabled BitW in-game. `LibSharedMedia-3.0` is still accessed with
`LibStub("LibSharedMedia-3.0", true)` and guarded with `if LSM`.

The bundled `Media/` files are registered with LSM under the keys `Cabin`
(font), `Smooth` (statusbar), `PlainBorder` (border) — the `Defaults` values.
The same files double as fallback (`FALLBACK_FONT_PATH`,
`FALLBACK_BAR_TEXTURE_PATH`, `FALLBACK_BORDER_PATH`) whenever a saved key isn't
registered (e.g. the SharedMedia addon that provided it got disabled). A new
bundled asset needs an LSM registration **and** a fallback constant.

`Libs/` is git-ignored (except `embeds.xml`); the packager fills it from the
`externals:` in `.pkgmeta` (short form = trunk HEAD). For
local in-game testing, `Libs/` must be filled by hand from the same sources —
adding a lib means updating both `.pkgmeta` and `Libs/embeds.xml`.

## WoW Forever

"WoW Forever" is Blizzard's official Classic-rules client on the modern (Midnight-era) engine: it reports
`WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (18, Blizzard's internal name; `WOW_PROJECT_MAINLINE` only in the
first beta builds, changed with beta patch 1.60.1 / build 70170 — the constant exists only on Forever, so
check it for `nil` first) and `GetClassicExpansionLevel() == 0` (Vanilla), Interface `16001`
(in the TOC's Interface line next to Retail's), and has AuraContainers, secret values, `C_Spell`,
`C_UnitAuras`.

**Implemented**

- `Addon.IS_FOREVER` (`WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`) picks the spell set. `Options.lua` reads it
  plus `Addon:IsSlotUsed(row, i)` / `Addon:HasComboPointBuffer()` to hide rows that don't exist there.
  If Forever ever shows Retail-only rows (Moonfire, Predatory Swiftness) or empty icons (e.g. Berserk in
  Config Mode), check `IS_FOREVER` first — Blizzard already changed the project ID once, which silently
  switched the whole addon to the Retail spell set:
  `/run print(LibStub("AceAddon-3.0"):GetAddon("BloodInTheWater").IS_FOREVER, WOW_PROJECT_ID)`.
- Spell IDs live in `SPELL_SETS` (`RETAIL` / `FOREVER`); each slot is a **list** of aura IDs because every
  Classic rank of Rake/Rip has its own ID. An empty list = unused slot (container/preview disabled, Options
  row hidden). `DEBUFF_SPELL_SETS` etc. are the precomputed `includeSpellIDs` sets.
- Forever tracks: Rake (1822, 1823, 1824, 9904), Rip (1079, 9492, 9493, 9752, 9894, 9896), Faerie Fire
  (770, 778, 9749, 9907 — its own debuff slot 4, empty on Retail, just as Moonfire's slot 3 is empty on
  Forever; default position between Rake and Rip, same spot as Moonfire's since only one exists per client;
  Faerie Fire (Feral) 16857/17390-17392 doesn't exist on Forever, Wowhead "Entity not found"; in-game not yet
  verified), Clearcasting (16870 — the proc buff; 16864 is the Omen of Clarity talent). Not there:
  Moonfire (not tracked — not used in the Cat Form rotation), Predatory Swiftness, Tiger's Fury and Berserk
  (both abilities were removed from Forever; former IDs 5217 / 417141 no longer tracked), Incarnation, combo
  point overflow buffer. Forever's `cooldowns` list is empty, so no cooldown container/preview frame exists
  there (all loops run over `NUM_COOLDOWN_BUFF_SLOTS = 0`) and the whole Cooldowns tab is hidden (not yet
  verified in-game).
  All IDs checked against Wowhead Forever: `https://nether.wowhead.com/forever/tooltip/spell/<id>` returns
  JSON whose `buff` field is the aura the spell applies (same ID). Plain `www.wowhead.com` is
  Cloudflare-blocked for scripts.
- Player power is a secret value in combat (`UnitPower("player", ...)`, confirmed live in Cat Form/combat on
  Forever — the one time this bar shows). `GetComboPoints("player", "target")` is just as secret when called
  from this addon's (tainted) code — confirmed live; an earlier `/run print()` test that saw a plain number ran
  untainted and is not comparable. `RefreshComboPoints` therefore never compares/branches on the value: it
  shows it via `SetText` (C-side sink) directly, and colors it unconditionally via
  `UnitPowerPercent("player", 4, false, curve)` with a step `ColorCurve` whose breakpoints are the 0/1-3/4/5+
  tiers expressed as percent-of-max — no secret/plain branch. **Not** `LuaColorCurveObject:Evaluate(cp)` — `Evaluate` takes the secret `cp` as an explicit Lua
  argument and is only `SecretArguments="AllowedWhenUntainted"`, so it throws the instant it's called in
  combat (confirmed live: "Secret values are only allowed during untainted execution for this argument").
  `UnitPowerPercent` reads the secret power value and evaluates the curve entirely C-side instead, so the
  secret number never crosses into Lua as an argument — same pattern as `UnitHealthPercent(unit,
  true, curve)` for health colors, not a curve's own `:Evaluate()`. No
  `C_CurveUtil`/`Enum.LuaCurveType` existence guard — confirmed present on both supported clients (Retail
  120100 and Forever 16001, both Midnight-engine; checked in `/bitwdebug`'s API table).
- Combo point **count** source differs per client: Retail reads `UnitPower("player", 4)` (shared across
  targets since patch 6.0.2); Forever reads `GetComboPoints("player", "target")` — confirmed live (former
  `/bitwcp` probe, see Debugging) that Forever's `UnitPower("player", 4)` does not reset on a target switch, so the count stuck at the
  previous target's value. The **color** still comes from `UnitPowerPercent` (i.e. `UnitPower`) on both
  clients — the only secret-safe curve sink; there is none for `GetComboPoints`. Under Vanilla rules only one
  target holds combo points, so both agree whenever the count is > 0; they only diverge right after a target
  switch. `Addon:OnTargetChanged` therefore re-runs `RefreshComboPoints` (on every client — no power event is
  guaranteed on a target switch) and, on Forever, then forces the plain `db.profile.cpColor0` color (a fresh
  target is always at 0); the next combo-point event overwrites it correctly.
- The combo point reset on a Forever target switch can arrive via `UNIT_POWER_UPDATE` instead of
  `UNIT_POWER_FREQUENT` — both are registered, same handler (`OnPowerUpdate`).
- `COMBO_TARGET_CHANGED` (Forever-only, no payload; registered behind `IS_FOREVER` → `Addon.OnComboTargetChanged`
  → `RefreshComboPoints`) fires when the **unit holding the combo points** changes: on the first point built on an
  enemy (e.g. combat start), when points move to a new enemy, and when they are lost (enemy dies / combat ends).
  It does **not** fire on a plain target switch — `PLAYER_TARGET_CHANGED` alone never triggered it (confirmed in
  logs; web descriptions claiming "fires when you target a new enemy" are wrong). Gap it closes: 1 CP on A, switch
  to B, build 1 CP on B → count stays 1 → 1, so **no** `UNIT_POWER_*` fires for `COMBO_POINTS` (only
  `COMBO_TARGET_CHANGED` plus `UNIT_POWER_UPDATE(ENERGY)`); without it text and color stayed at
  `OnTargetChanged`'s 0 / `cpColor0` until the next point. At that moment `UnitPower` already holds the new
  combo target's count, so the `UnitPowerPercent` color is correct again. `OnTargetChanged`'s refresh +
  `cpColor0` override stay (the event isn't a target-switch signal). Source: Blizzard's
  `Blizzard_UnitFrame/Camelot/TargetBoundComboPointBar.lua` (mixin of both the Rogue and Druid bars: "Moving
  points to a new target keeps the same count, so no power event fires"). Behavior verified live 2026-11-08 with
  a Rogue in Threat Plates (event logs); Druid uses the same mixin, BitW's own handler not yet tested in-game.
- Side note from the same Threat Plates test: there, `GetComboPoints("player", "target")` returned plain numbers
  in open-world combat from tainted addon code, never secret. BitW's live secret-value crash on it (see
  above) therefore likely depends on context (encounter/PvP/...) — keep the C-side-sink handling regardless.
- `GetShapeshiftFormID() == 1` (`CAT_FORM_ID`) is Cat Form on Forever too — confirmed in-game in Cat Form.
- Config Mode (preview with unused slots) works on Forever — confirmed in-game.
- Forever has the 12.1.5-era APIs this addon feature-detects: `AuraButton:AddAuraShownAnimation` (the proc burst
  plays on Clearcasting), the `UI-HUD-ActionBar-Proc-Start-Flipbook` atlas and `Region:SetRoundLayoutToNearestPixel`
  — all confirmed in-game, no Lua errors. `CustomAuraButtonSharedMixin` is **not** visible to addon code via `_G`
  (prints nil), so a `/run` check on it says nothing about the API — test on a real button/proc instead.
- `UNIT_COMBO_POINTS` does not exist on Forever; combo points arrive via `UNIT_POWER_FREQUENT`/
  `UNIT_POWER_UPDATE` (`COMBO_POINTS`), `PLAYER_TARGET_CHANGED` and the `PLAYER_REGEN_*`/shapeshift-driven `OnShapeshift` refresh (the old 0.5s
  `Bar.stateTicker` was removed).
- SavedVariables not loading on some Forever clients is a known client bug
  — not addon-fixable. Deliberately no workaround here; don't add one.
- The auras really do show up under the Forever IDs listed above (multi-ID `includeSpellIDs` filters, incl.
  in combat) — confirmed in-game.
- Options tabs (hidden rows: Moonfire, Predatory Swiftness, stack text, overflow buffer, Incarnation text) —
  confirmed in-game.
- The Pandemic glow never triggers under Vanilla rules — confirmed in-game (Rake/Rip run their full duration,
  glow never shows). Its Options row (label, color, style; Debuffs tab) is
  hidden with `function() return Addon.IS_FOREVER end` — the underlying `CreatePandemicGlow`/
  `AddPandemicRegion` machinery is left in place (harmless, Blizzard's own Shown-state gate just never fires),
  only the now-pointless config UI is hidden.

**Still unverified in-game**:

- The whole options window (`UI/Widgets.lua`, the rewritten `Options.lua`) on both clients — only checked
  outside the game (syntax, luacheck, a mocked smoke test building every tab and firing every control).
- The Retail code paths after the spell-table refactor (`SPELL_SETS.RETAIL`, list-based `includeSpellIDs`) —
  no Retail regression test done yet.

## Options tabs (Options.lua, in order)

1. **Energy Bar** — Appearance (texture/color, border texture/color/thickness/inset, background color, font size), Layout (size/position)
2. **Combo Points** — Appearance (per-count colors, font sizes), Layout (position, overflow buffer — hidden on Forever)
3. **Icons** — shared icon size/typeface/countdown-font-size across all rows
4. **Debuffs** — Rake/Rip/Moonfire/Faerie Fire (Moonfire hidden on Forever, Faerie Fire hidden on Retail) row layout Label | Show | X | Y (one grid column each) — Show toggle only for the optional slots Moonfire/Faerie Fire, Rake/Rip always shown with an empty `Label` in that column (`debuffEnabled[i]`, checked via `Addon:IsDebuffSlotShown` for both the real container and the Config Mode preview; `UI.Form` has no `disabled`, so the offsets stay editable while off) + position, countdown color, Pandemic Glow (color + Simple Border/WoW Border style; its 3 widgets hidden on Forever, no pandemic mechanic there)
5. **Proccs** — Clearcasting/Predatory Swiftness position, countdown color, Proc Animation toggle (12.1.5+ `AddAuraShownAnimation`), stack-count text position (Predatory Swiftness and stack text hidden on Forever)
6. **Cooldowns** — tracked-spells info text; Appearance (show icon, show bar, countdown color, per-spell bar colors, bar texture, border texture/color/thickness/inset, background color); Layout (column position, row spacing, bar width/height/gap, icon-on-right) (Tiger's Fury, Berserk/Incarnation sharing one slot since the talents are mutually exclusive; the tab isn't created at all on Forever, which tracks no cooldowns)
7. **Profiles** — own tab on AceDB's API: switch (`db:SetProfile`), create (an unknown name in
   `SetProfile`), copy from / delete / reset (each behind a confirm popup). `AceDB:New(..., true)` → every
   character starts on the shared `"Default"` profile; all profiles are available to all characters.
   `DeleteProfile` fires no refresh callback, so that tab calls `Addon:RefreshOptions()` itself.

Plus a Config Mode button in the bottom button bar (bottom right; the header holds the tabs); its label switches
between "Enable Config Mode" and "Disable Config Mode" (refreshed through `win.onRefresh`).

## Options window

`UI/Widgets.lua` is an internal UI library written for this addon from Blizzard's own UI elements only —
templates, mixins, atlases, Blizzard textures; no art of its own and no other addon's assets/code (an earlier
attempt adapted OneForAll's GPL widgets and art; that must not come back — BitW is "All Rights Reserved").
Plain addon-owned frames only — no secure templates, so the window can't become protected in combat.

Every template used was checked in the local `wow-ui-source` copies (Retail live 12.1.5.70688, Forever
1.60.1.70707, `C:\Users\Ich\Documents\WoW\ThreatPlates\Libraries`). Forever loads the **Mainline** variants
(`[Family]` = Mainline: its `Blizzard_SharedXML` has only `Mainline/` + `Camelot/` overrides), so the files are
the same on both clients unless noted:

| Element | Template / API | Defined in (both clients) |
| --- | --- | --- |
| Window | `ButtonFrameTemplate`, `ButtonFrameTemplate_HideButtonBar`, `SetTitle`, `SetPortraitToAsset` | `Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml/.lua`, `PortraitFrame.lua` |
| Tabs | `PanelTopTabButtonTemplate` (inherits `PanelTabButtonTemplate`; anchored like `Blizzard_Wardrobe.xml`), `PanelTemplates_SetNumTabs`/`SetTab` | `Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml/.lua` |
| Scrolling | `ScrollFrameTemplate` (creates a `MinimalScrollBar`, wires the wheel via `ScrollUtil`) | `Blizzard_SharedXML/SecureUIPanelTemplates.xml/.lua`, `Mainline/ScrollDefine.lua` |
| Slider | `MinimalSliderWithSteppersTemplate` (`Init`, `RegisterCallback(...Event.OnValueChanged)`) | `Blizzard_SharedXML/Shared/Slider/MinimalSlider.xml/.lua` |
| Drop-down | `WowStyle1DropdownTemplate` (`DropdownButton`), `SetupMenu`, `CreateRadio`, `SetScrollMode`, `AddInitializer`, `SetDefaultText` | `Blizzard_Menu/Mainline/MenuTemplates.xml`, `DropdownButton.lua`, `Menu.lua`, `MenuTemplates.lua` |
| Checkbox | `UICheckButtonArtTemplate` + own label | `Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml` |
| Buttons | `UIPanelButtonTemplate` | `Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml` |
| Text/value input | `InputBoxTemplate` | `Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml` |
| Color | `ColorSwatchTemplate`, `ColorPickerFrame:SetupColorPickerAndShow` | `Blizzard_SharedXMLBase/ColorSwatch.xml/.lua`, `Blizzard_ColorPickerFrame/Mainline/ColorPickerFrame.lua` |
| Confirm dialog | `DialogBorderTemplate` (NineSlice layout `Dialog`) | `Blizzard_SharedXML/Shared/Dialog/DialogTemplates.xml`, `Mainline/NineSliceLayouts.lua` |
| Section divider | atlas `Options_HorizontalDivider` (used by `Blizzard_AddOnList/AddonList.xml`) | — |
| Settings page | `Settings.RegisterCanvasLayoutCategory`/`RegisterAddOnCategory` | `Blizzard_Settings_Shared/Blizzard_Settings.lua` |

Choices and their reasons:

- `UICheckButtonArtTemplate` instead of `UICheckButtonTemplate`: the latter's label is `name="$parentText"`,
  which leaks one global per checkbox. `ButtonFrameTemplate` does the same for `Bg`, `CloseButton`, `Inset`,
  `Portrait`, `TitleText` — unavoidable, but they all hang off the window's own name
  (`BloodInTheWaterOptionsBg`, ...). An unnamed `ButtonFrameTemplate` would likely be worse: `$parent` is
  understood to fall back to the first named ancestor (`UIParentBg`, ...) — not verified in-game.
- Own confirm dialog instead of `StaticPopupDialogs`: StaticPopup's frames are shared with Blizzard's own
  popups and an addon-defined popup taints them; this addon keeps everything it shows addon-owned.
- `DropdownButtonMixin:OnLoad_Intrinsic` already calls `EnableMouseWheel(false)` (its wheel handler would
  rotate the selection), and `MinimalSlider` has no wheel script — so the wheel always scrolls the page.
- The window portrait is the Cat Form spell icon (`C_Spell.GetSpellTexture(768)`), not the addon logo.
- Forever-only differences in these files are gamepad/focus additions (`FocusFramesInterfaceMixin`,
  `SmartNavigation`) — the window's `OnShow`/`OnHide` are therefore hooked, never replaced.

- `UI.Window` — `ButtonFrameTemplate`, movable by the title bar, strata `HIGH` (Blizzard's `ColorPickerFrame` is
  `DIALOG` and must open on top), tabs sit on top in the header (right of the portrait), version line and Config Mode button in the bottom button bar (`ButtonFrameTemplate_ShowButtonBar`). Its frame is the addon's only named frame
  (`BloodInTheWaterOptions`): `UISpecialFrames` needs the name so Escape closes it (and the confirm dialog with
  it). Tabs build their page on first open; the window reopens on the last tab.
- `UI.Form` — the AceConfig replacement: `Section(title)` and `Row({controls}, hidden)` on a 4-column grid
  (`span` = columns). Controls: `Range` (slider + value box; type a value and Enter), `Select` (drop-down,
  sorted, optional LSM preview), `Color` (opens `ColorPickerFrame:SetupColorPickerAndShow`), `Toggle`,
  `Label`, `Text`, `Button`, `Input`. Specs keep AceConfig's shape: `name`, `desc` (tooltip), `get`, `set`,
  `hidden`, `min`/`max`/`step`/`isPercent`, `hasAlpha`, `values`.
- Rows always line up on one "control line"; a row or a single control with `hidden()` closes the gap.
  `Form:Refresh()` re-reads every `get()` and re-runs `hidden()` — on tab show and on `Addon:RefreshOptions()`.
- Sliders deliberately take no mouse wheel: the pages scroll, and the wheel must scroll the page.
- `Options.lua` helpers: `Value(key, after, spec)` / `Color(tbl, after, spec)` bind a spec to `db.profile`,
  `Offset(list, i, axis, ...)` binds an icon slot's X/Y, `MediaSelect(kind, key, after, spec)` an LSM list.
- Settings > AddOns gets a small canvas page (`Settings.RegisterCanvasLayoutCategory`) with an "Open Options"
  button — the options themselves live only in the window. `/bitw` toggles the window.

## Combat gating

Bar + every icon row hidden unless **both** in Cat Form (`GetShapeshiftFormID() ==
CAT_FORM_ID`, `CAT_FORM_ID = 1`) **and** in combat, or Config Mode is on
(force-shows everything). The condition lives in one place,
`ShouldShowInCombat()`, used by `Addon:OnShapeshift()` (Bar, combo points) **and**
the three `Update*ContainerFilters()` (all icon rows) — keep them in sync, don't
re-derive it per row.

"In combat" = `Addon.inCombat or InCombatLockdown()`. `Addon.inCombat` is set by
`Addon:OnCombatStarted()` (`PLAYER_REGEN_DISABLED`) and cleared at the top of
`Addon:OnCombatEnded()` (`PLAYER_REGEN_ENABLED`); `InCombatLockdown()` covers a
`/reload` mid-combat. Do not use `InCombatLockdown()` alone: with no polling, the
Bar and combo points stayed hidden in real combat while the icon rows showed
(tested in-game; the fix with `Addon.inCombat` was confirmed working — Bar,
combo points and all rows show in combat in Cat Form and hide on leaving Cat
Form or ending combat). The likely cause is `InCombatLockdown()` still being
false inside the `PLAYER_REGEN_DISABLED` handler; that part is not verified from
documentation.

State is purely event-driven (`UPDATE_SHAPESHIFT_FORM`, `PLAYER_REGEN_*`, aura/
target events). There is deliberately **no polling ticker** — the former
`Bar.stateTicker` (separate never-hidden frame, `OnUpdate` calling `OnShapeshift`
every 0.5s) was removed as unproven. Background, in case display problems
(Bar/rows stuck hidden or shown) ever show up in-game:

- The ticker's original rationale (a code comment) was that `PLAYER_REGEN_*`/
  `UPDATE_SHAPESHIFT_FORM` might be missed or reordered, e.g. by brief
  regen-enabled blips between back-to-back pulls. Never reproduced or
  confirmed. An earlier idea that `GetShapeshiftFormID()` returns the old form
  inside the event is **unverified speculation** (Blizzard's own tutorial
  handlers read it directly inside `UPDATE_SHAPESHIFT_FORM`). A ticker has to be
  its own never-hidden frame: a hidden frame gets no `OnUpdate`.
- Blizzard's own Personal Resource Display (checked against `wow-ui-source`
  live, `Blizzard_ClassNameplateBar_Druid.lua` / `DruidComboPointBar.lua` /
  `ClassResourceBarTemplate.lua`): the Feral combo bar shows when
  `UnitPowerType("player") == Enum.PowerType.Energy` — no form-ID check —
  and re-evaluates on `UNIT_DISPLAYPOWER`, `PLAYER_ENTERING_WORLD` and
  `PLAYER_TALENT_UPDATE`. No ticker/polling. Whether the PRD shows only in
  combat is an engine CVar matter, not visible in the Lua source.
- If display problems appear, two remedies to try: (1) reinstate the 0.5s
  ticker; (2) switch the Cat Form check to
  `UnitPowerType("player") == Enum.PowerType.Energy` and additionally register
  `UNIT_DISPLAYPOWER` (closer to Blizzard; also triggers for other Energy
  situations, so it changes behavior slightly).
- Config Mode's dummy countdowns are the one place that still needs a timer:
  `Addon:SetPreviewMode()` (called by the Options toggle — never flip
  `Addon.previewModeActive` directly) runs a 0.5s `C_Timer.NewTicker` calling
  `UpdatePreviewFrames` only while Config Mode is on, cancelled when it is
  turned off.
- Config Mode also force-shows the energy bar at a fixed half-max fill
  (`RefreshValue`/`UpdateBar`) instead of the player's real energy, same
  dummy-value reasoning as the other rows' preview frames. The floor for
  display only ever runs on this known-plain half-max number, never on the
  real `UnitPower` value in the non-preview branch — see the API-facts
  entry below on why flooring the real value crashed on a profile reset.

## Callbacks

Registered in `Addon:OnInitialize()`:

- AceDB `OnProfileChanged`/`OnProfileCopied`/`OnProfileReset` → `Addon:OnProfileRefresh()`
  (`UpdateBar()` + combo-point refresh + `Addon:RefreshOptions()` for the open options window).
  The Profiles tab only swaps the data, nothing repaints without this.
- AceDB `OnDatabaseShutdown` → `Addon:OnDatabaseShutdown()`. `PLAYER_LOGOUT` (also
  `/reload`) makes AceDB strip the defaults from `db.profile`; the handler
  unregisters all events, cancels the Config Mode timer and the LSM callback so
  nothing reads missing defaults afterwards.
- LSM `LibSharedMedia_Registered` → `Addon:OnMediaRegistered()`, debounced to one
  `Addon:RefreshMedia()` on the next frame (LSM fires it once per media entry,
  hundreds of times while other addons load). `RefreshMedia()` is also what
  `PLAYER_ENTERING_WORLD` runs.

`AuraContainer`s cannot be created during combat — creation is guarded by
`InCombatLockdown()` and retried from `Addon:OnCombatEnded()`.

## Critical WoW API facts

- Druid check: `select(2, UnitClass("player")) == "DRUID"`, top of `OnInitialize`/`OnEnable`.
- Energy: `UnitPower("player", 3)` / `UnitPowerMax("player", 3)` (talents raise the cap — always read max dynamically). Event: `UNIT_POWER_FREQUENT` for energy/combo point
  ticks; `UNIT_POWER_UPDATE` is registered too (same handler) because the Forever target-switch combo point
  reset can arrive only there.
- AceEvent has no `RegisterUnitEvent` — filter `unit == "player"` inside the handler.
- **Never touch Blizzard's own `EssentialCooldownViewer`/`BuffIconCooldownViewer`** — tainted their secret aura data and crashed the client when tried. Every row here is addon-owned or `AuraContainer`-based instead.
- Some aura fields (`applications`/`duration`/`expirationTime`) and, on Forever, `UnitPower("player", ...)`/`GetComboPoints` can be secret values — check `issecretvalue(...)` (file-local `IsSecret`) before comparing/`tostring`-ing (see `RefreshComboPointBuffer`), or avoid Lua-side handling entirely and only pass the value to C-side sinks (see `RefreshComboPoints`). Passing one straight to `SetText`/`SetValue` is fine.
- There is no safe way to read the player's own buff *aura* data (duration/applications) from plain addon code while in combat — confirmed in-game on two different APIs. `C_UnitAuras.GetPlayerAuraBySpellID` silently returns nothing (`RequiresNonSecretAura`'s `FailureMode` is `ReturnNothing`). `C_UnitAuras.GetAuraDataByIndex` instead hard-errors — `"Auras cannot be accessed when secret while tainted by 'BloodInTheWater'"` (`RequiresUnitAuraAccess`'s `FailureMode` is `Error`) — once this addon's own execution is tainted by something else (not root-caused). **Do not reach for `pcall` here** — it only trades a loud failure for a silent one; the feature stays broken in combat either way. `RefreshComboPointBuffer` (Überquellende Macht stacks) still has no fix and stays silently non-functional in combat for this reason.
- **`AuraButton:SetDurationBar(statusBar, options)` exists** (Patch 12.1.0+, alongside the already-used `SetDurationCooldown`) — confirmed by reading `Blizzard_AuraContainer/Blizzard_CustomAuraButton.lua` directly (local `wow-ui-source-live` checkout), not by any API lookup tool, wiki search, or web search, all of which missed it entirely. It marks the StatusBar's value secret (`AddSecretAspect(Enum.SecretAspect.BarValue)`) and keeps calling `statusBar:SetTimerDuration(auraDuration, interpolation, options.direction)` from Blizzard's own secure code (`ApplyDurationBar`) on every update — the addon never reads a duration, so it works in combat exactly like the Cooldown ring does. This is the row's actual fix: it tracks the buff's own remaining duration again (not spell cooldown — that was a wrong-metric dead end, and polling `C_UnitAuras` directly for the duration was a broken-in-combat dead end, see above). `CreateCooldownBuffContainers` builds one single-spell `AuraContainer` per tracked spell (not one shared pool) specifically so each AuraButton has a stable identity for its fixed bar color (`cooldownBuffBarColors`) — see `AttachCooldownBuffBar`. When hunting for a similarly-missing AuraButton method again, grep `Blizzard_CustomAuraButton.lua`'s `CustomAuraButtonSharedMixin` directly rather than trusting external tooling.
- `BackdropTemplateMixin:SetBackdrop` doesn't reliably recompute a live-shown border in place — `SetBackdrop(nil)` then rebuild the full table on every change (see `Addon:ApplyBarAppearance()`). Don't "fix" a stuck border via `Hide()`/`Show()` toggling — caused a runaway recursive layout loop (OOM crash) once.
- **`backdropInfo.insets` only ever repositions the backdrop's own "Center" bg region, and only when `bgFile` is set** — confirmed by reading `Blizzard_SharedXML/Backdrop.lua`'s `ApplyBackdrop` directly (`if self.backdropInfo.bgFile then` gates the entire inset calculation; the edge/corner pieces are never affected by insets at all). Neither bar's border ever sets `bgFile` (a separate addon-owned texture is used instead), so passing `db.*BorderInset` through `SetBackdrop`'s `insets` table did literally nothing — the "Border Position (Inset)" option had no effect, at any value, confirmed in-game. Fixed by dropping `insets` from both `SetBackdrop` calls entirely and instead resizing/repositioning a dedicated border frame around the bar: the energy bar's border now lives on its own `Bar.bg.border` frame (parented to `Bar.bg` so Show/Hide cascades), separate from `Bar.bg` itself, which stays a fixed size exactly matching `Bar` and carries only the Bar Background Color panel (`Bar.bg.bgTex`) — sharing one frame for both border and background panel made the background panel grow/shrink with the inset too, confirmed in-game. The cooldown-buff bars already had this separation (`auraButton.BarBg` always `SetAllPoints(bar)`, independent of `auraButton.BarBorder`); only `LayoutCooldownBuffBar` needed a new `inset` parameter, plus matching creation/live-reapply changes for the Config Mode preview frame.
- **`math.floor`/similar Lua-side arithmetic on a value from `UnitPower`/aura data is unsafe even outside combat and even on the player's own non-aura power number** — confirmed in-game: `AceDB`'s `ResetProfile` fires `OnProfileRefresh` → `UpdateBar` through a call chain crossing other addons' own embedded Ace3 libraries (seen in the traceback: `BetterBags/libs/AceDB-3.0`, `AdvancedInterfaceOptions/.../AceConfigDialog-3.0`), which left execution secret-tainted and made `UnitPower("player", 3)` return a secret number well outside of combat and with no aura involved at all — "attempt to perform numeric conversion on a secret number value" from `math.floor`. `SetValue`/`SetText` both accept a secret number fine as C-side sinks; only reading/converting it in Lua is the problem. `UpdateBar`/`RefreshValue` now only ever floor the plain Config Mode half-max dummy value, passing the real value straight through unmodified.
- **Never call `SomeFrame:SetBackdrop({...})` (a full rebuild, not just `SetBackdropBorderColor`) on a plain frame from inside the same function call that also touches a real secure `AuraButton`'s own Set* methods** (e.g. `SetPixelSnappedSize(auraButton, ...)`, formerly `PixelUtil.SetSize`) — confirmed in-game, reproduced twice: `Blizzard_SharedXML/Backdrop.lua: attempt to perform arithmetic on local 'width' (a secret number value, while execution tainted by 'BloodInTheWater')`, thrown from `ApplyCooldownBuffBarBorder`'s `SetBackdrop` call inside `ReapplyLiveAuraButtonSettings`'s per-button loop. Replacing `PixelUtil.SetSize` (Lua-side `GetEffectiveScale` arithmetic) with the native `SetPixelSnappedSize` did **not** fix it either — re-tested 2026-10-17, same error at combat end (`OnCombatEnded` → `ReapplyLiveAuraButtonSettings`). Switching the plain frame to an explicit `SetSize` + single anchor point (instead of two-opposite-corner anchoring to a `SecretAspect`-bearing frame) did **not** fix it — the real cause isn't the frame's own anchoring, it's that touching the secure `auraButton` earlier in the same Lua call taints the rest of that call's execution, and Blizzard's backdrop code then defensively treats *any* frame's width it reads as secret, regardless of whose frame it is. `CreatePandemicGlow`'s "custom" style already had the actual safe pattern: a full `SetBackdrop` only once, at creation, inside `InitializeAuraButton`'s own `securecallfunction` wrapper; every live reapply after that only calls `SetBackdropBorderColor` (color never needs the width-computing codepath). `ReapplyLiveAuraButtonSettings`'s cooldown-buff-bar border reapply follows the same rule now — Border Texture/Size/Inset changes only reach already-pooled buttons after `/reload`; only Border Color applies live.
- A freshly (re)built backdrop's border can settle back to full alpha a frame after `SetBackdrop` returns — reapply `SetBackdropBorderColor` once more via `C_Timer.After(0, ...)` to win that race (see `ApplyBarAppearance`).
- LSM-registered media from other addons may not exist yet at this addon's own load — re-apply LSM-dependent visuals on `PLAYER_ENTERING_WORLD` too (`Addon:OnPlayerEnteringWorld`).
- AuraButton sizing goes through `SetPixelSnappedSize` (native `SetRoundLayoutToNearestPixel(true)` + `SetSize`,
  `PixelUtil.SetSize` fallback — PixelUtil is deprecated since 12.1.5). Never read `GetRoundLayoutToNearestPixel()` on
  an AuraButton: it returns a secret boolean to this addon's tainted execution and the `if` throws — confirmed in-game.
  The setter is just called unconditionally every time.
- AuraButton animation triggers (12.1.5+, `AddPandemicActiveAnimation` for the WoW Border glow, `AddAuraShownAnimation`
  for the proc burst): the group's parent and every animation's target must be the button or a descendant (set
  `SetTarget` explicitly). After the hand-over the group is locked (no `CreateAnimation`/`IsPlaying`, no target change,
  no reliable `OnFinished` chaining) and the targets' Alpha/VertexColor/TexCoords become secret — so build everything
  first, and toggle an option by changing the animation's own values (e.g. alpha steps pinned to 0 = no-op), never by
  removing it. Feature-detect the method.
- The proc burst (`CreateProcBurst`) rebuilds the first half of Blizzard's action-bar spell alert
  (`ActionButtonSpellAlertTemplate`, `Blizzard_ActionBar/Shared/ActionButtonSpellAlerts.xml`): the one-shot flipbook
  `UI-HUD-ActionBar-Proc-Start-Flipbook` (0.7s). Blizzard's follow-up looping glow (`UI-HUD-ActionBar-Proc-Loop-Flipbook`)
  was built and tested, then dropped as too eye-catching. No Config Mode preview (a one-shot has no static look).
- Real `AuraButton`s are secure/pooled: `InitializeAuraButton` runs exactly once per physical button, ever. Live setting changes re-run the same `Set*` calls via `Addon:ReapplyLiveAuraButtonSettings()` (icon size/font/color) — only while `InCombatLockdown()` and `C_Secrets.ShouldAurasBeSecret()` are both false, retried from `OnCombatEnded` and `PLAYER_ENTERING_WORLD`. Anything not covered there won't update live on existing buttons until `/reload`.
- `InCombatLockdown()` alone does **not** tell whether an `AuraButton` may be touched. Blizzard sets `DenyTaintedAccessWhenAurasAreSecret` on each button after its initializer has run, so `InitializeAuraButton` is fine, but afterwards the button is a forbidden object to addon code whenever auras are secret — including out of combat in an active PvP match (`Enum.AddOnRestrictionType.PvPMatch`; M+ and encounters are restriction types too). Seen in-game in a battleground: `calling 'SetRoundLayoutToNearestPixel' on bad self (Attempt to access forbidden object from code tainted by an AddOn ...)` from `PLAYER_ENTERING_WORLD`, also after `/reload`. The `ShouldAurasBeSecret` guard that fixes it is not yet confirmed in-game.
- `AddPandemicRegion(region)` marks only the region's **Shown** state secret (`AddSecretAspect`) — color/size/blend stay addon-controlled always. Accepts any Region (Frame or Texture).
- The default `CooldownFrameTemplate` swipe is circular, not square — this is standard WoW behavior for aura/buff icons everywhere (target frame, unit frames all do the same), not a bug to fix.
- The main icon's spell-icon art has a thin border baked into the texture file itself — crop it with `SetTexCoord(0.08, 0.92, 0.08, 0.92)` (see `InitializeAuraButton`/`CreateIconFrame`), otherwise it shows through whenever the cooldown swipe doesn't happen to cover the edge.

## Conventions

- File-global variables: UpperCamelCase (`Addon`, `Bar`, `Defaults`).
- Local variables inside functions: lowerCamelCase.
- All code and comments: English only.
- No global (non-`local`) Lua variables except methods on `Addon`. The Addon
  Compartment entry is registered at runtime via
  `AddonCompartmentFrame:RegisterAddon` (`Addon:RegisterAddonCompartment()`,
  Druids only) — deliberately **not** via the TOC's `AddonCompartmentFunc`,
  which would list it for every class. Forever has an Addon Compartment too;
  confirmed in-game that a Warrior gets no BitW entry and a Druid's entry
  opens the options.
- Non-Druids: `OnInitialize` registers only `/bitw` (→ `Addon:PrintDruidOnly()`,
  a chat notice) and returns; no DB, frames, options or compartment entry.
- When two code paths do near-identical setup for different widget types
  (e.g. `InitializeAuraButton` for real secure `AuraButton`s vs.
  `CreateIconFrame` for plain preview/Config-Mode frames), a fix to one's
  visuals usually belongs on both — they're commented to cross-reference each
  other for this reason. Check both before considering a visual fix done.
- When modifying the database schema: update `Defaults` in `BloodInTheWater.lua`
  **and** the matching control in `Options.lua`'s `Build*Tab` functions.

## Changelog Workflow

Two files must stay in sync for every user-facing change:

- `BloodInTheWater_Changes.log` — full project history; new version blocks/entries are prepended at
  the top:

  ```text
  ------------------------------------------------------
  <version> (<date YYYY-MM-DD>)
  ------------------------------------------------------
  * Entry one.
  * Entry two [GH-NNN].
  ```

- `CHANGELOG.md` — mirrors **only** the entries of the current unreleased (top) version block in
  `BloodInTheWater_Changes.log`; keep its heading as `# @project-version@ (@build-time@)` —
  the packager fills `@project-version@`, while `@build-time@` is our own placeholder that the
  release workflow (`_package_release.yml`) replaces with the build date via `sed` (and fails the
  run if it is missing). The `.log` keeps literal dates, it is not touched.

Entry format: one `*`-bullet per logical change, starting with a capitalized past-tense verb (`Fixed`,
`Added`, `Changed`, `Removed`, `Updated`; use `Hopefully fixed` when the fix is unverified), ending with
a period. Reference GitHub issues/PRs as `[GH-NNN]` or `[PR GH-NNN by author]` (CurseForge comments
are disabled — feedback goes through GitHub Issues/Discussions), placed right before the final
period — never invent reference numbers.

Wording:

- Lead with the user-visible symptom in plain, player-facing language (e.g. "a Lua error", "the combo
  point overflow buffer not clearing"), never with the internal fix or code change.
- Optionally add root cause with a `, caused by ...` clause, phrased in terms of WoW/Blizzard behavior
  (a client-side API change, a secret-value restriction, a specific patch) — never in terms of this
  addon's internal functions, files, or variables.
- Two recurring shapes: `Fixed a Lua error when <doing X>, caused by <Y>.` and `Fixed a bug where
  <symptom>, caused by <Y> [ref].`
- One bullet per independent change, even closely related ones.

If the last released tag matches the current top version block, start a **new** version block
(incremented patch version, today's date) before adding the entry; otherwise append to the existing
top (unreleased) block.

## Debugging

Both debug commands below are **disabled**: their `RegisterChatCommand` lines in `Addon:OnInitialize()` are
commented out, the handler code is still in place. Uncomment those two lines to use them again.

`/bitwdebug` → `Addon:DebugCheck()` — full WoW Forever compatibility report (client signals, API
availability, Cat Form detection, energy/combo-point sources, event registration, spell-ID existence,
assets, AuraContainer state), ending with `Addon:DebugDumpDebuffs()` — the
target-debuff `AuraContainer` pipeline state (spell IDs, Cat Form, target, combat lockdown, pool frame
counts) for diagnosing a "no icon showing" report. `/bitwdebug live [seconds]` counts which events
really fire during a window.

`/bitwauras` → `Addon:ToggleAuraWatch()` — toggles a watcher that prints spell ID + name of every new
aura on the player (HELPFUL) / target (own HARMFUL) to chat; used to find the per-rank aura IDs of
Rake/Rip/Tiger's Fury/Clearcasting on WoW Forever. **Only works out of combat** — confirmed live
on Forever that `C_UnitAuras.GetAuraDataByIndex` throws immediately at index 1 in combat
("Auras cannot be accessed when secret while tainted by 'BloodInTheWater'"), because the whole call
chain (slash command → `AceConsole` → this addon's code) is addon-tainted; it's not a partial degrade to
`<secret>` fields, the call itself is refused. `ScanWatchedAuras` wraps the call in `pcall` and prints a
one-line "aura data inaccessible" notice instead of crashing, then stops that unit's scan. Training
dummies do **not** give an out-of-combat window on Midnight/Forever — confirmed live that hitting one
still flips `PLAYER_REGEN_DISABLED` (contrary to older-expansion behavior), so `/bitwauras` can't capture
a harmful-spell aura ID that way either. For a harmful spell's ID/ranks when no genuine out-of-combat
capture is possible, use the Wowhead Forever tooltip lookup instead (same URL pattern as above) against
known Classic rank spell IDs.

A former `/bitwcp` combo-point probe (on-screen box fed straight from `UnitPower("player", 4)` via `SetText`,
plus a chat log of `PLAYER_TARGET_CHANGED`/`UNIT_POWER_*` events) found the Forever `UnitPower` no-reset
behavior; it has been removed.

The debug commands are Forever-port diagnostics; trim them once the unverified items above are confirmed.
