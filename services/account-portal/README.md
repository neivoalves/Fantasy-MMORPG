# Account Portal

The Account Portal is the web-only boundary for creating and verifying a Game
Account. It runs as a Cloudflare Worker, reads the coarse country signal from
the Worker request, sends the verification link through Resend, and calls the
private Nakama `portal_onboarding` RPC. It does not store player records.

## Configure

Install the Cloudflare Wrangler CLI, then authenticate it with the production
Cloudflare account. Create these Worker secrets; do not put their values in
`wrangler.jsonc`, Godot, or Nakama client configuration:

```sh
wrangler secret put NAKAMA_RUNTIME_HTTP_KEY
wrangler secret put RESEND_API_KEY
```

Configure the remaining non-secret values through the Worker environment:

```text
ACCOUNT_PORTAL_ORIGIN=https://accounts.example-game.de
NAKAMA_ONBOARDING_URL=https://nakama.internal/v2/rpc/portal_onboarding?unwrap
RESEND_FROM=Fantasy MMORPG <verify@example-game.de>
```

`verify@example-game.de` must be a Resend-verified first-party sending domain.
Restrict Nakama ingress so the Account Portal is the only caller that can use
the runtime HTTP key. The Worker invokes Nakama itself; it never trusts a
browser-supplied country header.

For local Worker development, copy `.dev.vars.example` to `.dev.vars` and use
test values. The local Nakama contract test exercises the server-side contract;
it does not send email.

## Verify

```sh
npm test
npm run test:local # requires the local Nakama stack from infrastructure/nakama
wrangler deploy
```

The deployment must be attached to the `accounts.example-game.de` route only
after the Resend sending domain and Worker secrets are configured.

`test:local` follows the Portal's generated verification link against local
Nakama and records the message in an in-process delivery double. Production
email delivery is verified only after the first-party Resend sender and
Cloudflare secrets have been provisioned.
