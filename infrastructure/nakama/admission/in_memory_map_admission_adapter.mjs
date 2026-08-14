import { randomUUID } from "node:crypto";

export class InMemoryMapAdmissionAdapter {
  constructor({ ticketLifetimeMilliseconds, now = () => Date.now(), issueSecret = randomUUID }) {
    this.ticketLifetimeMilliseconds = ticketLifetimeMilliseconds;
    this.now = now;
    this.issueSecret = issueSecret;
    this.instances = new Map();
    this.sessionsByCharacter = new Map();
    this.sessionsByAccount = new Map();
    this.tickets = new Map();
    this.nextSession = 1;
  }

  execute(command) {
    switch (command.type) {
      case "register_instance":
        return this.#registerInstance(command);
      case "request_admission":
        return this.#requestAdmission(command);
      case "redeem_admission":
        return this.#redeemAdmission(command);
      case "request_reattachment_or_recovery":
        return this.#requestReattachment(command);
      case "report_authority_state":
        return this.#reportAuthorityState(command);
      default:
        return { accepted: false, reason: "command_unavailable" };
    }
  }

  #registerInstance(command) {
    if (this.instances.has(command.instance_id)) {
      return { accepted: false, reason: "instance_identity_reused" };
    }
    this.instances.set(command.instance_id, {
      hard_capacity: 20,
      reservation_count: 0,
      live_admission_count: 0,
      authority_lease_expires_at: Number.MAX_SAFE_INTEGER,
      ...command
    });
    return { accepted: true };
  }

  #requestAdmission(command) {
    this.#releaseExpiredPendingSession(command.character_id);
    if (this.sessionsByAccount.has(command.account_id) || this.sessionsByCharacter.has(command.character_id)) {
      return { accepted: false, reason: "gameplay_session_active" };
    }
    const instance = this.#compatibleInstance(command.compatibility, "");
    if (instance === undefined) {
      return { accepted: false, reason: "map_unavailable" };
    }
    const session = {
      session_id: `session-${this.nextSession++}`,
      account_id: command.account_id,
      character_id: command.character_id,
      state: "Connecting"
    };
    this.sessionsByAccount.set(command.account_id, session);
    this.sessionsByCharacter.set(command.character_id, session);
    const ticket = this.#issueTicket(session, instance, command.compatibility, "ordinary");
    return {
      accepted: true,
      session_id: session.session_id,
      state: session.state,
      ticket: ticket.ticket,
      instance_id: instance.instance_id,
      authority_generation: instance.authority_generation,
      reservation_id: ticket.reservation_id
    };
  }

  #requestReattachment(command) {
    this.#releaseExpiredPendingSession(command.character_id);
    const session = this.sessionsByCharacter.get(command.character_id);
    if (session === undefined || session.account_id !== command.account_id || session.state !== "Admitted") {
      return { accepted: false, reason: "gameplay_session_unavailable" };
    }
    const instance = this.instances.get(session.admission.instance_id);
    if (instance !== undefined && instance.lifecycle === "CommittedTransfer") {
      return this.#requestRecovery(session, command.compatibility, instance.committed_destination.map_id, instance.committed_destination.primary_hub);
    }
    if (instance === undefined || instance.lifecycle === "Unavailable" || instance.lifecycle === "Draining" || instance.authority_lease_expires_at < this.now() || instance.authority_generation !== session.admission.authority_generation || JSON.stringify(instance.compatibility) !== JSON.stringify(command.compatibility)) {
      return this.#requestRecovery(session, command.compatibility);
    }
    session.state = "Reattaching";
    const ticket = this.#issueTicket(session, instance, command.compatibility, "reattachment");
    return {
      accepted: true,
      session_id: session.session_id,
      state: session.state,
      ticket: ticket.ticket,
      admission_kind: ticket.admission_kind,
      instance_id: ticket.instance_id,
      authority_generation: ticket.authority_generation
    };
  }

  #reportAuthorityState(command) {
    const instance = this.instances.get(command.instance_id);
    if (instance === undefined || instance.authority_generation !== command.authority_generation) {
      return { accepted: false, reason: "authority_stale" };
    }
    instance.lifecycle = command.lifecycle;
    instance.committed_destination = command.committed_destination;
    return { accepted: true };
  }

  #requestRecovery(session, compatibility, recoveryMapId = session.admission.map_id, recoveryPrimaryHub = session.admission.primary_hub) {
    const instance = this.#compatibleInstance(compatibility, recoveryMapId, recoveryPrimaryHub);
    if (instance === undefined) {
      return { accepted: false, reason: "recovery_unavailable" };
    }
    session.state = "Recovering";
    const ticket = this.#issueTicket(session, instance, compatibility, "recovery");
    ticket.primary_hub = instance.primary_hub;
    ticket.death_loss = false;
    ticket.transfer_fee = false;
    ticket.voluntary_instance_change_cooldown = false;
    return {
      accepted: true,
      session_id: session.session_id,
      state: session.state,
      ticket: ticket.ticket,
      admission_kind: ticket.admission_kind,
      instance_id: ticket.instance_id,
      authority_generation: ticket.authority_generation,
      primary_hub: ticket.primary_hub,
      death_loss: false,
      transfer_fee: false,
      voluntary_instance_change_cooldown: false
    };
  }

  #redeemAdmission(command) {
    const ticket = this.tickets.get(command.ticket);
    if (ticket === undefined || ticket.expires_at < this.now()) {
      return { accepted: false, reason: "ticket_invalid" };
    }
    if (ticket.consumed_by !== null) {
      if (ticket.consumed_by === command.redemption_operation_id) {
        return structuredClone(ticket.redemption_result);
      }
      return { accepted: false, reason: "ticket_replayed" };
    }
    if (ticket.instance_id !== command.instance_id || ticket.authority_generation !== command.authority_generation) {
      return { accepted: false, reason: "authority_stale" };
    }
    const instance = this.instances.get(ticket.instance_id);
    if (instance === undefined || instance.lifecycle === "Unavailable" || instance.lifecycle === "Draining" || instance.authority_lease_expires_at < this.now() || instance.authority_generation !== ticket.authority_generation || JSON.stringify(instance.compatibility) !== JSON.stringify(ticket.compatibility)) {
      return { accepted: false, reason: "authority_stale" };
    }
    ticket.consumed_by = command.redemption_operation_id;
    if (ticket.reserves_capacity) {
      instance.reservation_count -= 1;
      instance.live_admission_count += 1;
    }
    const session = this.sessionsByCharacter.get(ticket.character_id);
    session.state = "Admitted";
    session.admission = { ...ticket };
    delete session.pending_ticket;
    delete session.pending_ticket_expires_at;
    ticket.redemption_result = {
      accepted: true,
      session_id: session.session_id,
      state: session.state,
      admission_kind: ticket.admission_kind,
      character_id: ticket.character_id,
      instance_id: ticket.instance_id,
      authority_generation: ticket.authority_generation
    };
    if (ticket.admission_kind === "recovery") {
      ticket.redemption_result.primary_hub = ticket.primary_hub;
      ticket.redemption_result.death_loss = false;
      ticket.redemption_result.transfer_fee = false;
      ticket.redemption_result.voluntary_instance_change_cooldown = false;
    }
    return structuredClone(ticket.redemption_result);
  }

  #compatibleInstance(compatibility, mapId, primaryHub = "") {
    for (const instance of this.instances.values()) {
      if ((instance.lifecycle === undefined || instance.lifecycle === "Available") && instance.authority_lease_expires_at >= this.now() && (mapId === "" || instance.map_id === mapId) && (primaryHub === "" || instance.primary_hub === primaryHub)) {
        if (JSON.stringify(instance.compatibility) === JSON.stringify(compatibility) && instance.reservation_count + instance.live_admission_count < instance.hard_capacity) {
          return instance;
        }
      }
    }
    return undefined;
  }

  #issueTicket(session, instance, compatibility, admissionKind) {
    const ticket = this.issueSecret();
    const reservesCapacity = admissionKind !== "reattachment";
    if (reservesCapacity) {
      instance.reservation_count += 1;
    }
    const issued = {
      ticket,
      session_id: session.session_id,
      character_id: session.character_id,
      instance_id: instance.instance_id,
      map_id: instance.map_id,
      primary_hub: instance.primary_hub,
      authority_generation: instance.authority_generation,
      compatibility: structuredClone(compatibility),
      reservation_id: this.issueSecret(),
      reserves_capacity: reservesCapacity,
      expires_at: this.now() + this.ticketLifetimeMilliseconds,
      admission_kind: admissionKind,
      consumed_by: null
    };
    this.tickets.set(ticket, issued);
    session.pending_ticket = ticket;
    session.pending_ticket_expires_at = issued.expires_at;
    return issued;
  }

  #releaseExpiredPendingSession(characterId) {
    const session = this.sessionsByCharacter.get(characterId);
    if (session === undefined || session.pending_ticket_expires_at === undefined || session.pending_ticket_expires_at >= this.now()) {
      return;
    }
    const ticket = this.tickets.get(session.pending_ticket);
    if (ticket?.reserves_capacity) {
      this.instances.get(ticket.instance_id).reservation_count -= 1;
    }
    if (session.state === "Connecting") {
      this.sessionsByCharacter.delete(session.character_id);
      this.sessionsByAccount.delete(session.account_id);
      this.tickets.delete(session.pending_ticket);
      return;
    }
    if (session.state === "Reattaching" || session.state === "Recovering") {
      session.state = "Admitted";
      this.tickets.delete(session.pending_ticket);
      delete session.pending_ticket;
      delete session.pending_ticket_expires_at;
    }
  }
}
