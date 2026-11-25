import { existsSync, readFileSync, readdirSync } from "node:fs";
import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import { join, resolve } from "node:path";

const root = resolve(import.meta.dirname, "..");
const requiredFiles = [
  "Package.swift",
  "project.yml",
  "Apps/PipGoWatch/App/PipGoApp.swift",
  "Apps/PipGoWatch/App/PipGoRootView.swift",
  "Sources/PipGoCore/PipGoAnimationEngine.swift",
  "Tests/PipGoCoreTests/PipGoAnimationEngineTests.swift",
  "Prototype/index.html",
  "Prototype/src/terminal.js",
  "PIP-GO Preview.html",
  "Apps/PipGoWatch/Views/SystemDestinations.swift",
  "Handoff/CLAUDE_HANDOFF.md",
  "Research/WATCHOS_RESTRICTIONS.md"
];

let failed = false;

for (const file of requiredFiles) {
  if (!existsSync(join(root, file))) {
    console.error(`MISSING ${file}`);
    failed = true;
  }
}

const sourceRoots = ["Apps", "Sources", "Tests", "Prototype/src", "Prototype/tests"];
const sourceExtensions = new Set([".swift", ".js"]);
const files = [];

function collect(directory) {
  if (!existsSync(directory)) return;
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) collect(path);
    else if ([...sourceExtensions].some((extension) => entry.name.endsWith(extension))) files.push(path);
  }
}

for (const directory of sourceRoots) collect(join(root, directory));

for (const file of files) {
  const contents = readFileSync(file, "utf8");
  if (/PipWatch|PIP[-_ ]WATCH/.test(contents)) {
    console.error(`LEGACY NAME IN SOURCE ${file.slice(root.length + 1)}`);
    failed = true;
  }
}

const testFiles = readdirSync(join(root, "Prototype", "tests"))
  .filter((name) => name.endsWith(".test.js"))
  .map((name) => join(root, "Prototype", "tests", name));

// Digests of the ordered Vault Boy frames in the owner's 0.3.1 personal handoff.
const vaultBoyDigests = {
  Walk: "3355f8411e9b2675a8c01eb6779e921d1b0ba7355cd0909bd3aca3f4fef244fb",
  Rope: "b9a2e40289ba87baa97d0d862efa73dc7c9beeeaefdc6ae5b273b39331353f9d"
};
for (const [base, folder, count] of [["Walk", "walk", 8], ["Rope", "endurance", 4]]) {
  const unique = new Set();
  const digest = createHash("sha256");
  for (let i = 0; i < count; i++) {
    const imageset = join(root, "Apps/PipGoWatch/Assets.xcassets", base + i + ".imageset");
    const entry = JSON.parse(readFileSync(join(imageset, "Contents.json"), "utf8")).images[0];
    const nativeFrame = readFileSync(join(imageset, entry.filename));
    const previewFrame = readFileSync(join(root, "Prototype/reference", folder, i + ".png"));
    if (!nativeFrame.equals(previewFrame)) throw Error("Watch and browser frame differ: " + base + i);
    digest.update(previewFrame);
    unique.add(previewFrame.toString("base64"));
  }
  if (digest.digest("hex") !== vaultBoyDigests[base]) throw Error("Vault Boy reference mismatch: " + base);
  if (unique.size !== count) throw Error("Repeated frame in " + base);
  console.log(base + ": verified " + count + " distinct, matching watch and web assets");
}

const nodeTests = spawnSync(process.execPath, ["--test", ...testFiles], {
  cwd: root,
  encoding: "utf8",
  stdio: "inherit"
});

if (nodeTests.status !== 0) failed = true;

const swiftVersion = spawnSync("swift", ["--version"], { cwd: root, encoding: "utf8" });
if (swiftVersion.error?.code === "ENOENT") {
  console.log("NATIVE TESTS: NOT RUN — Swift/Xcode is not installed on this Windows host.");
} else if (swiftVersion.status !== 0) {
  console.error("NATIVE TESTS: Swift exists but could not report its version.");
  failed = true;
} else {
  console.log(swiftVersion.stdout.trim());
  const swiftTests = spawnSync("swift", ["test"], { cwd: root, encoding: "utf8", stdio: "inherit" });
  if (swiftTests.status !== 0) failed = true;
}

if (failed) process.exit(1);
console.log("PIP-GO verification completed for every check available on this host.");
