var ADULT_AGE = 18;
var PLAYABLE_CLASSES = ["Warrior", "Mage", "Cleric"];
var RESERVED_CHARACTER_NAMES = ["admin", "gm", "moderator", "support"];
var PROHIBITED_CHARACTER_NAME_TERMS = ["hateword"];
var TerritoryAllowlist = {
  approvedTerritories: ["DE"],
  includes: function (territory) {
    return this.approvedTerritories.indexOf(territory) !== -1;
  }
};

function InitModule(ctx, logger, nk, initializer) {
  initializer.registerBeforeAuthenticateEmail(beforeAuthenticateEmail);
  initializer.registerRpc("onboarding", onboardingRpc);
  logger.info("Registered Nakama-owned onboarding RPC.");
}

function beforeAuthenticateEmail(ctx, logger, nk, request) {
  if (request.create) {
    throw new Error("Game Accounts must be created through verified onboarding.");
  }
  return request;
}

function onboardingRpc(ctx, logger, nk, payload) {
  var request;
  try {
    request = JSON.parse(payload);
  } catch (error) {
    return rejected("request_invalid");
  }

  switch (request.action) {
    case "evaluate_eligibility":
      return evaluateEligibility(ctx, nk, request);
    case "begin_registration":
      return beginRegistration(ctx, logger, nk, request);
    case "verify_email":
      return verifyEmail(ctx, nk, request);
    case "create_character":
      return createCharacter(ctx, nk, request);
    case "select_character":
      return selectCharacter(ctx, nk, request);
    default:
      return rejected("action_unavailable");
  }
}

function evaluateEligibility(ctx, nk, request) {
  var birthDate = parseIsoDate(request.birth_date);
  if (birthDate === null) {
    return rejected("birth_date_invalid");
  }

  var assessedOn = currentIsoDate();
  if (ageOn(birthDate, parseIsoDate(assessedOn)) < ADULT_AGE) {
    return rejected("age_ineligible");
  }

  var declaredTerritory = normalizeTerritory(request.declared_territory);
  var coarseTerritory = normalizeTerritory(ctx.env.FANTASY_COARSE_TERRITORY);
  if (!TerritoryAllowlist.includes(declaredTerritory)) {
    return rejected("territory_unavailable");
  }
  if (coarseTerritory !== declaredTerritory) {
    return rejected("territory_inconsistent");
  }

  var ageEvidence = {
    receipt_id: "age." + nk.uuidv4(),
    eligible: true,
    assessed_on: assessedOn
  };
  var territoryEvidence = { receipt_id: "territory." + nk.uuidv4() };
  nk.storageWrite([
    serverWrite("onboarding_receipts", ageEvidence.receipt_id, { kind: "age", eligible: true, assessed_on: assessedOn }),
    serverWrite("onboarding_receipts", territoryEvidence.receipt_id, { kind: "territory", country: declaredTerritory })
  ]);
  return accepted({ age_eligibility_evidence: ageEvidence, account_territory_evidence: territoryEvidence });
}

function beginRegistration(ctx, logger, nk, request) {
  var ageReceipt = receipt(nk, request.age_eligibility_evidence, "age");
  var territoryReceipt = receipt(nk, request.account_territory_evidence, "territory");
  if (ageReceipt === null || ageReceipt.eligible !== true) {
    return rejected("age_ineligible");
  }
  if (territoryReceipt === null || !TerritoryAllowlist.includes(territoryReceipt.country)) {
    return rejected("territory_unavailable");
  }

  var email = normalizedEmail(request.email);
  if (!validEmail(email)) {
    return rejected("email_invalid");
  }
  if (typeof request.password !== "string" || request.password.length < 12) {
    return rejected("password_invalid");
  }
  var encryptionKey = ctx.env.FANTASY_ONBOARDING_ENCRYPTION_KEY;
  if (typeof encryptionKey !== "string" || encryptionKey.length !== 32) {
    return rejected("onboarding_unavailable");
  }
  if (ctx.env.FANTASY_LOCAL_EMAIL_DELIVERY !== "enabled") {
    return rejected("email_delivery_unavailable");
  }

  var registrationId = nk.uuidv4();
  var verificationToken = nk.uuidv4();
  try {
    nk.storageWrite([
      serverWrite("onboarding_registrations", registrationId, {
        email: email,
        password_cipher: nk.aes256Encrypt(request.password, encryptionKey),
        verification_token_digest: nk.sha256Hash(verificationToken),
        age_receipt_id: request.age_eligibility_evidence.receipt_id,
        territory_receipt_id: request.account_territory_evidence.receipt_id
      }),
      serverWrite("onboarding_registration_emails", email, { registration_id: registrationId }, "*")
    ]);
  } catch (error) {
    return rejected("email_unavailable");
  }

  nk.storageDelete([
    serverKey("onboarding_receipts", request.age_eligibility_evidence.receipt_id),
    serverKey("onboarding_receipts", request.account_territory_evidence.receipt_id)
  ]);
  logger.info("local-email-verification registration_id=" + registrationId + " token=" + verificationToken);
  return accepted({ registration_id: registrationId });
}

function verifyEmail(ctx, nk, request) {
  var registrations = nk.storageRead([serverKey("onboarding_registrations", request.registration_id)]);
  if (registrations.length !== 1 || typeof request.verification_token !== "string") {
    return rejected("verification_invalid");
  }
  var registration = registrations[0].value;
  if (registration.verification_token_digest !== nk.sha256Hash(request.verification_token)) {
    return rejected("verification_invalid");
  }

  var encryptionKey = ctx.env.FANTASY_ONBOARDING_ENCRYPTION_KEY;
  if (typeof encryptionKey !== "string" || encryptionKey.length !== 32) {
    return rejected("onboarding_unavailable");
  }
  var gameAccount;
  try {
    gameAccount = nk.authenticateEmail(registration.email, nk.aes256Decrypt(registration.password_cipher, encryptionKey), "", true);
  } catch (error) {
    return rejected("email_unavailable");
  }
  if (!gameAccount.created) {
    return rejected("email_unavailable");
  }

  nk.storageDelete([
    serverKey("onboarding_registrations", request.registration_id),
    serverKey("onboarding_registration_emails", registration.email)
  ]);
  var session = nk.authenticateTokenGenerate(gameAccount.userId);
  return accepted({ account_id: gameAccount.userId, session_token: session.token });
}

function createCharacter(ctx, nk, request) {
  if (typeof ctx.userId !== "string" || ctx.userId === "") {
    return rejected("email_unverified");
  }
  if (PLAYABLE_CLASSES.indexOf(request.character_class) === -1) {
    return rejected("class_unavailable");
  }
  var normalizedName = normalizeCharacterName(request.character_name);
  if (normalizedName === "") {
    return rejected("character_name_invalid");
  }
  if (RESERVED_CHARACTER_NAMES.indexOf(normalizedName) !== -1) {
    return rejected("character_name_reserved");
  }
  for (var index = 0; index < PROHIBITED_CHARACTER_NAME_TERMS.length; index += 1) {
    if (normalizedName.indexOf(PROHIBITED_CHARACTER_NAME_TERMS[index]) !== -1) {
      return rejected("character_name_prohibited");
    }
  }

  var characterId = nk.uuidv4();
  var character = {
    character_id: characterId,
    account_id: ctx.userId,
    character_name: request.character_name.trim(),
    character_class: request.character_class
  };
  try {
    nk.storageWrite([
      userWrite("characters", characterId, ctx.userId, character),
      serverWrite("character_names", normalizedName, { character_id: characterId }, "*")
    ]);
  } catch (error) {
    return rejected("character_name_unavailable");
  }
  return accepted(character);
}

function selectCharacter(ctx, nk, request) {
  if (typeof ctx.userId !== "string" || ctx.userId === "") {
    return rejected("email_unverified");
  }
  var characters = nk.storageRead([{ collection: "characters", key: request.character_id, userId: ctx.userId }]);
  if (characters.length !== 1) {
    return rejected("character_unavailable");
  }
  return accepted({ character: characters[0].value });
}

function receipt(nk, evidence, kind) {
  if (evidence === null || typeof evidence !== "object" || typeof evidence.receipt_id !== "string") {
    return null;
  }
  var receipts = nk.storageRead([serverKey("onboarding_receipts", evidence.receipt_id)]);
  if (receipts.length !== 1 || receipts[0].value.kind !== kind) {
    return null;
  }
  return receipts[0].value;
}

function serverKey(collection, key) {
  return { collection: collection, key: key };
}

function serverWrite(collection, key, value, version) {
  var write = { collection: collection, key: key, value: value, permissionRead: 0, permissionWrite: 0 };
  if (version !== undefined) {
    write.version = version;
  }
  return write;
}

function userWrite(collection, key, userId, value) {
  return { collection: collection, key: key, userId: userId, value: value, permissionRead: 0, permissionWrite: 0 };
}

function parseIsoDate(value) {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return null;
  }
  var parts = value.split("-");
  var date = { year: Number(parts[0]), month: Number(parts[1]), day: Number(parts[2]) };
  var check = new Date(Date.UTC(date.year, date.month - 1, date.day));
  if (check.getUTCFullYear() !== date.year || check.getUTCMonth() !== date.month - 1 || check.getUTCDate() !== date.day) {
    return null;
  }
  return date;
}

function currentIsoDate() {
  return new Date().toISOString().slice(0, 10);
}

function ageOn(birthDate, referenceDate) {
  var age = referenceDate.year - birthDate.year;
  if (referenceDate.month < birthDate.month || (referenceDate.month === birthDate.month && referenceDate.day < birthDate.day)) {
    age -= 1;
  }
  return age;
}

function normalizedEmail(value) {
  return typeof value === "string" ? value.trim().toLowerCase() : "";
}

function validEmail(email) {
  return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email);
}

function normalizeTerritory(value) {
  return typeof value === "string" ? value.trim().toUpperCase() : "";
}

function normalizeCharacterName(value) {
  return typeof value === "string" ? value.trim().toLowerCase().replace(/\s+/g, " ") : "";
}

function accepted(payload) {
  payload.accepted = true;
  return JSON.stringify(payload);
}

function rejected(reason) {
  return JSON.stringify({ accepted: false, reason: reason });
}
