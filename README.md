# Upgrade Broker

<img src="docs/logo.png" alt="Upgrade Broker" width="96">

Gear upgrade addon for WoW Forever. It scans the Auction House and rates gear against what your character wears as one percentage in the upgrade window, bags, quest rewards, and item tooltips.

![Upgrade Broker in the auction house](docs/screenshot.png)

## Features

- Scans the Auction House with its own full scan or reads Auctionator's full scan, keeps the cheapest buyout per item variant, and lists the best upgrade per slot with price.
- Orders results by **Best value** or **Biggest upgrade**, with a **Max per item** price limit.
- Opens in an **Upgrades** tab inside the Auction House or anywhere with `/ub`. **Search Auction House** opens the item in the Auction House Buy view (addons cannot buy items on WoW Forever).
- Shows why an item is an upgrade: each changed stat with its share of the total, plus seconds per kill saved fighting and resting while leveling.
- Adds upgrade badges to gear in Blizzard bags and EllesmereUI Bags, marks quest rewards (frames the best usable choice, or puts a coin on the highest vendor value when nothing is an upgrade), and adds a rating line to item tooltips.
- Remembers every character you log in on (same realm and faction), so you can shop for alts from a bank character. Spec is detected from your talents.
- Shows gear a few levels ahead in amber with the level it needs.
- Skips gear the character cannot use: armor type (with an option for main armor type only), weapon skills, class restrictions, and professions (such as engineering goggles).
- Places settings in the EllesmereUI options panel when EllesmereUI is installed and follows EllesmereUI's theme.

## How scores work

![Upgrade Broker in an item tooltip](docs/tooltip.png)

Each item gets one percentage showing how much stronger the character gets.

- **Leveling:** Mostly more kills per hour from a kill cycle (fighting, walking, eating and drinking, sitting down) built on WoW Forever game data (mob health and damage per level, food and water, main spell ranks), plus a small share for survival.
- **Raiding:** Damage on a boss three levels above you, or healing for healers. Combat rules come from [wowsims/forever](https://github.com/wowsims/forever).
- Weapon ratings include supported permanent enchants and estimates for measured weapon procs on auto attacks. The scan keeps enchanted offers separate.
- Unsupported effects, on-use abilities and set bonuses are excluded. Spell rotations are estimates.

See [docs/leveling-model.md](docs/leveling-model.md) for the leveling math and data sources.

## Commands

- `/ub`: Open or close the upgrade window.
- `/ub item <link>`: Print the full rating for an item in chat.
- `/ub forget <name>`: Remove a remembered character.
- `/ub options`: Open settings.

## Development

### Tests

Run the unit and UI tests with Lua 5.1:

```sh
lua5.1 tests/run.lua
lua5.1 tests/ui.lua
lua5.1 tests/replay.lua
```

`tests/replay.lua` plays back a recording from the game instead of made-up items. It checks that the ratings match the game's, that every saved character gets plausible upgrades, and that rating a full scan stays within frame and memory budgets. To record:

1. In the game, scan the Auction House and keep it open, then type `/ub record` and wait for "Recorded".
2. `/reload`, then import the recording:

   ```sh
   lua5.1 tools/import-record.lua "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/UpgradeBroker.lua"
   ```

3. `/ub record clear` in the game frees the memory again.

The importer replaces character names with `Char1`, `Char2`, and so on. It writes `tests/fixtures/forever.lua` and a packed `forever.lua.gz`; only the `.gz` goes into the repository.

Without the Auction House open (scan cooldown, or after a `/reload`) the recording has no auction rows. Pass an earlier fixture of the same scan as a third argument to take them from there.

### Data

`Data/Leveling.lua` is generated from WoW Forever CSV exports from [wago.tools](https://wago.tools):

```sh
python3 tools/gen_leveling.py <csv-folder> Data/Leveling.lua
```

For weapon effects, use the Forever 1.60.1.71619 exports of ItemEffect, ItemXItemEffect, SpellEffect, SpellMisc and SpellDuration with the same `f_` filename prefix. The generator pairs them with [measured WoWSims weapon rates](https://github.com/wowsims/forever/blob/01cab7d4ddbcf7286f5e1dbe07d991d0d4273966/tools/database/overrides/weapon_procs.go).

```sh
python3 tools/gen_weapon_effects.py <csv-folder> <path-to-weapon_procs.go> Data/WeaponEffects.lua
```

### Releases

Push a version tag such as `v0.1.0`. GitHub Actions runs the tests and uses the BigWigs packager to upload the release to CurseForge and GitHub.

## Credits

Combat rules and class constants follow [wowsims/forever](https://github.com/wowsims/forever) (MIT).

## License

MIT
