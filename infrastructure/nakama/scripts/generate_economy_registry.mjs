#!/usr/bin/env node

// Generates the Nakama economy registry fragment from the authoritative JSON package.
// Usage: node generate_economy_registry.mjs <package.json> <canonical-package-digest>

import fs from "node:fs";

const [packagePath, digest] = process.argv.slice(2);
if (!packagePath || !/^[a-f0-9]{64}$/.test(digest ?? "")) {
  throw new Error("usage: generate_economy_registry.mjs <package.json> <canonical-package-digest>");
}

const packageDocument = JSON.parse(fs.readFileSync(packagePath, "utf8"));
const economy = packageDocument.journey?.economy;
if (!economy || !packageDocument.package_id) {
  throw new Error("package must contain package_id and journey.economy");
}

const key = `${packageDocument.package_id}:${digest}`;
process.stdout.write(`${JSON.stringify({ [key]: economy }, null, 2)}\n`);
