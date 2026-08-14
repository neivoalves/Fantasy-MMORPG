# Local Nakama

This is the project’s local-only Nakama development stack. It follows Nakama’s
official PostgreSQL Compose configuration and pins Nakama `3.37.0`.

## Start

```sh
cd infrastructure/nakama
cp .env.example .env
docker compose up -d
```

The first start runs Nakama’s database migrations. Once healthy, the endpoints
are available on the host:

- Client HTTP/WebSocket API: `http://127.0.0.1:7350`
- gRPC API: `127.0.0.1:7349`
- Admin console: `http://127.0.0.1:7351`

Use the console username and password in the untracked `.env` file. The local
database persists in the `fantasy-mmorpg-nakama_nakama-postgres` Docker volume.

## Onboarding authority

`portal_onboarding` is a private, runtime-key-protected RPC for the Account
Portal. It is the sole writer for Age Eligibility evidence, Account Territory
evidence, Game Accounts, Character Names, and characters. `characters` is the
separate authenticated player RPC for listing, creating, and selecting a
character. It also persists the shop-learned Active Skill, Skill Book inventory,
Skill Access Progress, and learned/available skill projection. `learn_skill`
consumes a server-issued Skill Book and enforces Qualifying Energy; Map Hosts
record loot with `map_authority`'s `record_skill_book` action. During play the
Map Host sends the awarded book to the player; the player presses `L` to call
`learn_skill`, after which the host refreshes the authoritative skill projection.
Godot never has the runtime key and cannot create a Game Account or grant skills.

`map_admissions` is the authenticated player interface that issues opaque Map
Admission or Reattachment Tickets. `map_authority` is the separate Map-server
interface for registering Map Instances, redeeming tickets, and reporting a
failed authority. It requires both the runtime HTTP key and
`FANTASY_MAP_AUTHORITY_KEY`; the Account Portal and Godot client must not hold
the latter. The local stack's value is development-only and is supplied by
`.env.example`.

Content releases use two maintenance RPCs on `map_authority`:
`begin_content_cutover` drains every instance for the current package and records
the target package, compatibility manifest, and class/skill catalog;
`complete_content_cutover` requires zero old-package reservations or live
admissions, migrates every indexed character through the target catalog, closes
old instances, activates the new immutable package identity, and writes
`content_cutover_evidence`. No Map Admission is issued while the activation
record is in `Maintenance`. A running Map Host polls its authority state every
15 simulation ticks and fences its ENet server as soon as Nakama marks the
instance `Draining`; cutover also fails closed unless the durable character
directory inventory is present for migration.
For a pre-existing deployment whose directory was created before this marker,
an operator must first call `backfill_character_directory` with the complete
trusted character/account inventory, an inventory digest, and the explicit
completion marker; the cutover is rejected until that backfill is marked
complete and its digest recomputes.

The Cloudflare Account Portal supplies the trusted coarse territory result and
uses Resend to send the verification link. See
[`services/account-portal`](../../services/account-portal) for its configuration
and deployment instructions. The local contract test invokes the private RPC
directly with the local runtime key; it is a deterministic test fixture, not an
email-delivery substitute.

Run the local RPC contract test with:

```sh
./tests/onboarding_rpc_test.sh
```

For an interactive local Map Admission, run the trusted Godot Map Host after
Nakama is healthy:

```sh
NAKAMA_RUNTIME_HTTP_KEY=fantasy-mmorpg-local-http-key \
FANTASY_MAP_AUTHORITY_KEY=fantasy-mmorpg-local-map-authority-key \
"/Applications/Godot.app/Contents/MacOS/Godot" --headless --path ../../game \
--script res://online/map_host_main.gd
```

It owns the per-instance renewable authority lease, redeems the opaque Map
Admission Ticket, runs the fixed 20 Hz Live Character State simulation, and
serves its separated ENet gameplay endpoint. It is a development Map-server
process, not a player-client credential source.
To remove local Nakama data as well as the containers, run:

```sh
docker compose down --volumes
```

`modules/` is mounted at Nakama’s runtime-module path. Do not put production
credentials in `.env` or this Compose stack.
