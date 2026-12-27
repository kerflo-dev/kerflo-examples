// Send a nest job to Kerflo, wait for it to finish, and save the layout.
// Needs Node 18 or later, and no packages.
//
//   export KERFLO_API_KEY=your-key-here
//   node node/nest.mjs

import { readFile, writeFile } from "node:fs/promises";
import { setTimeout as sleep } from "node:timers/promises";

const API_URL = process.env.KERFLO_API_URL ?? "https://api.kerflo.com";
const API_KEY = process.env.KERFLO_API_KEY;

if (!API_KEY) {
  console.error("Set KERFLO_API_KEY first. Get a free key at https://kerflo.com/sign-in");
  process.exit(1);
}

async function call(path, body) {
  const response = await fetch(API_URL + path, {
    method: body ? "POST" : "GET",
    headers: { Authorization: `Bearer ${API_KEY}`, "Content-Type": "application/json" },
    body: body && JSON.stringify(body),
  });
  if (!response.ok) {
    console.error(`Kerflo answered ${response.status}: ${await response.text()}`);
    process.exit(1);
  }
  return response;
}

async function drawing(name) {
  const content = await readFile(new URL(`../samples/${name}`, import.meta.url), "base64");
  return { format: "dxf", encoding: "base64", content };
}

const job = {
  units: "mm",
  spacing: 3,
  time_limit_seconds: 10,
  parts: [
    { id: "bracket", quantity: 12, geometry: await drawing("bracket.dxf") },
    { id: "gusset", quantity: 8, geometry: await drawing("gusset.dxf") },
  ],
  // Offcuts are filled first. New sheets are used only for what is left.
  offcuts: [
    {
      id: "offcut-1",
      outline: [[0, 0], [800, 0], [800, 250], [500, 250], [500, 500], [0, 500]],
    },
  ],
  sheets: [{ id: "sheet-1", width: 1000, height: 500, quantity: 1 }],
};

// 1. Submit the job.
let result = await (await call("/v1/nest", job)).json();
console.log(`Job ${result.job_id} accepted`);

// 2. Check every five seconds until it finishes.
while (result.status === "queued" || result.status === "running") {
  await sleep(5000);
  result = await (await call(`/v1/jobs/${result.job_id}`)).json();
}

if (result.status !== "completed") {
  console.error(`Job ${result.status}: ${result.error.message}`);
  process.exit(1);
}

for (const warning of result.warnings) {
  console.log(`${warning.part_id}: ${warning.message}`);
}

const { parts_placed, parts_unplaced, offcuts_used, sheets_used } = result.metrics;
console.log(
  `Placed ${parts_placed} parts, ${parts_unplaced} left out, ` +
    `on ${offcuts_used} offcut and ${sheets_used} new sheet`,
);

// 3. Download the layout: DXF to cut, SVG to look at.
for (const kind of ["dxf", "svg"]) {
  const layout = await call(`/v1/jobs/${result.job_id}/outputs/${kind}`);
  await writeFile(`layout.${kind}`, Buffer.from(await layout.arrayBuffer()));
  console.log(`Saved layout.${kind}`);
}

console.log("Check the preview before cutting");
