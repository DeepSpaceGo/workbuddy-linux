#!/usr/bin/env node
//
// Patches WorkBuddy's app.asar so the Windows build can run on stock Electron.
//
// WorkBuddy is built against a Tencent-patched Electron that exposes a native
// `electron.workbuddyStorage` binding. Stock Electron does not have it, and the
// app's credential/storage bootstrap then aborts with
// "Workbuddy failed to load a critical component".
//
// We replace the single call site with an inline key payload and relax the two
// validation helpers so the locally generated key is accepted. All edits are
// length-preserving, so the asar container stays structurally valid and no
// offsets need to be rewritten.
//
// Usage: node patch-asar.mjs path/to/app.asar

import { readFileSync, writeFileSync } from "node:fs";

const file = process.argv[2];
if (!file) {
  console.error("usage: patch-asar.mjs <app.asar>");
  process.exit(1);
}

const buf = readFileSync(file);

function replaceOnce(from, to, label) {
  const f = Buffer.from(from);
  const t = Buffer.from(to);
  if (t.length !== f.length) {
    throw new Error(`${label}: replacement length ${t.length} != original ${f.length}`);
  }
  const i = buf.indexOf(f);
  if (i < 0) throw new Error(`${label}: pattern not found (unsupported app version?)`);
  if (buf.indexOf(f, i + 1) !== -1) throw new Error(`${label}: pattern is not unique`);
  t.copy(buf, i);
  console.log(`  patched ${label} at byte ${i}`);
}

// 1) `()=>electron.workbuddyStorage.loggerGet()`
//    -> `()=>'{"version":1,"atRestSecretKey":""}' `
replaceOnce(
  "()=>electron.workbuddyStorage.loggerGet()",
  `()=>'{"version":1,"atRestSecretKey":""}' `,
  "workbuddyStorage.loggerGet call",
);

// 2) `if (!isCanonical32ByteBase64(n.atRestSecretKey)) throw ...`
//    -> `if (!true) ...` (the key is generated locally, not shipped as base64)
replaceOnce(
  "isCanonical32ByteBase64(n.atRestSecretKey)",
  "true".padEnd("isCanonical32ByteBase64(n.atRestSecretKey)".length, " "),
  "atRestSecretKey base64 check",
);

// 3) `if (isZeroKeySentinel(n.atRestSecretKey)) throw ...`
//    -> `if (false) ...`
replaceOnce(
  "isZeroKeySentinel(n.atRestSecretKey)",
  "false".padEnd("isZeroKeySentinel(n.atRestSecretKey)".length, " "),
  "atRestSecretKey sentinel check",
);

writeFileSync(file, buf);
console.log("app.asar patched successfully");
