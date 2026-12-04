# Blood in the Water

## What this is

WoW AddOn (Retail `## Interface: 120107` + WoW Forever `16001`, see "WoW Forever" below). Druid-only resource bar
(energy in Cat Form, rage in Bear Form — see "Combat gating") with combo points, target-debuff/player-buff/cooldown-buff
icon rows (those Cat Form only).
Everything is an addon-owned frame or Blizzard's `AuraContainer`/`AuraButton`
API — never Blizzard's own Cooldown Manager (CDM) frames. Config via `/bitw`.

No build system, no tests, no lint config. Validation is entirely in-game
(`/reload`, watch for red error text).

## Files

- `BloodInTheWater.toc` — metadata, load order (`Libs\embeds.xml`, then `BloodInTheWater.lua`, then `Options.lua`)
- `Libs/LibEclipseOptions-1.0/` — the user's own UI library for the options window (`LibEclipseOptions-1.0.lua`,
  `lib.xml`), see "Options window" below. **Checked into this repo** (a `.gitignore` exception), embedded via
  `Libs/embeds.xml`, deliberately **not** a `.pkgmeta` external. Meant to be reused by other addons (Threat Plates).
- `BloodInTheWater.lua` — addon logic: lifecycle, frame creation, aura rows, events
- `Options.lua` — the options window built with LibEclipseOptions-1.0 (`Addon:OpenConfig()`, `Addon:RefreshOptions()`)
- `Libs/embeds.xml` — include list for the embedded libraries (see Framework); the third-party libs themselves are not checked in
- `Media/` — bundled font (`Cabin.ttf`), statusbar texture (`Smooth.tga`), energy bar border (`PlainBorder.tga`), addon logo: `bitw_logo.png` (512 px, the master, not drawn anywhere and left out of release zips by `.pkgmeta`) and its copies `bitw_logo_<32|40|48|56|64|80|96|128>.png` (Lanczos, red rim redrawn ~1.6 px). Every place draws a copy near its pixel size, because bilinear filtering that shrinks more than 2x drops texels and broke the rim (seen in-game): the TOC `IconTexture` uses 40 px (AddOn list, 20x20 units), the Addon Compartment uses 32 px (16x16 units), and the options window picks one pixel for pixel (see "Options window")
- `.pkgmeta` — packager config (BigWigsMods/packager, used by `.github/workflows/`); fetches the `Libs/` externals, excludes `CLAUDE.md`/`README.md` and the logo master `Media/bitw_logo.png` from release zips
- `THIRD_PARTY_LICENSES.txt` — shipped: every bundled third-party component with its license (Ace3 License and LGPL 2.1 in full,
  LibStub Public Domain, Cabin → `Media/OFL.txt`, BetterBags MIT in full, because the options window's look and color
  palette are adapted from its "Quiet" theme). `Libs/LibEclipseOptions-1.0/LICENSE-BetterBags.txt` repeats the MIT
  notice and must stay with the library wherever it is copied (e.g. Threat Plates). `Media/OFL.txt` — Cabin's SIL Open Font License with the copyright from the font file's own metadata (2010,
  Impallari/Marini). **Adding or removing a library or bundled asset means updating this file** (and `README.md` →
  Credits); the packager fetches only the libs' subfolders, so their license files never arrive with them.
- `BloodInTheWater_Changes.log` — full changelog history; `CHANGELOG.md` — packager-facing mirror of only the current unreleased entry block (see Changelog Workflow below)

Options.lua is a separate Lua chunk — it has no access to BloodInTheWater.lua's
`local`s. It re-fetches the addon via `LibStub("AceAddon-3.0"):GetAddon(...)`
and re-declares `LSM`. Anything BloodInTheWater.lua needs Options.lua to read
or call must be a field/method on `Addon` (e.g. `Addon.previewModeActive`,
`Addon:RefreshComboPoints()`), never a bare `local`. The UI library is fetched
through LibStub: `LibStub("LibEclipseOptions-1.0"):New(cfg)` at the top of Options.lua.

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

`Libs/` is git-ignored (except `embeds.xml` and the own `LibEclipseOptions-1.0/`); the packager fills it from the
`externals:` in `.pkgmeta` (short form = trunk HEAD). For
local in-game testing, `Libs/` must be filled by hand from the same sources —
adding a lib means updating `.pkgmeta`, `Libs/embeds.xml` and `THIRD_PARTY_LICENSES.txt`.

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
  point overflow buffer.
  Bear Form (see "Combat gating"; none of it verified in-game yet): Lacerate (debuff slot 5, ranks 1-5: 414647,
  1328616, 414644, 1235826, 1235827 — unrelated IDs, so a range scan can't find them, and Wowhead's rank list is
  rendered by JavaScript, so WebFetch can't read it either; the user supplied them. Wowhead's tooltip shows no aura
  for rank 1; the TBC ID 33745 doesn't exist. Stacks up to 5, and the stacks matter more than the duration: its icon
  shows the stack count **instead of** the countdown number (`DEBUFF_SLOT_STACKS_AS_COUNTDOWN`: countdown numbers
  hidden, stack text in the icon's center with the countdown font size and color; no own offset option — the slot's
  X/Y offset places the icon, whose center carries the main information, countdown or stacks; the swipe still shows
  the remaining time; the Config Mode preview does the same with a 3-stack; confirmed in-game).
  `SetApplicationCount` shows the count only from 2 up (`ApplyApplicationCount`); a 1 would need a `NumericFormatter`
  in its `formatter` option — not done), Demoralizing Roar (slot 6: 99,
  1735, 9490, 9747, 9898), Faerie Fire (slot 7, same IDs as slot 4), Frenzied Regeneration (cooldown slot 3, only
  22842; 22895/22896 don't exist). Forever's cooldown slots 1-2 (Tiger's Fury, Berserk) are empty, so the Cooldowns
  tab shows only Frenzied Regeneration there.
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

- The whole options window (LibEclipseOptions-1.0, the rewritten `Options.lua`) on both clients — only checked
  outside the game (syntax, luacheck, a mocked smoke test building every tab and firing every control).
- The Retail code paths after the spell-table refactor (`SPELL_SETS.RETAIL`, list-based `includeSpellIDs`) —
  no Retail regression test done yet.

## Options tabs (Options.lua, in order)

1. **Resource Bar** (tab id `resource`, formerly "Energy Bar") — Appearance (texture, energy color `barColor`, rage color `barRageColor`, background color, border texture/color/thickness/inset, font size), Layout (size/position). The DB keys keep their `bar*` names so old profiles carry over.
2. **Combo Points** — Appearance (per-count colors, font sizes), Layout (position, overflow buffer — hidden on Forever)
3. **Icons** — shared icon size/typeface/countdown-font-size across all rows
4. **Debuffs** — section "Cat Form": Rake/Rip/Moonfire/Faerie Fire; section "Bear Form" (Forever only, hidden on Retail): Lacerate/Demoralizing Roar/Faerie Fire, Show toggle for the last two (rows via `SlotRow` in `BuildDebuffsTab`). Moonfire hidden on Forever, Faerie Fire hidden on Retail. Row layout Show | Label | X | Y (one grid column each; the Show switch first) — Show toggle only for the optional slots Moonfire/Faerie Fire, Rake/Rip always shown with an empty `Label` in that column (`debuffEnabled[i]`, checked via `Addon:IsDebuffSlotShown` for both the real container and the Config Mode preview; `UI.Form` has no `disabled`, so the offsets stay editable while off) + position, countdown color, Pandemic Glow (color + Simple Border/WoW Border style; its 3 widgets hidden on Forever, no pandemic mechanic there)
5. **Proccs** — Clearcasting/Predatory Swiftness position, countdown color, Proc Animation toggle (12.1.5+ `AddAuraShownAnimation`), stack-count text position (Predatory Swiftness and stack text hidden on Forever)
6. **Cooldowns** — tracked-spells info text; Appearance (show icon, show bar, countdown color, spell name font size (names are cut to the bar width with "...", `ApplyCooldownBuffName`), per-spell bar colors, bar texture, border texture/color/thickness/inset, background color); Layout (column position, row spacing, bar width/height/gap, icon-on-right) (Retail: Tiger's Fury, Berserk/Incarnation sharing one slot since the talents are mutually exclusive; Forever: only Frenzied Regeneration, Bear Form — info text and bar colors follow `Addon:IsSlotUsed`)
7. **Profiles** — own tab on AceDB's API: switch (`db:SetProfile`), create (an unknown name in
   `SetProfile`), copy from / delete / reset (each behind a confirm popup). `AceDB:New(..., true)` → every
   character starts on the shared `"Default"` profile; all profiles are available to all characters.
   `DeleteProfile` fires no refresh callback, so that tab calls `Addon:RefreshOptions()` itself.

Plus a Config Mode button (`Primary` look) in the footer under the page (`win.footer`, right). Its label switches
between "Enable Config Mode" and "Disable Config Mode", refreshed through `win.onRefresh`. Each page has a
one-line description under its title (fourth argument of `win:AddTab`).

## Options window

**LibEclipseOptions-1.0** (`Libs/LibEclipseOptions-1.0/`) is the user's own UI library, extracted from BitW so other
addons (Threat Plates) can use it too. It has **one fixed look**, modelled on the "Quiet" theme of BetterBags
Next's settings window:

- cool grays, flat fills and one-pixel edges;
- a sidebar with brand, pages and version;
- a header with the page's title, its description and a close cross;
- sections as cards with their title in capitals;
- a footer.

The look and the color palette (12 values of `C`, identical to `sonata/themes/next/quiet.lua`) are adapted from
BetterBags under its MIT License, so its copyright notice and license text must ship (`THIRD_PARTY_LICENSES.txt`,
`LICENSE-BetterBags.txt` in the library). The widgets are own code: copy no BetterBags art, and there is no dependency
on BetterBags. An
earlier attempt adapted OneForAll's GPL widgets and art; that must not come back — BitW is "All Rights Reserved".
The variants tried before (Blizzard templates, Aurora skin, BetterBags themes, Foundry) and their lessons are in
"Rejected options-UI approaches" below.

**Library shape.** A LibStub library (`MAJOR` `"LibEclipseOptions-1.0"`, `MINOR` an integer; bump it on every
change, since the highest loaded MINOR wins across all addons embedding it). Its whole body is a factory:
`lib:New(cfg)` returns an independent instance (`UI`) with its own font objects, tooltip, drop-down list, confirm
dialog and hairline registry, so two addons never share state. No BitW knowledge inside the library; everything
host-specific comes in:

- `cfg.prefix` (required) — start of the global font object names (`<prefix>Font_<role>`, `…_wow`);
- `cfg.font` — font file for every text it can draw (BitW: `Media/Cabin.ttf`); nil = WoW's default font only;
- `cfg.glyphs` — that font's code points as `{ first, last }` ranges (BitW: `CABIN_GLYPHS` in `Options.lua`);
  nil = ASCII;
- `UI.Window(opts)` — `opts.name` (global frame name), `title`, `subtitle`, `logo`, `width`, `height`.

The instance's API is the same as the former internal `UI/Widgets.lua`: `UI.Window`, `UI.FormPage`, `UI.Button`,
`UI.Confirm`, `UI.HideConfirm`, `UI.SetTooltip`, `UI.HINT`. A host fetches it with
`LibStub("LibEclipseOptions-1.0"):New({...})` and must load the library before its options code (BitW:
`Libs/embeds.xml`).

Every widget is built from plain frames and color textures (`SetColorTexture`, `SetGradient`). Even the close
cross and the drop-down chevron are rotated 1.5 px strokes (`SetRotation`), so the library ships **no art** of its
own. The brand shows the addon's logo **pixel for pixel**: `opts.logo = { file, sizes }`, set from `LOGO` in
`Options.lua`. The files are `Media/bitw_logo_<32|40|48|56|64|80|96|128>.png`, made from the TOC's 512 px
`IconTexture` with Lanczos, the red rim redrawn about 1.6 px wide.

`FitLogo` (on every open) works out how many screen pixels 32 units are (`PixelSize`), picks the closest copy, and
sizes it to exactly its pixel count, so the logo is never scaled. Two attempts failed in-game:

- the original drawn at 32 units was minified about 10x, lost texels, and its rim broke up;
- a single 64 px copy is scaled up on large screens (4K at UI scale 1: about 90 px), and it looked pixelated.

**Fonts — chosen per text, not per locale.** Every text is drawn in the bundled **Cabin** (`Media/Cabin.ttf`, the
addon's default bar font) when Cabin has all its glyphs, otherwise in **WoW's default font**.

- Cabin has only Latin-1 and a little punctuation. `CABIN_GLYPHS` (in `Options.lua`, passed as `cfg.glyphs`) is
  read from its `cmap`: 226 code points, no Cyrillic, Hangul or Han.
- WoW's default is built as a `CreateFontFamily` with the members of Blizzard's `SystemFont_Shadow_Med1`
  (`Blizzard_Fonts_Shared/Shared/Fonts.xml`, identical on Retail and Forever): roman `FRIZQT__`, korean `2002`,
  simplifiedchinese `ARKai_T`, traditionalchinese `blei00d`, russian `FRIZQT___CYR`. There are two font objects per
  role: `BloodInTheWaterFont_<role>` and `…_<role>_wow`.
- `FontCovers(text)` (in the library) decodes the UTF-8 and checks it against `cfg.glyphs`. The choice is made wherever text is set:
  - `NewText`'s font strings override `SetText`; `text:SetRole(role)` changes a state's look;
  - buttons override `SetText` and set all three state fonts, because the button re-applies them;
  - edit boxes switch on `OnTextChanged`;
  - the brand (`FitBrand`) does the same.
- Result: a Cyrillic profile name or a Chinese LSM media name on a German client shows in WoW's font instead of as
  squares.

From Blizzard it uses only:

- `ColorPickerFrame:SetupColorPickerAndShow` — the one Blizzard window left, a deliberate exception (an own color
  picker would be a project of its own);
- WoW's font files for non-Latin text (above).

**No Blizzard UI templates.** With templates, their art has to be hidden by alpha and their scripts keep restyling
it (`OnButtonStateChanged`, `PanelTemplates_*`, stepper desaturation). Own widgets need none of that.

Plain addon-owned frames only, no secure templates, so the window can't become protected in combat. The drop-down
list and the confirm dialog are this addon's own frames too: Blizzard's `Menu` frames and StaticPopups are shared
and pooled, and touching them risks taint.

Globals: the window frame (`BloodInTheWaterOptions`; `UISpecialFrames` needs its name for Escape) and the font
objects (`BloodInTheWaterFont_<role>`; `CreateFont` needs unique names).

- `C` holds the palette (Quiet's values): body, wash, accent (a light cool gray, Quiet's "gold"), line (edges and
  knobs at an alpha), text, muted, control fill/hover/pressed, track, danger, sidebar, scrim. Sizes are constants
  at the top of the file. `FONTS` lists one font role per use, made on first use (`Font(role)`).
- `UI.Window` — a plain frame of `opts.width × opts.height` (960 × 680). It is movable by dragging any empty spot,
  and strata `HIGH`, because Blizzard's `ColorPickerFrame` is `DIALOG` and must open on top.
  - Background: body fill, a wash gradient down from the top (`ADD`), and an edge.
  - Sidebar (230 px): brand (the addon logo + title, an accent line fading out under it; the title shrinks 17 → 12 px
    until it fits, `FitBrand` on every open), one nav entry per
    `AddTab` (indicator bar, selected/hover fill, fonts per state), and the version line at its foot.
  - Header: page title and description, close cross.
  - Footer: 52 px with a line above, `win.footer`.
  - Pages are built on first open; the window reopens on the last page. Escape closes the window, and with it the
    drop-down list and the confirm dialog.
- `UI.Form` — the AceConfig replacement: `Section(title)` and `Row({controls}, hidden)` on a 4-column grid inside a
  card per section (`span` = columns). Specs keep AceConfig's shape: `name`, `desc` (tooltip), `get`, `set`,
  `hidden`, `min`/`max`/`step`/`isPercent`, `hasAlpha`, `values`.

  | Control | Built from | Notes |
  | --- | --- | --- |
  | `Range` | `Slider` frame + value box | Thin track filled up to the thumb; type a value and press Enter. No mouse wheel, because the wheel must scroll the page. |
  | `Select` | own drop-down button | Sorted; optional LSM preview (font or statusbar texture); `placeholder`. |
  | `Color` | swatch | Opens `ColorPickerFrame`. |
  | `Toggle` | `CheckButton` drawn as a switch | The knob slides in 0.12 s (`OnUpdate`, ease-out). |
  | `Button` | own button | `style`: `Plain`/`Primary`/`Danger`. |
  | `Label`, `Text`, `Input` | own text and edit box | `Text` with `color = UI.HINT` is a muted hint. |

  - Rows line up on one "control line"; a divider separates the rows of a card. A row, a single control, or a
    whole section whose rows are all hidden leaves no gap.
  - `Form:Refresh()` re-reads every `get()` and re-runs `hidden()`, on page show and on `Addon:RefreshOptions()`.
- **Drop-down list** — one shared list of this addon's own. It is a card under the drop-down with up to 12 rows,
  scrolled with the wheel, opened with the chosen entry in view. A screen-wide catcher (strata
  `FULLSCREEN_DIALOG`) closes it on any click elsewhere. It also closes when its page or the window hides. It is
  clamped to the screen, so a drop-down near the bottom keeps its list visible.
- **Tooltip** — the window's own (`UI.SetTooltip`), not `GameTooltip`, which every addon and Blizzard share and
  which keeps Blizzard's look. It is a card right of the hovered frame (strata `TOOLTIP`, clamped to the screen),
  with the title and the description wrapped 280 px wide. It hides on leave and when its frame hides.
- **Hairlines** — every edge, divider and separator is exactly one screen pixel thick at any UI scale (`Hairline`).
  The thickness is `768 / physical screen height / effective scale`, Blizzard's `PixelUtil` factor, so it doesn't
  depend on the deprecated `PixelUtil`. Pixel-grid snapping is turned off on these textures. A UI unit is a
  fraction of a pixel at most scales, so 1-unit lines blur or vanish. Every hairline is registered and sized again
  on each window open, so a UI-scale change applies on the next open.
- **Scroll page** — a `ScrollFrame` with a thin vertical `Slider` as its bar, so the thumb drags natively. The bar
  widens and lightens under the pointer, uses the accent while dragged, and hides when there is nothing to scroll.
  The wheel scrolls the page.
- `UI.Button(parent, text, width, height, style)` — at least 26 px tall. `UI.Confirm(text, onAccept, acceptLabel,
  danger)` — its own dialog (strata `DIALOG`) with a scrim over the options window. Delete and reset pass
  `danger`.
- `Options.lua` helpers: `Value(key, after, spec)` / `Color(tbl, after, spec)` bind a spec to `db.profile`,
  `Offset(list, i, axis, ...)` binds an icon slot's X/Y, `MediaSelect(kind, key, after, spec)` an LSM list.
- The window opens with `/bitw` (toggle) and from the Addon Compartment. There is deliberately no Settings > AddOns
  page: an earlier version had one, with only an "Open Options" button, and it was dropped as unnecessary.
- APIs used: `Texture:SetRotation`, `Texture:SetGradient(orientation, ColorMixin, ColorMixin)`,
  `Slider:SetObeyStepOnDrag`, `CreateFont`. They are Midnight-engine APIs, so they are on both clients — not yet
  verified in-game on Forever.

### Rejected options-UI approaches (why the own widgets)

The Ace3 options dialog (AceConfig/AceConfigDialog/AceGUI/AceDBOptions) was replaced in several attempts. All were
checked only outside the game unless noted, and their branches still exist. Keep these lessons in mind before
reaching for any of them again:

- **OneForAll look** (`feature/oneforall-options-ui`).
  - Blizzard templates with their art hidden (`SetAlpha(0)`) and OneForAll's own TGA art on top.
  - **GPL-3**, so it is incompatible with "All Rights Reserved"; code and art must not come back.
- **Plain Blizzard templates** (`feature/blizzard-options-ui`, `8bcc585`). This is the base of the current branch.
  It is the least code, but the look is Blizzard's, and the templates have side effects:
  - `$parent…` names leak globals: `UICheckButtonTemplate`'s `$parentText`, `ButtonFrameTemplate`'s `Bg`,
    `CloseButton`, ….
  - `PanelTemplates_SelectTab` disables the chosen tab.
  - `MinimalSliderWithSteppers` desaturates its steppers.
  - `WowStyle1Dropdown`'s `OnButtonStateChanged` resets the text color on every state change.
  - The drop-down list is Blizzard's pooled `Menu` frame and must not be restyled (taint).
- **Aurora skin on top** (`feature/aurora-options-ui`). This is the only variant that was in the game, where a bug
  showed up:
  - Aurora's button skin writes `tab.isDisabled = true`. `PanelTemplates_UpdateTabs` reads it, so a tab clicked once
    could never be clicked again. Lesson: a skin can write fields that Blizzard's own code reads.
  - Aurora's skins aren't idempotent.
  - Aurora is "All rights reserved"; it may only be called at runtime.
- **BetterBags theme engines** (`feature/sonata-options-ui`, `49d8233`).
  - Classic **Sonata**: decorator and element stylers. Most controls had no style, so their look had to be derived
    and reversed again.
  - **SonataNext**: theme data drawn with BetterBags' own painters. Themes had to be "baked", because
    `NextStyle`/`next/controls` read one global theme, BetterBags' own. Never call `ApplyTheme`/`NextStyle:Use`.
  - Both depend on undocumented internals, and neither could style the drop-down list. BetterBags has two separate
    theme registries: Sonata for the classic bags, SonataNext for the Next design.
- **Foundry-1.0 instead of all of Ace3** (`feature/foundry-ui`, `d7326fa`; the UI from the Blizzard-templates
  variant). Foundry is MIT. Lessons, if dropping Ace3 entirely ever comes back:
  - `Foundry.DB` has no profile management and no callbacks. BitW implemented them on `db.sv` with AceDB semantics.
  - A live profile switch rebuilds the DB object, so code must never keep a `local db = Addon.db`.
  - Foundry strips defaults only from the newest store at logout. Profiles left during the session need their own
    strip.
  - The embedded Foundry reads the host's TOC version: an unpackaged checkout is a dev build, and misuse `error`s.
  - Foundry's Events refuse invalid event names, so client-only events must stay behind their client check.
  - The library was deleted from the local `Libs/` on 2026-11-21; refetch tag `v1.0.114`.

Ranking that led to the current design:

1. Own widgets: full coverage of every element (drop-down list and tooltip included), no third-party internals, and
   the most stable API base.
2. Plain Blizzard templates as the lean fallback.

Theme engines and external skins cost the most and break with other addons' updates.

### Options UI pitfalls

- **Lua**:
  - `strtrim(s:gsub(...))` passes gsub's match count as `strtrim`'s second argument, the set of characters to trim.
    Assign the result first, as in `ParseValue`. This bug happened twice.
  - `tonumber(x, 10)` rejects decimals.
  - Callbacks defined with `:` inside methods shadow `self`; use fields with plain functions.
  - A no-wrap FontString truncates silently ("Blood in the Wat…"), so measure long texts in fixed-width places
    (`GetUnboundedStringWidth`).
  - Anchor a FontString with matching pairs (`TOPLEFT`+`TOPRIGHT`), never `TOPLEFT`+`RIGHT`.
- **Color picker**: `ColorPickerFrame:SetupColorPickerAndShow(info)` takes `r`, `g`, `b`, `opacity`, `hasOpacity`,
  `swatchFunc`, `opacityFunc` and `cancelFunc(previousValues)`. Read the color back with `GetColorRGB()` and
  `GetColorAlpha()`. It is strata `DIALOG`, so the window must be `HIGH`. It is the same on both clients.
- **Version line**: an unpackaged checkout still has `@project-version@` in the TOC, so it shows
  "Development version" (`AddonVersion` in `Options.lua`).
- **Profiles directly on AceDB**:
  - creating one is `SetProfile` with an unknown name;
  - `DeleteProfile` fires no refresh callback;
  - copy, delete and reset go through `UI.Confirm`.
- **Images**: a small detailed image with thin lines must be drawn 1:1 (see the logo above). Bilinear filtering that
  shrinks more than 2x drops texels, and scaling up blurs.

### Verifying the options window without the game

- `luac -p` on every changed file. `luacheck --no-global --no-max-line-length --no-unused-args` must report 0
  warnings. The IDE's luacheck has no `--no-global` and reports every WoW global; ignore that.
- A **mocked smoke test**, written per session in the scratchpad (not in the repo).
  - It loads the real LibStub, `Libs/LibEclipseOptions-1.0/LibEclipseOptions-1.0.lua` (twice: the second load must
    be a no-op) and `Options.lua` with an AceAddon stub, plus a second library instance without a font, and the real `Defaults`, extracted from
    `BloodInTheWater.lua`.
  - It opens every page, hovers, clicks and sets every control, opens every drop-down list and picks a row, opens the
    confirm dialog, then refreshes, closes and reopens the window.
  - It asserts:
    - no new globals besides the window and `BloodInTheWaterFont_*`;
    - `strtrim` never gets a second argument;
    - `GameTooltip` is never touched;
    - Cabin is chosen for Latin-1 text and the WoW font family for Cyrillic or Han text.
- Mock pitfalls (not addon bugs):
  - Auto-created table keys must be uppercase only, or `ipairs` and `rawget` checks break.
  - A mock frame starts hidden, but a real one starts shown.
  - `unpack` is global in WoW, not in Lua 5.4.
  - A mock texture must know its parent.
  - A mock only proves the addon's own logic. Layout, look, strata and real API behavior need the game.

## Combat gating

Everything is hidden unless the player is in the right form **and** in combat, or Config Mode is on. Every slot
belongs to one form, Cat Form (`GetShapeshiftFormID() == CAT_FORM_ID`, `CAT_FORM_ID = 1`) or Bear Form
(`IsBearForm()`, `BEAR_FORM_IDS = {5, 8}`: 5 is Bear Form on both clients, Blizzard's `DRUID_BEAR_FORM`; 8 is assumed
Dire Bear Form on Forever). **BitW is a Cat Form addon**; only Forever really
covers Bear Form, since it has no split between cat and bear specializations. On Retail a cat can shift to Bear Form
too, so the rage bar shows there as well (intended), but it can do little as a bear, so no Bear Form debuffs or
cooldowns. User-facing descriptions (README, TOC) mention Bear Form only as an additional feature on WoW
Forever. The slots:

- **Resource bar** — both forms, both clients (`ShouldShowResourceBar()`, used by `OnShapeshift`): energy in Cat Form, rage in Bear
  Form (`UnitPower("player", 1)`, color `barRageColor`, default `{1, 0, 0}` = Blizzard's `PowerBarColor["RAGE"]`).
  `GetBarPowerType()` picks the power type, `ApplyBarColor()`/`SetBarValue()` follow it, `OnShapeshift` re-colors on
  every form change.
- **Combo points** (`cpText`, `cpBufferText`) — Cat Form only, set in `OnShapeshift`/`RefreshComboPointBuffer`.
- **Proccs row** — Cat Form only, `ShouldShowInCombat()` in `UpdateBuffContainerFilters`.
- **Debuff and cooldown slots** — per slot: `DEBUFF_SLOT_FORM` / `COOLDOWN_SLOT_FORM` name each slot's form, the
  filters check `IsInCombat() and IsSlotFormActive(form)`. Debuff slots 5-7 (Lacerate, Demoralizing Roar, Faerie
  Fire) and cooldown slot 3 (Frenzied Regeneration) are Bear Form, Forever-only. Both forms' slots share positions,
  since only one form is ever shown. The cooldown column stacks per form over used slots only (`COOLDOWN_STACK_ROW`),
  so each form starts at the top and unused slots leave no gap.
- **Config Mode** previews the layout of the form you're in (`IsPreviewForm`): Bear Form's slots (bar, no combo points,
  no procs) while in Bear Form, Cat Form's otherwise.

Keep these checks in their helpers; don't re-derive them per row. The whole Bear Form path is not yet verified in-game.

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
- Energy: `UnitPower("player", 3)` / `UnitPowerMax("player", 3)`, rage: power type 1 (talents raise the cap — always read max dynamically). `OnPowerUpdate`/`OnMaxPower` react to `ENERGY` and `RAGE`. Event: `UNIT_POWER_FREQUENT` for energy/combo point
  ticks; `UNIT_POWER_UPDATE` is registered too (same handler) because the Forever target-switch combo point
  reset can arrive only there.
- AceEvent has no `RegisterUnitEvent` — filter `unit == "player"` inside the handler.
- **Never touch Blizzard's own `EssentialCooldownViewer`/`BuffIconCooldownViewer`** — tainted their secret aura data and crashed the client when tried. Every row here is addon-owned or `AuraContainer`-based instead.
- Some aura fields (`applications`/`duration`/`expirationTime`) and, on Forever, `UnitPower("player", ...)`/`GetComboPoints` can be secret values — check `issecretvalue(...)` (file-local `IsSecret`) before comparing/`tostring`-ing (see `RefreshComboPointBuffer`), or avoid Lua-side handling entirely and only pass the value to C-side sinks (see `RefreshComboPoints`). Passing one straight to `SetText`/`SetValue` is fine.
- Unless Blizzard exempts the spell, there is no safe way to read the player's own buff *aura* data (duration/applications) from plain addon code while in combat — confirmed in-game on two different APIs. `C_UnitAuras.GetPlayerAuraBySpellID` silently returns nothing (`RequiresNonSecretAura`'s `FailureMode` is `ReturnNothing`). `C_UnitAuras.GetAuraDataByIndex` instead hard-errors — `"Auras cannot be accessed when secret while tainted by 'BloodInTheWater'"` (`RequiresUnitAuraAccess`'s `FailureMode` is `Error`) — once this addon's own execution is tainted by something else (not root-caused). **Do not reach for `pcall` here** — it only trades a loud failure for a silent one; the feature stays broken in combat either way. **Exception:** the combo point overflow buffer (Überquellende Macht, 405189) is exempt: `C_Secrets.GetSpellAuraSecrecy(405189)` returns 0 (`NeverSecret`) on Retail (checked in-game 2026-11-30), so `RefreshComboPointBuffer`'s `GetPlayerAuraBySpellID` is not blocked; confirmed in-game: empty and +1 to +3, always in sync with Blizzard's own aura display. Check a spell's secrecy with that call before assuming its aura is unreadable.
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
