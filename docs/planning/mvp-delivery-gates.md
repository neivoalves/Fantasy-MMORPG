# MVP delivery gates

This is the acceptance-criteria source for the Fantasy Reset MMORPG MVP plan. It consolidates accepted Wayfinder decisions into phase exits; it does not replace their detailed contracts.

## How to use a gate

A gate passes only when its evidence is recorded against an immutable source revision, exact content/package and schema versions, environment, run window, participant count where applicable, raw measurements or test results, known exceptions, and the Launch Owner's pass/fail decision. A dashboard screenshot, a successful deployment, or a claim that a test was run is not sufficient evidence.

Any stated assertion failure, unexplained durable-data inconsistency, unsupported platform result, or missing evidence blocks the applicable phase. A later phase may not waive an earlier gate. Numerical tuning remains deliberately outside these gates unless a decision has fixed a number.

## Phase 0 — Offline combat prototype

**Exit: the offline combat loop is ready to carry into authoritative work.**

- Run five target-player sessions after a controls briefing of no more than two minutes. Each player clears three packs without coaching.
- At least four of the five rate movement ownership, action predictability, and pack-clearing enjoyment at least 4/5, and voluntarily accept an offered fourth pack.
- No two participants independently report that the game stole control.
- Observation proves that manual override immediately stops auto-approach or a hard cast, ground placement never auto-approaches, and a homing projectile never retargets.
- Retain the participant records and diagnostic pack-clear time, kills/minute, rejected casts, and override counts. These diagnose failures; they are not substitute enjoyment thresholds.
- Preserve only the accepted input grammar, behavioral cases, provisional feel measurements, evidence records, and explicitly validated licensed assets. Dispose of the prototype authority loop and its implementation shell.

## Phase 1 — Authoritative vertical slice

**Exit: one player can play, reconnect, and preserve acknowledged progression without corrupting state.**

- Record a one-player authoritative run covering movement, combat, Experience/level change, an acknowledged item or Gold mutation, reconnect, Safe Logout, and a server/process interruption.
- For every acknowledged Durable Command exercised, the resulting state, ledger/audit entry, and Durable Operation Receipt agree. Replaying the same Operation ID returns the original result; reusing it with a different request is rejected; no acknowledged result is lost, duplicated, rerolled, or partially applied.
- Progression Checkpoints are monotonic: duplicate and old checkpoint sequence submissions do not advance or regress state. A forced Safe Logout, Map Handoff, drain, or cutover settles eligible progress before authority ends. The test proves that no more than the accepted continuous-combat window can be lost on authority failure.
- The Godot transport spike proves distinct ENet channels and transfer modes at both 100 ms RTT and the supported 150 ms RTT, with representative jitter and loss. It records correction count and magnitude, hard snaps, action latency/rejection, loss/retransmit, interpolation underruns, tick percentiles/debt, message bytes, client bandwidth, total egress, and interest-set churn.
- Re-run the movement-ownership evidence with impairment enabled. Manual movement must react locally and converge to authority; a repeated "the game stole control" observation fails the phase.

## Phase 2 — Multiplayer hunting slice

**Exit: multiplayer hunting is responsive and physical loot cannot be duplicated.**

- A 10–20-player representative session exercises dense hunting, Party creation and continuity, party and public chat, contribution/Experience allocation, Ground Drops, pickup reservations, instance joining, reconnect, and an instance handoff.
- The recorded scenario set includes concurrent or lost-reply pickup attempts, expired reservations, recipient selection, disconnect/reconnect, party regrouping, duplicate admission redemption, stale authority, and capacity disagreement. Each reaches the contractually specified outcome; none creates duplicated loot, an overlapping live authority, an overbooked hard occupancy, or an unaccounted acknowledged mutation.
- Support, healer, and damage contribution cases demonstrate the accepted Claimant and nearby-party reward rules; loot remains individually eligible and party membership does not become a cross-instance combat or loot channel.
- The emitted Telemetry Contract contains the Phase 1 network measures plus admissions, reservations, reattachments, queue states, instance lease health, Durable Command/checkpoint latency and backlog, and per-instance occupancy.

## Phase 3 — Reset slice

**Exit: the Reset loop is reliable and understandable without a hidden progression gate.**

- Each class completes the accelerated test journey to level 400 and performs a Reset. The recorded before/after state proves the approved retained equipment and Skills, reset count, attribute reconstruction, fee, Map 1 destination, and removal of only the approved progress.
- Lost-reply, retry, stale-authority, and duplicate-operation cases show the Reset fee and result apply exactly once. Any error is resolved through the original Durable Operation Receipt, never by issuing a new operation.
- Reset travel, Map access, skill access, death, and loot cases prove that no Boss, party, Legendary, quest, or random drop becomes a required Reset or basic progression gate.
- Reset telemetry records time-to-level-400, reset completion, return-cycle start, fee/source-sink effects, and failures. It is retained as tuning evidence, not treated as a success threshold.

## Phase 4 — Content-complete MVP Alpha

**Exit: the complete wipeable MVP content floor is playable and internally consistent.**

- Content validation reports exactly three solo-viable classes, three Maps, nine seamless World Bands, three Primary Hubs, at least 18 Hotspots, at least 36 independently usable Spawn Regions, six public Boss territories, six reusable Monster Families, and the Reset 20 route. Every normal Hotspot is within the accepted roughly three-minute base-speed travel budget from its Primary Hub.
- Each World Band contains both Open and Confined Hotspots with two independently usable Spawn Regions; normal travel, Map access, and Reset progression remain unblocked by Bosses or other optional content.
- A per-class content report verifies the approved seven-part kits, solo-progression safeguard, supported weapon/off-hand restrictions, Health/Mana recovery contract, and at least one viable build direction without a Legendary.
- Item and drop validation covers five mechanical equipment tiers, three visual equipment tiers per class, five rarities, server-generated Affixes, transactional refinement through +15, accepted Ground Drop visibility/reservation behavior, recipient-first Class Weighting, and the approved 24-item Legendary roster. Normal Monsters never yield Legendaries.
- Content-package validation proves immutable Content Identifiers, schema validation, display-safe projections, a compatibility manifest, eager migration behavior, and a single authoritative package. A candidate with an unknown identifier or failed invariant cannot activate.
- Alpha remains wipeable. The evidence bundle records the source/content digest, playthrough and acceptance-case results, content validation report, known balance findings, and explicit wipe notice posture.

## Phase 5 — scale, Persistent Hosting, and publishability

### Instance performance and capacity

- The representative Godot workload includes hard occupancy (Map Admissions, vulnerable Disconnect Presences, and Admission Reservations), dense Monsters, area attacks, homing projectiles, Ground Drops, Party views, interest churn, normal staggered 60-second checkpoints, forced-settlement bursts, and synchronous Durable Commands. Empty socket counts do not qualify capacity.
- The 20-player public guarantee passes only with simulation p95 at most 25 ms, p99 at most 40 ms, no sustained tick debt, client p95 at most 80 KB/s downstream and 15 KB/s upstream, checkpoint p99 below two minutes, database transactions at most 100 ms p95 and 250 ms p99, and no unbounded command/checkpoint backlog.
- Start with one Map Instance per map-server process. More instances per process require simultaneous representative-load evidence showing every sibling independently holds the same gates. The service queues rather than lowers its 20 Hz simulation rate or exceeds proven capacity.
- Profile 50 players before release if feasible; it may be enabled only after repeated passes of the same gates plus gameplay egress at most 40 Mbit/s. A 100-player run is stretch-only and cannot weaken the 20-player guarantee.
- The production forecast remains within €600–€900/month expected cost and the €1,200 monthly / €15,000 rolling annual pre-VAT ceiling. Alerts exist at 50%, 75%, and 90%; a non-compliant topology delays launch rather than weakening a gate.

### Persistent Hosting qualification before Closed Beta

- Run the PostgreSQL correctness suite for duplicate/different-digest operations, stale versions/generations, checkpoint ordering, inventory/economy/refinement/Party/session/admission/lease/handoff races, connection loss around commit, fencing, deletion, restore-without-resurrection, and interrupted content migration. An unexplained deadlock, orphan, duplicate, partial result, acknowledged loss, constraint bypass, or resurrection fails the gate.
- Use at least 10,000 accounts, 30,000 Characters, 3 million items, 10 million receipt/ledger rows, and full-retention chat/audit/support data—or twice the projected first-year population, if higher.
- Run two hours at 500 concurrent sessions/admissions with the gameplay mix, 100 Durable Commands/second, staggered checkpoints, chat, and directory work; add a 15-minute 200-command/second burst with reconnect/login pressure, drain settlement, admission/handoff churn, support/report reads, and a writer failover.
- Pass with zero integrity failures; pool acquisition and lock wait at most 50 ms p99; runtime connections below 70%; steady CPU below 60% and burst below 80%; stable memory/IO/vacuum; reader lag below one second steady and five seconds burst, recovering below one second within five minutes; and critical query plans retaining their gate.
- A failover and isolated full restore prove acknowledged durability, four-hour restoration, deletion-journal reapplication, receipt/ledger/audit continuity, package/schema compatibility, and staged reopening. The evidence bundle includes migration checksums, query plans, load/invariant data, timeline, restore report, role grants, retention jobs, and signed Release Gate.

### Security, operations, and launch surfaces

- Persistent Hosting runs in Frankfurt on the accepted separated topology: private PostgreSQL durable quorum across three Availability Zones, redundant application services over at least two, pre-provisioned map capacity, immutable artifacts/backups, separate Public Site, Account Portal, and protected Operator Console. No Kubernetes, Agones, day-one Redis, or direct Map-server database access is introduced.
- The release evidence contains an immutable artifact digest, compatibility manifest, migration dry run, recovery point, announced drain, forward/rollback posture, health checks, and Launch Owner approval. Releases never use unattended migration, hidden override, or production hot reload.
- Windows x86_64 is timestamp-signed, macOS Universal 2 is Developer-ID signed, hardened, notarized, and stapled, and Linux x86_64 passes clean Ubuntu 24.04 verification. itch.io remains No payments and Butler promotion is an explicit Release Gate action.
- The launch territory is Germany for adults 18+ only. Before public registration, retain the counsel/Launch Owner evidence for the territory policy and a defensible German Game Classification, display the required age/classification information, and prove the Neutral Age Screen does not retain raw date of birth. Platform, privacy, Terms, account recovery, export/deletion, and fallback support surfaces are live and verified.
- Security review verifies first-party verified-email accounts, 12–128-character compromised-password protection, time-limited reset links, phishing-resistant MFA for Privileged Operator Identities, separated roles, audited sensitive actions, managed secret rotation, layered rate controls, and no automatic account/IP sanctions, invasive fingerprinting, or payment-linked authority.
- Public web services sit behind the accepted AWS edge. The evidence includes current support/contract capture, written UDP-path confirmation, quota approvals, origin-isolation and controlled-overload tests, redacted WAF/flow/application telemetry, an escalation rehearsal, and normal/attack cost estimates. Automation may expire traffic controls but never impose permanent IP or account sanctions.
- Monitoring and alerts cover durable quorum, backup/restore, encryption/key faults, Release Gate failures, tick debt, checkpoint age, and security incidents. The support/incident drill verifies intake receipts, protected fallback contact, Service Status, escalation records, evidence retention, and Recovery Reconciliation without manual possession grants.

## Closed Beta and public MVP release

**Closed Beta opens only after the Phase 5 Persistent Hosting gate.** It starts with fresh Accounts and persistent progression under final territory, age, privacy, security, and recovery controls; no Prototype Hosting player state carries over. A planned wipe after this boundary blocks release.

**Public MVP release requires:** all preceding gates passing against the release candidate, a signed Release Gate, no unresolved acknowledged-data integrity defect, a completed recovery drill, verified release artifacts on all supported platforms, current legal/classification/territory evidence, live status/support/security routes, and a cost forecast within the hard ceiling. The 99% monthly availability target is an internal operational target, not a public SLA.

## Post-launch validation (not a release gate)

For the eight weeks after a stable public release, the validation scorecard records 50 players completing three sessions, 20 reaching level 400, 10 completing a Reset and beginning another cycle, more than 50% positive combat-and-grinding ratings from the returning cohort, at least 25% receiving a tracked high-value item that makes or is reported to make a meaningful build change, and zero confirmed loss or duplication of acknowledged durable transactions. Downloads, donations, and revenue do not count as validation evidence.
