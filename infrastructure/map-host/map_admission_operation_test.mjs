import assert from "node:assert/strict";
import test from "node:test";
import { durableRedemptionOperationId } from "./map_admission_operation.mjs";

test("a Map Host derives the same redemption operation after restart for one opaque ticket", () => {
  const ticket = "admission-ticket-from-nakama";

  assert.equal(durableRedemptionOperationId(ticket), durableRedemptionOperationId(ticket));
  assert.notEqual(durableRedemptionOperationId(ticket), durableRedemptionOperationId("another-ticket"));
});
