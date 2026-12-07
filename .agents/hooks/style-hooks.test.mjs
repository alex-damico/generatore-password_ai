import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import {
  classifyProjectFile,
  isStyleHookDisabled,
  resolvePrettierCommand,
} from "./style-utils.mjs";
import { handlePostToolUse } from "./format-on-edit.mjs";
import { evaluateStopHook, parseGitStatusFiles } from "./check-style-on-stop.mjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const WORKSPACE_ROOT = resolve(__dirname, "..", "..");
const FORMAT_HOOK = join(__dirname, "format-on-edit.mjs");
const STOP_HOOK = join(__dirname, "check-style-on-stop.mjs");

test("classifyProjectFile routes backend, frontend, and tests and ignores build artifacts", () => {
  assert.deepEqual(
    classifyProjectFile("backend/Services/PasswordGeneratorService.cs", WORKSPACE_ROOT),
    {
      area: "backend",
      absPath: join(WORKSPACE_ROOT, "backend/Services/PasswordGeneratorService.cs"),
      relPath: "backend/Services/PasswordGeneratorService.cs",
      areaRelPath: "Services/PasswordGeneratorService.cs",
    }
  );

  assert.deepEqual(
    classifyProjectFile(join(WORKSPACE_ROOT, "frontend/lib/app.dart"), WORKSPACE_ROOT),
    {
      area: "frontend",
      absPath: join(WORKSPACE_ROOT, "frontend/lib/app.dart"),
      relPath: "frontend/lib/app.dart",
      areaRelPath: "lib/app.dart",
    }
  );

  assert.deepEqual(
    classifyProjectFile("tests/cypress/e2e/password-generator.cy.js", WORKSPACE_ROOT),
    {
      area: "tests",
      absPath: join(WORKSPACE_ROOT, "tests/cypress/e2e/password-generator.cy.js"),
      relPath: "tests/cypress/e2e/password-generator.cy.js",
      areaRelPath: "cypress/e2e/password-generator.cy.js",
    }
  );

  // Ignored paths and extensions
  assert.equal(classifyProjectFile("backend/obj/Debug/Generated.cs", WORKSPACE_ROOT), null);
  assert.equal(classifyProjectFile("frontend/.dart_tool/foo.dart", WORKSPACE_ROOT), null);
  assert.equal(classifyProjectFile("tests/node_modules/pkg/index.js", WORKSPACE_ROOT), null);
  assert.equal(classifyProjectFile("tests/package-lock.json", WORKSPACE_ROOT), null);
  assert.equal(classifyProjectFile("README.md", WORKSPACE_ROOT), null);
  assert.equal(classifyProjectFile("/outside/workspace/file.dart", WORKSPACE_ROOT), null);
});

test("handlePostToolUse invokes the right formatter for each area and respects guards", () => {
  const calls = [];
  const baseOptions = {
    env: {},
    fileExists: () => true,
    resolveDotnet: () => "dotnet",
    resolveDart: () => ({ command: "fvm", prefixArgs: ["dart"] }),
    resolvePrettier: () => ({ command: process.execPath, prefixArgs: ["/path/to/prettier.cjs"] }),
    runCommand: (command, args, opts) => calls.push({ command, args, cwd: opts.cwd }),
  };

  // Backend .cs
  const csResult = handlePostToolUse(
    {
      workspacePaths: [WORKSPACE_ROOT],
      toolCall: { args: { Path: join(WORKSPACE_ROOT, "backend/Program.cs") } },
    },
    baseOptions
  );
  assert.equal(csResult.formatted, true);
  assert.equal(calls[0].command, "dotnet");
  assert.deepEqual(calls[0].args, [
    "format",
    "whitespace",
    "--folder",
    join(WORKSPACE_ROOT, "backend"),
    "--include",
    "Program.cs",
  ]);

  // Frontend .dart
  const dartResult = handlePostToolUse(
    {
      workspacePaths: [WORKSPACE_ROOT],
      toolCall: { args: { Path: join(WORKSPACE_ROOT, "frontend/lib/app.dart") } },
    },
    baseOptions
  );
  assert.equal(dartResult.formatted, true);
  assert.equal(calls[1].command, "fvm");
  assert.deepEqual(calls[1].args, [
    "dart",
    "format",
    join(WORKSPACE_ROOT, "frontend/lib/app.dart"),
  ]);

  // Tests .js
  const jsResult = handlePostToolUse(
    {
      workspacePaths: [WORKSPACE_ROOT],
      toolCall: { args: { Path: join(WORKSPACE_ROOT, "tests/cypress.config.js") } },
    },
    baseOptions
  );
  assert.equal(jsResult.formatted, true);
  assert.equal(calls[2].command, process.execPath);
  assert.deepEqual(calls[2].args, [
    "/path/to/prettier.cjs",
    "--write",
    join(WORKSPACE_ROOT, "tests/cypress.config.js"),
  ]);

  // Skips on tool error or DISABLE_STYLE_HOOK=1
  assert.deepEqual(
    handlePostToolUse(
      {
        error: "edit failed",
        workspacePaths: [WORKSPACE_ROOT],
        toolCall: { args: { Path: join(WORKSPACE_ROOT, "backend/Program.cs") } },
      },
      baseOptions
    ),
    { formatted: false, skippedReason: "tool_error" }
  );

  assert.equal(isStyleHookDisabled({ DISABLE_STYLE_HOOK: "1" }), true);
  assert.deepEqual(
    handlePostToolUse(
      {
        workspacePaths: [WORKSPACE_ROOT],
        toolCall: { args: { Path: join(WORKSPACE_ROOT, "backend/Program.cs") } },
      },
      { ...baseOptions, env: { DISABLE_STYLE_HOOK: "1" } }
    ),
    { formatted: false, skippedReason: "disabled" }
  );
});

test("parseGitStatusFiles handles porcelain -z records including non-ASCII, arrows, renames, and deletions", () => {
  const sample = [
    " M backend/Program.cs",
    "?? frontend/lib/città_widget.dart",
    "?? tests/arrow -> file.cy.js",
    "R  tests/new.cy.js",
    "tests/old.cy.js",
    " D backend/Deleted.cs",
    "",
  ].join("\0");

  assert.deepEqual(parseGitStatusFiles(sample), [
    "backend/Program.cs",
    "frontend/lib/città_widget.dart",
    "tests/arrow -> file.cy.js",
    "tests/new.cy.js",
  ]);
});

test("evaluateStopHook skips on continuationActive, non-normal termination, or opt-out", () => {
  const failingOptions = {
    env: {},
    getChangedFiles: () => ["backend/Program.cs"],
    fileExists: () => true,
    resolveDotnet: () => "dotnet",
    runCheck: () => ({ ok: false, output: "should not run" }),
  };

  assert.deepEqual(
    evaluateStopHook(
      { continuationActive: true, terminationReason: "NO_TOOL_CALL" },
      failingOptions
    ),
    { decision: "allow" }
  );

  assert.deepEqual(
    evaluateStopHook(
      { continuationActive: false, terminationReason: "USER_CANCELED" },
      failingOptions
    ),
    { decision: "allow" }
  );

  assert.deepEqual(
    evaluateStopHook(
      { continuationActive: false, terminationReason: "NO_TOOL_CALL" },
      { ...failingOptions, env: { DISABLE_STYLE_HOOK: "1" } }
    ),
    { decision: "allow" }
  );
});

test("evaluateStopHook passes --fatal-infos to dart analyze, deduplicates paths, and blocks stop on failure", () => {
  const payload = {
    workspacePaths: [WORKSPACE_ROOT],
    continuationActive: false,
    terminationReason: "NO_TOOL_CALL",
  };

  const capturedCalls = [];
  const failingResult = evaluateStopHook(payload, {
    env: {},
    getChangedFiles: () => [
      "backend/Program.cs",
      "backend/Program.cs",
      "frontend/lib/app.dart",
      "tests/cypress.config.js",
    ],
    fileExists: () => true,
    resolveDotnet: () => "dotnet",
    resolveDart: () => ({ command: "fvm", prefixArgs: ["dart"] }),
    resolvePrettier: () => ({ command: process.execPath, prefixArgs: ["prettier.cjs"] }),
    runCheck: (command, args, opts) => {
      capturedCalls.push({ command, args, timeoutMs: opts.timeoutMs });
      if (args.includes("prettier.cjs")) {
        return { ok: false, output: "Code style issues found in cypress.config.js" };
      }
      if (command === "fvm" && args.includes("analyze")) {
        return { ok: false, output: "info • prefer_const_constructors" };
      }
      return { ok: true, output: "" };
    },
  });

  // Verify backend path was deduplicated
  const dotnetCall = capturedCalls.find((call) => call.command === "dotnet");
  assert.deepEqual(dotnetCall.args, [
    "format",
    "whitespace",
    "--folder",
    join(WORKSPACE_ROOT, "backend"),
    "--verify-no-changes",
    "--include",
    "Program.cs",
  ]);

  // Verify dart analyze includes --fatal-infos
  const analyzeCall = capturedCalls.find(
    (call) => call.command === "fvm" && call.args.includes("analyze")
  );
  assert.ok(analyzeCall, "Expected dart analyze check to run");
  assert.ok(
    analyzeCall.args.includes("--fatal-infos"),
    "Expected --fatal-infos flag on dart analyze"
  );

  assert.equal(failingResult.decision, "continue");
  assert.match(failingResult.reason, /Frontend lint \(dart analyze --fatal-infos\)/);
  assert.match(failingResult.reason, /Tests formatting \(prettier --check\)/);

  const passingResult = evaluateStopHook(payload, {
    env: {},
    getChangedFiles: () => ["backend/Program.cs", "tests/cypress.config.js"],
    fileExists: () => true,
    resolveDotnet: () => "dotnet",
    resolvePrettier: () => ({ command: process.execPath, prefixArgs: ["prettier.cjs"] }),
    runCheck: () => ({ ok: true, output: "" }),
  });

  assert.deepEqual(passingResult, { decision: "allow" });
});

test("evaluateStopHook stops scheduling checks once total timeout budget is exhausted", () => {
  let fakeNow = 0;
  let checksExecuted = 0;

  const result = evaluateStopHook(
    {
      workspacePaths: [WORKSPACE_ROOT],
      continuationActive: false,
      terminationReason: "NO_TOOL_CALL",
    },
    {
      env: {},
      totalTimeoutMs: 5000,
      now: () => fakeNow,
      getChangedFiles: () => ["backend/Program.cs", "tests/cypress.config.js"],
      fileExists: () => true,
      resolveDotnet: () => "dotnet",
      resolvePrettier: () => ({ command: process.execPath, prefixArgs: ["prettier.cjs"] }),
      runCheck: () => {
        checksExecuted += 1;
        fakeNow += 4500;
        return { ok: true, output: "" };
      },
    }
  );

  assert.equal(checksExecuted, 1);
  assert.deepEqual(result, { decision: "allow" });
});

test("resolvePrettierCommand runs local prettier.cjs via Node and formats JS end-to-end", () => {
  const prettierCmd = resolvePrettierCommand(WORKSPACE_ROOT, process.env);
  assert.ok(prettierCmd, "Expected local Prettier command to resolve");
  assert.equal(prettierCmd.command, process.execPath);
  assert.match(prettierCmd.prefixArgs[0], /prettier\.cjs$/);

  const tempDir = mkdtempSync(join(tmpdir(), "style-hook-test-"));
  try {
    const sampleFile = join(tempDir, "sample.js");
    writeFileSync(sampleFile, 'const   greeting="hello"\n', "utf8");
    execFileSync(
      prettierCmd.command,
      [
        ...prettierCmd.prefixArgs,
        "--config",
        join(WORKSPACE_ROOT, "tests/.prettierrc.json"),
        "--write",
        sampleFile,
      ],
      { stdio: "ignore" }
    );
    assert.equal(readFileSync(sampleFile, "utf8"), "const greeting = 'hello';\n");
  } finally {
    rmSync(tempDir, { recursive: true, force: true });
  }
});

test("CLI stdin/stdout contracts work for format-on-edit and check-style-on-stop", () => {
  const postStdout = execFileSync(process.execPath, [FORMAT_HOOK], {
    input: JSON.stringify({
      hookEventName: "PostToolUse",
      workspacePaths: [WORKSPACE_ROOT],
      toolCall: { args: { Path: join(WORKSPACE_ROOT, "README.md") } },
    }),
    encoding: "utf8",
  });
  assert.deepEqual(JSON.parse(postStdout), {});

  const stopStdout = execFileSync(process.execPath, [STOP_HOOK], {
    input: JSON.stringify({
      hookEventName: "Stop",
      workspacePaths: [WORKSPACE_ROOT],
      continuationActive: true,
      terminationReason: "NO_TOOL_CALL",
    }),
    encoding: "utf8",
  });
  assert.deepEqual(JSON.parse(stopStdout), { decision: "allow" });
});
