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

## Local onboarding

The `onboarding` Nakama runtime RPC is the sole writer for Age Eligibility
evidence, Account Territory evidence, Game Accounts, Character Names, and
characters. The Godot client calls it over HTTP; it never owns an in-memory
account or character index.

For local development only, `FANTASY_COARSE_TERRITORY=DE` is a hosting-boundary
signal and verification links are delivered to the Nakama container logs. The
Godot client receives only a `registration_id`, never the verification token.
Retrieve a local token with:

```sh
docker compose logs nakama | rg 'local-email-verification'
```

Production must provide its coarse location signal at the hosting boundary and
replace the local email delivery mode before accepting registrations. The module
fails closed when local delivery is disabled.

Run the local RPC contract test with:

```sh
./tests/onboarding_rpc_test.sh
```
To remove local Nakama data as well as the containers, run:

```sh
docker compose down --volumes
```

`modules/` is mounted at Nakama’s runtime-module path for future server-side
modules. Do not put production credentials in `.env` or this Compose stack.
