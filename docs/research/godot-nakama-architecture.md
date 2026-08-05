# Godot–Nakama architecture capability check

Research date: 2026-08-05  
Source question: [Verify the Godot–Nakama architecture against current capabilities](https://github.com/neivoalves/Fantasy-MMORPG/issues/3)

## Decision

The proposed topology is viable for the MVP **if it is narrowed to a deliberately simple two-plane architecture**:

- Godot clients keep an HTTPS/WebSocket connection to Nakama for accounts, character APIs, parties, presence, and durable mutations.
- The same clients connect directly to a pre-provisioned Godot headless map server over ENet for authoritative movement and combat.
- Nakama runtime RPCs issue and redeem short-lived, single-use map-admission tickets and commit all durable character/economy changes.
- Map servers never connect directly to PostgreSQL.
- The MVP uses a fixed pool of map-server processes plus a small registry/allocator in Nakama runtime code; automatic process creation and autoscaling remain post-MVP.

This fits a solo developer because every required building block is currently supported, while the custom work is limited to game-specific runtime RPCs, a small instance registry, ticket redemption, and the Godot replication protocol. It does **not** assume that Nakama automatically discovers, launches, health-checks, or retires arbitrary Godot server processes.

Two parts of the draft should be corrected before `/to-spec`:

1. Replace the proposed gameplay-specific PostgreSQL tables and direct map-server database path with Nakama's Storage Engine, wallets, and runtime transactions for the MVP. Current Nakama guidance calls that its sanctioned persistence layer and advises against custom SQL and custom tables because they bypass managed compatibility, permissions, clustering support, and schema management. Batched storage writes are transactional, and `MultiUpdate` can atomically combine storage and wallet changes. ([Nakama runtime best practices](https://heroiclabs.com/docs/nakama/server-framework/introduction/best-practices/), [authoritative storage](https://heroiclabs.com/docs/nakama/client-libraries/snippets/authoritative-write/))
2. Replace “automatic map instancing” with “application-level allocation from a fixed, pre-provisioned pool” for the MVP. Nakama documents external headless servers as session-based multiplayer that requires an orchestration layer; its first-party example delegates provisioning to GameLift, and it says other game-server management services can be integrated. Nakama therefore supplies useful coordination primitives, not a generic self-hosted Godot process orchestrator. ([Nakama session-based multiplayer](https://heroiclabs.com/docs/nakama/concepts/multiplayer/session-based/), [Nakama authoritative multiplayer](https://heroiclabs.com/docs/nakama/concepts/multiplayer/authoritative/))

## Capability findings

### Godot client and authoritative map server

Godot supports this half of the topology without an engine fork:

- Current stable Godot can run an editor or exported project with `--headless`, and its dedicated-server export mode can strip visual resources and set the `dedicated_server` feature tag. ([Godot dedicated-server export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html))
- Current stable Godot supports exported projects on Windows, macOS, and Linux. Its export tooling produces the corresponding `.exe`, `.app`/`.zip`, and Linux executable artifacts. ([Godot feature list](https://docs.godotengine.org/en/stable/about/list_of_features.html), [Godot project export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html))
- Godot's high-level multiplayer API uses UDP/ENet and supports unreliable, reliable, and ordered transfers; ENet channels allow unrelated ordered streams to avoid blocking one another. ([Godot feature list](https://docs.godotengine.org/en/stable/about/list_of_features.html), [Godot high-level multiplayer](https://docs.godotengine.org/en/4.0/tutorials/networking/high_level_multiplayer.html))
- `ENetMultiplayerPeer` can create a server or client, exposes channel and bandwidth controls, and supports up to 4095 configured clients while explicitly warning that achievable concurrency depends on the application. The 100-player target therefore remains a load-test result, not a framework guarantee. ([Godot `ENetMultiplayerPeer`](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html))

The client and map server are both Godot, which matters: Godot documents its high-level `MultiplayerAPI` protocol as an implementation detail not intended for non-Godot servers. The proposed Godot-to-Godot ENet leg stays within that constraint. ([Godot `MultiplayerPeer`](https://docs.godotengine.org/en/stable/classes/class_multiplayerpeer.html))

### Nakama integration

Nakama supplies the proposed account/social plane:

- Nakama's official Godot client is written in GDScript for Godot 4.0+ and implements its HTTP API and socket options. The current guide covers authentication, sessions, storage, RPCs, real-time sockets, matchmaker, and parties. ([official SDK repository](https://github.com/heroiclabs/nakama-godot), [Godot 4 client guide](https://heroiclabs.com/docs/nakama/client-libraries/godot/))
- Authentication produces signed JWT session tokens, while the socket connection exposes real-time features such as presence and chat. ([Nakama authentication](https://heroiclabs.com/docs/nakama/concepts/authentication/), [Nakama sessions](https://heroiclabs.com/docs/nakama/concepts/session/))
- Real-time parties are ephemeral, require at least one connected member to continue existing, and can place a party into matchmaking together. They suit the MVP's online party metadata but do not satisfy durable party persistence by themselves. ([Nakama parties](https://heroiclabs.com/docs/nakama/concepts/parties/))
- Nakama runtime code can expose RPCs, distinguish server-to-server invocations from client calls, and integrate with external services over HTTPS. The `runtime.http_key` protects server-to-server runtime invocations and must never be shipped in client code. ([runtime introduction](https://heroiclabs.com/docs/nakama/server-framework/introduction/), [server configuration](https://heroiclabs.com/docs/nakama/getting-started/configuration/), [Heroic Cloud key guidance](https://heroiclabs.com/docs/heroic-cloud/titles/nakama-deployments/))

These capabilities support a clean trust boundary: the client authenticates to Nakama normally; Nakama returns a game-specific map ticket; the client presents that ticket to the Godot map server; and the map server redeems it through a server-only Nakama RPC before loading character state. This ticket protocol is custom application logic, not a built-in Nakama-to-Godot handoff feature.

### Runtime and supported versions

As of the research date, Nakama 3.40.0 is the latest documented release and requires `nakama-common` 1.47.0 for Go runtime modules. The compatibility pair must be pinned together. ([Nakama release notes](https://heroiclabs.com/docs/nakama/getting-started/release-notes/))

Go runtime extensions remain supported, but they are not the lowest-complexity default. The current runtime introduction recommends the JavaScript VM, while the Go runtime requires a compiled plugin whose dependency version matches Nakama; it also discourages goroutines and process-global shared state for multi-node compatibility. For a solo MVP, TypeScript/JavaScript runtime code is the safer default for allocation, tickets, character commands, and telemetry. Adopt Go only if a measured runtime bottleneck or required library justifies the extra build/version coupling. ([runtime introduction](https://heroiclabs.com/docs/nakama/server-framework/introduction/), [Go runtime restrictions](https://heroiclabs.com/docs/nakama/server-framework/go-runtime/), [Nakama release notes](https://heroiclabs.com/docs/nakama/getting-started/release-notes/))

Docker Compose with Nakama and PostgreSQL is an officially documented development setup. However, self-hosted multi-node Nakama clustering is an Enterprise feature; the open-source MVP should plan around one Nakama node and scale map-server processes independently. A later need for Nakama high availability requires Heroic Cloud, Nakama Enterprise, or a separate architecture decision. ([Docker Compose installation](https://heroiclabs.com/docs/nakama/getting-started/install/docker/), [Nakama architecture](https://heroiclabs.com/docs/nakama/getting-started/architecture/), [server configuration](https://heroiclabs.com/docs/nakama/getting-started/configuration/))

## Recommended MVP topology

```text
Godot desktop client
  ├─ HTTPS + WebSocket/TLS → single Nakama node
  │    auth, session, character APIs, party/presence,
  │    instance registry/allocation, durable mutations
  │
  └─ ENet/UDP → assigned Godot headless map server
       movement, combat, monsters, interest management,
       drops while on the ground, authoritative replication
           │
           └─ HTTPS + runtime HTTP key → Nakama server-only RPCs
                redeem map ticket, load snapshot,
                commit idempotent progression/economy operations

Nakama → PostgreSQL through Nakama's managed persistence APIs
```

### Admission and handoff protocol

1. Client authenticates to Nakama and selects a character.
2. A Nakama RPC checks access and chooses a healthy compatible process from a fixed instance registry.
3. The RPC creates an opaque, random, short-lived, single-use ticket stored server-only with character ID, account ID, instance ID, content/protocol version, expiry, and a consumed flag.
4. Client connects to the advertised Godot ENet endpoint and sends the ticket as its first application message.
5. The map server calls a server-only Nakama RPC using the runtime HTTP key; the RPC atomically consumes the ticket and returns the authoritative character snapshot.
6. The map server admits the player only after successful redemption.

An opaque redeemed ticket is preferable to reusing the Nakama session JWT: it avoids distributing Nakama's session-signing key to map processes, constrains admission to one character and instance, permits one-time use, and gives Nakama a revocation/audit point. These properties are an architectural recommendation inferred from Nakama's separate client session and privileged runtime-key trust models. ([Nakama session management](https://heroiclabs.com/docs/nakama/concepts/session/management/), [Heroic Cloud key guidance](https://heroiclabs.com/docs/heroic-cloud/titles/nakama-deployments/))

### Persistence contract

- Only Nakama runtime code mutates durable player state.
- Map servers submit typed commands with a unique operation ID; they do not submit a whole trusted replacement snapshot for economy changes.
- Runtime code validates the command against the current authoritative storage version and writes all affected storage objects in one batch; currency-changing operations use `MultiUpdate` so storage and wallet updates commit atomically. ([Nakama runtime best practices](https://heroiclabs.com/docs/nakama/server-framework/introduction/best-practices/), [authoritative storage](https://heroiclabs.com/docs/nakama/client-libraries/snippets/authoritative-write/))
- Operation IDs are claimed with conditional writes, whose version preconditions reject concurrent modifications; completed results are retained long enough to make retries idempotent. ([Nakama storage conditional writes](https://heroiclabs.com/docs/nakama/concepts/storage/collections/))
- Periodic progression snapshots may be batched, but loot pickup, sale, refinement, reset, and map transfer require command-level commits at the point they become durable.

## Required validation gates

The architecture is supportable, but documentation cannot prove the game's workload. Retain these gates:

1. **Phase 1 integration spike:** one Godot client authenticates, receives and redeems a ticket, joins one headless server, earns an item, disconnects, and reconnects with exactly one durable result.
2. **Transport spike:** verify separate ENet channels and transfer modes for input, snapshots, and reliable gameplay events; measure prediction/reconciliation at representative regional latency and packet loss.
3. **Failure tests:** duplicate ticket redemption, expired ticket, duplicated operation ID, map-server crash before/after commit, Nakama restart, client reconnect, and version mismatch must all fail closed or converge without duplication.
4. **Load staircase:** prove 20, then 50, then 100 players with representative monsters, area effects, drops, interest filtering, and persistence traffic. Godot's API maximum is not a performance guarantee. ([Godot `ENetMultiplayerPeer`](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html))
5. **Public-network security decision:** explicitly choose and test transport protection for the direct UDP leg. Godot's ENet transport is UDP; application admission still requires the one-time ticket even if transport encryption is added. ([Godot `ENetMultiplayerPeer`](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html))
6. **Desktop CI:** export and smoke-test Windows, macOS, and Linux artifacts. Godot supports all three, but signing/notarization, packaging, patch distribution, and platform-specific failures remain delivery work rather than architecture capabilities. ([Godot project export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html))

## Consequences for the Wayfinder map

- The technology selection itself does not need reopening: Godot 4.x + Nakama + PostgreSQL can reach the public MVP.
- A persistence-model decision must choose the concrete Storage Engine object boundaries, wallet usage, idempotency record lifetime, and command contracts.
- An instance-lifecycle decision must define static process registration, health expiry, capacity reservation, party co-allocation, and restart behavior without assuming an orchestrator.
- A transport/security decision must specify ENet channels, message schemas, prediction/reconciliation, admission sequencing, and protection for the public UDP endpoint.
- The operating-envelope decision must account for one Nakama node in the initial open-source deployment and treat Nakama clustering/high availability as a paid-service or later-scope choice.

## Sources

All sources are first-party Godot, Heroic Labs, or official Heroic Labs GitHub material and were checked on 2026-08-05:

- [Godot dedicated-server export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html)
- [Godot stable feature list](https://docs.godotengine.org/en/stable/about/list_of_features.html)
- [Godot project export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html)
- [Godot `ENetMultiplayerPeer`](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html)
- [Godot high-level multiplayer](https://docs.godotengine.org/en/4.0/tutorials/networking/high_level_multiplayer.html)
- [Nakama Godot SDK](https://github.com/heroiclabs/nakama-godot)
- [Nakama Godot 4 client guide](https://heroiclabs.com/docs/nakama/client-libraries/godot/)
- [Nakama authentication](https://heroiclabs.com/docs/nakama/concepts/authentication/)
- [Nakama sessions](https://heroiclabs.com/docs/nakama/concepts/session/)
- [Nakama parties](https://heroiclabs.com/docs/nakama/concepts/parties/)
- [Nakama authoritative multiplayer](https://heroiclabs.com/docs/nakama/concepts/multiplayer/authoritative/)
- [Nakama session-based multiplayer](https://heroiclabs.com/docs/nakama/concepts/multiplayer/session-based/)
- [Nakama runtime introduction](https://heroiclabs.com/docs/nakama/server-framework/introduction/)
- [Nakama runtime best practices](https://heroiclabs.com/docs/nakama/server-framework/introduction/best-practices/)
- [Nakama Go runtime](https://heroiclabs.com/docs/nakama/server-framework/go-runtime/)
- [Nakama authoritative storage](https://heroiclabs.com/docs/nakama/client-libraries/snippets/authoritative-write/)
- [Nakama storage collections](https://heroiclabs.com/docs/nakama/concepts/storage/collections/)
- [Nakama architecture](https://heroiclabs.com/docs/nakama/getting-started/architecture/)
- [Nakama server configuration](https://heroiclabs.com/docs/nakama/getting-started/configuration/)
- [Nakama Docker Compose installation](https://heroiclabs.com/docs/nakama/getting-started/install/docker/)
- [Nakama release notes](https://heroiclabs.com/docs/nakama/getting-started/release-notes/)
