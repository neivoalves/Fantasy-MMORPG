var ADULT_AGE = 18;
var VERIFICATION_TTL_MILLIS = 20 * 60 * 1000;
var RESERVED_CHARACTER_NAMES = ["admin", "gm", "moderator", "support"];
var PROHIBITED_CHARACTER_NAME_TERMS = ["hateword"];
var MAP_ADMISSION_TICKET_TTL_MILLIS = 60 * 1000;
var MAP_AUTHORITY_LEASE_TTL_MILLIS = 60 * 1000;
var COMPATIBILITY_SURFACES = ["protocol", "interface", "schema", "simulation", "server_content", "display"];
// GENERATED from game/content/packages/phase_0_combat.json; keyed by immutable package identity.
// Regenerate this registry with infrastructure/nakama/scripts/generate_economy_registry.mjs.
var ECONOMY_REGISTRY = {
  "package.phase_0.combat.v8:274b0d8fa50786a2dff7e920e78a0f1bee8442bd7fe61107cbb924f0942352e1": {
    services: [
      { id: "service.starter_fallback", display_name: "Starter Fallback", kind: "starter_fallback", npc_id: "npc.aurevia.armorer", gold_cost: 25 },
      { id: "service.potion.small", display_name: "Small Potion", kind: "potion", potion_id: "potion.small", npc_id: "npc.aurevia.apothecary", gold_cost: 10 },
      { id: "service.potion.medium", display_name: "Medium Potion", kind: "potion", potion_id: "potion.medium", npc_id: "npc.aurevia.apothecary", gold_cost: 24 },
      { id: "service.potion.large", display_name: "Large Potion", kind: "potion", potion_id: "potion.large", npc_id: "npc.aurevia.apothecary", gold_cost: 52 }
    ],
    refinement: {
      npc_id: "npc.tenebris.refiner",
      map_id: "map.tenebris",
      hub_id: "tenebris.primary_hub",
      max_level: 15,
      destruction_from_level: 10,
      protection_consumable_available: false,
      attempts: [
        { from_level: 10, to_level: 11, gold_cost: 100, success_chance: 0.5, destroys_on_failure: true },
        { from_level: 11, to_level: 12, gold_cost: 150, success_chance: 0.4, destroys_on_failure: false },
        { from_level: 12, to_level: 13, gold_cost: 225, success_chance: 0.3, destroys_on_failure: false },
        { from_level: 13, to_level: 14, gold_cost: 325, success_chance: 0.2, destroys_on_failure: false },
        { from_level: 14, to_level: 15, gold_cost: 450, success_chance: 0.1, destroys_on_failure: false }
      ]
    }
  }
};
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
  initializer.registerRpc("map_admissions", mapAdmissionsRpc);
  initializer.registerRpc("map_authority", mapAuthorityRpc);
  logger.info("Registered Nakama Account Portal and character RPCs.");
}

function mapAdmissionsRpc(ctx, logger, nk, payload) {
  var request = parsedRequest(payload);
  if (request === null || typeof ctx.userId !== "string" || ctx.userId === "" || !hasVerifiedEligibility(ctx, nk)) {
    return rejected("email_unverified");
  }
  if (!ownsCharacter(ctx, nk, request.character_id)) {
    return rejected("character_unavailable");
  }
  var activationRecords = nk.storageRead([serverKey("content_activation", "current")]);
  if (activationRecords.length === 1 && activationRecords[0].value.lifecycle === "Maintenance") {
    return rejected("content_cutover_in_progress");
  }
  if (!validCompatibility(request.compatibility) || !matchesActiveContentPackage(ctx, nk, request)) {
    return rejected("compatibility_invalid");
  }
  switch (request.action) {
    case "request_admission":
      return requestMapAdmission(ctx, nk, request);
    case "request_reattachment_or_recovery":
      return requestReattachmentOrRecovery(ctx, nk, request);
    default:
      return rejected("action_unavailable");
  }
}

function mapAuthorityRpc(ctx, logger, nk, payload) {
  var request = parsedRequest(payload);
  if (request === null || typeof ctx.env.FANTASY_MAP_AUTHORITY_KEY !== "string" || ctx.env.FANTASY_MAP_AUTHORITY_KEY.length === 0 || request.map_authority_key !== ctx.env.FANTASY_MAP_AUTHORITY_KEY) {
    return rejected("map_authority_unauthorized");
  }
  if (["register_instance", "backfill_character_directory", "begin_content_cutover", "complete_content_cutover"].indexOf(request.action) === -1 && !hasCurrentAuthorityLease(nk, request)) {
    return rejected("authority_stale");
  }
  switch (request.action) {
    case "register_instance":
      return registerMapInstance(ctx, nk, request);
    case "backfill_character_directory":
      return backfillCharacterDirectory(nk, request);
    case "redeem_admission":
      return redeemMapAdmission(nk, request);
    case "report_authority_state":
      return reportAuthorityState(nk, request);
    case "renew_authority_lease":
      return renewAuthorityLease(nk, request);
    case "poll_authority_state":
      return pollAuthorityState(nk, request);
    case "refresh_skill_access":
      return refreshSkillAccess(nk, request);
    case "refresh_character_state":
      return refreshCharacterState(nk, request);
    case "begin_content_cutover":
      return beginContentCutover(ctx, nk, request);
    case "complete_content_cutover":
      return completeContentCutover(ctx, nk, request);
    case "record_skill_book":
      return recordSkillBook(nk, request);
    case "record_skill_access_attempt":
      return recordSkillAccessAttempt(nk, request);
    case "claim_mentor_offer":
      return claimMentorOffer(nk, request);
    case "reset_character":
      return resetCharacter(nk, request);
    case "record_journey_checkpoint":
      return recordJourneyCheckpoint(nk, request);
    case "record_ground_drop_pickup":
      return recordGroundDropPickup(nk, request);
    case "equip_equipment":
      return equipEquipment(nk, request);
    case "purchase_service":
      return purchaseService(nk, request);
    case "refine_equipment":
      return refineEquipment(nk, request);
    default:
      return rejected("action_unavailable");
  }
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
    case "learn_skill":
      return learnSkill(ctx, nk, request);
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
  var activationRecords = nk.storageRead([serverKey("content_activation", "current")]);
  if (activationRecords.length === 1 && activationRecords[0].value.lifecycle === "Maintenance") {
    return rejected("content_cutover_in_progress");
  }
  var catalog = activeContentCatalog(ctx, nk);
  if (catalog === null || !catalogAllowsCharacter(catalog, request.character_class, request.build_path)) {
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
    character_class: request.character_class,
    build_path: request.build_path,
    learned_skill_ids: [catalogEntry(catalog, request.character_class).shop_active_skill_id],
    skill_access_progress: skillAccessProgress(catalogEntry(catalog, request.character_class)),
    skill_book_ids: [],
    skill_book_records: [],
    equipment_inventory: [],
    equipped_item_ids: {},
    equipment_refinement_levels: {}
  };
  var directoryRecords = nk.storageRead([serverKey("character_directory_index", "active")]);
  var characterIds = directoryRecords.length === 1 ? directoryRecords[0].value.character_ids : [];
  characterIds.push(characterId);
  try {
    nk.storageWrite([
      userWrite("characters", characterId, ctx.userId, character),
      serverWrite("character_names", normalizedName, { character_id: characterId }, "*"),
      serverWrite("character_directory", characterId, { character_id: characterId, account_id: ctx.userId }, "*"),
      serverWrite("character_directory_index", "active", { character_ids: characterIds, complete: true, inventory_version: 1, inventory_digest: nk.sha256Hash(JSON.stringify(characterIds.slice().sort())), inventory_digest_mode: "character_ids" }, directoryRecords.length === 1 ? directoryRecords[0].version : "*")
    ]);
  } catch (error) {
    return rejected("character_name_unavailable");
  }
  return accepted(character);
}

function learnSkill(ctx, nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.skill_id !== "string" || typeof request.skill_book_id !== "string" || typeof request.instance_id !== "string" || typeof request.authority_generation !== "number" || typeof request.expected_character_version !== "string") {
    return rejected("skill_learning_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    if (prior.command !== "learn_skill") {
      return rejected("durable_operation_conflict");
    }
    return JSON.stringify(prior.result);
  }
  function terminal(result) {
    try {
      nk.storageWrite([serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "learn_skill", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
      return result;
    } catch (error) {
      return rejected("durable_receipt_unavailable");
    }
  }
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: ctx.userId }]);
  if (records.length !== 1) {
    return terminal(rejected("character_unavailable"));
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.account_id !== ctx.userId || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return terminal(rejected("gameplay_session_unavailable"));
  }
  if (records[0].version !== request.expected_character_version) {
    return terminal(rejected("character_state_changed"));
  }
  var character = records[0].value;
  var catalog = activeContentCatalog(ctx, nk);
  character = ensureCharacterSkillState(catalog, character);
  var matchingBook = character.skill_book_records.filter(function (book) { return book.book_id === request.skill_book_id && book.skill_id === request.skill_id; });
  if (matchingBook.length !== 1) {
    return terminal(rejected("skill_book_unavailable"));
  }
  var entry = catalogEntry(catalog, character.character_class);
  if (entry === null || entry.dropped_active_skill_ids.indexOf(request.skill_id) === -1 || character.learned_skill_ids.indexOf(request.skill_id) !== -1) {
    return terminal(rejected("skill_unavailable"));
  }
  if (Number(entry.skill_energy_requirements[request.skill_id]) > characterQualifyingEnergy(catalog, character)) {
    return terminal(rejected("energy_required"));
  }
  character.learned_skill_ids.push(request.skill_id);
  character.skill_book_records = character.skill_book_records.filter(function (book) { return book.book_id !== request.skill_book_id; });
  character.skill_book_ids = character.skill_book_records.map(function (book) { return book.book_id; });
  var result = accepted({ character_id: character.character_id, learned_skill_ids: character.learned_skill_ids });
  try {
    nk.storageWrite([userWrite("characters", character.character_id, ctx.userId, character, records[0].version), serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "learn_skill", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function selectCharacter(ctx, nk, request) {
  var accountSessions = nk.storageRead([serverKey("gameplay_sessions_by_account", ctx.userId)]);
  if (accountSessions.length === 1) {
    var characterSessions = nk.storageRead([serverKey("gameplay_sessions_by_character", accountSessions[0].value.character_id)]);
    if (characterSessions.length !== 1 || characterSessions[0].value.state !== "Expired") {
      return rejected("gameplay_session_active");
    }
  }
  var characters = nk.storageRead([{ collection: "characters", key: request.character_id, userId: ctx.userId }]);
  if (characters.length !== 1) {
    return rejected("character_unavailable");
  }
  return accepted({ character: characters[0].value });
}

function requestMapAdmission(ctx, nk, request) {
  releaseExpiredPendingSession(nk, ctx.userId, request.character_id);
  var existingCharacterSession = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  var existingAccountSession = nk.storageRead([serverKey("gameplay_sessions_by_account", ctx.userId)]);
  if ((existingCharacterSession.length === 1 && existingCharacterSession[0].value.state !== "Expired") || (existingAccountSession.length === 1 && !expiredSessionForAccount(nk, existingAccountSession[0].value.character_id, ctx.userId))) {
    return rejected("gameplay_session_active");
  }
  var instanceRecord = compatibleAvailableInstanceRecord(ctx, nk, request.compatibility, "");
  if (instanceRecord === null) {
    return rejected("map_unavailable");
  }
  var instance = instanceRecord.value;
  instance.reservation_count += 1;
  var session = {
    session_id: nk.uuidv4(),
    account_id: ctx.userId,
    character_id: request.character_id,
    state: "Connecting"
  };
  var issued = issueMapAdmissionTicket(nk, session, instance, request.compatibility, "ordinary");
  try {
    nk.storageWrite([
      serverWrite("gameplay_sessions_by_character", session.character_id, session, existingCharacterSession.length === 1 ? existingCharacterSession[0].version : "*"),
      serverWrite("gameplay_sessions_by_account", session.account_id, { character_id: session.character_id }, existingAccountSession.length === 1 ? existingAccountSession[0].version : "*"),
      serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version),
      serverWrite("map_admission_tickets", issued.ticket_digest, issued.ticket_record, "*")
    ]);
  } catch (error) {
    return rejected("gameplay_session_active");
  }
  return accepted(admissionOffer(session, issued.ticket, issued.ticket_record));
}

function requestReattachmentOrRecovery(ctx, nk, request) {
  releaseExpiredPendingSession(nk, ctx.userId, request.character_id);
  var records = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (records.length !== 1 || records[0].value.account_id !== ctx.userId || records[0].value.state !== "Admitted") {
    return rejected("gameplay_session_unavailable");
  }
  var session = records[0].value;
  var liveAdmission = session.live_admission;
  var sourceRecord = liveAdmission === undefined ? null : readMapInstanceRecord(nk, liveAdmission.instance_id);
  var source = sourceRecord === null ? null : sourceRecord.value;
  var healthy = source !== null && source.lifecycle === "Available" && source.authority_lease_expires_at >= Date.now() && source.authority_generation === liveAdmission.authority_generation && sameCompatibility(source.compatibility, request.compatibility);
  var recoveryMapId = liveAdmission === undefined ? "" : liveAdmission.map_id;
  var recoveryPrimaryHub = liveAdmission === undefined ? "" : liveAdmission.primary_hub;
  if (source !== null && source.lifecycle === "CommittedTransfer" && source.committed_destination !== undefined) {
    recoveryMapId = source.committed_destination.map_id;
    recoveryPrimaryHub = source.committed_destination.primary_hub;
  }
  var instanceRecord = healthy ? sourceRecord : compatibleAvailableInstanceRecord(ctx, nk, request.compatibility, liveAdmission === undefined ? "" : liveAdmission.instance_id, recoveryMapId, recoveryPrimaryHub);
  if (instanceRecord === null) {
    return rejected(healthy ? "reattachment_unavailable" : "recovery_unavailable");
  }
  var instance = instanceRecord.value;
  var admissionKind = healthy ? "reattachment" : "recovery";
  if (!healthy) {
    instance.reservation_count += 1;
    if (sourceRecord !== null && source.live_admission_count > 0) {
      source.live_admission_count -= 1;
    }
  }
  session.state = healthy ? "Reattaching" : "Recovering";
  var issued = issueMapAdmissionTicket(nk, session, instance, request.compatibility, admissionKind);
  try {
    var writes = [
      serverWrite("gameplay_sessions_by_character", session.character_id, session, records[0].version),
      serverWrite("map_admission_tickets", issued.ticket_digest, issued.ticket_record, "*")
    ];
    if (!healthy) {
      writes.push(serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version));
      if (sourceRecord !== null) {
        writes.push(serverWrite("map_instances", source.instance_id, source, sourceRecord.version));
      }
    }
    nk.storageWrite(writes);
  } catch (error) {
    return rejected("gameplay_session_changed");
  }
  return accepted(admissionOffer(session, issued.ticket, issued.ticket_record));
}

function registerMapInstance(ctx, nk, request) {
  if (typeof request.instance_id !== "string" || typeof request.map_id !== "string" || typeof request.primary_hub !== "string" || typeof request.gameplay_endpoint !== "string" || typeof request.content_package_id !== "string" || typeof request.content_package_digest !== "string" || !/^[a-f0-9]{64}$/.test(request.content_package_digest) || typeof request.authority_generation !== "number" || request.authority_generation < 1 || !validCompatibility(request.compatibility) || !validClassCatalog(request.class_catalog) || !validResetConfig(request.reset_config) || !matchesActiveContentPackage(ctx, nk, request) || !sameEconomyConfig(request.content_package_id, request.content_package_digest, request.economy_config)) {
    return rejected("instance_invalid");
  }
  var instanceRecords = nk.storageRead([serverKey("map_instances", request.instance_id)]);
  if (instanceRecords.length === 1) {
    return rejected("instance_identity_reused");
  }
  var authorityLease = nk.uuidv4();
  var instance = {
    instance_id: request.instance_id,
    map_id: request.map_id,
    primary_hub: request.primary_hub,
    gameplay_endpoint: request.gameplay_endpoint,
    content_package_id: request.content_package_id,
    content_package_digest: request.content_package_digest,
    class_catalog: request.class_catalog,
    equipment_catalog: request.equipment_catalog || [],
    reset_config: request.reset_config,
    economy_config: request.economy_config,
    authority_generation: request.authority_generation,
    compatibility: request.compatibility,
    lifecycle: "Available",
    hard_capacity: typeof request.hard_capacity === "number" && request.hard_capacity > 0 ? request.hard_capacity : 20,
    reservation_count: 0,
    live_admission_count: 0
  };
  instance.authority_lease_digest = nk.sha256Hash(authorityLease);
  instance.authority_lease_expires_at = Date.now() + MAP_AUTHORITY_LEASE_TTL_MILLIS;
  var directoryRecords = nk.storageRead([serverKey("map_instance_directory", "active")]);
  var instanceIds = directoryRecords.length === 1 ? directoryRecords[0].value.instance_ids : [];
  if (instanceIds.indexOf(request.instance_id) === -1) {
    instanceIds.push(request.instance_id);
  }
  try {
    nk.storageWrite([
      serverWrite("map_instances", request.instance_id, instance, "*"),
      serverWrite("map_instance_directory", "active", { instance_ids: instanceIds }, directoryRecords.length === 1 ? directoryRecords[0].version : "*")
    ]);
  } catch (error) {
    return rejected("instance_changed");
  }
  return accepted({ instance_id: instance.instance_id, authority_generation: instance.authority_generation, authority_lease: authorityLease });
}

function backfillCharacterDirectory(nk, request) {
  if (!validOperationRequest(request) || request.inventory_complete !== true || typeof request.inventory_digest !== "string" || !/^[a-f0-9]{64}$/.test(request.inventory_digest) || !Array.isArray(request.character_entries) || request.character_entries.length === 0) {
    return rejected("content_cutover_migration_inventory_required");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "backfill_character_directory" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var digestEntries = request.character_entries.slice().sort(function (left, right) { return String(left.character_id).localeCompare(String(right.character_id)); });
  if (nk.sha256Hash(JSON.stringify(digestEntries)) !== request.inventory_digest) {
    return rejected("content_cutover_migration_inventory_required");
  }
  var directoryRecords = nk.storageRead([serverKey("character_directory_index", "active")]);
  var existingIds = directoryRecords.length === 1 && Array.isArray(directoryRecords[0].value.character_ids) ? directoryRecords[0].value.character_ids.slice() : [];
  var seen = {};
  for (var existingIndex = 0; existingIndex < existingIds.length; existingIndex += 1) {
    seen[existingIds[existingIndex]] = true;
  }
  var writes = [];
  for (var index = 0; index < request.character_entries.length; index += 1) {
    var entry = request.character_entries[index];
    if (entry === null || typeof entry !== "object" || typeof entry.character_id !== "string" || typeof entry.account_id !== "string" || entry.character_id === "" || entry.account_id === "") {
      return rejected("content_cutover_migration_inventory_required");
    }
    var characters = nk.storageRead([{ collection: "characters", key: entry.character_id, userId: entry.account_id }]);
    if (characters.length !== 1) {
      return rejected("content_cutover_migration_inventory_required");
    }
    var directoryEntry = nk.storageRead([serverKey("character_directory", entry.character_id)]);
    if (directoryEntry.length === 1 && (directoryEntry[0].value.account_id !== entry.account_id || directoryEntry[0].value.character_id !== entry.character_id)) {
      return rejected("content_cutover_migration_inventory_conflict");
    }
    if (directoryEntry.length !== 1) {
      writes.push(serverWrite("character_directory", entry.character_id, { character_id: entry.character_id, account_id: entry.account_id }, "*"));
    }
    if (!seen[entry.character_id]) {
      existingIds.push(entry.character_id);
      seen[entry.character_id] = true;
    }
  }
  var result = accepted({ character_ids: existingIds, complete: true, inventory_digest: request.inventory_digest });
  writes.push(serverWrite("character_directory_index", "active", { character_ids: existingIds, complete: true, inventory_version: 1, inventory_digest: request.inventory_digest, inventory_digest_mode: "directory_entries" }, directoryRecords.length === 1 ? directoryRecords[0].version : "*"));
  writes.push(serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "backfill_character_directory", result: JSON.parse(result), inventory_digest: request.inventory_digest, completed_at: Date.now() }, "*"));
  try {
    nk.storageWrite(writes);
  } catch (error) {
    return rejected("content_cutover_migration_inventory_conflict");
  }
  return result;
}

function inventoryDigest(nk, characterIds, mode) {
  if (mode === "character_ids") {
    return nk.sha256Hash(JSON.stringify(characterIds.slice().sort()));
  }
  var entries = [];
  for (var index = 0; index < characterIds.length; index += 1) {
    var records = nk.storageRead([serverKey("character_directory", characterIds[index])]);
    if (records.length !== 1) {
      return "";
    }
    entries.push({ character_id: records[0].value.character_id, account_id: records[0].value.account_id });
  }
  entries.sort(function (left, right) { return String(left.character_id).localeCompare(String(right.character_id)); });
  return nk.sha256Hash(JSON.stringify(entries));
}

function renewAuthorityLease(nk, request) {
  var records = nk.storageRead([serverKey("map_instances", request.instance_id)]);
  if (records.length !== 1 || records[0].value.authority_generation !== request.authority_generation || records[0].value.lifecycle !== "Available") {
    return rejected("authority_stale");
  }
  var instance = records[0].value;
  instance.authority_lease_expires_at = Date.now() + MAP_AUTHORITY_LEASE_TTL_MILLIS;
  try {
    nk.storageWrite([serverWrite("map_instances", instance.instance_id, instance, records[0].version)]);
  } catch (error) {
    return rejected("authority_stale");
  }
  return accepted({ authority_lease: request.authority_lease });
}

function beginContentCutover(ctx, nk, request) {
  var active = activeContentIdentity(ctx, nk);
  if (active === null || typeof request.expected_package_id !== "string" || typeof request.expected_digest !== "string" || request.expected_package_id !== active.package_id || request.expected_digest !== active.digest || typeof request.target_package_id !== "string" || typeof request.target_digest !== "string" || !/^[a-f0-9]{64}$/.test(request.target_digest) || !validCompatibility(request.target_compatibility) || !validClassCatalog(request.target_class_catalog)) {
    return rejected("content_cutover_invalid");
  }
  var currentRecords = nk.storageRead([serverKey("content_activation", "current")]);
  if (currentRecords.length === 1 && currentRecords[0].value.lifecycle === "Maintenance") {
    return rejected("content_cutover_active");
  }
  var maintenanceId = nk.uuidv4();
  var directory = nk.storageRead([serverKey("map_instance_directory", "active")]);
  var instanceIds = directory.length === 1 ? directory[0].value.instance_ids : [];
  var characterDirectory = nk.storageRead([serverKey("character_directory_index", "active")]);
  if (characterDirectory.length !== 1 || characterDirectory[0].value.complete !== true || typeof characterDirectory[0].value.inventory_digest !== "string" || !/^[a-f0-9]{64}$/.test(characterDirectory[0].value.inventory_digest) || ["character_ids", "directory_entries"].indexOf(characterDirectory[0].value.inventory_digest_mode) === -1 || !Array.isArray(characterDirectory[0].value.character_ids) || inventoryDigest(nk, characterDirectory[0].value.character_ids, characterDirectory[0].value.inventory_digest_mode) !== characterDirectory[0].value.inventory_digest) {
    return rejected("content_cutover_migration_inventory_required");
  }
  var writes = [];
  var drainingInstanceIds = [];
  var endedSessionIds = [];
  var drainingInstances = {};
  for (var index = 0; index < instanceIds.length; index += 1) {
    var record = readMapInstanceRecord(nk, instanceIds[index]);
    if (record !== null && record.value.content_package_id === active.package_id && record.value.content_package_digest === active.digest && record.value.lifecycle !== "Closed") {
      var instance = record.value;
      instance.lifecycle = "Draining";
      instance.content_cutover_id = maintenanceId;
      writes.push(serverWrite("map_instances", instance.instance_id, instance, record.version));
      drainingInstances[instance.instance_id] = instance;
      drainingInstanceIds.push(instance.instance_id);
    }
  }
  var characterIds = characterDirectory[0].value.character_ids;
  var migrationCharacterIds = characterIds.slice();
  for (var characterIndex = 0; characterIndex < characterIds.length; characterIndex += 1) {
    var directoryRecords = nk.storageRead([serverKey("character_directory", characterIds[characterIndex])]);
    if (directoryRecords.length !== 1) {
      return rejected("content_cutover_migration_inventory_required");
    }
    var directoryEntry = directoryRecords[0].value;
    var sessionRecords = nk.storageRead([serverKey("gameplay_sessions_by_character", directoryEntry.character_id)]);
    if (sessionRecords.length !== 1) {
      continue;
    }
    var liveInstanceId = sessionRecords[0].value.live_admission === undefined ? "" : sessionRecords[0].value.live_admission.instance_id;
    var pendingTicket = sessionRecords[0].value.pending_ticket_digest === undefined ? null : nk.storageRead([serverKey("map_admission_tickets", sessionRecords[0].value.pending_ticket_digest)]);
    var pendingInstanceId = pendingTicket !== null && pendingTicket.length === 1 ? pendingTicket[0].value.instance_id : "";
    var endedInstanceId = drainingInstanceIds.indexOf(liveInstanceId) !== -1 ? liveInstanceId : pendingInstanceId;
    if (endedInstanceId === "") {
      continue;
    }
    var endedSession = sessionRecords[0].value;
    endedSession.state = "Expired";
    delete endedSession.live_admission;
    delete endedSession.pending_ticket_digest;
    delete endedSession.pending_ticket_expires_at;
    writes.push(serverWrite("gameplay_sessions_by_character", directoryEntry.character_id, endedSession, sessionRecords[0].version));
    if (drainingInstances[endedInstanceId] !== undefined) {
      if (liveInstanceId === endedInstanceId && drainingInstances[endedInstanceId].live_admission_count > 0) {
        drainingInstances[endedInstanceId].live_admission_count -= 1;
      } else if (pendingInstanceId === endedInstanceId && drainingInstances[endedInstanceId].reservation_count > 0) {
        drainingInstances[endedInstanceId].reservation_count -= 1;
      }
    }
    endedSessionIds.push(endedSession.session_id);
  }
  var maintenance = { lifecycle: "Maintenance", maintenance_id: maintenanceId, previous_package_id: active.package_id, previous_digest: active.digest, target_package_id: request.target_package_id, target_digest: request.target_digest, target_compatibility: request.target_compatibility, target_class_catalog: request.target_class_catalog, migration_character_ids: migrationCharacterIds, started_at: Date.now(), draining_instance_ids: drainingInstanceIds, migration: { from_schema: active.package_id, to_schema: request.target_package_id, status: "Pending", strategy: "indexed_character_state_migration" } };
  writes.push(serverWrite("content_activation", "current", maintenance, currentRecords.length === 1 ? currentRecords[0].version : "*"));
  try {
    nk.storageWrite(writes);
  } catch (error) {
    return rejected("content_cutover_conflict");
  }
  return accepted({ maintenance_id: maintenanceId, lifecycle: "Maintenance", draining_instance_ids: drainingInstanceIds, ended_session_ids: endedSessionIds });
}

function completeContentCutover(ctx, nk, request) {
  var records = nk.storageRead([serverKey("content_activation", "current")]);
  if (records.length !== 1 || records[0].value.lifecycle !== "Maintenance" || records[0].value.maintenance_id !== request.maintenance_id || request.target_package_id !== records[0].value.target_package_id || request.target_digest !== records[0].value.target_digest) {
    return rejected("content_cutover_invalid");
  }
  var maintenance = records[0].value;
  var directory = nk.storageRead([serverKey("map_instance_directory", "active")]);
  var instanceIds = directory.length === 1 ? directory[0].value.instance_ids : [];
  var writes = [];
  var closedInstanceIds = [];
  var migratedCharacterIds = [];
  var characterIds = maintenance.migration_character_ids || [];
  for (var characterIndex = 0; characterIndex < characterIds.length; characterIndex += 1) {
    var directoryRecords = nk.storageRead([serverKey("character_directory", characterIds[characterIndex])]);
    if (directoryRecords.length !== 1) {
      return rejected("content_cutover_migration_incomplete");
    }
    var directoryEntry = directoryRecords[0].value;
    var characterRecords = nk.storageRead([{ collection: "characters", key: directoryEntry.character_id, userId: directoryEntry.account_id }]);
    if (characterRecords.length !== 1) {
      return rejected("content_cutover_migration_incomplete");
    }
    if (!catalogAllowsCharacter(maintenance.target_class_catalog, characterRecords[0].value.character_class, characterRecords[0].value.build_path)) {
      return rejected("content_cutover_migration_incomplete");
    }
    var migratedCharacter = ensureCharacterEquipmentState(ensureCharacterSkillState(maintenance.target_class_catalog, characterRecords[0].value));
    var targetEntry = catalogEntry(maintenance.target_class_catalog, migratedCharacter.character_class);
    var retiredSkillIds = migratedCharacter.learned_skill_ids.filter(function (skillId) { return targetEntry.active_skill_ids.indexOf(skillId) === -1; });
    var retiredSkillBookRecords = migratedCharacter.skill_book_records.filter(function (book) { return targetEntry.dropped_active_skill_ids.indexOf(book.skill_id) === -1; });
    migratedCharacter.learned_skill_ids = migratedCharacter.learned_skill_ids.filter(function (skillId) { return targetEntry.active_skill_ids.indexOf(skillId) !== -1; });
    if (migratedCharacter.learned_skill_ids.indexOf(targetEntry.shop_active_skill_id) === -1) {
      migratedCharacter.learned_skill_ids.unshift(targetEntry.shop_active_skill_id);
    }
    migratedCharacter.skill_book_records = migratedCharacter.skill_book_records.filter(function (book) { return targetEntry.dropped_active_skill_ids.indexOf(book.skill_id) !== -1; });
    migratedCharacter.skill_book_ids = migratedCharacter.skill_book_records.map(function (book) { return book.book_id; });
    migratedCharacter.retired_skill_ids = retiredSkillIds;
    migratedCharacter.retired_skill_book_records = retiredSkillBookRecords;
    migratedCharacter = ensureCharacterSkillState(maintenance.target_class_catalog, migratedCharacter);
    migratedCharacter.content_package_id = maintenance.target_package_id;
    migratedCharacter.content_package_digest = maintenance.target_digest;
    writes.push(userWrite("characters", migratedCharacter.character_id, directoryEntry.account_id, migratedCharacter, characterRecords[0].version));
    migratedCharacterIds.push(migratedCharacter.character_id);
  }
  for (var index = 0; index < instanceIds.length; index += 1) {
    var instanceRecord = readMapInstanceRecord(nk, instanceIds[index]);
    if (instanceRecord !== null && instanceRecord.value.content_cutover_id === maintenance.maintenance_id) {
      if (instanceRecord.value.live_admission_count > 0 || instanceRecord.value.reservation_count > 0) {
        return rejected("content_cutover_admissions_active");
      }
      var instance = instanceRecord.value;
      instance.lifecycle = "Closed";
      writes.push(serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version));
      closedInstanceIds.push(instance.instance_id);
    }
  }
  var activation = { lifecycle: "Active", package_id: maintenance.target_package_id, digest: maintenance.target_digest, compatibility: maintenance.target_compatibility, activated_at: Date.now(), maintenance_id: maintenance.maintenance_id, previous_package_id: maintenance.previous_package_id, previous_digest: maintenance.previous_digest, migration: { from_package_id: maintenance.previous_package_id, to_package_id: maintenance.target_package_id, status: "Complete", strategy: maintenance.migration.strategy, migrated_character_ids: migratedCharacterIds, completed_at: Date.now() } };
  writes.push(serverWrite("content_activation", "current", activation, records[0].version));
  writes.push(serverWrite("content_cutover_evidence", maintenance.maintenance_id, { maintenance_id: maintenance.maintenance_id, previous_package_id: maintenance.previous_package_id, previous_digest: maintenance.previous_digest, activated_package_id: activation.package_id, activated_digest: activation.digest, drained_instance_ids: maintenance.draining_instance_ids, closed_instance_ids: closedInstanceIds, migrated_character_ids: migratedCharacterIds, migration: activation.migration, completed_at: Date.now() }));
  try {
    nk.storageWrite(writes);
  } catch (error) {
    return rejected("content_cutover_conflict");
  }
  return accepted({ maintenance_id: maintenance.maintenance_id, lifecycle: "Active", package_id: activation.package_id, digest: activation.digest, closed_instance_ids: closedInstanceIds, migration: activation.migration });
}

function recordSkillBook(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.skill_id !== "string" || typeof request.skill_book_id !== "string" || typeof request.expected_character_version !== "string") {
    return rejected("skill_book_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    if (prior.command !== "record_skill_book") {
      return rejected("durable_operation_conflict");
    }
    return JSON.stringify(prior.result);
  }
  function terminal(result) {
    try {
      nk.storageWrite([serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "record_skill_book", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
      return result;
    } catch (error) {
      return rejected("durable_receipt_unavailable");
    }
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return terminal(rejected("gameplay_session_unavailable"));
  }
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  var instance = instanceRecord === null ? null : instanceRecord.value;
  var characters = nk.storageRead([{ collection: "characters", key: request.character_id, userId: sessions[0].value.account_id }]);
  var entry = instance === null ? null : catalogEntry(instance.class_catalog, characters.length === 1 ? characters[0].value.character_class : "");
  if (characters.length !== 1 || entry === null || entry.dropped_active_skill_ids.indexOf(request.skill_id) === -1) {
    return terminal(rejected("skill_book_invalid"));
  }
  if (characters[0].version !== request.expected_character_version) {
    return terminal(rejected("character_state_changed"));
  }
  var character = ensureCharacterSkillState(instance.class_catalog, characters[0].value);
  var existingBook = character.skill_book_records.filter(function (book) { return book.book_id === request.skill_book_id; });
  if (existingBook.length > 0 && existingBook[0].skill_id !== request.skill_id) {
    return terminal(rejected("skill_book_conflict"));
  }
  var characterChanged = existingBook.length === 0;
  if (characterChanged) {
    character.skill_book_records.push({ book_id: request.skill_book_id, skill_id: request.skill_id, awarded_at: Date.now() });
  }
  character.skill_book_ids = character.skill_book_records.map(function (book) { return book.book_id; });
  var result = accepted({ character_id: character.character_id, skill_book_id: request.skill_book_id, skill_id: request.skill_id });
  try {
    var writes = [serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "record_skill_book", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")];
    if (characterChanged) {
      writes.unshift(userWrite("characters", character.character_id, sessions[0].value.account_id, character, characters[0].version));
    }
    nk.storageWrite(writes);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function recordSkillAccessAttempt(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.skill_id !== "string" || typeof request.source_hotspot_id !== "string" || typeof request.expected_character_version !== "string") {
    return rejected("skill_access_attempt_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "record_skill_access_attempt" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: sessions[0].value.account_id }]);
  if (instanceRecord === null || records.length !== 1 || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  var entry = catalogEntry(instanceRecord.value.class_catalog, records[0].value.character_class);
  var source = entry === null ? null : skillBookSource(entry, request.skill_id);
  if (source === null || source.normal_drop_hotspot_ids.indexOf(request.source_hotspot_id) === -1) {
    return rejected("skill_access_attempt_invalid");
  }
  var character = ensureCharacterSkillState(instanceRecord.value.class_catalog, records[0].value);
  if (character.learned_skill_ids.indexOf(request.skill_id) !== -1 || character.skill_book_records.some(function (book) { return book.skill_id === request.skill_id; })) {
    return accepted({ character_id: character.character_id, skill_id: request.skill_id, normal_drop_due: false, mentor_offers: character.mentor_offers });
  }
  character.skill_access_progress[request.skill_id] = Number(character.skill_access_progress[request.skill_id] || 0) + 1;
  var attempts = character.skill_access_progress[request.skill_id];
  var offerId = mentorOfferId(character.character_id, request.skill_id);
  if (attempts >= Number(source.mentor_offer_after_normal_attempts) && !character.mentor_offers.some(function (offer) { return offer.offer_id === offerId; })) {
    character.mentor_offers.push({ offer_id: offerId, skill_id: request.skill_id, source_hotspot_id: request.source_hotspot_id, offered_at: Date.now() });
  }
  var result = accepted({ character_id: character.character_id, skill_id: request.skill_id, normal_drop_due: attempts % Number(source.normal_drop_every_attempts) === 0, mentor_offers: character.mentor_offers });
  try {
    nk.storageWrite([userWrite("characters", character.character_id, sessions[0].value.account_id, character, records[0].version), serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "record_skill_access_attempt", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function claimMentorOffer(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.offer_id !== "string" || typeof request.expected_character_version !== "string") {
    return rejected("mentor_offer_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "claim_mentor_offer" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: sessions[0].value.account_id }]);
  if (instanceRecord === null || records.length !== 1 || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  var character = ensureCharacterSkillState(instanceRecord.value.class_catalog, records[0].value);
  var offer = character.mentor_offers.filter(function (candidate) { return candidate.offer_id === request.offer_id; })[0];
  if (offer === undefined || character.learned_skill_ids.indexOf(offer.skill_id) !== -1 || character.skill_book_records.some(function (book) { return book.skill_id === offer.skill_id; })) {
    return rejected("mentor_offer_unavailable");
  }
  var bookId = "mentor-book:" + character.character_id + ":" + offer.skill_id;
  character.skill_book_records.push({ book_id: bookId, skill_id: offer.skill_id, awarded_at: Date.now(), acquisition_source: "mentor_offer" });
  character.skill_book_ids = character.skill_book_records.map(function (book) { return book.book_id; });
  character.mentor_offers = character.mentor_offers.filter(function (candidate) { return candidate.offer_id !== request.offer_id; });
  var result = accepted({ character_id: character.character_id, skill_id: offer.skill_id, skill_book_id: bookId, mentor_offers: character.mentor_offers });
  try {
    nk.storageWrite([userWrite("characters", character.character_id, sessions[0].value.account_id, character, records[0].version), serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "claim_mentor_offer", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function resetCharacter(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.expected_character_version !== "string" || request.confirmed !== true) {
    return rejected("reset_confirmation_required");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "reset_character" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: sessions[0].value.account_id }]);
  if (instanceRecord === null || records.length !== 1 || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  var resetConfig = instanceRecord.value.reset_config;
  var journeyState = normalizeJourneyCheckpoint(records[0].value.journey_state);
  if (!validResetConfig(resetConfig) || journeyState === null || journeyState.level < resetConfig.required_level || journeyState.current_map_id !== resetConfig.interaction_map_id) {
    return rejected("reset_ineligible");
  }
  var character = ensureCharacterEquipmentState(ensureCharacterSkillState(instanceRecord.value.class_catalog, records[0].value));
  character.journey_state = {
    character_id: character.character_id,
    level: 1,
    experience: 0,
    gold: journeyState.gold,
    current_map_id: resetConfig.restart_map_id,
    unlocked_map_ids: journeyState.unlocked_map_ids.slice(),
    unlocked_route_ids: journeyState.unlocked_route_ids.slice(),
    potion_inventory: journeyState.potion_inventory,
    progression_epoch: journeyState.progression_epoch + 1,
    progression_sequence: journeyState.progression_sequence + 1
  };
  if (character.journey_state.unlocked_map_ids.indexOf(resetConfig.restart_map_id) === -1) {
    character.journey_state.unlocked_map_ids.push(resetConfig.restart_map_id);
  }
  if (character.journey_state.unlocked_map_ids.indexOf(resetConfig.first_reset_unlock_map_id) === -1) {
    character.journey_state.unlocked_map_ids.push(resetConfig.first_reset_unlock_map_id);
  }
  character.reset_count = Number(character.reset_count || 0) + 1;
  character.permanent_starting_attribute_points = Number(character.permanent_starting_attribute_points || 0) + resetConfig.permanent_starting_attribute_points;
  var result = accepted({ character_id: character.character_id, reset_count: character.reset_count, permanent_starting_attribute_points: character.permanent_starting_attribute_points, journey_state: character.journey_state, learned_skill_ids: character.learned_skill_ids, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels });
  try {
    nk.storageWrite([userWrite("characters", character.character_id, sessions[0].value.account_id, character, records[0].version), serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "reset_character", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function recordJourneyCheckpoint(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.instance_id !== "string" || typeof request.authority_generation !== "number" || typeof request.expected_character_version !== "string" || request.journey_state === null || typeof request.journey_state !== "object") {
    return rejected("journey_checkpoint_invalid");
  }
  var durableState = normalizeJourneyCheckpoint(request.journey_state);
  if (durableState === null || durableState.character_id !== request.character_id) {
    return rejected("journey_checkpoint_invalid");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  if (records.length !== 1) {
    return rejected("character_unavailable");
  }
  var character = records[0].value;
  var existingJourneyState = normalizeJourneyCheckpoint(character.journey_state);
  if (existingJourneyState !== null) {
    durableState.gold = existingJourneyState.gold;
  }
  var existingSequence = character.journey_state && typeof character.journey_state.progression_sequence === "number" ? character.journey_state.progression_sequence : -1;
  var existingEpoch = character.journey_state && typeof character.journey_state.progression_epoch === "number" ? character.journey_state.progression_epoch : 0;
  if (durableState.progression_epoch !== existingEpoch || (durableState.progression_epoch === existingEpoch && Number(durableState.progression_sequence) <= existingSequence)) {
    return accepted({ character_id: request.character_id, checkpoint_sequence: existingSequence, applied: false });
  }
  character.journey_state = durableState;
  try {
    nk.storageWrite([userWrite("characters", character.character_id, accountId, character, request.expected_character_version || records[0].version)]);
  } catch (error) {
    return rejected("journey_checkpoint_unavailable");
  }
  var refreshed = nk.storageRead([{ collection: "characters", key: character.character_id, userId: accountId }]);
  return accepted({ character_id: character.character_id, checkpoint_sequence: Number(durableState.progression_sequence), character_state_version: refreshed.length === 1 ? refreshed[0].version : "", applied: true });
}

function recordGroundDropPickup(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.expected_character_version !== "string" || request.drop === null || typeof request.drop !== "object" || request.journey_state === null || typeof request.journey_state !== "object") {
    return rejected("ground_drop_pickup_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "record_ground_drop_pickup" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var requestedJourneyState = normalizeJourneyCheckpoint(request.journey_state);
  if (requestedJourneyState === null || requestedJourneyState.character_id !== request.character_id) {
    return rejected("ground_drop_pickup_invalid");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  if (records.length !== 1 || instanceRecord === null || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  var character = ensureCharacterEquipmentState(records[0].value);
  var durableState = normalizeJourneyCheckpoint(character.journey_state) || requestedJourneyState;
  var drop = request.drop;
  if (typeof drop.drop_id !== "string" || drop.drop_id.length === 0 || typeof drop.kind !== "string") {
    return rejected("ground_drop_pickup_invalid");
  }
  var collectedDropRecords = nk.storageRead([serverKey("collected_ground_drops", drop.drop_id)]);
  if (collectedDropRecords.length === 1) {
    return rejected("ground_drop_collected");
  }
  if (drop.kind === "gold" && Number.isInteger(drop.gold) && drop.gold > 0) {
    durableState.gold += drop.gold;
  } else if (drop.kind === "equipment" && typeof drop.item_id === "string") {
    var item = equipmentCatalogEntry(instanceRecord.value.equipment_catalog || [], drop.item_id);
    if (item === null) {
      return rejected("equipment_unavailable");
    }
    if (character.equipment_inventory.indexOf(drop.item_id) !== -1) {
      return rejected("equipment_already_collected");
    }
    character.equipment_inventory.push(drop.item_id);
  } else {
    return rejected("ground_drop_pickup_invalid");
  }
  character.journey_state = durableState;
  var result = accepted({ character_id: character.character_id, drop_id: drop.drop_id, journey_state: durableState, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels });
  try {
    nk.storageWrite([
      userWrite("characters", character.character_id, accountId, character, records[0].version),
      serverWrite("collected_ground_drops", drop.drop_id, { drop_id: drop.drop_id, operation_id: request.operation_id, character_id: character.character_id, collected_at: Date.now() }, "*"),
      serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "record_ground_drop_pickup", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")
    ]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function equipEquipment(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.item_id !== "string" || typeof request.expected_character_version !== "string") {
    return rejected("equipment_request_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "equip_equipment" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  if (records.length !== 1 || instanceRecord === null || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  var character = ensureCharacterEquipmentState(records[0].value);
  var item = equipmentCatalogEntry(instanceRecord.value.equipment_catalog || [], request.item_id);
  if (item === null || character.equipment_inventory.indexOf(request.item_id) === -1 || (item.class_id !== character.character_class && item.class_id !== "class." + String(character.character_class).toLowerCase())) {
    return rejected("equipment_unavailable");
  }
  character.equipped_item_ids[item.slot] = request.item_id;
  var result = accepted({ character_id: character.character_id, item_id: request.item_id, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels });
  try {
    nk.storageWrite([
      userWrite("characters", character.character_id, accountId, character, records[0].version),
      serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "equip_equipment", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")
    ]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function purchaseService(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.service_id !== "string" || typeof request.expected_character_version !== "string") {
    return rejected("service_request_invalid");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "purchase_service" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  if (records.length !== 1 || instanceRecord === null || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  function terminal(result) {
    try {
      nk.storageWrite([serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "purchase_service", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
      return result;
    } catch (error) {
      return rejected("durable_receipt_unavailable");
    }
  }
  var economy = instanceRecord.value.economy_config || {};
  var services = Array.isArray(economy.services) ? economy.services : [];
  var service = services.filter(function (entry) { return entry !== null && typeof entry === "object" && entry.id === request.service_id; })[0] || null;
  if (service === null || typeof service.gold_cost !== "number" || service.gold_cost < 0) {
    return terminal(rejected("service_unavailable"));
  }
  var character = ensureCharacterEquipmentState(records[0].value);
  var journeyState = normalizeJourneyCheckpoint(character.journey_state);
  if (journeyState === null) {
    return terminal(rejected("journey_state_unavailable"));
  }
  if (journeyState.gold < service.gold_cost) {
    return terminal(rejected("gold_required"));
  }
  if (service.kind === "potion") {
    if (typeof service.potion_id !== "string") {
      return terminal(rejected("service_unavailable"));
    }
    journeyState.potion_inventory[service.potion_id] = Number(journeyState.potion_inventory[service.potion_id] || 0) + 1;
  } else if (service.kind === "starter_fallback") {
    var starter = (instanceRecord.value.equipment_catalog || []).filter(function (item) {
      return item !== null && typeof item === "object" && typeof item.id === "string" && typeof item.class_id === "string" && item.class_id === ("class." + String(character.character_class).toLowerCase()) && item.rarity !== "Legendary";
    })[0] || null;
    if (starter === null || character.equipment_inventory.indexOf(starter.id) !== -1) {
      return terminal(rejected("starter_fallback_unavailable"));
    }
    character.equipment_inventory.push(starter.id);
  } else {
    return terminal(rejected("service_unavailable"));
  }
  journeyState.gold -= Number(service.gold_cost);
  character.journey_state = journeyState;
  var result = accepted({ character_id: character.character_id, service_id: request.service_id, gold_spent: Number(service.gold_cost), journey_state: journeyState, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels });
  try {
    nk.storageWrite([
      userWrite("characters", character.character_id, accountId, character, records[0].version),
      serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "purchase_service", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")
    ]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function refineEquipment(nk, request) {
  if (!validOperationRequest(request) || typeof request.character_id !== "string" || typeof request.item_id !== "string" || typeof request.expected_character_version !== "string" || typeof request.npc_id !== "string" || request.consent !== true) {
    return rejected(request.consent === true ? "refinement_request_invalid" : "refinement_consent_required");
  }
  var prior = readOperationReceipt(nk, request.operation_id);
  if (prior !== null) {
    return prior.command === "refine_equipment" ? JSON.stringify(prior.result) : rejected("durable_operation_conflict");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  if (records.length !== 1 || instanceRecord === null || records[0].version !== request.expected_character_version) {
    return rejected(records.length === 1 ? "character_state_changed" : "character_unavailable");
  }
  function terminal(result) {
    try {
      nk.storageWrite([serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "refine_equipment", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")]);
      return result;
    } catch (error) {
      return rejected("durable_receipt_unavailable");
    }
  }
  var character = ensureCharacterEquipmentState(records[0].value);
  var item = equipmentCatalogEntry(instanceRecord.value.equipment_catalog || [], request.item_id);
  if (item === null || character.equipment_inventory.indexOf(request.item_id) === -1) {
    return terminal(rejected("equipment_unavailable"));
  }
  var economy = instanceRecord.value.economy_config || {};
  var refinement = economy.refinement || {};
  if (request.npc_id !== refinement.npc_id) return terminal(rejected("refinement_npc_required"));
  var currentLevel = Number(character.equipment_refinement_levels[request.item_id] || 0);
  var maxLevel = Number(refinement.max_level || 15);
  if (!Number.isInteger(currentLevel) || currentLevel < 0 || currentLevel >= maxLevel) {
    return terminal(rejected("refinement_maximum"));
  }
  var attempt = { from_level: currentLevel, to_level: currentLevel + 1, gold_cost: 0, success_chance: 1, destroys_on_failure: false };
  (Array.isArray(refinement.attempts) ? refinement.attempts : []).forEach(function (candidate) {
    if (Number(candidate.from_level) === currentLevel) attempt = candidate;
  });
  var journeyState = normalizeJourneyCheckpoint(character.journey_state);
  if (journeyState === null) return terminal(rejected("journey_state_unavailable"));
  if (journeyState.gold < Number(attempt.gold_cost)) return terminal(rejected("gold_required"));
  var roll = parseInt(nk.sha256Hash(nk.uuidv4() + ":" + request.item_id).slice(0, 8), 16) / 4294967295;
  var succeeded = roll < Number(attempt.success_chance);
  var destroyed = !succeeded && attempt.destroys_on_failure === true;
  journeyState.gold -= Number(attempt.gold_cost);
  character.journey_state = journeyState;
  if (destroyed) {
    character.equipment_inventory = character.equipment_inventory.filter(function (itemId) { return itemId !== request.item_id; });
    delete character.equipment_refinement_levels[request.item_id];
    Object.keys(character.equipped_item_ids).forEach(function (slot) { if (character.equipped_item_ids[slot] === request.item_id) delete character.equipped_item_ids[slot]; });
  } else if (succeeded) {
    character.equipment_refinement_levels[request.item_id] = Number(attempt.to_level);
  }
  var result = accepted({ character_id: character.character_id, item_id: request.item_id, from_level: currentLevel, to_level: Number(attempt.to_level), succeeded: succeeded, destroyed: destroyed, gold_spent: Number(attempt.gold_cost), journey_state: journeyState, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels });
  try {
    nk.storageWrite([
      userWrite("characters", character.character_id, accountId, character, records[0].version),
      serverWrite("durable_operation_receipts", request.operation_id, { operation_id: request.operation_id, command: "refine_equipment", result: JSON.parse(result), instance_id: request.instance_id, authority_generation: request.authority_generation, expected_character_version: request.expected_character_version, completed_at: Date.now() }, "*")
    ]);
  } catch (error) {
    return rejected("durable_receipt_unavailable");
  }
  return result;
}

function normalizeJourneyCheckpoint(value) {
  var integerFields = ["level", "experience", "gold", "progression_sequence"];
  var stringFields = ["character_id", "current_map_id"];
  for (var i = 0; i < integerFields.length; i += 1) {
    if (typeof value[integerFields[i]] !== "number" || !Number.isInteger(value[integerFields[i]]) || value[integerFields[i]] < 0) return null;
  }
  for (var j = 0; j < stringFields.length; j += 1) {
    if (typeof value[stringFields[j]] !== "string" || value[stringFields[j]].length === 0) return null;
  }
  if (!Array.isArray(value.unlocked_map_ids) || !Array.isArray(value.unlocked_route_ids) || value.unlocked_map_ids.some(function (id) { return typeof id !== "string"; }) || value.unlocked_route_ids.some(function (id) { return typeof id !== "string"; })) return null;
  if (value.potion_inventory === null || typeof value.potion_inventory !== "object") return null;
  var potionInventory = {};
  var potionIds = Object.keys(value.potion_inventory);
  for (var k = 0; k < potionIds.length; k += 1) {
    var potionCount = value.potion_inventory[potionIds[k]];
    if (typeof potionCount !== "number" || !Number.isInteger(potionCount) || potionCount < 0) return null;
    potionInventory[potionIds[k]] = potionCount;
  }
  return {
    character_id: value.character_id,
    level: value.level,
    experience: value.experience,
    gold: value.gold,
    current_map_id: value.current_map_id,
    unlocked_map_ids: value.unlocked_map_ids.slice(),
    unlocked_route_ids: value.unlocked_route_ids.slice(),
    potion_inventory: potionInventory,
    progression_epoch: typeof value.progression_epoch === "number" && Number.isInteger(value.progression_epoch) && value.progression_epoch >= 0 ? value.progression_epoch : 0,
    progression_sequence: value.progression_sequence
  };
}

function pollAuthorityState(nk, request) {
  var records = nk.storageRead([serverKey("map_instances", request.instance_id)]);
  if (records.length !== 1 || records[0].value.authority_generation !== request.authority_generation) {
    return rejected("authority_stale");
  }
  var instance = records[0].value;
  return accepted({
    instance_id: instance.instance_id,
    lifecycle: instance.lifecycle,
    authority_generation: instance.authority_generation,
    authority_lease_expires_at: instance.authority_lease_expires_at,
    content_package_id: instance.content_package_id,
    content_package_digest: instance.content_package_digest
  });
}

function refreshSkillAccess(nk, request) {
  if (typeof request.character_id !== "string") {
    return rejected("character_unavailable");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var accountId = sessions[0].value.account_id;
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: accountId }]);
  var instanceRecord = readMapInstanceRecord(nk, request.instance_id);
  if (records.length !== 1 || instanceRecord === null) {
    return rejected("character_unavailable");
  }
  var character = ensureCharacterSkillState(instanceRecord.value.class_catalog, records[0].value);
  return accepted({
    character_id: character.character_id,
    learned_skill_ids: character.learned_skill_ids,
    available_skill_ids: characterAvailableSkills(character),
    skill_book_records: character.skill_book_records,
    mentor_offers: character.mentor_offers,
    character_state_version: records[0].version
  });
}

function refreshCharacterState(nk, request) {
  if (typeof request.character_id !== "string") {
    return rejected("character_unavailable");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", request.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.state !== "Admitted" || sessions[0].value.live_admission === undefined || sessions[0].value.live_admission.instance_id !== request.instance_id || sessions[0].value.live_admission.authority_generation !== request.authority_generation) {
    return rejected("gameplay_session_unavailable");
  }
  var records = nk.storageRead([{ collection: "characters", key: request.character_id, userId: sessions[0].value.account_id }]);
  if (records.length !== 1) {
    return rejected("character_unavailable");
  }
  var character = ensureCharacterEquipmentState(records[0].value);
  return accepted({ character_id: character.character_id, journey_state: character.journey_state || {}, equipment_inventory: character.equipment_inventory, equipped_item_ids: character.equipped_item_ids, equipment_refinement_levels: character.equipment_refinement_levels, character_state_version: records[0].version });
}

function validOperationRequest(request) {
  return typeof request.operation_id === "string" && /^[a-zA-Z0-9._:-]{8,128}$/.test(request.operation_id);
}

function readOperationReceipt(nk, operationId) {
  var records = nk.storageRead([serverKey("durable_operation_receipts", operationId)]);
  return records.length === 1 ? records[0].value : null;
}

function reportAuthorityState(nk, request) {
  var records = nk.storageRead([serverKey("map_instances", request.instance_id)]);
  if (records.length !== 1 || records[0].value.authority_generation !== request.authority_generation || ["Unavailable", "Draining", "Closed", "CommittedTransfer"].indexOf(request.lifecycle) === -1) {
    return rejected("authority_stale");
  }
  if (request.lifecycle === "CommittedTransfer" && (request.committed_destination === null || typeof request.committed_destination !== "object" || typeof request.committed_destination.map_id !== "string" || typeof request.committed_destination.primary_hub !== "string")) {
    return rejected("handoff_invalid");
  }
  var instance = records[0].value;
  instance.lifecycle = request.lifecycle;
  instance.committed_destination = request.committed_destination;
  try {
    nk.storageWrite([serverWrite("map_instances", request.instance_id, instance, records[0].version)]);
  } catch (error) {
    return rejected("authority_stale");
  }
  return accepted({});
}

function hasCurrentAuthorityLease(nk, request) {
  if (typeof request.instance_id !== "string" || typeof request.authority_generation !== "number" || typeof request.authority_lease !== "string") {
    return false;
  }
  var records = nk.storageRead([serverKey("map_instances", request.instance_id)]);
  return records.length === 1 && records[0].value.authority_generation === request.authority_generation && records[0].value.authority_lease_expires_at >= Date.now() && records[0].value.authority_lease_digest === nk.sha256Hash(request.authority_lease);
}

function redeemMapAdmission(nk, request) {
  if (typeof request.ticket !== "string" || typeof request.redemption_operation_id !== "string") {
    return rejected("ticket_invalid");
  }
  var ticketDigest = nk.sha256Hash(request.ticket);
  var tickets = nk.storageRead([serverKey("map_admission_tickets", ticketDigest)]);
  if (tickets.length !== 1 || tickets[0].value.expires_at < Date.now()) {
    return rejected("ticket_invalid");
  }
  var ticket = tickets[0].value;
  if (ticket.consumed_by !== null) {
    return ticket.consumed_by === request.redemption_operation_id ? accepted(ticket.redemption_result) : rejected("ticket_replayed");
  }
  if (ticket.instance_id !== request.instance_id || ticket.authority_generation !== request.authority_generation) {
    return rejected("authority_stale");
  }
  var instanceRecord = readMapInstanceRecord(nk, ticket.instance_id);
  var instance = instanceRecord === null ? null : instanceRecord.value;
  if (instance === null || instance.lifecycle !== "Available" || instance.authority_generation !== ticket.authority_generation || !sameCompatibility(instance.compatibility, ticket.compatibility)) {
    return rejected("authority_stale");
  }
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", ticket.character_id)]);
  if (sessions.length !== 1 || sessions[0].value.session_id !== ticket.session_id || ["Connecting", "Reattaching", "Recovering"].indexOf(sessions[0].value.state) === -1) {
    return rejected("gameplay_session_changed");
  }
  var session = sessions[0].value;
  var characterRecords = nk.storageRead([{ collection: "characters", key: ticket.character_id, userId: ticket.account_id }]);
  if (characterRecords.length !== 1 || !catalogAllowsCharacter(instance.class_catalog, characterRecords[0].value.character_class, characterRecords[0].value.build_path)) {
    return rejected("class_unavailable");
  }
  var character = ensureCharacterSkillState(instance.class_catalog, characterRecords[0].value);
  session.state = "Admitted";
  delete session.pending_ticket_digest;
  delete session.pending_ticket_expires_at;
  session.live_admission = mapAdmissionFromTicket(ticket);
  ticket.consumed_by = request.redemption_operation_id;
  ticket.redemption_result = admissionResult(session, ticket, character, characterRecords[0].version);
  if (ticket.reserves_capacity === true) {
    instance.reservation_count -= 1;
    instance.live_admission_count += 1;
  }
  try {
    nk.storageWrite([
      serverWrite("gameplay_sessions_by_character", session.character_id, session, sessions[0].version),
      serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version),
      serverWrite("map_admission_tickets", ticketDigest, ticket, tickets[0].version),
      userWrite("characters", character.character_id, ticket.account_id, character, characterRecords[0].version)
    ]);
  } catch (error) {
    return rejected("gameplay_session_changed");
  }
  return accepted(ticket.redemption_result);
}

function issueMapAdmissionTicket(nk, session, instance, compatibility, admissionKind) {
  var ticket = nk.uuidv4();
  var ticketRecord = {
    session_id: session.session_id,
    account_id: session.account_id,
    character_id: session.character_id,
    instance_id: instance.instance_id,
    map_id: instance.map_id,
    authority_generation: instance.authority_generation,
    compatibility: compatibility,
    reservation_id: nk.uuidv4(),
    reserves_capacity: admissionKind !== "reattachment",
    expires_at: Date.now() + MAP_ADMISSION_TICKET_TTL_MILLIS,
    admission_kind: admissionKind,
    primary_hub: instance.primary_hub,
    gameplay_endpoint: instance.gameplay_endpoint,
    content_package_id: instance.content_package_id,
    content_package_digest: instance.content_package_digest,
    consumed_by: null
  };
  var ticketDigest = nk.sha256Hash(ticket);
  session.pending_ticket_digest = ticketDigest;
  session.pending_ticket_expires_at = ticketRecord.expires_at;
  return { ticket: ticket, ticket_digest: ticketDigest, ticket_record: ticketRecord };
}

function releaseExpiredPendingSession(nk, accountId, characterId) {
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", characterId)]);
  if (sessions.length !== 1 || sessions[0].value.account_id !== accountId || sessions[0].value.pending_ticket_expires_at === undefined || sessions[0].value.pending_ticket_expires_at >= Date.now()) {
    return;
  }
  var session = sessions[0].value;
  var expiredTicketDigest = session.pending_ticket_digest;
  var tickets = nk.storageRead([serverKey("map_admission_tickets", expiredTicketDigest)]);
  var ticket = tickets.length === 1 ? tickets[0].value : null;
  var instanceRecord = ticket === null ? null : readMapInstanceRecord(nk, ticket.instance_id);
  var instance = instanceRecord === null ? null : instanceRecord.value;
  if (ticket !== null && ticket.reserves_capacity === true && instance !== null && instance.reservation_count > 0) {
    instance.reservation_count -= 1;
  }
  if (session.state === "Reattaching" || session.state === "Recovering") {
    session.state = "Admitted";
    delete session.pending_ticket_digest;
    delete session.pending_ticket_expires_at;
    try {
      var writes = [serverWrite("gameplay_sessions_by_character", characterId, session, sessions[0].version)];
      if (instance !== null) {
        writes.push(serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version));
      }
      nk.storageWrite(writes);
    } catch (error) {
      return;
    }
    return;
  }
  if (session.state !== "Connecting") {
    return;
  }
  session.state = "Expired";
  delete session.pending_ticket_digest;
  delete session.pending_ticket_expires_at;
  try {
    var expiryWrites = [serverWrite("gameplay_sessions_by_character", characterId, session, sessions[0].version)];
    if (instance !== null) {
      expiryWrites.push(serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version));
    }
    nk.storageWrite(expiryWrites);
  } catch (error) {
    return;
  }
}

function admissionOffer(session, ticket, ticketRecord) {
  var offer = {
    session_id: session.session_id,
    state: session.state,
    ticket: ticket,
    admission_kind: ticketRecord.admission_kind,
    instance_id: ticketRecord.instance_id,
    authority_generation: ticketRecord.authority_generation,
    reservation_id: ticketRecord.reservation_id
  };
  offer.gameplay_endpoint = ticketRecord.gameplay_endpoint;
  offer.content_package_id = ticketRecord.content_package_id;
  offer.content_package_digest = ticketRecord.content_package_digest;
  if (ticketRecord.admission_kind === "recovery") {
    offer.primary_hub = ticketRecord.primary_hub;
    offer.death_loss = false;
    offer.transfer_fee = false;
    offer.voluntary_instance_change_cooldown = false;
  }
  return offer;
}

function admissionResult(session, ticket, character, characterVersion) {
  var result = {
    session_id: session.session_id,
    state: session.state,
    admission_kind: ticket.admission_kind,
    character_id: ticket.character_id,
    instance_id: ticket.instance_id,
    authority_generation: ticket.authority_generation,
    character_class: character.character_class,
    build_path: character.build_path,
    learned_skill_ids: character.learned_skill_ids || [],
    available_skill_ids: characterAvailableSkills(character),
    skill_book_records: character.skill_book_records || [],
    mentor_offers: character.mentor_offers || [],
    reset_count: character.reset_count || 0,
    permanent_starting_attribute_points: character.permanent_starting_attribute_points || 0,
    equipment_inventory: character.equipment_inventory || [],
    equipped_item_ids: character.equipped_item_ids || {},
    equipment_refinement_levels: character.equipment_refinement_levels || {},
    journey_state: character.journey_state || {},
    character_state_version: characterVersion
  };
  if (ticket.admission_kind === "recovery") {
    result.primary_hub = ticket.primary_hub;
    result.death_loss = false;
    result.transfer_fee = false;
    result.voluntary_instance_change_cooldown = false;
  }
  return result;
}

function mapAdmissionFromTicket(ticket) {
  return {
    instance_id: ticket.instance_id,
    map_id: ticket.map_id,
    primary_hub: ticket.primary_hub,
    authority_generation: ticket.authority_generation,
    compatibility: ticket.compatibility,
    admission_kind: ticket.admission_kind
  };
}

function compatibleAvailableInstanceRecord(ctx, nk, compatibility, excludedInstanceId, requiredMapId, requiredPrimaryHub) {
  var directory = nk.storageRead([serverKey("map_instance_directory", "active")]);
  if (directory.length !== 1) {
    return null;
  }
  for (var index = 0; index < directory[0].value.instance_ids.length; index += 1) {
    var instanceId = directory[0].value.instance_ids[index];
    if (instanceId === excludedInstanceId) {
      continue;
    }
    var instanceRecord = readMapInstanceRecord(nk, instanceId);
    var instance = instanceRecord === null ? null : instanceRecord.value;
    var active = activeContentIdentity(ctx, nk);
    if (instance !== null && instance.lifecycle === "Available" && instance.authority_lease_expires_at >= Date.now() && active !== null && active.lifecycle === "Active" && instance.content_package_id === active.package_id && instance.content_package_digest === active.digest && (requiredMapId === undefined || requiredMapId === "" || instance.map_id === requiredMapId) && (requiredPrimaryHub === undefined || requiredPrimaryHub === "" || instance.primary_hub === requiredPrimaryHub) && instance.live_admission_count + instance.reservation_count < instance.hard_capacity && sameCompatibility(instance.compatibility, compatibility)) {
      return instanceRecord;
    }
  }
  return null;
}

function expiredSessionForAccount(nk, characterId, accountId) {
  var sessions = nk.storageRead([serverKey("gameplay_sessions_by_character", characterId)]);
  return sessions.length === 1 && sessions[0].value.account_id === accountId && sessions[0].value.state === "Expired";
}

function readMapInstance(nk, instanceId) {
  var record = readMapInstanceRecord(nk, instanceId);
  return record === null ? null : record.value;
}

function readMapInstanceRecord(nk, instanceId) {
  var records = nk.storageRead([serverKey("map_instances", instanceId)]);
  return records.length === 1 ? records[0] : null;
}

function ownsCharacter(ctx, nk, characterId) {
  if (typeof characterId !== "string") {
    return false;
  }
  return nk.storageRead([{ collection: "characters", key: characterId, userId: ctx.userId }]).length === 1;
}

function validCompatibility(value) {
  if (value === null || typeof value !== "object") {
    return false;
  }
  for (var index = 0; index < COMPATIBILITY_SURFACES.length; index += 1) {
    if (typeof value[COMPATIBILITY_SURFACES[index]] !== "string" || value[COMPATIBILITY_SURFACES[index]] === "") {
      return false;
    }
  }
  return true;
}

function sameCompatibility(left, right) {
  if (!validCompatibility(left) || !validCompatibility(right)) {
    return false;
  }
  for (var index = 0; index < COMPATIBILITY_SURFACES.length; index += 1) {
    var surface = COMPATIBILITY_SURFACES[index];
    if (left[surface] !== right[surface]) {
      return false;
    }
  }
  return true;
}

function canonicalValue(value) {
  if (Array.isArray(value)) return value.map(canonicalValue);
  if (value !== null && typeof value === "object") {
    var result = {};
    Object.keys(value).sort().forEach(function (key) { result[key] = canonicalValue(value[key]); });
    return result;
  }
  return value;
}

function sameEconomyConfig(packageId, digest, value) {
  var approved = ECONOMY_REGISTRY[String(packageId) + ":" + String(digest)];
  return approved !== undefined && value !== null && typeof value === "object" && JSON.stringify(canonicalValue(value)) === JSON.stringify(canonicalValue(approved));
}

function activeContentIdentity(ctx, nk) {
  var records = nk.storageRead([serverKey("content_activation", "current")]);
  if (records.length === 1) {
    return records[0].value;
  }
  if (typeof ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID !== "string" || ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID.length === 0 || typeof ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST !== "string" || !/^[a-f0-9]{64}$/.test(ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST)) {
    return null;
  }
  var initial = { lifecycle: "Active", package_id: ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID, digest: ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST, activated_at: Date.now(), maintenance_id: "bootstrap" };
  try {
    nk.storageWrite([serverWrite("content_activation", "current", initial, records.length === 1 ? records[0].version : "*")]);
    return initial;
  } catch (error) {
    return records.length === 1 ? records[0].value : null;
  }
}

function matchesActiveContentPackage(ctx, nk, request) {
  var active = activeContentIdentity(ctx, nk);
  return active !== null && active.lifecycle === "Active" && request.content_package_id === active.package_id && request.content_package_digest === active.digest && (active.compatibility === undefined || sameCompatibility(request.compatibility, active.compatibility));
}

function activeContentCatalog(ctx, nk) {
  var directory = nk.storageRead([serverKey("map_instance_directory", "active")]);
  if (directory.length !== 1) {
    return null;
  }
  for (var index = 0; index < directory[0].value.instance_ids.length; index += 1) {
    var instanceRecord = readMapInstanceRecord(nk, directory[0].value.instance_ids[index]);
    if (instanceRecord !== null && ["Available", "Draining", "Unavailable"].indexOf(instanceRecord.value.lifecycle) !== -1 && matchesActiveContentPackage(ctx, nk, instanceRecord.value) && validClassCatalog(instanceRecord.value.class_catalog)) {
      return instanceRecord.value.class_catalog;
    }
  }
  return null;
}

function validClassCatalog(catalog) {
  if (!Array.isArray(catalog) || catalog.length === 0) {
    return false;
  }
  for (var index = 0; index < catalog.length; index += 1) {
    var entry = catalog[index];
    if (entry === null || typeof entry !== "object" || typeof entry.class_id !== "string" || typeof entry.display_name !== "string" || !Array.isArray(entry.build_path_ids) || entry.build_path_ids.length < 2 || !Array.isArray(entry.build_paths) || entry.build_paths.length !== entry.build_path_ids.length || typeof entry.base_energy !== "number" || !Array.isArray(entry.active_skill_ids) || entry.active_skill_ids.length !== 5 || typeof entry.shop_active_skill_id !== "string" || !Array.isArray(entry.dropped_active_skill_ids) || entry.dropped_active_skill_ids.length !== 4 || (entry.skill_book_sources !== undefined && !validSkillBookSources(entry)) || entry.dropped_active_skill_ids.indexOf(entry.shop_active_skill_id) !== -1 || entry.active_skill_ids.indexOf(entry.shop_active_skill_id) === -1 || entry.dropped_active_skill_ids.some(function (skillId) { return entry.active_skill_ids.indexOf(skillId) === -1; }) || entry.skill_energy_requirements === null || typeof entry.skill_energy_requirements !== "object") {
      return false;
    }
    for (var buildIndex = 0; buildIndex < entry.build_path_ids.length; buildIndex += 1) {
      if (typeof entry.build_path_ids[buildIndex] !== "string") {
        return false;
      }
      if (entry.build_paths[buildIndex] === null || entry.build_paths[buildIndex].id !== entry.build_path_ids[buildIndex] || typeof entry.build_paths[buildIndex].allocated_energy !== "number") {
        return false;
      }
    }
  }
  return true;
}

function catalogEntry(catalog, className) {
  if (!validClassCatalog(catalog)) {
    return null;
  }
  for (var index = 0; index < catalog.length; index += 1) {
    if (catalog[index].display_name === className || catalog[index].class_id === className || catalog[index].class_id === "class." + String(className).toLowerCase()) {
      return catalog[index];
    }
  }
  return null;
}

function skillAccessProgress(entry) {
  var progress = {};
  if (entry !== null) {
    for (var index = 0; index < entry.dropped_active_skill_ids.length; index += 1) {
      progress[entry.dropped_active_skill_ids[index]] = 0;
    }
  }
  return progress;
}

function validSkillBookSources(entry) {
  if (!Array.isArray(entry.skill_book_sources) || entry.skill_book_sources.length !== entry.dropped_active_skill_ids.length) {
    return false;
  }
  var sourceIds = {};
  for (var index = 0; index < entry.skill_book_sources.length; index += 1) {
    var source = entry.skill_book_sources[index];
    if (source === null || typeof source !== "object" || typeof source.skill_id !== "string" || entry.dropped_active_skill_ids.indexOf(source.skill_id) === -1 || sourceIds[source.skill_id] === true || !Array.isArray(source.normal_drop_hotspot_ids) || source.normal_drop_hotspot_ids.length === 0 || !Array.isArray(source.boss_guarantee_hotspot_ids) || source.boss_guarantee_hotspot_ids.length === 0 || typeof source.normal_drop_every_attempts !== "number" || typeof source.mentor_offer_after_normal_attempts !== "number" || source.mentor_offer_after_normal_attempts >= source.normal_drop_every_attempts) {
      return false;
    }
    sourceIds[source.skill_id] = true;
  }
  return true;
}

function validResetConfig(config) {
  return config !== null && typeof config === "object" && typeof config.required_level === "number" && config.required_level === 400 && typeof config.interaction_map_id === "string" && typeof config.interaction_hub === "string" && typeof config.restart_map_id === "string" && typeof config.first_reset_unlock_map_id === "string" && config.first_reset_unlock_map_id.length > 0 && typeof config.permanent_starting_attribute_points === "number" && config.permanent_starting_attribute_points > 0;
}

function skillBookSource(entry, skillId) {
  if (entry === null || !Array.isArray(entry.skill_book_sources)) {
    return null;
  }
  for (var index = 0; index < entry.skill_book_sources.length; index += 1) {
    if (entry.skill_book_sources[index].skill_id === skillId) {
      return entry.skill_book_sources[index];
    }
  }
  return null;
}

function mentorOfferId(characterId, skillId) {
  return "mentor-offer:" + characterId + ":" + skillId;
}

function characterQualifyingEnergy(catalog, character) {
  var entry = catalogEntry(catalog, character.character_class);
  if (entry === null) {
    return 0;
  }
  for (var index = 0; index < entry.build_paths.length; index += 1) {
    if (entry.build_paths[index].id === character.build_path) {
      return Number(entry.base_energy) + Number(entry.build_paths[index].allocated_energy);
    }
  }
  return 0;
}

function characterAvailableSkills(character) {
  return character.available_skill_ids || character.learned_skill_ids || [];
}

function ensureCharacterSkillState(catalog, character) {
  var entry = catalogEntry(catalog, character.character_class);
  if (entry === null) {
    return character;
  }
  if (!Array.isArray(character.learned_skill_ids)) {
    character.learned_skill_ids = [entry.shop_active_skill_id];
  }
  if (character.learned_skill_ids.indexOf(entry.shop_active_skill_id) === -1) {
    character.learned_skill_ids.unshift(entry.shop_active_skill_id);
  }
  if (character.skill_access_progress === null || typeof character.skill_access_progress !== "object") {
    character.skill_access_progress = skillAccessProgress(entry);
  }
  if (!Array.isArray(character.skill_book_ids)) {
    character.skill_book_ids = [];
  }
  if (!Array.isArray(character.skill_book_records)) {
    character.skill_book_records = character.skill_book_ids.map(function (bookId) { return { book_id: bookId, skill_id: "", awarded_at: 0 }; });
  }
  if (!Array.isArray(character.mentor_offers)) {
    character.mentor_offers = [];
  }
  var qualifyingEnergy = characterQualifyingEnergy(catalog, character);
  character.available_skill_ids = character.learned_skill_ids.filter(function (skillId) {
    return Number(entry.skill_energy_requirements[skillId]) <= qualifyingEnergy;
  });
  return character;
}

function ensureCharacterEquipmentState(character) {
  if (!Array.isArray(character.equipment_inventory)) {
    character.equipment_inventory = [];
  }
  if (character.equipped_item_ids === null || typeof character.equipped_item_ids !== "object" || Array.isArray(character.equipped_item_ids)) {
    character.equipped_item_ids = {};
  }
  if (character.equipment_refinement_levels === null || typeof character.equipment_refinement_levels !== "object" || Array.isArray(character.equipment_refinement_levels)) {
    character.equipment_refinement_levels = {};
  }
  return character;
}

function equipmentCatalogEntry(catalog, itemId) {
  if (!Array.isArray(catalog)) {
    return null;
  }
  for (var index = 0; index < catalog.length; index += 1) {
    var item = catalog[index];
    if (item !== null && typeof item === "object" && item.id === itemId && typeof item.class_id === "string" && typeof item.slot === "string" && typeof item.damage_bonus === "number") {
      return item;
    }
  }
  return null;
}

function catalogAllowsCharacter(catalog, className, buildPath) {
  if (!validClassCatalog(catalog) || typeof className !== "string" || typeof buildPath !== "string") {
    return false;
  }
  for (var index = 0; index < catalog.length; index += 1) {
    if (catalog[index].display_name === className && catalog[index].build_path_ids.indexOf(buildPath) !== -1) {
      return true;
    }
  }
  return false;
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
  var write = { collection: collection, key: key, userId: userId, value: value, permissionRead: 1, permissionWrite: 0 };
  if (arguments.length >= 5 && arguments[4] !== undefined) {
    write.version = arguments[4];
  }
  return write;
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
