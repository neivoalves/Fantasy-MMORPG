import test from "node:test";
import assert from "node:assert/strict";
import worker from "../src/worker.js";

const environment = {
  ACCOUNT_PORTAL_ORIGIN: "https://accounts.example-game.de",
  NAKAMA_ONBOARDING_URL: "https://nakama.internal/v2/rpc/portal_onboarding?unwrap",
  NAKAMA_RUNTIME_HTTP_KEY: "runtime-key",
  RESEND_API_KEY: "resend-key",
  RESEND_FROM: "Fantasy MMORPG <verify@example-game.de>"
};

function ageEligibilityRequest(birthDate = "1990-04-10") {
  return new Request("https://accounts.example-game.de/api/age-eligibility", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ birth_date: birthDate })
  });
}

function registrationRequest(ageEvidence, country = "DE", territory = "DE") {
  const request = new Request("https://accounts.example-game.de/api/registration", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      age_eligibility_evidence: ageEvidence,
      declared_territory: territory,
      email: "mage@example.de",
      password: "not-a-real-password"
    })
  });
  Object.defineProperty(request, "cf", { value: { country } });
  return request;
}

test("Neutral Age Screen retains only Age Eligibility evidence", async () => {
  const response = await worker.fetch(ageEligibilityRequest(), environment, {
    fetch: async (_url, options) => {
      assert.deepEqual(JSON.parse(options.body), { action: "evaluate_age_eligibility", birth_date: "1990-04-10" });
      return Response.json({ accepted: true, age_eligibility_evidence: { receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" } });
    }
  });

  const result = await response.json();
  assert.equal(result.accepted, true);
  assert.equal(result.age_eligibility_evidence.birth_date, undefined);
  assert.equal(result.age_eligibility_evidence.declared_territory, undefined);
});

test("portal binds the Wrangler fetch dependency before calling Nakama", async () => {
  const executionContext = {
    fetch: function (_url, _options) {
      assert.equal(this, globalThis);
      return Promise.resolve(Response.json({ accepted: true, age_eligibility_evidence: { receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" } }));
    }
  };
  const response = await worker.fetch(ageEligibilityRequest(), environment, executionContext);

  assert.equal(response.status, 200);
  assert.equal((await response.json()).accepted, true);
});

test("local portal returns a verification link without sending external email", async () => {
  const localEnvironment = { ...environment, LOCAL_DEVELOPMENT: "true", ACCOUNT_PORTAL_ORIGIN: "http://127.0.0.1:8787" };
  const ageEvidence = { receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" };
  const request = registrationRequest(ageEvidence);
  const response = await worker.fetch(request, localEnvironment, {
    fetch: async (url) => {
      assert.equal(url, localEnvironment.NAKAMA_ONBOARDING_URL);
      return Response.json({ accepted: true, registration_id: "registration-1", verification_token: "opaque-token" });
    }
  });

  assert.equal(response.status, 202);
  const result = await response.json();
  assert.equal(result.accepted, true);
  assert.match(result.verification_url, /127\.0\.0\.1:8787\/verify/);
  assert.match(result.verification_url, /registration_id=registration-1/);
});

test("portal sends a first-party verification link only after Nakama accepts trusted German eligibility", async () => {
  const calls = [];
  const response = await worker.fetch(registrationRequest({ receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" }), environment, {
    fetch: async (url, options) => {
      calls.push({ url, options });
      if (url === environment.NAKAMA_ONBOARDING_URL) {
        return Response.json({ accepted: true, registration_id: "registration-1", verification_token: "opaque-token" });
      }
      return Response.json({ id: "email-1" }, { status: 200 });
    }
  });

  assert.equal(response.status, 202);
  assert.deepEqual(await response.json(), { accepted: true });
  assert.equal(calls.length, 2);
  assert.equal(calls[0].options.headers.Authorization, "Basic cnVudGltZS1rZXk6");
  assert.deepEqual(JSON.parse(calls[0].options.body), {
    action: "begin_registration",
    age_eligibility_evidence: { receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" },
    declared_territory: "DE",
    trusted_coarse_territory: "DE",
    email: "mage@example.de",
    password: "not-a-real-password"
  });
  const email = JSON.parse(calls[1].options.body);
  assert.equal(email.from, environment.RESEND_FROM);
  assert.equal(email.to[0], "mage@example.de");
  assert.match(email.html, /registration_id=registration-1/);
  assert.match(email.html, /token=opaque-token/);
});

test("portal refuses an unavailable or inconsistent Account Territory before calling Nakama", async () => {
  const evidence = { receipt_id: "age-1", eligible: true, assessed_on: "2026-08-13" };
  const response = await worker.fetch(registrationRequest(evidence, "FR"), environment, {
    fetch: async () => assert.fail("a rejected territory must not reach a trusted service")
  });

  assert.equal(response.status, 403);
  assert.deepEqual(await response.json(), { accepted: false, reason: "territory_inconsistent" });

  const unavailable = await worker.fetch(registrationRequest(evidence, "FR", "FR"), environment, {
    fetch: async () => assert.fail("an unavailable territory must not reach a trusted service")
  });
  assert.equal(unavailable.status, 403);
  assert.deepEqual(await unavailable.json(), { accepted: false, reason: "territory_unavailable" });
});

test("verification link consumes its Nakama registration and does not expose a game session", async () => {
  let call;
  const response = await worker.fetch(new Request("https://accounts.example-game.de/verify?registration_id=registration-1&token=opaque-token"), environment, {
    fetch: async (url, options) => {
      call = { url, options };
      return Response.json({ accepted: true, account_id: "account-1" });
    }
  });

  assert.equal(response.status, 200);
  assert.match(await response.text(), /Email verified/);
  assert.deepEqual(JSON.parse(call.options.body), {
    action: "verify_email",
    registration_id: "registration-1",
    verification_token: "opaque-token"
  });
});
