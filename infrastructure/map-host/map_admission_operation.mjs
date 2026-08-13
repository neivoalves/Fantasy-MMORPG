import { createHash } from "node:crypto";

export function durableRedemptionOperationId(ticket) {
  return createHash("sha256").update(`map-admission-redemption:${ticket}`).digest("hex");
}
