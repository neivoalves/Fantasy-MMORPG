var ADULT_AGE = 18;
var VERIFICATION_TTL_MILLIS = 20 * 60 * 1000;
var RESERVED_CHARACTER_NAMES = ["admin", "gm", "moderator", "support"];
var PROHIBITED_CHARACTER_NAME_TERMS = ["hateword"];
var MAP_ADMISSION_TICKET_TTL_MILLIS = 60 * 1000;
var MAP_AUTHORITY_LEASE_TTL_MILLIS = 60 * 1000;
var COMPATIBILITY_SURFACES = ["protocol", "interface", "schema", "simulation", "server_content", "display"];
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
  if (!validCompatibility(request.compatibility) || !matchesActiveContentPackage(ctx, request)) {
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
  if (request.action !== "register_instance" && !hasCurrentAuthorityLease(nk, request)) {
    return rejected("authority_stale");
  }
  switch (request.action) {
    case "register_instance":
      return registerMapInstance(ctx, nk, request);
    case "redeem_admission":
      return redeemMapAdmission(nk, request);
    case "report_authority_state":
      return reportAuthorityState(nk, request);
    case "renew_authority_lease":
      return renewAuthorityLease(nk, request);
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
    build_path: request.build_path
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
  if (typeof request.instance_id !== "string" || typeof request.map_id !== "string" || typeof request.primary_hub !== "string" || typeof request.gameplay_endpoint !== "string" || typeof request.content_package_id !== "string" || typeof request.content_package_digest !== "string" || !/^[a-f0-9]{64}$/.test(request.content_package_digest) || typeof request.authority_generation !== "number" || request.authority_generation < 1 || !validCompatibility(request.compatibility) || !validClassCatalog(request.class_catalog) || !matchesActiveContentPackage(ctx, request)) {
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
  session.state = "Admitted";
  delete session.pending_ticket_digest;
  delete session.pending_ticket_expires_at;
  session.live_admission = mapAdmissionFromTicket(ticket);
  ticket.consumed_by = request.redemption_operation_id;
  ticket.redemption_result = admissionResult(session, ticket, characterRecords[0].value.character_class, characterRecords[0].value.build_path);
  if (ticket.reserves_capacity === true) {
    instance.reservation_count -= 1;
    instance.live_admission_count += 1;
  }
  try {
    nk.storageWrite([
      serverWrite("gameplay_sessions_by_character", session.character_id, session, sessions[0].version),
      serverWrite("map_instances", instance.instance_id, instance, instanceRecord.version),
      serverWrite("map_admission_tickets", ticketDigest, ticket, tickets[0].version)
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

function admissionResult(session, ticket, characterClass, buildPath) {
  var result = {
    session_id: session.session_id,
    state: session.state,
    admission_kind: ticket.admission_kind,
    character_id: ticket.character_id,
    instance_id: ticket.instance_id,
    authority_generation: ticket.authority_generation,
    character_class: characterClass,
    build_path: buildPath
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
    if (instance !== null && instance.lifecycle === "Available" && instance.authority_lease_expires_at >= Date.now() && instance.content_package_id === ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID && instance.content_package_digest === ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST && (requiredMapId === undefined || requiredMapId === "" || instance.map_id === requiredMapId) && (requiredPrimaryHub === undefined || requiredPrimaryHub === "" || instance.primary_hub === requiredPrimaryHub) && instance.live_admission_count + instance.reservation_count < instance.hard_capacity && sameCompatibility(instance.compatibility, compatibility)) {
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

function matchesActiveContentPackage(ctx, request) {
  return typeof ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID === "string" && ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID.length > 0 && typeof ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST === "string" && /^[a-f0-9]{64}$/.test(ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST) && request.content_package_id === ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_ID && request.content_package_digest === ctx.env.FANTASY_ACTIVE_CONTENT_PACKAGE_DIGEST;
}

function activeContentCatalog(ctx, nk) {
  var directory = nk.storageRead([serverKey("map_instance_directory", "active")]);
  if (directory.length !== 1) {
    return null;
  }
  for (var index = 0; index < directory[0].value.instance_ids.length; index += 1) {
    var instanceRecord = readMapInstanceRecord(nk, directory[0].value.instance_ids[index]);
    if (instanceRecord !== null && instanceRecord.value.lifecycle === "Available" && matchesActiveContentPackage(ctx, instanceRecord.value) && validClassCatalog(instanceRecord.value.class_catalog)) {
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
    if (entry === null || typeof entry !== "object" || typeof entry.class_id !== "string" || typeof entry.display_name !== "string" || !Array.isArray(entry.build_path_ids) || entry.build_path_ids.length < 2) {
      return false;
    }
    for (var buildIndex = 0; buildIndex < entry.build_path_ids.length; buildIndex += 1) {
      if (typeof entry.build_path_ids[buildIndex] !== "string") {
        return false;
      }
    }
  }
  return true;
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
