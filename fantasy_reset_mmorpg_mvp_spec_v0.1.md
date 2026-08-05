# Fantasy Reset MMORPG — MVP Product and Technical Specification

**Document status:** Draft v0.1  
**Date:** 2026-08-05  
**Working title:** TBD  
**Product type:** Cross-platform desktop, live-service fantasy MMORPG  
**Target platforms:** Windows, macOS, Linux  
**Primary purpose:** Personal learning project and publishable prototype  
**Decision labels used in this document:**

- **Committed** — explicitly agreed product decision.
- **Recommended default** — current proposal, subject to playtesting or later confirmation.
- **Open** — requires a future design decision.

---

## 1. Executive Summary

The product is a 2.5D isometric fantasy MMORPG inspired by the feel of early grind-focused online RPGs, while using responsive WASD movement and real-time server-authoritative combat.

The central fantasy combines:

1. Becoming a legendary hero who can grow indefinitely through repeated resets.
2. Hunting increasingly rare, powerful, and visually distinctive equipment.

The core loop is:

> Enter a hunting zone → rapidly kill dense groups of monsters → gain levels → collect gold, equipment, jewels, and skill books → improve the character and equipment → reach level 400 → perform a reset → return stronger → access harder content → repeat.

The first public MVP is intended to validate three hypotheses:

1. The combat and grinding loop is enjoyable for sessions of approximately one to three hours.
2. The reset system creates satisfying long-term motivation.
3. Loot drops create anticipation, excitement, and meaningful build decisions.

The reset counter is technically unlimited. MVP content will be intentionally balanced through approximately **Reset 20**. Future live-service releases will add maps and progression targets as established players begin completing the latest content too easily.

---

## 2. Product Vision

### 2.1 Player promise

The game should let players feel that:

- Their character is always capable of becoming stronger.
- Every monster can potentially produce a valuable surprise.
- A reset is not a loss of progress, but the beginning of a faster and more powerful journey.
- Equipment is both functional progression and visible status.
- Other players make the world feel alive without preventing solo progression.
- A short period of efficient grinding produces visible progress, while long sessions remain rewarding.

### 2.2 Design pillars

#### Pillar 1 — Endless heroic progression

Progression continues beyond the level cap through resets, retained equipment, later map releases, and future systems.

#### Pillar 2 — Dense, satisfying monster clearing

The game emphasizes hotspots containing large concentrations of monsters. Appropriately equipped players should clear normal monsters rapidly rather than treating each one as a tactical duel.

#### Pillar 3 — Exciting physical loot

Important drops appear in the world, are visible to nearby players, and must be collected before their ownership reservation expires.

#### Pillar 4 — Meaningful stat trade-offs

Attributes should produce understandable specialization choices. The Cleric is the strongest example: Agility improves offensive battle performance, while Energy improves healing and buffs.

#### Pillar 5 — Social presence without mandatory dependence

Players see one another, can form parties, and compete for or share hunting areas. Every class must remain capable of solo progression.

---

## 3. MVP Scope

### 3.1 Included in MVP

- Cross-platform desktop client for Windows, macOS, and Linux.
- Account authentication.
- Persistent character creation and selection.
- Character name and class selection.
- Three playable classes:
  - Warrior
  - Mage
  - Cleric
- Three maps:
  - Map 1: safe-ish frontier region
  - Map 2: ruined underground dungeon
  - Map 3: demonic desert
- Automatic map instancing.
- Up to approximately 100 players per map instance.
- Ability for players to change instance after login to join friends.
- Real-time WASD movement.
- Mouse-driven, target-assisted combat broadly inspired by the responsiveness of twin-stick/action RPG movement.
- Server-authoritative movement validation, combat, drops, inventory, progression, and refinement.
- Dense monster hotspots.
- Character levels 1–400.
- Unlimited reset counter.
- Content deliberately balanced through Reset 20.
- Four universal attributes:
  - Strength
  - Agility
  - Vitality
  - Energy
- Five distributable attribute points per level gained.
- Twenty-five permanent starting points per completed reset.
- No manual stat redistribution.
- Forced stat redistribution through resetting.
- Equipment retained through reset.
- Skills retained through reset.
- Class-specific equipment.
- Nine equipment slots.
- Five visible equipment tiers per class.
- Five rarity levels.
- Equipment refinement from +0 through +15.
- Jewels, gold, equipment, and skill books as monster drops.
- Class-weighted skill-book drops.
- NPC shops for potions, basic equipment, and the first class skill.
- Six-player parties.
- Random party loot assignment among nearby eligible members.
- Ground loot ownership reservation.
- Natural health and mana recovery.
- Death and respawn.
- Reset-dependent death penalties.
- Basic chat required for party coordination. Exact chat channels remain open.
- Settings option to disable equipment glow effects.

### 3.2 Explicitly excluded from MVP

- Open-world PvP.
- Killer/criminal status.
- PvP events.
- PvP rankings.
- General rankings.
- Direct player trading.
- Player-operated shops.
- Guilds.
- Mounts.
- Vehicles.
- Movement-speed progression.
- Equipment durability.
- Durability repair.
- Item protection consumables.
- Refinement downgrade or reset-on-failure.
- Manual stat respec.
- Accuracy.
- Miss chance.
- Evasion.
- Elemental resistance.
- Multiple difficulties of the same map.
- Instanced dungeons separate from public map instances.
- Crafting.
- Quests as a primary progression system.
- Auction house.
- Mobile clients.
- Controller-first support.

### 3.3 Planned post-MVP capabilities

The architecture and data model should anticipate, but not fully implement:

- Direct trading.
- Player shops.
- Open-world PvP and event-based PvP.
- Killer status after unlawful player kills.
- Rankings and leaderboards.
- Guilds.
- Mounts and vehicles.
- Equipment durability.
- Increased durability loss when retained equipment requirements are not met after reset.
- Refinement downgrade or reset-on-failure.
- Protection items that prevent item destruction.
- Additional maps.
- Additional equipment tiers.
- Additional classes.
- Live events.
- Seasonal or time-limited content.
- More complex economic sinks.
- Social and guild progression.
- Optional regional deployments.

---

## 4. Target Audience and Session Model

### 4.1 Intended audience

Players who enjoy:

- Long-term character growth.
- Repeated grinding with visible efficiency gains.
- Rare-drop hunting.
- Gear refinement and visual prestige.
- Build optimization.
- Shared hunting zones.
- Party play without mandatory group dependence.
- Old-school MMORPG progression presented through more responsive controls.

### 4.2 Session length

**Committed target:** One to three hours per normal session.

Meaningful progress should still be possible in shorter sessions, but the economy, hotspot density, travel time, and recovery systems should support extended hunting sessions without excessive interruption.

---

## 5. World and Map Structure

### 5.1 World model

The game presents one logical world to the player.

The backend automatically places players into map instances. Each instance has a target capacity of approximately 100 concurrent players.

Players may use an instance selector after login to join friends. Party members should be offered a one-click option to move to the party leader's instance when capacity permits.

### 5.2 Map navigation

Players choose unlocked destinations through a map interface.

Map access depends primarily on completed resets. The complete geography of an unlocked map remains explorable; there are no internal reset gates within a map. Monster difficulty naturally limits which areas are practical.

Teleportation is the expected MVP travel mechanism. Exact gold fees and destination rules remain open.

### 5.3 Map 1 — Frontier

**Committed identity:**

- Safe-ish opening region.
- Familiar medieval-fantasy atmosphere.
- Open terrain.
- Settlement or town area.
- Monsters are mostly overgrown or corrupted animals.
- Intended emotional reference: an accessible first fantasy hunting region rather than an exotic or highly dangerous environment.

**Gameplay purpose:**

- Character levels begin here.
- Introduce movement, attacks, attributes, loot, equipment, NPC shops, and skill books.
- Provide early dense hunting hotspots.
- Allow reset characters to accelerate rapidly through familiar content.
- Contain no forced PvP.
- Serve as the post-reset return point.

**Open:**

- Name.
- Exact biome.
- Town layout.
- Number of monster families.
- Boss identity.
- Level range.
- Teleport destinations.
- Whether an elite zone exists.

### 5.4 Map 2 — Fallen Dungeon

**Committed identity:**

- Underground or enclosed dungeon.
- Stone walls.
- Fallen pillars.
- Ancient ruined architecture.
- Darker and more dangerous than Map 1.

**Gameplay purpose:**

- Main midgame and initial endgame map.
- A first-run character can reach level 400 here.
- Contains the reset NPC.
- Supports the first complete level 1–400 journey without requiring Map 3.
- Contains strong monster hotspots and boss encounters.
- Provides higher-tier equipment, jewels, and advanced skill books.

**Open:**

- Map access level and/or stat expectation.
- Exact monster families.
- Bosses.
- Internal teleport points.
- Reset NPC fee formula.
- Whether the reset NPC is located at a safe entrance hub or deeper in the dungeon.

### 5.5 Map 3 — Demonic Desert

**Committed identity:**

- Demonic desert.
- Hostile, corrupted, late-game atmosphere.
- Strong visual contrast with the first two maps.
- Designed for characters with one or more resets.

**Gameplay purpose:**

- Reset-gated endgame map.
- Stronger monsters and denser high-value hotspots.
- Best MVP equipment sources.
- Highest MVP jewel and skill-book probabilities.
- Primary progression location for later resets.
- Supports content through approximately Reset 20.

**Recommended internal structure:**

Although the map has no hard internal reset gates, it should contain escalating geographical danger:

1. Outer Wastes
2. Scorched Ruins
3. Demon Encampment
4. Infernal Crater
5. Final Boss Region

Players may technically enter any area once the map is unlocked, but underpowered characters should be unable to farm deeper regions efficiently.

**Open:**

- Minimum reset requirement.
- Monster and boss families.
- Number of hotspots.
- Whether the map contains a safe outpost.
- Whether teleport points require discovery.
- How Reset 1 through Reset 20 are distributed across enemy tiers.

---

## 6. Core Gameplay Loop

### 6.1 Primary loop

1. Select or create a character.
2. Enter an available map instance.
3. Travel to a monster hotspot.
4. Kill dense groups of monsters.
5. Gain experience and levels.
6. Allocate attribute points.
7. Collect gold, equipment, jewels, and skill books.
8. Equip stronger items.
9. Refine valuable items.
10. Learn new skills.
11. Move to more efficient or more dangerous hotspots.
12. Reach level 400.
13. Optionally continue farming at level 400.
14. Visit the reset NPC in Map 2.
15. Pay the reset fee and confirm.
16. Return to level 1 in Map 1 with retained equipment, skills, currency, and inventory.
17. Allocate reset points into a new or repeated build.
18. Repeat faster and access later content.

### 6.2 Combat pacing

**Committed direction:**

- Large packs of approximately 5–15 monsters are common.
- Maps contain particularly dense hunting hotspots.
- Normal monsters appropriate to the player's progression should die quickly.
- Combat emphasizes rapid area clearing.
- Normal grinding should not feel difficult or methodical.

**Recommended initial tuning target:**

- A normal same-tier monster survives approximately 2–4 seconds when attacked alone by an adequately built character.
- A suitable area skill clears a small pack in approximately 6–12 seconds.
- Elite monsters survive approximately 10–25 seconds.
- Bosses require substantially longer and may encourage parties.

These are test hypotheses, not promises.

### 6.3 Natural recovery

Health and mana recover naturally.

Potions are not intended to be continuously consumed to sustain routine grinding. They are convenience and emergency resources and constitute the main MVP gold sink.

**Open:**

- In-combat versus out-of-combat regeneration.
- Delay before accelerated recovery begins.
- Potion cooldown.
- Potion tiers.
- Inventory stacking.
- Whether auto-potion use exists.
- Whether natural recovery is percentage-based or flat.

---

## 7. Character Creation and Persistence

### 7.1 Character creation

The player selects:

- Character name.
- Class.

No visual customization is required for the MVP.

### 7.2 Character identity

Each character permanently retains its chosen class.

Class change is outside MVP scope.

### 7.3 Persistent state

The server persistently stores at minimum:

- Account ID.
- Character ID.
- Character name.
- Class.
- Current level.
- Current experience.
- Reset count.
- Unallocated attribute points.
- Allocated Strength.
- Allocated Agility.
- Allocated Vitality.
- Allocated Energy.
- Current health and mana or safe reconstruction inputs.
- Current map.
- Preferred or last map instance where relevant.
- Position, if logout-position persistence is retained.
- Currency.
- Inventory.
- Equipment.
- Refinement levels.
- Item rarity and affixes.
- Learned skills.
- Skill hotbar.
- Party membership only while online unless persistent parties are later chosen.
- Death-penalty state if needed.
- Relevant timestamps and version numbers.

---

## 8. Level and Reset Progression

### 8.1 Level progression

- Minimum level: 1.
- Maximum level: 400.
- The player begins at level 1.
- Level 1 grants no distributable points.
- Each level gained grants 5 distributable attribute points.
- The journey from level 1 to level 400 grants:

```text
399 gained levels × 5 points = 1,995 level-earned points
```

### 8.2 Reset progression

Reset points are calculated as:

```text
Reset starting points = completed reset count × 25
```

Immediately after completing a reset, the new reset count is used.

Examples:

| State | Reset starting points | Level-earned points | Total distributable points available during that cycle |
|---|---:|---:|---:|
| Reset 0, Level 1 | 0 | 0 | 0 |
| Reset 0, Level 400 | 0 | 1,995 | 1,995 |
| Reset 1, Level 1 | 25 | 0 | 25 |
| Reset 1, Level 400 | 25 | 1,995 | 2,020 |
| Reset 2, Level 1 | 50 | 0 | 50 |
| Reset 10, Level 1 | 250 | 0 | 250 |
| Reset 20, Level 1 | 500 | 0 | 500 |
| Reset 20, Level 400 | 500 | 1,995 | 2,495 |

There is no maximum attribute value in the MVP.

### 8.3 Reset procedure

A reset is available when the character reaches level 400.

The player visits an NPC in Map 2 and pays a small gold fee.

Resetting:

1. Requires level 400.
2. Does not require filling an additional level-400 experience bar.
3. Is optional; a player may remain level 400 indefinitely.
4. Requires explicit confirmation.
5. Is immediate after confirmation.
6. Increments completed reset count by one.
7. Returns level to 1.
8. Returns experience to 0.
9. Removes all level-earned and previously allocated points.
10. Restores class base attributes.
11. Grants `25 × completed reset count` unallocated starting points.
12. Retains equipment.
13. Retains inventory.
14. Retains gold.
15. Retains jewels and other items.
16. Retains learned skills.
17. Retains equipment refinement.
18. Removes active buffs.
19. Recalculates maximum health, current health, maximum mana, and current mana from the reset attributes.
20. Displays a small “Reset complete” message.
21. Teleports the player to Map 1.

### 8.4 Progression-time hypothesis

The requested acceptable range is approximately 5–25 hours for a level 1–400 journey.

**Recommended initial targets:**

| Journey | Target average time |
|---|---:|
| First journey, Reset 0 | 15–18 hours |
| Reset 1–4 | 11–15 hours |
| Reset 5–9 | 8–12 hours |
| Reset 10–14 | 6–9 hours |
| Reset 15–20 | 5–8 hours |

These targets assume retained equipment, improved player knowledge, reset points, and access to later maps.

The game should not directly force these values. They are telemetry and playtest targets.

### 8.5 Experience-curve design principle

The curve should create regular early levels, slower late levels, and a visible efficiency advantage for experienced reset characters.

**Recommended implementation approach:**

- Store required experience per level in data rather than hardcoding one formula into gameplay code.
- Start with a smooth exponential or piecewise curve.
- Tune monster experience so each map and hotspot has a target experience-per-minute range.
- Measure:
  - Time per level band.
  - Experience per minute.
  - Monsters killed per minute.
  - Travel and recovery downtime.
  - Average reset completion time.
  - Reset time by class and build.
  - Reset time by solo versus party.
- Never balance only from theoretical damage formulas.

---

## 9. Attributes

### 9.1 Universal attributes

All classes use the same four attributes.

#### Strength

- Primary Warrior damage attribute.
- Improves all Warrior skill damage.
- Required by Warrior weapons and heavier Warrior equipment.
- Scaling is linear.

#### Agility

- Increases attack speed for all classes.
- Primary offensive attribute for the battle-oriented Cleric.
- Improves Cleric battle-skill damage.
- May be required by lighter or battle-oriented Cleric equipment.
- Does not increase movement speed.
- Scaling is linear.

#### Vitality

- Increases maximum health.
- Increases health regeneration.
- Does not increase Warrior skill damage.
- Does not directly create threat, defense, accuracy, or evasion in the MVP.
- Scaling is linear.

#### Energy

- Increases Mage spell damage.
- Increases Cleric healing.
- Increases Cleric buff effectiveness.
- Increases maximum mana.
- Increases mana regeneration.
- Required by magical equipment.
- Scaling is linear.

### 9.2 Excluded derived mechanics

The MVP does not include:

- Accuracy.
- Random misses.
- Evasion.
- Attribute-based movement speed.
- Elemental resistance.
- Diminishing returns.

### 9.3 Formula design principle

Attribute formulas must be server-owned and data-configurable.

Example structure:

```text
Warrior skill damage =
    skill base damage
    + weapon contribution
    + Strength × skill coefficient

Mage spell damage =
    skill base damage
    + weapon contribution
    + Energy × skill coefficient

Cleric battle damage =
    skill base damage
    + weapon contribution
    + Agility × skill coefficient

Cleric healing =
    skill base healing
    + Energy × skill coefficient
```

Exact coefficients remain open and must be tested.

---

## 10. Classes

The classes use familiar fantasy archetypes but should have original names for skills, equipment, lore, visual design, and exact mechanics. The game should not depend on protected tabletop wording or copied rules text.

### 10.1 Warrior

**Role:** Melee area-damage bruiser.  
**Primary attribute:** Strength.  
**Secondary attribute:** Vitality.  
**Core fantasy:** Enter the middle of dense packs and destroy them through weapon momentum.  
**Committed playstyle:** Whirlwind bruiser.

#### Allowed weapon families — recommended

One-handed:

- Sword.
- Axe.
- Mace.
- War pick.

Two-handed:

- Greatsword.
- Greataxe.
- Maul.
- Polearm or halberd.

Off-hand:

- Physical shield.

Rules:

- Every weapon is explicitly one-handed or two-handed.
- The Warrior cannot dual-wield two one-handed weapons.
- Two-handed weapons disable the off-hand slot.
- One-handed weapons permit a shield.

#### Suggested signature ability

**Tempest Cleave** — working name.

The Warrior spins through a complete arc, repeatedly damaging nearby enemies for a short duration. Strength increases its damage. The character may move slowly while channeling, but crowd-control immunity is not implied.

Alternative working names:

- Cyclone Rend
- Iron Tempest
- Bladestorm
- Whirling Ruin

The user’s “twisting slicing” concept should be represented as a forceful circular cutting technique rather than copied terminology.

#### Recommended passive trait

**Momentum:** Hitting multiple enemies with one ability grants a short stacking damage or attack-speed bonus.

#### Open

- Final weapon list.
- Shield benefits.
- Whether the Warrior has a charge or leap.
- Exact number of skills.
- Whether two-handed and shield builds have exclusive skills.
- Resource model.
- Passive mechanics.

### 10.2 Mage

**Role:** Ranged magical area damage.  
**Primary attribute:** Energy.  
**Secondary attribute:** Vitality.  
**Core fantasy:** Destroy large groups through powerful arcane area effects.

#### Equipment

- One-handed staff.
- Magical shield in off-hand.
- Class-specific magical armor.

#### Signature ability

**Ring of Flame** — working name.

The Mage creates or releases a circular wall/burst of fire around the character, damaging nearby enemies.

Potential behaviors to decide later:

- Instant radial burst.
- Persistent damaging ring.
- Expanding fire wave.
- Defensive fire perimeter.

#### Defensive ability

A magical barrier that absorbs or reduces damage.

#### MVP elemental policy

Skills may use different visual elements, but the MVP has no elemental-resistance system. Element choice is visual and mechanical identity, not a resistance-matching puzzle.

#### Open

- Basic attack behavior.
- Projectile homing.
- Barrier duration and scaling.
- Whether the Mage can teleport.
- Exact number of skills.
- Resource model.
- Passive trait.

### 10.3 Cleric

**Role:** Hybrid battle-support class.  
**Core build conflict:**

- Agility improves battle-skill damage.
- Energy improves healing and buffs.
- Vitality improves survival.

**Committed safeguard for solo play:** The Cleric has at least one basic holy attack that scales with Energy. This permits a support-focused Cleric to progress alone, while Agility remains the superior attribute for offensive battle skills.

#### Recommended equipment

- One-handed mace, hammer, or sceptre.
- Physical or sacred shield.
- Class-specific medium or sacred armor.

#### Recommended skill categories

- Energy-scaling holy basic attack.
- Agility-scaling melee area attack.
- Single-target heal.
- Area heal or healing pulse.
- Party buff.
- Defensive shield or damage reduction.

#### Open

- Final weapon families.
- Whether the shield is physical, magical, or a separate Cleric category.
- Primary buff effect.
- Whether buffs affect the Cleric.
- Signature ability.
- Exact number of skills.
- Resource model.
- Passive trait.
- Healing targeting.

---

## 11. Skills and Skill Books

### 11.1 Skill acquisition

- Each class begins with a basic attack.
- The first active class skill is purchased from an NPC shop.
- Additional active skills are learned from class-specific dropped skill books.
- Learned skills are permanent through resets.
- Duplicate skill books can be sold to NPCs.
- Skill books are designed to be tradable when trading is introduced.
- Important skill books can drop from bosses.
- Drops are weighted toward the current player's class.

### 11.2 Recommended initial skill count

Per class:

- 1 basic attack.
- 1 NPC-shop beginner skill.
- 4 dropped active skills.
- 1 passive class trait.

Classes may have different total skill counts where the design requires it.

### 11.3 Open

- Level and attribute requirements.
- Whether books can drop before the player meets requirements.
- Exact boss guarantees.
- Drop pity or NPC fallback.
- Skill upgrade system.
- Hotbar size.
- Cooldowns.
- Cast times.
- Mana costs.
- Interruptions.
- Skill rank progression.

---

## 12. Controls and Combat Networking

### 12.1 Player controls

- WASD moves the character.
- Mouse input selects targets and directs combat interaction.
- Movement should feel immediate and action-oriented.
- The reference is the responsiveness of games such as *Realm of the Mad God*, but the game uses target-assisted abilities rather than being a pure projectile-dodging bullet-hell game.

### 12.2 Recommended targeting behavior

- Left-click selects a monster or player.
- Basic attacks and target-based skills use the selected target.
- The character rotates toward the target when attacking.
- Area skills may be:
  - centered on the caster;
  - centered on the selected target;
  - manually placed on the ground.
- Cleric heals can target party frames and world characters.
- The client sends player intent, not trusted results.
- The server validates:
  - movement speed;
  - position;
  - range;
  - cooldowns;
  - mana;
  - target validity;
  - damage;
  - healing;
  - death;
  - drops;
  - pickups;
  - experience;
  - inventory changes.

### 12.3 Network model

**Committed principle:** Server-authoritative.

**Recommended initial simulation:**

- Server simulation tick: begin testing at 10–15 Hz.
- Client rendering: target 60 frames per second.
- Remote players and monsters use interpolation.
- Local movement may use client-side prediction with server reconciliation if latency makes strict server movement feel poor.
- Combat results are always server-owned.
- Interest management sends only nearby and relevant entities to each client.
- Position snapshots are compressed and rate-limited.
- Reliable messages are used for inventory, drops, skill learning, refinement, reset, and persistence.
- Unreliable or sequenced messages may be used for frequent movement snapshots.

Exact tick and update rates require load and latency tests.

---

## 13. Monsters, Hotspots, Experience, and Contribution

### 13.1 Hotspots

Maps contain recognizable hunting hotspots with substantially higher monster density.

A hotspot should:

- Be easy to identify visually or through the minimap.
- Support continuous group clearing.
- Respawn monsters quickly enough to reduce downtime.
- Create competition or cooperation between players.
- Have enough physical area to avoid one player permanently blocking all spawns.
- Contain a predictable monster family and loot profile.
- Be tuneable through data.

### 13.2 Monster categories — recommended

- Normal.
- Champion or elite.
- Boss.

Optional later:

- Rare roaming monster.
- World boss.
- Event monster.

### 13.3 Contribution rules

For solo loot ownership, the eligible player with the highest damage contribution receives the initial reservation.

For a party, the party's combined contribution determines eligibility.

Experience attribution remains open. It must allow the Cleric to receive fair experience for party contribution even when healing rather than dealing damage.

---

## 14. Party System

### 14.1 Party size

Maximum party size: **6**.

### 14.2 MVP party capabilities

- Invite.
- Accept or decline.
- Leave.
- Kick by leader.
- Promote leader.
- Party member list.
- Health display.
- Map and instance display.
- Nearby member indicators.
- Shared eligibility for party-owned drops.
- Random assignment of eligible drops among nearby party members.
- Ability to join the leader's map instance when capacity permits.

### 14.3 Recommended experience rule

A party member receives experience when:

- The party was eligible for the monster.
- The member is alive.
- The member is within a configured proximity radius.
- The member has recently contributed through damage, healing, buffing, shielding, or qualifying presence.

Recommended XP model:

```text
Base monster XP
÷ number of nearby eligible party members
× party size bonus
```

Suggested initial party-size bonus:

| Nearby eligible members | Total XP available to party |
|---:|---:|
| 1 | 100% |
| 2 | 115% |
| 3 | 130% |
| 4 | 145% |
| 5 | 160% |
| 6 | 175% |

This rewards grouping without making six-player parties mandatory. Exact values require testing.

### 14.4 Recommended level/reset fairness

Do not initially block parties by level or reset difference.

Instead:

- Experience depends on monster relevance to each player.
- A very overpowered player may reduce the efficiency of lower-level members if clearing monsters far outside their appropriate range.
- Later anti-boosting rules can be added only if telemetry shows abuse.

### 14.5 Open

- Exact experience formula.
- Contribution window.
- Buff/heal contribution score.
- Distance.
- Offline/disconnected party behavior.
- Whether party membership persists across logout.
- Whether leader can change loot rules.
- Party chat.

---

## 15. Loot

### 15.1 Drop types

Monsters may drop:

- Gold.
- Equipment.
- Jewels.
- Skill books.

### 15.2 Ground loot ownership

#### Solo

The item is reserved for the eligible player who dealt the most damage.

#### Party

The party's combined contribution determines ownership eligibility.

The item is randomly assigned among nearby eligible party members.

#### Timers

- Reservation: 8 seconds.
- After reservation: free-for-all.
- Despawn: 60 seconds after dropping.

### 15.3 Pickup validation

The server validates:

- Item still exists.
- Player is within pickup range.
- Reservation permits pickup.
- Inventory has capacity.
- Item has not already been collected.
- Player is in the correct map instance.

Pickup must be transactional to prevent duplication.

### 15.4 Open

- Manual click versus pickup key.
- Optional auto-pickup.
- Gold pickup behavior.
- Inventory capacity.
- Stack sizes.
- Whether low-rarity filtering exists.
- Drop labels.
- Rare-drop sound and announcement.
- Personal versus shared visibility during reservation.

---

## 16. Equipment

### 16.1 Equipment slots

1. Weapon
2. Off-hand or shield
3. Helmet
4. Chest armor
5. Gloves
6. Pants
7. Boots
8. Ring 1
9. Ring 2

### 16.2 Equipment restrictions

Equipment may have:

- Class restriction.
- Attribute requirements.
- Weapon-hand rules.
- Equipment-slot restriction.

There is no level requirement unless later explicitly added.

### 16.3 Reset equipment rule

Equipment worn at the moment of reset remains equipped and fully active even when the reset character no longer meets its attribute requirements.

Once removed, that item cannot be re-equipped until the character again meets its requirements.

Planned future durability behavior:

- Retained equipment used without meeting requirements loses durability faster.
- Durability is not implemented in the MVP.

### 16.4 Visual equipment

- Equipment appears on the character.
- Five visual equipment tiers exist per class.
- Helmet, chest, gloves, pants, boots, weapon, and off-hand visually change independently.
- Rings do not need visible world models.
- Refinement glow appears on individual equipment pieces.
- The settings menu allows glow effects to be disabled for lower-specification computers or visual preference.

### 16.5 Hand rules

- A one-handed weapon permits an off-hand item.
- A two-handed weapon disables the off-hand slot.
- The Warrior cannot dual-wield.
- The Mage uses a one-handed staff plus magical shield.
- Final Cleric weapon/off-hand rules remain open.

---

## 17. Item Rarity and Affixes

### 17.1 Rarity ladder

1. Common
2. Magic
3. Rare
4. Epic
5. Legendary

### 17.2 Rarity behavior

**Committed model:** Random bonuses by rarity.

Recommended initial rule:

| Rarity | Random affixes | Notes |
|---|---:|---|
| Common | 0 | Base item |
| Magic | 1 | One meaningful modifier |
| Rare | 2 | Build-relevant combination |
| Epic | 3 | High-value item |
| Legendary | Fixed | Named item with fixed identity and bonuses |

### 17.3 Recommended MVP affix pool

- Flat Strength.
- Flat Agility.
- Flat Vitality.
- Flat Energy.
- Increased maximum health.
- Increased maximum mana.
- Increased health regeneration.
- Increased mana regeneration.
- Increased physical damage.
- Increased magical damage.
- Increased healing.
- Increased attack speed.
- Increased gold drop amount.
- Increased experience gain.

The last two are potentially dangerous for long-term economy and progression and require confirmation before inclusion.

### 17.4 Affix restrictions — recommended

Use weighted and slot-restricted affix pools.

Examples:

- Weapons favor damage and primary attributes.
- Shields favor Vitality, health, and defensive values.
- Mage equipment favors Energy and mana.
- Cleric equipment may roll Agility, Energy, healing, or attack-speed bonuses.
- Rings may roll a broad pool.
- Avoid useless class-item combinations unless cross-build experimentation is intentional.

### 17.5 Legendary items

- Named.
- Visually distinct.
- Fixed bonuses.
- Approximately one expected drop per 50 hours of appropriate endgame hunting.
- Exact probability varies by content and boss.
- The 50-hour figure is an average target, not a guarantee.
- Global announcement remains open.

---

## 18. Refinement

### 18.1 Refinement range

Equipment can be refined from +0 through +15.

### 18.2 Refinement resources

- A jewel is consumed for each attempt.
- Jewels can drop from any monster.
- Bosses have a higher jewel-drop probability.
- Refinement may also require gold; this remains open.
- Refinement location remains open.

### 18.3 MVP success model

| Upgrade attempt | Success chance | Destruction chance if the attempt fails |
|---|---:|---:|
| +0 → +1 | 100% | 0% |
| +1 → +2 | 100% | 0% |
| +2 → +3 | 100% | 0% |
| +3 → +4 | 100% | 0% |
| +4 → +5 | 100% | 0% |
| +5 → +6 | 100% | 0% |
| +6 → +7 | 100% | 0% |
| +7 → +8 | 80% | 0% |
| +8 → +9 | 70% | 0% |
| +9 → +10 | 60% | 0% |
| +10 → +11 | 50% | 0.10% |
| +11 → +12 | 40% | 0.20% |
| +12 → +13 | 30% | 0.35% |
| +13 → +14 | 20% | 0.50% |
| +14 → +15 | 10% | 1.00% |

In the MVP:

- Failure consumes the jewel.
- Failure normally preserves the current refinement level.
- Failure never downgrades or resets the item.
- A high-level failed attempt has the listed very small conditional chance to destroy the item.
- All randomness is executed server-side.
- The result is persisted transactionally before being shown to the client.

### 18.4 Refinement stat increase

Each successful refinement increases the item's base damage or base defense by a fixed amount.

Exact increments remain open.

Recommended implementation:

```text
Refined value =
    base item value
    + refinement level × item-specific refinement increment
```

This allows high-tier items to define larger increments without requiring percentage compounding.

### 18.5 Visual refinement stages

| Refinement | Visual treatment |
|---|---|
| +0 to +2 | No glow |
| +3 to +5 | Faint glow |
| +6 to +8 | Visible glow |
| +9 to +11 | Strong glow |
| +12 to +14 | Intense animated glow |
| +15 | Unique maximum-refinement effect |

The effect applies to individual visible equipment pieces.

---

## 19. Shops and Economy

### 19.1 NPC shops

NPC shops sell:

- Potions.
- Basic equipment.
- The first active skill for each class.

### 19.2 Currency

The MVP uses at least one standard gold currency.

Premium currency is not part of the current MVP specification.

### 19.3 Gold sources

- Direct monster drops.
- Selling unwanted equipment.
- Selling duplicate skill books.
- Potential later rewards.

### 19.4 MVP gold sinks

Committed:

- Potions.
- Small reset fee.

Recommended:

- Basic equipment.
- Beginner skill.
- Teleportation fee.
- Optional refinement fee.

### 19.5 Economy principle

The game must avoid generating gold faster than players can meaningfully spend it.

Telemetry should measure:

- Gold generated per hour.
- Gold spent per hour.
- Gold held by reset count.
- Potion spending.
- Reset spending.
- Item vendor value.
- Jewel acquisition.
- Inflation over time.

---

## 20. Death

### 20.1 Respawn

On death, the character respawns in town.

Exact map-specific respawn location remains open.

### 20.2 Penalties

#### Reset 0–2

- No experience loss.
- No gold loss.

#### Reset 3+

- Lose 3% of current progress toward the next level.
- Lose 1% of carried gold.
- Cannot lose a completed level.
- Gold disappears; dropping it in the world is not currently specified.
- Equipment damage does not exist in MVP.

### 20.3 Open

- Respawn delay.
- Health and mana on respawn.
- Temporary invulnerability.
- Whether players may revive party members later.
- Boss-area respawn behavior.
- Future PvP death rules.

---

## 21. Live-Service Progression Strategy

### 21.1 MVP horizon

The MVP is balanced through approximately Reset 20.

The reset counter remains unlimited, and players may continue resetting beyond 20, but content beyond the supported horizon is not guaranteed to remain challenging or efficient.

### 21.2 Future map cadence

A new map should be considered when established players:

- Complete the latest map too quickly.
- Reach the supported reset horizon.
- Have exhausted the latest equipment chase.
- Concentrate excessively in one optimal hotspot.
- Show declining retention after repeated identical cycles.

### 21.3 Expansion principle

A new map should normally add:

- New reset-access threshold.
- New monster families.
- New visual identity.
- New hotspots.
- New bosses.
- New equipment tier or selected items.
- New named Legendary items.
- New skill books or class progression where appropriate.
- New economic sink or progression choice only when needed.

New maps should not automatically invalidate all previous equipment or zones.

---

## 22. Recommended Technology Architecture

### 22.1 Architecture goals

- Server-authoritative gameplay.
- Cross-platform desktop client.
- Automatic map instancing.
- Approximately 500 concurrent players initially.
- Approximately 100 players per map instance.
- Horizontal path toward approximately 2,000 concurrent players across multiple servers.
- Persistent progression.
- Low operational complexity during solo development.
- No premature dependence on Kubernetes.
- Ability to split services later without rewriting the client protocol.

### 22.2 Recommended stack

#### Client and game presentation

**Godot 4.x**

- 3D environment with an isometric camera.
- Godot UI for inventory, attributes, party, shops, and map selection.
- GDScript for rapid iteration or C# where the developer strongly prefers static typing.
- Desktop export targets for Windows, macOS, and Linux.

#### Authoritative map simulation

**Godot 4.x headless dedicated server** for the first implementation.

Advantages:

- Shared movement and gameplay code with the client where appropriate.
- Headless dedicated-server export.
- Faster iteration for a personal project.
- Natural fit for map instances and 3D navigation.

Restrictions:

- Never share trusted results with the client merely because code is common.
- Server-only code owns combat, drops, refinement, and persistence.
- Load testing must prove whether one process should host one or multiple map instances.

#### Backend and social services

**Nakama with server runtime code**, preferably Go for performance-sensitive extensions and long-term maintainability.

Responsibilities:

- Account authentication.
- Session management.
- Character list.
- Persistent character data.
- Inventory and currency transactions.
- Party metadata.
- Instance directory and allocation.
- Player presence.
- Future chat, trading, rankings, and guild functions.
- Handoff between login and authoritative map server.
- Administrative RPCs.
- Telemetry events.

#### Durable database

**PostgreSQL**

Responsibilities:

- Accounts and characters.
- Inventory and item instances.
- Equipment.
- Skills.
- progression.
- Currency ledger.
- Reset history.
- Refinement history.
- Audit and idempotency records.

#### Cache and ephemeral coordination

Do not add Redis on day one unless a measured need appears.

Potential later uses:

- Distributed locks.
- Rate limiting.
- Presence cache.
- Hot instance metadata.
- Queues.

#### Packaging and deployment

MVP development:

- Docker Compose.
- One Nakama instance.
- One PostgreSQL instance.
- One or more Godot headless map-server processes.
- Local or low-cost hosted environment.

Initial public deployment:

- Containerized services.
- Managed PostgreSQL where affordable.
- Multiple map-server processes.
- Reverse proxy/load balancer.
- Structured logs and metrics.
- Automated backups.

Later scaling:

- Multiple Nakama nodes.
- More map-server containers.
- Regional deployment if latency requires it.
- Agones/Kubernetes only when operational scale justifies dedicated game-server orchestration and autoscaling.

### 22.3 Why Kubernetes is deferred

Kubernetes and Agones can provide dedicated-game-server orchestration and autoscaling, but adopting them during the earliest prototype would add operational work before combat, reset, and loot are validated.

The software should be containerized and stateless where practical so migration remains possible.

### 22.4 Recommended service boundaries

```text
Godot Client
    |
    +-- HTTPS/WebSocket --> Nakama
    |       - authentication
    |       - character APIs
    |       - party and presence
    |       - instance allocation
    |
    +-- UDP/ENet or selected real-time protocol --> Godot Map Server
            - movement simulation
            - monsters
            - combat
            - drops
            - pickups
            - map-local party state
            - authoritative state replication
            |
            +-- trusted server API --> Nakama/PostgreSQL
                    - load character
                    - save progression
                    - transactional inventory changes
                    - reset
                    - refinement
                    - logout snapshot
```

### 22.5 Instance allocation

Recommended flow:

1. Client authenticates with Nakama.
2. Client selects character.
3. Backend validates character and desired map.
4. Backend selects an available compatible map instance.
5. Backend issues a short-lived signed connection ticket.
6. Client connects to the selected map server.
7. Map server validates the ticket with the backend or signed key.
8. Character state is loaded.
9. Player joins the map.
10. A player choosing another instance requests a controlled handoff.

### 22.6 Persistence safety

Use transactional and idempotent operations for:

- Loot pickup.
- Item sale.
- Skill learning.
- Equipment changes.
- Refinement.
- Reset.
- Gold spending.
- Character logout.
- Map transfer.

Every economy-changing command should include a unique operation ID so retries cannot duplicate items or currency.

### 22.7 Scaling model

- One logical map may have many instances.
- Each instance is owned by exactly one authoritative map-server process at a time.
- Players inside an instance only receive nearby entity updates.
- Instance capacity begins below 100 during testing and increases only after load tests.
- Map-server processes scale horizontally.
- Parties are allocated together where capacity allows.
- Cross-instance world state is minimal in MVP.
- No combat or loot interaction occurs across instances.

### 22.8 Scalability risk

A target of 100 players plus dense monster populations in one real-time action instance is ambitious.

Before treating 100 as guaranteed, load tests must simulate:

- 100 connected players.
- Dense hotspots.
- Hundreds or thousands of active monsters.
- Frequent movement.
- Area-of-effect skills.
- Drop creation and pickup.
- Party updates.
- Interest-management filtering.
- Save traffic.
- Client bandwidth on typical consumer connections.

The implementation should initially validate 20, then 50, then 100 players per instance.

---

## 23. Security and Anti-Cheat Principles

The server must never trust the client for:

- Position.
- Movement speed.
- Attack rate.
- Cooldowns.
- Mana.
- Damage.
- Healing.
- Monster death.
- Drop creation.
- Drop ownership.
- Loot pickup.
- Experience.
- Levels.
- Reset eligibility.
- Attribute points.
- Inventory.
- Gold.
- Item rarity.
- Affixes.
- Refinement result.

Recommended controls:

- Signed sessions and short-lived map tickets.
- Rate limiting.
- Input sequence numbers.
- Server-side distance and line-of-sight checks where applicable.
- Server-generated random results.
- Transaction logs for economy changes.
- Idempotency keys.
- Administrative audit logs.
- Detection of impossible movement or action frequency.
- No direct client database access.

---

## 24. Data-Driven Content

The following should be data-configured rather than hardcoded:

- Classes.
- Base attributes.
- Level experience table.
- Monster definitions.
- Monster spawn regions.
- Respawn rates.
- Drop tables.
- Skill definitions.
- Skill coefficients.
- Item bases.
- Equipment requirements.
- Rarity weights.
- Affix pools.
- Refinement probabilities.
- Refinement increments.
- Map reset requirements.
- Shop inventory.
- Prices.
- Death penalties.
- Party experience bonuses.
- Teleport destinations.

Recommended format during development:

- Version-controlled JSON, YAML, CSV, or Godot Resources.
- Validated by automated content-schema tests.
- Imported into server-owned definitions.
- Client receives only display-safe content.

---

## 25. Observability and Analytics

### 25.1 Technical telemetry

- Connected players.
- Players per instance.
- Server tick duration.
- Tick overruns.
- CPU and memory.
- Incoming and outgoing bandwidth.
- Entity counts.
- Monster counts.
- Drops per minute.
- Database latency.
- Save failures.
- Disconnect rate.
- Crash rate.
- Map transfer failures.

### 25.2 Product telemetry

- Session duration.
- Time to level bands.
- Time to first reset.
- Time per later reset.
- Deaths by map and monster.
- Experience per minute.
- Gold generated and spent.
- Loot pickup rate.
- Items left to despawn.
- Rarity frequency.
- Jewel frequency.
- Refinement attempts, successes, failures, and destructions.
- Build distribution.
- Skill-book acquisition time.
- Party formation rate.
- Solo versus party progression.
- Retention after first reset.
- Retention after Reset 5, 10, and 20.

### 25.3 Core MVP success indicators

The MVP has promising evidence when:

- Players voluntarily continue grinding after understanding the loop.
- Players perform a reset and begin another cycle without requiring external rewards.
- Rare drops create observable excitement and build changes.
- No class has dramatically worse progression without an intentional support benefit.
- Party play is attractive but not mandatory.
- Server performance remains stable at the tested instance target.

Exact numeric thresholds remain open.

---

## 26. Initial Delivery Phases

### Phase 0 — Offline combat prototype

- One class.
- One small test arena.
- WASD movement.
- Targeting.
- Basic attack.
- One area ability.
- One monster type.
- Dense spawn test.
- No networking.

**Exit criterion:** Movement and pack clearing are enjoyable.

### Phase 1 — Authoritative vertical slice

- Godot client.
- Headless authoritative server.
- One class.
- One map section.
- Server-owned movement and combat.
- Experience and levels.
- Basic equipment.
- Persistent character.

**Exit criterion:** One player can reconnect without progression corruption.

### Phase 2 — Multiplayer hunting slice

- 10–20 concurrent test players.
- Interest management.
- Monster contribution.
- Ground loot.
- Pickup reservation.
- Party basics.
- Instance joining.

**Exit criterion:** Multiplayer hunting remains responsive and loot cannot be duplicated.

### Phase 3 — Reset slice

- Level curve accelerated for testing.
- Level 400.
- Reset NPC.
- Reset fee.
- Reset point calculation.
- Equipment retention.
- Skill retention.
- Teleport to Map 1.
- Reset telemetry.

**Exit criterion:** Repeated resets are reliable and understandable.

### Phase 4 — Content-complete MVP alpha

- Three classes.
- Three maps.
- Five equipment tiers per class.
- Nine equipment slots.
- Rarity and affixes.
- Refinement +15.
- Skill books.
- Shops.
- Death penalties.
- Six-player parties.
- Automated instancing.

### Phase 5 — Scale and publishability

- 20-player load test.
- 50-player load test.
- 100-player target test.
- Backup and restore.
- Moderation basics.
- Patch/version compatibility.
- Crash reporting.
- Security review.
- Closed external playtest.

---

## 27. MVP Acceptance Criteria

### Accounts and characters

- A player can authenticate.
- A player can create a named Warrior, Mage, or Cleric.
- Character state persists after reconnect.
- Duplicate character names are handled according to the chosen naming policy.

### Combat

- Movement is responsive.
- The server rejects impossible movement and action rates.
- Normal monsters support rapid group clearing.
- Damage and healing are server-calculated.
- All three classes can progress solo.

### Progression

- Level 1–400 works.
- Every gained level grants exactly five points.
- Reset points use `completed resets × 25`.
- No stat respec exists outside reset.
- Reset is optional at level 400.
- Reset retains the agreed state and removes the agreed state.
- Content is test-balanced through Reset 20.

### Equipment and loot

- Drops appear in the world.
- Reservation lasts eight seconds.
- Loot despawns after sixty seconds.
- Solo and party ownership rules work.
- Equipment restrictions work.
- Equipped reset-retained items remain active until removed.
- Five rarities work.
- Affixes are server-generated.
- Five visible equipment tiers exist per class.
- Refinement +0 to +15 works transactionally.
- Glow can be disabled.

### Multiplayer

- Players see nearby players.
- Parties support up to six players.
- Party loot assigns items randomly among nearby eligible members.
- Players can switch instance to meet friends when capacity permits.
- Map instances are isolated from one another.
- The system supports progressive load testing toward 100 players per instance.

---

## 28. Major Risks

### 28.1 Content-production risk

Five visual sets × three classes × independently visible armor pieces creates significant 3D-art work before weapons, monsters, maps, effects, animation, and Legendary items are counted.

**Mitigation:** Modular equipment, shared skeletons, aggressive reuse of animation rigs, and a strict visual-tier plan.

### 28.2 Networking risk

One hundred players plus dense monsters and frequent area attacks may exceed the first implementation's CPU or bandwidth budget.

**Mitigation:** Interest management, low initial tick rate, server profiling, incremental load tests, and instance caps lower than 100 until proven.

### 28.3 Balance risk

Unlimited resets and retained equipment can make early content trivial and cause class progression to diverge.

**Mitigation:** Balance MVP through Reset 20, add later maps, track time-per-reset by class, and keep all values data-driven.

### 28.4 Cleric fairness risk

Damage-based contribution can under-reward healing.

**Mitigation:** Party ownership, healing/buff contribution rules, and party experience eligibility independent of raw damage.

### 28.5 Loot frustration risk

Rare class skills can be blocked by randomness.

**Mitigation:** Class-weighted skill books, boss sources, and a future fallback or pity system if testing shows excessive frustration.

### 28.6 Economy risk

Gold from dense grinding can inflate rapidly while potions remain the main sink.

**Mitigation:** Reset, teleport, refinement, and vendor costs; telemetry before adding trading.

### 28.7 Item-destruction risk

Even a one-percent conditional destruction chance can cause severe frustration on a rare Legendary item.

**Mitigation:** Explicit confirmation, transparent probabilities, audit logging, and later protection items. This must be playtested.

### 28.8 Legal/IP risk

The game may use generic fantasy archetypes, but should not copy proprietary names, creatures, skills, text, maps, assets, UI, or lore from existing games or tabletop systems.

**Mitigation:** Original naming, visual identity, mechanics, lore, assets, and a license review before directly adapting any open rules material.

---

## 29. Open Decisions Register

### Product and progression

- Exact experience curve.
- Exact map access reset thresholds.
- Exact reset fee.
- Teleport fees.
- Level relevance for experience.
- Target time per reset by class.

### Combat

- Targeting details.
- Attack-while-moving rules.
- Auto-approach behavior.
- Homing projectiles.
- Ground-targeted skills.
- Cast interruption.
- Resource systems.
- Cooldowns.
- Crowd control.
- Boss mechanics.

### Classes

- Final skill lists.
- Warrior weapon families and signature-skill name.
- Mage Ring of Flame behavior.
- Cleric weapon, shield, buff, and signature skill.
- Passive traits.
- Number of skills per class.

### Monsters and maps

- Map names.
- Monster families.
- Boss roster.
- Spawn and respawn model.
- Hotspot count.
- Map 3 progression distribution through Reset 20.

### Loot and equipment

- Inventory design.
- Drop-label and pickup interaction.
- Affix list.
- Affix ranges.
- Class weighting.
- Legendary roster.
- Legendary announcement.
- Refinement stat increments.
- Refinement location and fees.
- Item destruction presentation.

### Social and operations

- Chat channels.
- Naming and moderation policy.
- Disconnection handling.
- Instance-change cooldown.
- Party persistence.
- Server region.
- Patch distribution.
- Account recovery.
- Privacy and terms.

---

## 30. Technical Reference Notes

The recommended stack is based on capabilities documented by the respective projects:

- Godot supports headless operation and dedicated-server exports in Godot 4.x.
- Nakama supports server-authoritative real-time multiplayer, match/session management, clustering, and backend game services.
- Agones is intended for hosting and scaling dedicated game servers on Kubernetes and is a possible later operational layer rather than an MVP requirement.

Official references:

- https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html
- https://docs.godotengine.org/en/stable/about/list_of_features.html
- https://heroiclabs.com/docs/nakama/concepts/multiplayer/authoritative/
- https://heroiclabs.com/docs/nakama/getting-started/architecture/
- https://heroiclabs.com/docs/nakama/concepts/multiplayer/session-based/
- https://agones.dev/site/docs/

---

## 31. Revision History

| Version | Date | Summary |
|---|---|---|
| 0.1 | 2026-08-05 | Initial product and technical specification assembled from design interview rounds 1–3. |
