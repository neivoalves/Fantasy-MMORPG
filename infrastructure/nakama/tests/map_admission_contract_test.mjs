import assert from "node:assert/strict";
import test from "node:test";
import { InMemoryMapAdmissionAdapter } from "../admission/in_memory_map_admission_adapter.mjs";

const compatibility = {
  protocol: "phase_0.protocol.v1",
  interface: "phase_0.interface.v1",
  schema: "phase_0.schema.v1",
  simulation: "phase_0.combat.v1",
  server_content: "phase_0.server.v1",
  display: "phase_0.display.v1"
};

function admittedAdapter() {
  const adapter = new InMemoryMapAdmissionAdapter({ ticketLifetimeMilliseconds: 30_000 });
  adapter.execute({
    type: "register_instance",
    instance_id: "aurevia-1",
    map_id: "aurevia",
    authority_generation: 7,
    compatibility,
    primary_hub: "aurevia.primary_hub"
  });
  return adapter;
}

test("a selected character receives one bound Map Admission Ticket that its assigned authority consumes once", () => {
  const adapter = admittedAdapter();
  const requested = adapter.execute({
    type: "request_admission",
    account_id: "account-1",
    character_id: "character-1",
    compatibility
  });

  assert.deepEqual(requested, {
    accepted: true,
    session_id: "session-1",
    state: "Connecting",
    ticket: requested.ticket,
    instance_id: "aurevia-1",
    authority_generation: 7,
    reservation_id: requested.reservation_id
  });
  assert.equal(typeof requested.ticket, "string");
  assert.notEqual(requested.ticket, "character-1");

  const admitted = adapter.execute({
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "redeem-1",
    instance_id: "aurevia-1",
    authority_generation: 7
  });
  assert.deepEqual(admitted, {
    accepted: true,
    session_id: "session-1",
    state: "Admitted",
    admission_kind: "ordinary",
    character_id: "character-1",
    instance_id: "aurevia-1",
    authority_generation: 7
  });

  assert.deepEqual(adapter.execute({
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "replay-elsewhere",
    instance_id: "aurevia-1",
    authority_generation: 7
  }), { accepted: false, reason: "ticket_replayed" });
});

test("the same redemption operation is idempotent but a second operation cannot replay a Map Admission Ticket", () => {
  const adapter = admittedAdapter();
  const requested = adapter.execute({ type: "request_admission", account_id: "account-2", character_id: "character-2", compatibility });
  const command = {
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "redeem-2",
    instance_id: "aurevia-1",
    authority_generation: 7
  };

  const first = adapter.execute(command);
  assert.deepEqual(adapter.execute(command), first);
  assert.deepEqual(adapter.execute({ ...command, redemption_operation_id: "replay-2" }), {
    accepted: false,
    reason: "ticket_replayed"
  });
});

test("a superseded Map Instance authority generation fences an unredeemed ticket", () => {
  const adapter = admittedAdapter();
  const requested = adapter.execute({ type: "request_admission", account_id: "account-3", character_id: "character-3", compatibility });
  adapter.execute({ type: "report_authority_state", instance_id: "aurevia-1", authority_generation: 7, lifecycle: "Unavailable" });

  assert.deepEqual(adapter.execute({
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "redeem-stale",
    instance_id: "aurevia-1",
    authority_generation: 7
  }), { accepted: false, reason: "authority_stale" });
});

test("a healthy authority provides Reattachment without creating another Map Admission", () => {
  const adapter = admittedAdapter();
  const requested = adapter.execute({ type: "request_admission", account_id: "account-4", character_id: "character-4", compatibility });
  adapter.execute({
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "redeem-4",
    instance_id: "aurevia-1",
    authority_generation: 7
  });

  const reattachment = adapter.execute({
    type: "request_reattachment_or_recovery",
    account_id: "account-4",
    character_id: "character-4",
    compatibility
  });
  assert.deepEqual(reattachment, {
    accepted: true,
    session_id: "session-1",
    state: "Reattaching",
    ticket: reattachment.ticket,
    admission_kind: "reattachment",
    instance_id: "aurevia-1",
    authority_generation: 7
  });

  assert.deepEqual(adapter.execute({
    type: "redeem_admission",
    ticket: reattachment.ticket,
    redemption_operation_id: "reattach-4",
    instance_id: "aurevia-1",
    authority_generation: 7
  }), {
    accepted: true,
    session_id: "session-1",
    state: "Admitted",
    admission_kind: "reattachment",
    character_id: "character-4",
    instance_id: "aurevia-1",
    authority_generation: 7
  });
});

test("an unavailable authority produces Recovery Admission at a compatible Primary Hub without penalties", () => {
  const adapter = admittedAdapter();
  adapter.execute({
    type: "register_instance",
    instance_id: "aurevia-2",
    map_id: "aurevia",
    authority_generation: 3,
    compatibility,
    primary_hub: "aurevia.primary_hub"
  });
  const requested = adapter.execute({ type: "request_admission", account_id: "account-5", character_id: "character-5", compatibility });
  adapter.execute({
    type: "redeem_admission",
    ticket: requested.ticket,
    redemption_operation_id: "redeem-5",
    instance_id: "aurevia-1",
    authority_generation: 7
  });
  adapter.execute({ type: "report_authority_state", instance_id: "aurevia-1", authority_generation: 7, lifecycle: "Unavailable" });

  const recovery = adapter.execute({
    type: "request_reattachment_or_recovery",
    account_id: "account-5",
    character_id: "character-5",
    compatibility
  });
  assert.deepEqual(recovery, {
    accepted: true,
    session_id: "session-1",
    state: "Recovering",
    ticket: recovery.ticket,
    admission_kind: "recovery",
    instance_id: "aurevia-2",
    authority_generation: 3,
    primary_hub: "aurevia.primary_hub",
    death_loss: false,
    transfer_fee: false,
    voluntary_instance_change_cooldown: false
  });

  assert.deepEqual(adapter.execute({
    type: "redeem_admission",
    ticket: recovery.ticket,
    redemption_operation_id: "recover-5",
    instance_id: "aurevia-2",
    authority_generation: 3
  }), {
    accepted: true,
    session_id: "session-1",
    state: "Admitted",
    admission_kind: "recovery",
    character_id: "character-5",
    instance_id: "aurevia-2",
    authority_generation: 3,
    primary_hub: "aurevia.primary_hub",
    death_loss: false,
    transfer_fee: false,
    voluntary_instance_change_cooldown: false
  });
});

test("an expired authority lease produces Recovery Admission instead of a fenced Reattachment", () => {
  let now = 1_000;
  const adapter = new InMemoryMapAdmissionAdapter({ ticketLifetimeMilliseconds: 30_000, now: () => now });
  adapter.execute({ type: "register_instance", instance_id: "expired-authority", map_id: "aurevia", authority_generation: 1, authority_lease_expires_at: 1_010, compatibility, primary_hub: "aurevia.primary_hub" });
  adapter.execute({ type: "register_instance", instance_id: "recovery-authority", map_id: "aurevia", authority_generation: 2, compatibility, primary_hub: "aurevia.primary_hub" });
  const ordinary = adapter.execute({ type: "request_admission", account_id: "account-expired", character_id: "character-expired", compatibility });
  adapter.execute({ type: "redeem_admission", ticket: ordinary.ticket, redemption_operation_id: "ordinary-expired", instance_id: "expired-authority", authority_generation: 1 });
  now = 1_011;

  const recovery = adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-expired", character_id: "character-expired", compatibility });
  assert.equal(recovery.accepted, true);
  assert.equal(recovery.admission_kind, "recovery");
  assert.equal(recovery.instance_id, "recovery-authority");
});

test("Recovery Admission never changes the failed character's Map", () => {
  const adapter = admittedAdapter();
  adapter.execute({ type: "register_instance", instance_id: "tenebris-1", map_id: "tenebris", authority_generation: 1, compatibility, primary_hub: "tenebris.primary_hub" });
  const ordinary = adapter.execute({ type: "request_admission", account_id: "account-map", character_id: "character-map", compatibility });
  adapter.execute({ type: "redeem_admission", ticket: ordinary.ticket, redemption_operation_id: "ordinary-map", instance_id: "aurevia-1", authority_generation: 7 });
  adapter.execute({ type: "report_authority_state", instance_id: "aurevia-1", authority_generation: 7, lifecycle: "Unavailable" });

  assert.deepEqual(adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-map", character_id: "character-map", compatibility }), {
    accepted: false,
    reason: "recovery_unavailable"
  });
});

test("Recovery Admission returns at the failed admission's Primary Hub", () => {
  const adapter = admittedAdapter();
  adapter.execute({ type: "register_instance", instance_id: "aurevia-secondary", map_id: "aurevia", authority_generation: 2, compatibility, primary_hub: "aurevia.secondary_hub" });
  adapter.execute({ type: "register_instance", instance_id: "aurevia-primary", map_id: "aurevia", authority_generation: 3, compatibility, primary_hub: "aurevia.primary_hub" });
  const ordinary = adapter.execute({ type: "request_admission", account_id: "account-hub", character_id: "character-hub", compatibility });
  adapter.execute({ type: "redeem_admission", ticket: ordinary.ticket, redemption_operation_id: "ordinary-hub", instance_id: "aurevia-1", authority_generation: 7 });
  adapter.execute({ type: "report_authority_state", instance_id: "aurevia-1", authority_generation: 7, lifecycle: "Unavailable" });

  const recovery = adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-hub", character_id: "character-hub", compatibility });
  assert.equal(recovery.accepted, true);
  assert.equal(recovery.instance_id, "aurevia-primary");
  assert.equal(recovery.primary_hub, "aurevia.primary_hub");
});

test("a committed-transfer authority failure recovers at the committed destination Map Primary Hub", () => {
  const adapter = admittedAdapter();
  adapter.execute({ type: "register_instance", instance_id: "tenebris-destination", map_id: "tenebris", authority_generation: 2, compatibility, primary_hub: "tenebris.primary_hub" });
  const ordinary = adapter.execute({ type: "request_admission", account_id: "account-transfer", character_id: "character-transfer", compatibility });
  adapter.execute({ type: "redeem_admission", ticket: ordinary.ticket, redemption_operation_id: "ordinary-transfer", instance_id: "aurevia-1", authority_generation: 7 });
  adapter.execute({
    type: "report_authority_state",
    instance_id: "aurevia-1",
    authority_generation: 7,
    lifecycle: "CommittedTransfer",
    committed_destination: { map_id: "tenebris", primary_hub: "tenebris.primary_hub" }
  });

  const recovery = adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-transfer", character_id: "character-transfer", compatibility });
  assert.equal(recovery.accepted, true);
  assert.equal(recovery.admission_kind, "recovery");
  assert.equal(recovery.instance_id, "tenebris-destination");
  assert.equal(recovery.primary_hub, "tenebris.primary_hub");
});

test("a reservation consumes the Map Instance hard capacity until redemption", () => {
  const adapter = new InMemoryMapAdmissionAdapter({ ticketLifetimeMilliseconds: 30_000 });
  adapter.execute({ type: "register_instance", instance_id: "capacity-1", map_id: "aurevia", authority_generation: 1, hard_capacity: 1, compatibility, primary_hub: "aurevia.primary_hub" });
  const first = adapter.execute({ type: "request_admission", account_id: "account-capacity-1", character_id: "character-capacity-1", compatibility });
  assert.equal(first.accepted, true);
  assert.deepEqual(adapter.execute({ type: "request_admission", account_id: "account-capacity-2", character_id: "character-capacity-2", compatibility }), {
    accepted: false,
    reason: "map_unavailable"
  });
});

test("an expired unredeemed Map Admission Ticket releases its pending Gameplay Session", () => {
  let now = 1_000;
  const adapter = new InMemoryMapAdmissionAdapter({ ticketLifetimeMilliseconds: 10, now: () => now });
  adapter.execute({
    type: "register_instance",
    instance_id: "aurevia-expiry",
    map_id: "aurevia",
    authority_generation: 1,
    hard_capacity: 1,
    compatibility,
    primary_hub: "aurevia.primary_hub"
  });
  adapter.execute({ type: "request_admission", account_id: "account-6", character_id: "character-6", compatibility });
  now = 1_011;

  assert.equal(adapter.execute({
    type: "request_admission",
    account_id: "account-6",
    character_id: "character-6",
    compatibility
  }).accepted, true);
});

test("an expired Reattachment Ticket restores the active Gameplay Session for another safe reconnect", () => {
  let now = 1_000;
  const adapter = new InMemoryMapAdmissionAdapter({ ticketLifetimeMilliseconds: 10, now: () => now });
  adapter.execute({ type: "register_instance", instance_id: "aurevia-reconnect", map_id: "aurevia", authority_generation: 1, compatibility, primary_hub: "aurevia.primary_hub" });
  const ordinary = adapter.execute({ type: "request_admission", account_id: "account-7", character_id: "character-7", compatibility });
  adapter.execute({ type: "redeem_admission", ticket: ordinary.ticket, redemption_operation_id: "ordinary-7", instance_id: "aurevia-reconnect", authority_generation: 1 });
  adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-7", character_id: "character-7", compatibility });
  now = 1_011;

  const retry = adapter.execute({ type: "request_reattachment_or_recovery", account_id: "account-7", character_id: "character-7", compatibility });
  assert.equal(retry.accepted, true);
  assert.equal(retry.admission_kind, "reattachment");
});
