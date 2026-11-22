# Blood in the Water

A Feral Druid addon for Cat Form. It adds its own resource bar, combo points, timers for important debuffs, and icons for key procs and cooldowns, all positioned exactly where you want them. It only shows up in combat while in Cat Form and stays out of the way otherwise. In Bear Form the resource bar shows your rage, and on WoW Forever you also get timers for your Bear Form debuffs and Frenzied Regeneration.

## Features

- **Resource bar** — energy in Cat Form, rage in Bear Form, each with its own color
- **Combo point display** with a color per combo point count
- **Debuff timers** for your important DoTs, with a glow when it's time to refresh them early
- **Proc icons** for procs like Clearcasting
- **Cooldown icons with a fill bar** for cooldowns like Tiger's Fury and Berserk
- Shown only in combat while in Cat Form, hidden automatically otherwise — no manual toggling needed

## More

- **Config Mode** — shows everything at once with the real spell icons and dummy timers, so you can position it all without a target or active buffs
- **Custom look** — pick your own bar texture, border, and font; the addon's own ones are used again automatically if yours is no longer available
- **Profiles** — settings are saved in profiles that all of your characters can share, switch, copy, and reset
- Nothing else to install

## Configuration

Type `/bitw` or click the addon's entry in the Addon Compartment (the addon menu at the minimap) to open the options window. Its pages are listed in the sidebar:

- **Resource Bar** — e.g. bar size, position, texture, and the energy and rage colors
- **Combo Points** — e.g. text position, font size, and colors
- **Icons** — e.g. icon size and font shared by all icons
- **Debuffs** — e.g. icon positions and the refresh glow
- **Proccs** — e.g. icon positions and countdown color
- **Cooldowns** — e.g. fill bar color and texture, icon/bar visibility, position and spacing
- **Profiles** — manage your profiles
- **Enable / Disable Config Mode** button (bottom right, under each page) — preview everything at once for positioning

## Known limitations

- Druid-only, Cat Form-only — by design, not a bug
- Supports Retail and WoW Forever. On WoW Forever Rake, Rip, Faerie Fire and Clearcasting are tracked; Moonfire, Predatory Swiftness, Tiger's Fury, Berserk, Incarnation, the combo point overflow buffer, the refresh glow and the Clearcasting stack count don't exist there

## Feedback & Issues

Comments are disabled on the CurseForge project page. Please use GitHub instead:

- [Issues](https://github.com/Backupiseasy/BloodInTheWater/issues) — bug reports and feature requests
- [Discussions](https://github.com/Backupiseasy/BloodInTheWater/discussions) — questions, ideas, and general feedback

## Credits

- The look of the options window is inspired by the "Quiet" theme of [BetterBags](https://github.com/Cidan/BetterBags) by Cidan. No BetterBags code or art is included — thanks for the design.
- Bundled: [Ace3](https://www.wowace.com/projects/ace3) (AceAddon, AceEvent, AceConsole, AceDB, CallbackHandler), [LibSharedMedia-3.0](https://www.wowace.com/projects/libsharedmedia-3-0), LibStub, and the [Cabin](https://github.com/impallari/Cabin) font by Pablo Impallari and Igino Marini.

## License

All Rights Reserved. The bundled third-party components keep their own licenses, listed in `THIRD_PARTY_LICENSES.txt` (Cabin: `Media/OFL.txt`).
