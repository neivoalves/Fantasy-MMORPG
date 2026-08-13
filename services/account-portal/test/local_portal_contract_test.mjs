import assert from "node:assert/strict";
import worker from "../src/worker.js";

const nakamaUrl = process.env.NAKAMA_URL || "http://127.0.0.1:7350";
const runtimeHttpKey = process.env.NAKAMA_RUNTIME_HTTP_KEY || "fantasy-mmorpg-local-http-key";
const clientServerKey = process.env.NAKAMA_CLIENT_SERVER_KEY || "nakama-local-socket-server-key";
const runId = Date.now();
const environment = {
  ACCOUNT_PORTAL_ORIGIN: "https://accounts.example-game.de",
  NAKAMA_ONBOARDING_URL: `${nakamaUrl}/v2/rpc/portal_onboarding?unwrap`,
  NAKAMA_RUNTIME_HTTP_KEY: runtimeHttpKey,
  RESEND_API_KEY: "local-contract-key",
  RESEND_FROM: "Fantasy MMORPG <verify@example-game.de>"
};
const deliveredEmails = [];
const dependencies = {
  fetch: async (url, options) => {
    if (url === "https://api.resend.com/emails") {
      deliveredEmails.push(JSON.parse(options.body));
      return Response.json({ id: "local-delivery" });
    }
    return globalThis.fetch(url, options);
  }
};

const ageResponse = await worker.fetch(new Request("https://accounts.example-game.de/api/age-eligibility", {
  method: "POST",
  headers: { "content-type": "application/json" },
  body: JSON.stringify({ birth_date: "1990-04-10" })
}), environment, dependencies);
const age = await ageResponse.json();
assert.equal(age.accepted, true);
assert.equal(age.age_eligibility_evidence.birth_date, undefined);

const registrationRequest = new Request("https://accounts.example-game.de/api/registration", {
  method: "POST",
  headers: { "content-type": "application/json" },
  body: JSON.stringify({
    age_eligibility_evidence: age.age_eligibility_evidence,
    declared_territory: "DE",
    email: `portal-${runId}@example.de`,
    password: "not-a-real-password"
  })
});
Object.defineProperty(registrationRequest, "cf", { value: { country: "DE" } });
const registrationResponse = await worker.fetch(registrationRequest, environment, dependencies);
assert.equal(registrationResponse.status, 202);
assert.equal(deliveredEmails.length, 1);

const verificationLink = deliveredEmails[0].html.match(/href="([^"]+)"/)[1];
const verificationResponse = await worker.fetch(new Request(verificationLink), environment, dependencies);
assert.equal(verificationResponse.status, 200);

const loginResponse = await globalThis.fetch(`${nakamaUrl}/v2/account/authenticate/email?create=false`, {
  method: "POST",
  headers: {
    Authorization: `Basic ${Buffer.from(`${clientServerKey}:`).toString("base64")}`,
    "content-type": "application/json"
  },
  body: JSON.stringify({ email: `portal-${runId}@example.de`, password: "not-a-real-password", create: false })
});
assert.equal(loginResponse.status, 200);
assert.ok((await loginResponse.json()).token);
console.log("Local Account Portal verification contract passed.");
