import { createServer } from "node:http";
import { durableRedemptionOperationId } from "./map_admission_operation.mjs";

const nakamaUrl = process.env.NAKAMA_URL || "http://127.0.0.1:7350";
const runtimeHttpKey = required("NAKAMA_RUNTIME_HTTP_KEY", "fantasy-mmorpg-local-http-key");
const mapAuthorityKey = required("FANTASY_MAP_AUTHORITY_KEY", "fantasy-mmorpg-local-map-authority-key");
const listenPort = Number(process.env.MAP_HOST_PORT || 7450);
const hostEndpoint = process.env.MAP_HOST_ENDPOINT || `http://127.0.0.1:${listenPort}`;
const instance = {
  instance_id: process.env.MAP_INSTANCE_ID || "aurevia-local-1",
  map_id: "aurevia",
  primary_hub: "aurevia.primary_hub",
  host_endpoint: hostEndpoint,
  authority_generation: 1,
  hard_capacity: 20,
  compatibility: JSON.parse(process.env.MAP_COMPATIBILITY || '{"protocol":"gameplay.protocol.v1","interface":"combat.interface.v1","schema":"content.schema.v1","simulation":"phase_0.combat.v1","server_content":"server_content.v1","display":"phase_0.display.v1"}')
};

let authorityLease;

async function authority(command) {
  const response = await fetch(`${nakamaUrl}/v2/rpc/map_authority?unwrap`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${Buffer.from(`${runtimeHttpKey}:`).toString("base64")}`,
      "content-type": "application/json"
    },
    body: JSON.stringify({ ...command, map_authority_key: mapAuthorityKey, authority_lease: authorityLease })
  });
  return response.json();
}

async function register() {
  const registered = await authority({ action: "register_instance", ...instance });
  if (!registered.accepted) {
    throw new Error(`Map Instance registration rejected: ${registered.reason}`);
  }
  authorityLease = registered.authority_lease;
}

async function redeem(ticket) {
  return authority({
    action: "redeem_admission",
    ticket,
    redemption_operation_id: durableRedemptionOperationId(ticket),
    instance_id: instance.instance_id,
    authority_generation: instance.authority_generation
  });
}

function required(name, fallback) {
  const value = process.env[name] || fallback;
  if (value.length === 0) {
    throw new Error(`${name} is required`);
  }
  return value;
}

const server = createServer(async (request, response) => {
  if (request.method !== "POST" || request.url !== "/redeem") {
    response.writeHead(404).end();
    return;
  }
  const chunks = [];
  for await (const chunk of request) chunks.push(chunk);
  let body;
  try {
    body = JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    response.writeHead(400).end();
    return;
  }
  const result = await redeem(body.ticket);
  response.writeHead(result.accepted ? 200 : 409, { "content-type": "application/json" }).end(JSON.stringify(result));
});

await new Promise((resolve, reject) => {
  server.once("error", reject);
  server.listen(listenPort, () => {
    server.off("error", reject);
    resolve();
  });
});
try {
  await register();
} catch (error) {
  server.close();
  throw error;
}
setInterval(async () => {
  const renewed = await authority({ action: "renew_authority_lease", instance_id: instance.instance_id, authority_generation: instance.authority_generation });
  if (!renewed.accepted) {
    throw new Error(`Map Instance authority lease lost: ${renewed.reason}`);
  }
}, 45_000).unref();
console.log(`Local Map Host listening at ${hostEndpoint}`);
