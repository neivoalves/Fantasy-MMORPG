# External onboarding boundaries for the German launch

**Decision recommendation:** use a first-party **Account Portal** at the
Cloudflare Worker edge, **Resend** for transactional verification mail, and a
private server-to-server Nakama onboarding RPC. This is the smallest production
boundary that keeps Nakama the writer of Game Account and Account Territory
state, keeps Godot as an untrusted client, and does not introduce a direct
PostgreSQL path.

This is an engineering recommendation, not legal clearance or evidence that an
IP-derived country proves habitual residence. The project definition deliberately
requires a *coarse location-consistency signal*, not invasive identity or device
profiling. The Launch Owner should obtain the required German launch and privacy
clearance separately.

## What the boundary must establish

For the initial `DE` Territory Allowlist, account creation needs two separate
facts:

1. The person can receive email at the submitted address.
2. The declared Account Territory is `DE` and is consistent with a coarse,
   hosting-derived country signal at registration time.

Neither fact is enough by itself to prove a person's identity or residence.
The second is a consistency check only; a VPN, mobile routing, travel, or an
unknown country result must not be silently converted into a residence claim.
That limit follows the project's Account Territory definition and is an
intentional product constraint.

## Recommended production architecture

```mermaid
flowchart LR
    browser["Browser: Account Portal"] --> edge["Cloudflare Worker\nreads request.cf.country"]
    edge -->|"single-use link"| email["Resend\ntransactional email"]
    edge -->|"server-to-server RPC\nruntime HTTP key"| nakama["Nakama onboarding authority"]
    nakama --> postgres[("PostgreSQL\nprivate Nakama adapter")]
    godot["Godot game client"] -->|"verified login / client session only"| nakama
```

The Account Portal is the only public surface for registration, verification,
recovery, Account Territory declaration, and age-screen submission. It runs
the following flow:

1. Receive the Neutral Age Screen, declared Account Territory, email, and
   password over HTTPS. Read only `request.cf.country` from the incoming
   Cloudflare Worker request. Cloudflare documents this as a two-letter country
   code derived from the incoming request; it can be `null`. [Cloudflare Workers
   Request API](https://developers.cloudflare.com/workers/runtime-apis/request/#incomingrequestcfproperties)
2. Fail closed unless the declared country is `DE`, the coarse result is `DE`,
   and the normal Neutral Age Screen rule passes. Do not accept a country header
   supplied by the browser. Do not retain the IP address, city, coordinates, or
   the complete Cloudflare request metadata for this purpose.
3. Call a dedicated, runtime-key-protected Nakama onboarding RPC over a private
   service path. It writes the age and Account Territory receipts, registration
   state, token digest, expiry, attempt counters, and audit outcome atomically
   enough for its domain invariants. Nakama describes the runtime HTTP key as
   protection for runtime invocations; its server-to-server example uses that
   key to invoke an RPC. [Nakama configuration](https://heroiclabs.com/docs/nakama/getting-started/configuration/)
   and [server-to-server RPC guide](https://heroiclabs.com/docs/nakama/server-framework/runtime-examples/server-to-server/)
4. Ask Resend to send a link containing the opaque registration identifier and
   high-entropy, single-use token. The token is stored only as a digest with a
   short expiry. The Portal consumes the link once and calls Nakama to create or
   verify the Game Account. It never returns the verification token to Godot.
5. After Nakama creates the verified Game Account, the player signs in through
   the normal Nakama client authentication flow. Godot receives only its client
   session and may request a Map Admission later; it never receives a Resend key,
   a Nakama runtime key, raw territory signal, or a route to create an account
   directly.

The runtime HTTP key is higher-privilege and must not be placed in game-client
code; Heroic's deployment documentation explicitly distinguishes it as a
server-to-server credential and says not to include it in game clients.
[Nakama deployments](https://heroiclabs.com/docs/heroic-cloud/titles/nakama-deployments/)
Store it only in the Account Portal's production secret store, rotate it, and
limit Nakama's ingress so public clients cannot invoke the trusted onboarding
operation with that credential. This preserves ADR 0001: PostgreSQL remains
behind Nakama and the Portal is an input/delivery boundary, not a second durable
state writer.

## Email boundary assessment

| Candidate | Evidence | Assessment |
| --- | --- | --- |
| **Resend — recommend** | Resend supports sending mail through its email API after a domain is verified. Its setup requires adding and verifying a domain, creating an API key, and sending from an address on that verified domain. [Send email API](https://resend.com/docs/api-reference/emails/send-email) · [verified sender setup](https://resend.com/docs/knowledge-base/how-do-I-create-an-email-address-or-sender-in-resend) | Smallest operational surface for the launch: one verified sending subdomain and one server-side API integration. Configure the DNS records Resend supplies; its documentation recommends a sending subdomain and explains the MX/SPF/DKIM setup. Add DMARC as part of the sending-domain configuration. [domain setup](https://resend.com/docs/knowledge-base/godaddy) · [deliverability guidance](https://resend.com/docs/knowledge-base/how-do-i-avoid-gmails-spam-folder) |
| **Postmark — viable alternative** | Postmark requires a confirmed sender signature and supports domain authentication; its API uses a server token. [sender signatures](https://postmarkapp.com/developer/user-guide/managing-your-account/managing-sender-signatures) · [send API](https://postmarkapp.com/developer/user-guide/send-email-with-api/send-a-single-email) | Choose this instead if its bounce/webhook operating model is preferred. Validate webhook signatures against the raw body and process events idempotently. [webhook overview](https://postmarkapp.com/developer/webhooks/webhooks-overview) · [bounce webhook](https://postmarkapp.com/developer/webhooks/bounce-webhook) |

Use `verify.example-game.de` (or equivalent) as a dedicated sending subdomain.
Keep the Resend API key only in the Portal's secret store. Do not use the
Nakama container log, a client-entered code supplied by the game, or a general
mailbox as the production verification channel. Delivery/bounce webhooks are
optional for the first implementation; when enabled, verify the provider
signature over the raw payload and make event handling idempotent. Resend
documents both the signing secret and raw-body requirement. [Resend webhook
verification](https://resend.com/docs/webhooks/verify-webhooks-requests)

Before procurement, the Launch Owner must review the provider's current DPA,
subprocessors, retention, and transfer terms against the German launch's
approved privacy position. Resend publishes its DPA, but this research does not
infer an EU-only processing guarantee from it. [Resend DPA](https://resend.com/legal/dpa)

## Account Territory signal assessment

| Candidate | Evidence | Assessment |
| --- | --- | --- |
| **Cloudflare Worker `request.cf.country` — recommend** | Cloudflare makes `request.cf.country` available to a Worker as the two-letter country of the incoming request. [Worker request metadata](https://developers.cloudflare.com/workers/runtime-apis/request/#incomingrequestcfproperties) | The Portal evaluates this value at the edge rather than trusting a browser header. Store only the accepted `DE` result and a Nakama-owned receipt/audit reference, not the IP-derived source data. Treat `null`, `XX`, `T1`, and every non-`DE` result as inconsistent or unavailable. |
| **`CF-IPCountry` at a traditional origin — not the preferred first implementation** | Cloudflare can add `CF-IPCountry` as a two-character visitor country header, but it is an origin request header and must be enabled. [Cloudflare headers](https://developers.cloudflare.com/fundamentals/reference/http-headers/#cf-ipcountry) | Safe only if the origin is unreachable except through Cloudflare or other explicitly trusted services. Cloudflare recommends allowing Cloudflare IP ranges and blocking other traffic to prevent direct-origin bypass. [origin protection](https://developers.cloudflare.com/fundamentals/concepts/cloudflare-ip-addresses/) The Worker design avoids making a forwarded header the primary proof boundary. |

The recommended Worker must issue its server-to-server request itself. It must
not forward a browser-provided `CF-IPCountry`, `X-Forwarded-For`, or client
territory assertion to Nakama. If a separate Portal origin is introduced later,
enforce the Cloudflare-only origin rule and authenticate the Worker-to-origin
hop; otherwise an attacker who discovers the origin can bypass the proxy's
location signal.

## Explicit local-development boundary

The existing Docker Compose setup is useful only for deterministic local work:

- `FANTASY_COARSE_TERRITORY=DE` is a fixed test fixture, not per-user evidence.
- Writing a verification token to a Nakama container log proves RPC flow only;
  it does not prove mail delivery or mailbox control.
- Local secrets and the local runtime HTTP key must never be promoted to the
  Portal, Godot export, production Nakama configuration, or a repository file.

Keep the in-memory onboarding adapter and log-delivery path test-only. The
production acceptance test should instead run against a staging Portal with a
verified disposable sending subdomain, invoke the Cloudflare edge path, and
assert that only a completed emailed link causes Nakama to issue a client
session and permit subsequent character/admission actions.

## Implementation handoff

1. Create the Account Portal Worker and its private binding/secret configuration
   for `RESEND_API_KEY` and the Nakama runtime HTTP key.
2. Split the Nakama onboarding RPC into a trusted Portal registration/verify
   operation and authenticated player operations. Reject public runtime-key
   access from Godot and all account creation that does not carry a trusted
   Portal invocation.
3. Replace log email delivery with the Resend call. Add expiring, single-use
   token consumption, resend throttling, and an auditable terminal outcome.
4. Replace the fixed `FANTASY_COARSE_TERRITORY` production path with the Worker
   country comparison, retaining only minimized receipt/audit data in Nakama.
5. Keep character creation and Map Admission behind an authenticated, verified
   Nakama session. The client never decides whether territory or email evidence
   is sufficient.
