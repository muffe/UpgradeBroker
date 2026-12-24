# Leveling model

While leveling, an item's value is the change in **kills per hour** against a normal mob of your level, plus a
small share for survival. Code: `Model.LevelCycle` and `Model.Gain` in `Model.lua`; data: `Data/Leveling.lua`.

## The kill cycle

```
time per kill = fight + travel + rest + stops
fight  = mob health / your damage per second
rest   = soft max(health lost / food rate, mana spent / water rate)        (power-4 soft max)
         warlocks (Life Tap): max(health lost / food rate, (health lost + mana spent) / (food rate + water rate))
stops  = 3 s x (health lost / max health + mana spent / max mana)
gain   = (time per kill before / after) x (effective health after / before) ^ 0.05 - 1
```

- **health lost** = mob DPS x (1 - your armor reduction) x (1 - avoidance) x pet share x fight.
- **mana spent** = mana per second of casting your rotation x share of the fight spent casting x fight, minus
  regeneration while fighting and while walking.
- **your damage per second** in absolute numbers comes from the part with a real size (auto attacks, auto shot or
  your spells) divided by its share of your damage (`Specs.lua`); physical damage goes through the mob's armor.
- **your spells** (`Model.Rotation`): the spec's damage over time spells go on each mob first, in its order, each
  only while it does more per second of casting than the filler; a dot counts the ticks before the mob dies. The
  rest of the casting time goes to the filler. How long a mob lives depends on the dots and the dots on how long it
  lives, so a few rounds settle the fight length at your current gear; it then stays fixed for every item. On a boss
  every dot stays up.

## Weapon effects

The comparison reads permanent enchants on the offered and equipped links. Flat damage applies per swing
of that hand, including each paw hit in cat and bear form. The auction scan keeps the cheapest offer
per enchant. Browse results with an ambiguous price leave those offers unchanged until the next scan.

The model uses [measured weapon rates](https://github.com/wowsims/forever/blob/01cab7d4ddbcf7286f5e1dbe07d991d0d4273966/tools/database/overrides/weapon_procs.go)
by item ID and [enchant rates](https://github.com/wowsims/forever/blob/01cab7d4ddbcf7286f5e1dbe07d991d0d4273966/tools/database/overrides/enchant_procs.go)
by enchant ID. Per landed auto attack, the chance is the measured procs per minute times the base swing
interval divided by 60, capped at 100%. Haste, misses, dodge, parry, dual wielding and time spent
shooting or casting change the number of rolls. Special attacks and chains of procs are excluded.

Damage uses the mean spell amount against one target. Physical hits use normal mob armor as an estimate.
There is no extra roll for proc crits or resists. Healing and mana returns reduce the expected deficit
after a kill. Temporary buffs start inactive. For a proc rate of `r` per second the chance of a buff
being active at time `t` is `1 - exp(-r * min(t, duration))`, averaged over the estimated fight.
Periodic effects lose ticks after the target dies or a refresh replaces the effect. The estimate uses
the fight length before procs while leveling and 180 seconds for raids.

## Sources (WoW Forever game data unless noted)

| Input | Value | Source |
|---|---|---|
| Mob health, DPS before armor, armor, armor constant, levels 1-60 | e.g. level 35: 1586 HP, 33.91 DPS, 1387 armor, 3375 | `ExpectedStat` (ContentSetID 0), wago.tools build 1.60.1.71619 (2026-12-22). The table includes the December 1 damage increase |
| Armor reduction | armor / (armor + 400 + 85 x level) | `ExpectedStat.ArmorConstant` (same numbers) |
| Food and water per second by required level | e.g. level 35 gives 58 HP/s and 83 mana/s | SpellEffect auras 84/85 include the December 1 increase, rounded per rank |
| Filler rank per level: base damage, mana, cast time, spell power coefficient | e.g. Shadow Bolt at 35: 84 dmg, 160 mana, 3.0 s, 0.857 | SpellLevels, SpellPower, SpellCastTimes, SpellEffect, wago.tools. Forever cut base damage of most fillers to 50-90 % of Classic Era (Shadow Bolt 84 vs 160 at 35) |
| Damage over time per level: ticks, duration, spell damage coefficient, mana, cast time | e.g. level 38: Corruption 6 x 28 over 18 s, 120 % (20 % a tick), 160 mana, 2 s cast; Bane of Agony 12 x 21 over 24 s, 160 %, 130 mana; Immolate 64 + 5 x 19 over 15 s, 20 % + 65 % | SpellEffect (periodic auras), SpellDuration, SpellPower, SpellCastTimes, wago.tools. Ticks can crit (wowsims/forever `warlock/corruption.go`) |
| Spirit mana regeneration | 6.25 + Spirit / 8 per second | wowsims/forever `sim/core/mana.go` (no level term); the game's own value is used when the client reports it |
| Combat table (miss, dodge, parry, glancing, crit suppression, weapon skill) | | wowsims/forever `sim/core/target.go` |
| Special attacks | one swing + attack power x normalized speed / 14 (dagger 1.7, one-hander 2.4, two-hander 3.3, ranged 2.8) | wowsims/forever `sim/core/attack.go` |
| Spell penetration | bonus damage P / (P + 8 x level + 19), none under 1 % | wowsims/forever `sim/core/spell_resistances.go`, measured (EV-0142) |
| Talents in the rotation | Siphon Life only with the talent; Improved Corruption takes 0.4 s a rank off Corruption's cast | ranks from the client |
| Talents that turn one stat into another | Champion of the Light, Mental Dexterity, Mental Quickness, Careful Aim, Spiritual Guidance, Arcane Charges, Cat Form | talent rows as wowsims/forever reads them; ranks from the client |
| What pets take from you | demons: 17 % of spell damage as attack power, Demonic Brand 0.078 x spell damage; hunter pets: 10 % of attack power, your crit, ranged hit and expertise; hawks: 80 % of (ranged AP + 14 x main-hand dps) with the pet's whole crit | wowsims/forever `sim/warlock/pets.go`, `sim/hunter/pets.go`, `summon_hawk.go` |
| Feral paw | the weapon's dps at the form's speed (cat 1.0, bear 2.5) | wowsims/forever `sim/druid/forms.go` (EV-0041) |

Generator: `tools/gen_leveling.py` (CSV exports from wago.tools).

## December 2026 adjustments

Checked against [Blizzard’s hotfixes through December 18](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-18-2026)
and [WoWSims on December 13](https://github.com/wowsims/forever/tree/5bb3c7237b5ddb832b63d5a63fc9817455062b92/sim).

- Call of Thunder halves the mana cost of Lightning Bolt. Other spells in the rotation keep their own costs.
- Improved Mind Flay increases each tick over the previous one by 18 % or 25 %. The model averages the three ticks of a full channel.
- Hunter pets and hawks inherit shared and ranged-only hit. Melee-only hit stays with the hunter.
- Blizzard describes a 20 % reduction to pet auto attacks. The model uses the 17 % reduction in the
  [pet scaling auras](https://github.com/wowsims/forever/blob/5bb3c7237b5ddb832b63d5a63fc9817455062b92/sim/core/spelldata/spells_auto_gen.go)
  (415429 and 416189). Applied to the updated creature base this gives 1.20 x 0.83 = 0.996 of the old base.
- [Hawk swings](https://github.com/wowsims/forever/blob/5bb3c7237b5ddb832b63d5a63fc9817455062b92/sim/hunter/summon_hawk.go)
  use 12.5 % of creature DPS plus one DPS per 112 inherited attack power. Divide by 1.20 x 1.02 to remove the talents present in the logs.
  The fit is an estimate based on December 4 logs. Blizzard corrected hawk damage again on December 8 without publishing a coefficient.

### December 14 to 18

Spell amounts, coefficients and talent IDs come from build 1.60.1.71619. The following estimates describe
how often each ability contributes. They apply when the character has the relevant talent.

- Arms adds the extra 50 % of a normalized Mortal Strike every 6 s to the existing special attack share.
  Both weapons use the same calibration. Rage shortages and Spearing Strike are outside the model.
- Enrage starts inactive on each solo pull. Each 2 s swing can trigger the weaker bonus on a landed hit
  (30 %) or the stronger one on a crit (5 % base crit before defense). The estimate gives the stronger
  bonus priority for all 12 s and ignores incoming hits when attacking a raid boss from behind.
- Arcane Wrath adds 5 % of maximum mana as spell damage. Gnome mages average Eureka! over 8 s in 120.
  Arcane Subtlety contributes 8 or 15 spell penetration before gear. Fireball and Arcane Wrath use the new ranks.
- Holy paladins cast Holy Shock every 10 s and fill with Holy Light on the Oath of Light target.
  Infusion covers 15 s after a Shock crit. Illumination refunds 70 % of base cost on a crit with a
  20 % chance per rank. Flash of Light and Light's Vigil are outside this rotation.
- Priests channel three Penance ticks every 12 s. With Soul Warding they use one fully consumed
  Power Word: Shield per 15 s at 40 % of base cost. The absorb cannot crit.
- Restoration shamans rotate Riptide targets every 8 s so all six ticks land. One Chain Heal per Riptide
  counts the boosted first target only. Healing Wave fills the remaining time. Purification shortens
  both casts by 0.1 s per rank. One Mana Tide in a 180 s raid fight returns four ticks less the totem cost.
- Mana for healers is the pool and regeneration divided by the fraction of base costs paid.
  Fixed discounts such as Tidal Focus (2 % per rank) cancel in a relative comparison. Crit-dependent
  refunds and changes to the mix of spells can change an item's score.

The model omits overhealing, pet health, stacking debuffs such as Shadow Weaving, and individual raid encounters.

## Estimates (no source found)

| Estimate | Value | Effect |
|---|---|---|
| Walking and pulling between mobs | 8 s | dilutes every gain the same way |
| Sitting down and getting up per rest | 3 s | the only reason a bigger health or mana pool helps in steady leveling |
| Survival share (deaths, bad pulls) | 5 % on effective health (20 % for tank specs, who pull several mobs) | stamina, armor and dodge get a little extra |
| Share of mob damage that reaches you with a pet tanking | 35 % (warlock, hunter; from level 10) | how much warlocks and hunters eat |
| Mana use of melee hybrids | 25-35 % of casting their reference spell nonstop | how much paladins, enhancement shamans and hunters drink |
| Share of your damage per part (white, specials, spell, pet, wand) | `Specs.lua` | splits damage between stats |
| A pet's own damage | 0.6 (demon) or 1.25 (hunter pet) x a mob of your level; about 3 hawks | how much of the pet grows with your gear |
| Demonic Brand | half of a demon's hits branded at 3/3 (a Searing Pain every 12 s) | how much the brand adds to spell damage |
| Arcane Charges | 2 on average while leveling, 3.5 on a boss | Intellect for Arcane mages |
| Melee hybrids' spell part | level curve, spell damage scaled to wowsims/forever's level 60 weights (Retribution 2, Enhancement 1.3 a point of attack power) | spell damage for paladins and enhancement shamans |
| Demonology and Destruction filler | 85 % Shadow Bolt, 15 % Searing Pain (Demonic Brand); Immolate counts as Fire on its own | Shadow against Fire gear |
| Share of the fight spent casting | the spell share of what you do yourself (spell / (spell + wand + melee) in `Specs.lua`), e.g. 81 % for a Demonology warlock | filler casts after the dots and mana spent per fight |
| Which dots each spec uses | Warlock: Corruption, Bane of Agony, Immolate (Affliction also Siphon Life); Shadow priest: Shadow Word: Pain; Balance: Moonfire; Elemental: Flame Shock | the base damage and coefficient of the spell part |

Known gaps: spells on a cooldown and channels besides Mind Flay are left out (Mind Blast, Drain Life, Drain Soul,
Insect Swarm, Starfire), and the dot order is fixed per spec. Spell availability follows the data: a level 1 Frost
mage uses Fireball until Frostbolt (level 4), a Shadow priest Smite until Mind Flay (level 20); priests heal with
Lesser Heal, Heal or Greater Heal by level.

Community reports agree in direction (anecdotal, forums and guides): warriors eat after most pulls, warlocks and
hunters have the least downtime, mages drink most. The model gives, for example, rest per kill of 10 s for a
level 20 warrior (fight 21 s) and 8 s for a level 35 Demonology warlock (fight 21 s).

## What it means for stats while leveling

Example numbers from `tests/` characters (+10 of a stat on an empty slot):

| Character | +10 main stat | +10 Stamina | +10 Intellect | +10 Spirit | +100 Armor |
|---|---|---|---|---|---|
| Warlock 35 Demonology | +3.1 % (spell damage, demon included) | +0.67 % | +0.37 % | +0.22 % | +0.25 % |
| Paladin 25 Retribution | +3.0 % (Strength) | +0.77 % | +0.50 % | +0.30 % | +0.61 % |
| Warrior 20 Arms | +5.4 % (Strength) | +1.2 % | | | +1.1 % |

Stamina is worth much less than in fixed stat weights: at a steady pace you eat back what you lose, so a bigger
pool only saves sitting down and makes bad pulls survivable. Spell damage is worth a lot because Forever lowered
the base damage of caster spells, so each point of spell damage is a larger share of a cast.
