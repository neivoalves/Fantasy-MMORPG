# Fantasy Reset MMORPG

A persistent fantasy online role-playing game centered on dense monster hunting, physical loot, and long-term character growth through repeated resets.

## Language

**MVP**:
The first freely downloadable, non-monetized version with open account registration, intended to validate the combat-and-grinding loop, reset motivation, and loot-driven build decisions, with content balanced through Reset 20. It follows Closed Beta, inherits its persistent progression, and has no planned wipes; unconditional goodwill donations confer no access, benefits, influence, or commitments.
_Avoid_: Prototype, Phase 0, alpha

**Phase 0**:
The first implementation milestone: an offline combat prototype that tests movement, targeting, and dense pack clearing without networking.
_Avoid_: MVP

**Prototype phases**:
Phases 0–3, where individual gameplay and technical slices are validated and all test data may be wiped at any time.
_Avoid_: MVP releases, Beta

**MVP Alpha**:
The content-complete invited-testing stage in which progression data may still be wiped with notice.
_Avoid_: Public MVP, Beta

**Closed Beta**:
The final invited pre-release stage, beginning after the last planned wipe. Progression becomes persistent when Closed Beta begins and carries into the public MVP.
_Avoid_: Closed external playtest, public MVP

**Reset**:
A voluntary progression cycle available at level 400 that returns the character to level 1, retains equipment and skills, and grants permanent starting attribute points.
_Avoid_: Prestige, rebirth

**Experience relevance**:
The relationship between a character's current level and a monster's intended level band that determines the experience awarded. Reset count and map access do not directly determine experience relevance.
_Avoid_: Reset-scaled experience, map-only experience

**Map unlock**:
The permanent access state for a world map. Map 1 is always available, Map 2 unlocks during the first level journey, and Map 3 unlocks upon completing the first Reset.
_Avoid_: Instance access, internal map gate

**World band**:
The progression region whose monsters, rewards, and danger are intended for a range of completed Resets. World bands guide the efficient route but do not impose internal Reset gates within an unlocked map.
_Avoid_: Difficulty mode, hard reset gate

**Reset journey target**:
A telemetry and playtest target for average time from level 1 to level 400 within a completed-Reset band. It is not a player-facing promise or a mandatory completion time.
_Avoid_: Time limit, reset timer

**Visual equipment tier**:
A distinct class-specific equipment appearance tier. The public MVP has three visual equipment tiers per class, while its five mechanical equipment tiers remain separate progression tiers.
_Avoid_: Mechanical equipment tier, rarity

**Validation window**:
The eight-week period after stable public-MVP launch in which player behavior is evaluated against the combat, reset, and loot-build hypotheses. Downloads, donations, and revenue do not themselves establish validation success.
_Avoid_: Launch period, revenue target

**MVP content floor**:
The smallest public-MVP content scope that still tests the three validation hypotheses: three solo-viable classes, three maps, the Reset 20 world-band route, five mechanical equipment tiers, and three visual equipment tiers per class.
_Avoid_: Stretch content, production backlog

**Validation scorecard**:
The minimum observed outcomes required within the validation window to treat the public MVP as validated: returning sessions, first resets and continued reset play, loot-driven build decisions, positive loop ratings, and no confirmed durable-transaction loss or duplication.
_Avoid_: Download target, revenue goal

**Conditional item destruction**:
The intentional refinement outcome in which a failed high-level attempt permanently removes the refined item according to its disclosed probability. It is part of the public-MVP refinement contract rather than a later-release change.
_Avoid_: Transaction loss, accidental deletion

**Refinement NPC**:
The NPC required for every destruction-risk refinement attempt, beginning with +10 to +11. It is the future interaction point for an optional item-protection consumable without changing the core refinement flow.
_Avoid_: Normal refinement interaction, protection item

**Destruction-risk confirmation**:
The per-attempt explicit confirmation required before a destruction-risk refinement attempt. It discloses the item, current and target refinement, success and destruction probabilities, consumed costs, and permanent outcome.
_Avoid_: Generic warning, one-time opt-in

**Ground-loot pickup**:
The action that collects the nearest eligible ground drop within pickup range when the player presses the pickup key. It includes gold as well as inventory items and does not require selecting the drop first.
_Avoid_: Click-to-loot, selected-item pickup

**Loot reservation state**:
The visible ownership status of a physical ground drop: reserved to the player, reserved to another player, or free-for-all after reservation expiry.
_Avoid_: Hidden ownership, personal loot

**Universal Health and Mana**:
The two combat resources every class has: Health determines survival, and Mana powers active skills. They recover naturally and are not class-specific systems.
_Avoid_: Rage, stamina, class resource

**Sustainable normal grinding**:
The expected state of same-tier hunting in which ordinary pack clearing can continue without scheduled recovery breaks or potion consumption; recovery pressure comes from overreach, unusual damage, or depleted reserves.
_Avoid_: Potion-led grinding, mandatory downtime

**Manual potion activation**:
Potion use that occurs only from an explicit player input. The MVP has no threshold-triggered or automatic potion use.
_Avoid_: Auto-potion, automatic recovery

**In-combat recovery**:
The slow natural Health and Mana regeneration active while a character is in combat. It is distinct from the faster recovery available after combat.
_Avoid_: No-combat-only regeneration

**Accelerated recovery**:
The faster natural Health and Mana regeneration that begins after a short period with no hostile action or damage. Movement, targeting, looting, and nearby monsters do not prevent it.
_Avoid_: Proximity-based recovery

**Independent potion cooldowns**:
The rule that Health and Mana potions have separate cooldowns, so using one does not delay use of the other.
_Avoid_: Shared potion cooldown

**Resource-family potion cooldown**:
The cooldown shared by every potion tier for one resource type. Drinking any Health potion delays all Health potions but not Mana potions, and vice versa.
_Avoid_: Tier-specific cooldown

**Potion tier**:
One of the three progression-banded, shop-purchasable Health or Mana potion strengths: early, mid, or late.
_Avoid_: Potion rarity

**Manual instant potion**:
A shop-purchased potion that immediately restores Health or Mana only when the player activates it. It may be used while moving or during a hard cast without interrupting that action.
_Avoid_: Recovery-over-time potion, auto-potion
