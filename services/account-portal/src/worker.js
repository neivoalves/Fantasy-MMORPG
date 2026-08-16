const APPROVED_TERRITORY = "DE";

export default {
  async fetch(request, environment, executionContext) {
    const dependencies = executionContext && typeof executionContext.fetch === "function"
      ? { fetch: executionContext.fetch.bind(globalThis) }
      : { fetch: globalThis.fetch.bind(globalThis) };
    const url = new URL(request.url);
    if (request.method === "GET" && url.pathname === "/") {
      return neutralAgeScreen();
    }
    if (request.method === "POST" && url.pathname === "/api/age-eligibility") {
      return evaluateAgeEligibility(request, environment, dependencies);
    }
    if (request.method === "POST" && url.pathname === "/api/registration") {
      return beginRegistration(request, environment, dependencies);
    }
    if (request.method === "GET" && url.pathname === "/verify") {
      return verifyEmail(url, environment, dependencies);
    }
    return new Response("Not found", { status: 404 });
  }
};

function neutralAgeScreen() {
  return new Response(`<!doctype html>
<html lang="en"><meta charset="utf-8"><title>Fantasy MMORPG Account Portal</title>
<body><main><h1>Neutral Age Screen</h1><p>Enter your birth date to check whether you can create a Game Account.</p>
<form id="age-form"><label>Birth date <input name="birth_date" type="date" required></label><button>Continue</button></form>
<form id="registration-form" hidden><h2>Create a Game Account</h2><label>Habitual country <input name="declared_territory" maxlength="2" required></label><label>Email <input name="email" type="email" required></label><label>Password <input name="password" type="password" minlength="12" required></label><button>Create account</button></form><p id="status" role="status"></p>
<script>
let evidence;
const status = document.querySelector('#status');
document.querySelector('#age-form').addEventListener('submit', async event => { event.preventDefault(); const response = await fetch('/api/age-eligibility', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({birth_date: new FormData(event.target).get('birth_date')}) }); const result = await response.json(); if (!result.accepted) { status.textContent = 'This account cannot be created.'; return; } evidence = result.age_eligibility_evidence; event.target.hidden = true; document.querySelector('#registration-form').hidden = false; status.textContent = 'You may continue.'; });
document.querySelector('#registration-form').addEventListener('submit', async event => { event.preventDefault(); const data = Object.fromEntries(new FormData(event.target)); const response = await fetch('/api/registration', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({...data, age_eligibility_evidence: evidence}) }); const result = await response.json(); status.textContent = response.ok ? (result.verification_url ? 'Account created. Verify it here: ' + result.verification_url : 'Check your email for the verification link.') : 'Account creation could not be completed: ' + (result.reason || 'unknown error'); });
</script></main></body></html>`, { headers: { "content-type": "text/html; charset=utf-8" } });
}

async function evaluateAgeEligibility(request, environment, dependencies) {
  const requestBody = await jsonBody(request);
  if (requestBody === null) {
    return rejected("request_invalid", 400);
  }
  const assessment = await nakama(environment, dependencies, {
    action: "evaluate_age_eligibility",
    birth_date: requestBody.birth_date
  });
  return json(assessment, assessment.accepted ? 200 : 422);
}

async function beginRegistration(request, environment, dependencies) {
  const requestBody = await jsonBody(request);
  if (requestBody === null) {
    return rejected("request_invalid", 400);
  }
  const declaredTerritory = normalizedTerritory(requestBody.declared_territory);
  const coarseTerritory = normalizedTerritory(request.cf && request.cf.country)
    || (environment.LOCAL_DEVELOPMENT === "true" ? APPROVED_TERRITORY : "");
  if (declaredTerritory !== APPROVED_TERRITORY) {
    return rejected("territory_unavailable", 403);
  }
  if (coarseTerritory !== declaredTerritory) {
    return rejected("territory_inconsistent", 403);
  }

  const registration = await nakama(environment, dependencies, {
    action: "begin_registration",
    age_eligibility_evidence: requestBody.age_eligibility_evidence,
    declared_territory: declaredTerritory,
    trusted_coarse_territory: coarseTerritory,
    email: requestBody.email,
    password: requestBody.password
  });
  if (!registration.accepted) {
    return json(registration, 422);
  }

  const link = new URL("/verify", environment.ACCOUNT_PORTAL_ORIGIN);
  link.searchParams.set("registration_id", registration.registration_id);
  link.searchParams.set("token", registration.verification_token);
  if (environment.LOCAL_DEVELOPMENT === "true") {
    return json({ accepted: true, verification_url: link.toString() }, 202);
  }
  const delivery = await dependencies.fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${environment.RESEND_API_KEY}`,
      "content-type": "application/json"
    },
    body: JSON.stringify({
      from: environment.RESEND_FROM,
      to: [requestBody.email],
      subject: "Verify your Fantasy MMORPG Game Account",
      html: `<p>Verify your Game Account by opening <a href="${link}">this single-use link</a>.</p>`
    })
  });
  if (!delivery.ok) {
    await nakama(environment, dependencies, { action: "cancel_registration", registration_id: registration.registration_id });
    return rejected("email_delivery_unavailable", 503);
  }
  return json({ accepted: true }, 202);
}

async function verifyEmail(url, environment, dependencies) {
  const registrationId = url.searchParams.get("registration_id");
  const verificationToken = url.searchParams.get("token");
  if (!registrationId || !verificationToken) {
    return new Response("Invalid verification link.", { status: 400 });
  }
  const verified = await nakama(environment, dependencies, {
    action: "verify_email",
    registration_id: registrationId,
    verification_token: verificationToken
  });
  if (!verified.accepted) {
    return new Response("This verification link is invalid or expired.", { status: 400 });
  }
  return new Response("Email verified. You can now sign in through the game client.", {
    headers: { "content-type": "text/plain; charset=utf-8" }
  });
}

async function nakama(environment, dependencies, payload) {
  const response = await dependencies.fetch(environment.NAKAMA_ONBOARDING_URL, {
    method: "POST",
    headers: {
      Authorization: `Basic ${btoa(`${environment.NAKAMA_RUNTIME_HTTP_KEY}:`)}`,
      "content-type": "application/json"
    },
    body: JSON.stringify(payload)
  });
  if (!response.ok) {
    return { accepted: false, reason: "onboarding_unavailable" };
  }
  return response.json();
}

async function jsonBody(request) {
  try {
    return await request.json();
  } catch {
    return null;
  }
}

function normalizedTerritory(value) {
  return typeof value === "string" ? value.trim().toUpperCase() : "";
}

function json(payload, status = 200) {
  return Response.json(payload, { status });
}

function rejected(reason, status) {
  return json({ accepted: false, reason }, status);
}
