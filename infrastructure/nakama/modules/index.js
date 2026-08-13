var ADULT_AGE = 18;
var VERIFICATION_TTL_MILLIS = 20 * 60 * 1000;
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
  initializer.registerRpc("portal_onboarding", portalOnboardingRpc);
  initializer.registerRpc("characters", characterRpc);
  logger.info("Registered Nakama Account Portal and character RPCs.");
}

function beforeAuthenticateEmail(ctx, logger, nk, request) {
  if (request.create) {
    throw new Error("Game Accounts must be created through verified Account Portal onboarding.");
  }
  return request;
}

function portalOnboardingRpc(ctx, logger, nk, payload) {
  var request = parsedRequest(payload);
  if (request === null) {
    return rejected("request_invalid");
  }
  switch (request.action) {
    case "evaluate_age_eligibility":
      return evaluateAgeEligibility(nk, request);
    case "begin_registration":
      return beginRegistration(ctx, nk, request);
    case "cancel_registration":
      return cancelRegistration(nk, request);
    case "verify_email":
      return verifyEmail(ctx, nk, request);
    default:
      return rejected("action_unavailable");
  }
}

function characterRpc(ctx, logger, nk, payload) {
  var request = parsedRequest(payload);
  if (request === null) {
    return rejected("request_invalid");
  }
  if (typeof ctx.userId !== "string" || ctx.userId === "" || !hasVerifiedEligibility(ctx, nk)) {
    return rejected("email_unverified");
  }
  switch (request.action) {
    case "list_characters":
      return listCharacters(ctx, nk);
    case "create_character":
      return createCharacter(ctx, nk, request);
    case "select_character":
      return selectCharacter(ctx, nk, request);
    default:
      return rejected("action_unavailable");
  }
}

function beginRegistration(ctx, nk, request) {
  var ageEvidence = validAgeEvidence(nk, request.age_eligibility_evidence);
  if (ageEvidence === null) {
    return rejected("age_ineligible");
  }
  var declaredTerritory = normalizeTerritory(request.declared_territory);
  var coarseTerritory = normalizeTerritory(request.trusted_coarse_territory);
  if (!TerritoryAllowlist.includes(declaredTerritory)) {
    return rejected("territory_unavailable");
  }
  if (coarseTerritory !== declaredTerritory) {
    return rejected("territory_inconsistent");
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

  var registrationId = nk.uuidv4();
  var verificationToken = nk.uuidv4();
  try {
    nk.storageWrite([
      serverWrite("onboarding_registrations", registrationId, {
        email: email,
        password_cipher: nk.aes256Encrypt(nk.base64Encode(request.password), encryptionKey),
        verification_token_digest: nk.sha256Hash(verificationToken),
        verification_expires_at: Date.now() + VERIFICATION_TTL_MILLIS,
        age_eligibility: ageEvidence,
        account_territory: declaredTerritory
      }),
      serverWrite("onboarding_registration_emails", email, { registration_id: registrationId }, "*"),
      serverWrite("onboarding_consumed_age_receipts", request.age_eligibility_evidence.receipt_id, { consumed_at: Date.now() }, "*")
    ]);
    nk.storageDelete([serverKey("onboarding_age_receipts", request.age_eligibility_evidence.receipt_id)]);
  } catch (error) {
    return rejected("email_unavailable");
  }
  return accepted({ registration_id: registrationId, verification_token: verificationToken });
}

function evaluateAgeEligibility(nk, request) {
  var birthDate = parseIsoDate(request.birth_date);
  if (birthDate === null || ageOn(birthDate, parseIsoDate(currentIsoDate())) < ADULT_AGE) {
    return rejected("age_ineligible");
  }
  var evidence = {
    receipt_id: "age." + nk.uuidv4(),
    eligible: true,
    assessed_on: currentIsoDate()
  };
  nk.storageWrite([serverWrite("onboarding_age_receipts", evidence.receipt_id, {
    eligible: true,
    assessed_on: evidence.assessed_on,
    expires_at: Date.now() + VERIFICATION_TTL_MILLIS
  })]);
  return accepted({ age_eligibility_evidence: evidence });
}

function cancelRegistration(nk, request) {
  var registrations = nk.storageRead([serverKey("onboarding_registrations", request.registration_id)]);
  if (registrations.length !== 1) {
    return accepted({});
  }
  nk.storageDelete([
    serverKey("onboarding_registrations", request.registration_id),
    serverKey("onboarding_registration_emails", registrations[0].value.email)
  ]);
  return accepted({});
}

function verifyEmail(ctx, nk, request) {
  var operation = nk.storageRead([serverKey("onboarding_verification_receipts", request.registration_id)]);
  if (operation.length === 1) {
    if (typeof request.verification_token !== "string" || operation[0].value.verification_token_digest !== nk.sha256Hash(request.verification_token)) {
      return rejected("verification_invalid");
    }
    return accepted({ account_id: operation[0].value.account_id });
  }
  var registrations = nk.storageRead([serverKey("onboarding_registrations", request.registration_id)]);
  if (registrations.length !== 1 || typeof request.verification_token !== "string") {
    return rejected("verification_invalid");
  }
  var registration = registrations[0].value;
  if (registration.verification_expires_at < Date.now() || registration.verification_token_digest !== nk.sha256Hash(request.verification_token)) {
    return rejected("verification_invalid");
  }
  var encryptionKey = ctx.env.FANTASY_ONBOARDING_ENCRYPTION_KEY;
  if (typeof encryptionKey !== "string" || encryptionKey.length !== 32) {
    return rejected("onboarding_unavailable");
  }
  var gameAccount;
  try {
    gameAccount = nk.authenticateEmail(registration.email, decryptedPassword(nk, registration.password_cipher, encryptionKey), "", true);
  } catch (error) {
    return rejected("email_unavailable");
  }
  try {
    nk.storageWrite([
      userWrite("account_eligibility", "verified", gameAccount.userId, {
        eligible: true,
        assessed_on: registration.age_eligibility.assessed_on,
        account_territory: registration.account_territory
      }),
      serverWrite("onboarding_verification_receipts", request.registration_id, {
        account_id: gameAccount.userId,
        verification_token_digest: registration.verification_token_digest,
        completed_at: Date.now()
      }, "*")
    ]);
  } catch (error) {
    var completed = nk.storageRead([serverKey("onboarding_verification_receipts", request.registration_id)]);
    if (completed.length !== 1) {
      return rejected("onboarding_unavailable");
    }
    return accepted({ account_id: completed[0].value.account_id });
  }
  nk.storageDelete([
    serverKey("onboarding_registrations", request.registration_id),
    serverKey("onboarding_registration_emails", registration.email)
  ]);
  return accepted({ account_id: gameAccount.userId });
}

function hasVerifiedEligibility(ctx, nk) {
  var eligibility = nk.storageRead([{ collection: "account_eligibility", key: "verified", userId: ctx.userId }]);
  return eligibility.length === 1 && eligibility[0].value.eligible === true && TerritoryAllowlist.includes(eligibility[0].value.account_territory);
}

function validAgeEvidence(nk, value) {
  if (value === null || typeof value !== "object" || typeof value.receipt_id !== "string" || value.eligible !== true || typeof value.assessed_on !== "string") {
    return null;
  }
  var receipts = nk.storageRead([serverKey("onboarding_age_receipts", value.receipt_id)]);
  if (receipts.length !== 1 || receipts[0].value.eligible !== true || receipts[0].value.assessed_on !== value.assessed_on || receipts[0].value.expires_at < Date.now()) {
    return null;
  }
  return { eligible: true, assessed_on: receipts[0].value.assessed_on };
}

function listCharacters(ctx, nk) {
  var characterList = nk.storageList(ctx.userId, "characters", 100, "", ctx.userId);
  var characters = [];
  for (var index = 0; index < characterList.objects.length; index += 1) {
    characters.push(characterList.objects[index].value);
  }
  return accepted({ characters: characters });
}

function createCharacter(ctx, nk, request) {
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
  var characters = nk.storageRead([{ collection: "characters", key: request.character_id, userId: ctx.userId }]);
  if (characters.length !== 1) {
    return rejected("character_unavailable");
  }
  return accepted({ character: characters[0].value });
}

function parsedRequest(payload) {
  try {
    return JSON.parse(payload);
  } catch (error) {
    return null;
  }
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
  return { collection: collection, key: key, userId: userId, value: value, permissionRead: 1, permissionWrite: 0 };
}

function decryptedPassword(nk, cipherText, encryptionKey) {
  var bytes = new Uint8Array(nk.base64Decode(nk.aes256Decrypt(cipherText, encryptionKey)));
  var password = "";
  for (var index = 0; index < bytes.length; index += 1) {
    password += String.fromCharCode(bytes[index]);
  }
  return password;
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
