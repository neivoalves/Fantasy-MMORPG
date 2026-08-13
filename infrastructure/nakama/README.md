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
character. Godot never has the runtime key and cannot create a Game Account.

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
To remove local Nakama data as well as the containers, run:

```sh
docker compose down --volumes
```

`modules/` is mounted at Nakama’s runtime-module path. Do not put production
credentials in `.env` or this Compose stack.
