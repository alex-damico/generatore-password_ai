import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { chmodSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { delimiter, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

import {
  evaluatePreToolUse,
  isExecutableInPath,
  isHookDisabled,
  rewriteCommandLine,
} from "./enforce-fvm.mjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const HOOK_SCRIPT = join(__dirname, "enforce-fvm.mjs");

test("rewrites bare flutter and dart commands", () => {
  assert.deepEqual(rewriteCommandLine("flutter test"), {
    commandLine: "fvm flutter test",
    changed: true,
  });

  assert.deepEqual(rewriteCommandLine("dart analyze"), {
    commandLine: "fvm dart analyze",
    changed: true,
  });
});

test("leaves commands already prefixed with fvm unchanged", () => {
  assert.deepEqual(rewriteCommandLine("fvm flutter test"), {
    commandLine: "fvm flutter test",
    changed: false,
  });

  assert.deepEqual(rewriteCommandLine("fvm dart format ."), {
    commandLine: "fvm dart format .",
    changed: false,
  });
});

test("rewrites chained and compound shell commands", () => {
  assert.deepEqual(
    rewriteCommandLine("cd frontend && flutter pub get && dart analyze"),
    {
      commandLine: "cd frontend && fvm flutter pub get && fvm dart analyze",
      changed: true,
    }
  );

  assert.deepEqual(
    rewriteCommandLine("fvm use stable && flutter --version; dart --version"),
    {
      commandLine:
        "fvm use stable && fvm flutter --version; fvm dart --version",
      changed: true,
    }
  );

  assert.deepEqual(
    rewriteCommandLine("cd frontend && (flutter test || dart analyze)"),
    {
      commandLine: "cd frontend && (fvm flutter test || fvm dart analyze)",
      changed: true,
    }
  );
});

test("preserves leading environment variable assignments", () => {
  assert.deepEqual(rewriteCommandLine('CI=true FOO="a && b" flutter test'), {
    commandLine: 'CI=true FOO="a && b" fvm flutter test',
    changed: true,
  });
});

test("does not rewrite flutter or dart inside quotes, arguments, paths, or comments", () => {
  const unchangedCases = [
    'echo "run flutter test && dart analyze"',
    "echo 'dart analyze'",
    'git commit -m "fix flutter and dart tests"',
    "grep -rn flutter frontend/",
    "which flutter",
    "command -v dart",
    "./flutter/bin/flutter --version",
    "ls frontend/.dart_tool",
    "# flutter test",
    "dotnet build",
    'grep flutter <<< "flutter"',
  ];

  for (const commandLine of unchangedCases) {
    assert.deepEqual(
      rewriteCommandLine(commandLine),
      { commandLine, changed: false },
      `Expected unchanged for: ${commandLine}`
    );
  }
});

test("does not rewrite lines inside heredoc bodies but still rewrites commands after heredoc", () => {
  const heredocOnly = [
    "cat <<EOF",
    "flutter test",
    "dart analyze",
    "EOF",
  ].join("\n");

  assert.deepEqual(rewriteCommandLine(heredocOnly), {
    commandLine: heredocOnly,
    changed: false,
  });

  const heredocThenCommand = [
    "cat <<-'END'",
    "\tflutter test",
    "\tdart analyze",
    "\tEND",
    "flutter --version",
  ].join("\n");

  assert.deepEqual(rewriteCommandLine(heredocThenCommand), {
    commandLine: [
      "cat <<-'END'",
      "\tflutter test",
      "\tdart analyze",
      "\tEND",
      "fvm flutter --version",
    ].join("\n"),
    changed: true,
  });
});

test("evaluatePreToolUse emits overwrite only when changed and respects BypassSandbox", () => {
  const fvmEnabledOptions = { env: {}, isFvmAvailable: () => true };

  const rewrittenSandboxed = evaluatePreToolUse(
    {
      toolCall: {
        id: "toolu_01",
        name: "run_command",
        args: { CommandLine: "cd frontend && flutter test" },
      },
    },
    fvmEnabledOptions
  );

  assert.equal(rewrittenSandboxed.decision, "allow");
  assert.deepEqual(rewrittenSandboxed.overwrite, {
    CommandLine: "cd frontend && fvm flutter test",
  });

  const rewrittenUnsandboxed = evaluatePreToolUse(
    {
      toolCall: {
        id: "toolu_02",
        name: "run_command",
        args: { CommandLine: "flutter pub get", BypassSandbox: true },
      },
    },
    fvmEnabledOptions
  );

  assert.equal(rewrittenUnsandboxed.decision, "ask");
  assert.deepEqual(rewrittenUnsandboxed.overwrite, {
    CommandLine: "fvm flutter pub get",
  });

  let fvmChecked = false;
  const untouched = evaluatePreToolUse(
    {
      toolCall: {
        id: "toolu_03",
        name: "run_command",
        args: { CommandLine: "git status" },
      },
    },
    {
      env: {},
      isFvmAvailable: () => {
        fvmChecked = true;
        return true;
      },
    }
  );

  assert.deepEqual(untouched, { decision: "allow" });
  assert.equal(fvmChecked, false);
});

test("skips rewriting when DISABLE_FVM_HOOK is enabled or fvm is not installed", () => {
  assert.equal(isHookDisabled({ DISABLE_FVM_HOOK: "1" }), true);
  assert.equal(isHookDisabled({ DISABLE_FVM_HOOK: "TRUE" }), true);
  assert.equal(isHookDisabled({ DISABLE_FVM_HOOK: "yes" }), true);
  assert.equal(isHookDisabled({ DISABLE_FVM_HOOK: "0" }), false);
  assert.equal(isHookDisabled({}), false);

  const payload = {
    toolCall: {
      id: "toolu_04",
      name: "run_command",
      args: { CommandLine: "flutter test" },
    },
  };

  assert.deepEqual(
    evaluatePreToolUse(payload, {
      env: { DISABLE_FVM_HOOK: "1" },
      isFvmAvailable: () => true,
    }),
    { decision: "allow" }
  );

  assert.deepEqual(
    evaluatePreToolUse(payload, {
      env: {},
      isFvmAvailable: () => false,
    }),
    { decision: "allow" }
  );
});

test("isExecutableInPath detects executable files, ignores directories, and handles missing PATH", () => {
  assert.equal(isExecutableInPath("node", process.env), true);
  assert.equal(
    isExecutableInPath("definitely-not-a-real-binary-xyz", process.env),
    false
  );
  assert.equal(isExecutableInPath("node", { PATH: "" }), false);

  const tempDir = mkdtempSync(join(tmpdir(), "fvm-path-test-"));
  try {
    // A directory named "fvm" in PATH must NOT be mistaken for an executable file
    mkdirSync(join(tempDir, "fvm"));
    assert.equal(isExecutableInPath("fvm", { PATH: tempDir }, "darwin"), false);
  } finally {
    rmSync(tempDir, { recursive: true, force: true });
  }
});

test("CLI stdin/stdout contract works hermetically across environments and handles malformed JSON", () => {
  const stdinPayload = JSON.stringify({
    hookEventName: "PreToolUse",
    toolCall: {
      id: "toolu_99",
      name: "run_command",
      args: {
        CommandLine: "cd frontend && dart analyze",
      },
    },
    stepIdx: 1,
  });

  const tempBinDir = mkdtempSync(join(tmpdir(), "fvm-mock-bin-"));
  try {
    const mockFvmPath = join(tempBinDir, "fvm");
    writeFileSync(mockFvmPath, "#!/bin/sh\nexit 0\n", "utf8");
    chmodSync(mockFvmPath, 0o755);

    const mockEnv = {
      ...process.env,
      PATH: `${tempBinDir}${delimiter}${process.env.PATH ?? ""}`,
      DISABLE_FVM_HOOK: "",
    };

    const rewrittenStdout = execFileSync(process.execPath, [HOOK_SCRIPT], {
      input: stdinPayload,
      encoding: "utf8",
      env: mockEnv,
    });

    const rewritten = JSON.parse(rewrittenStdout);
    assert.equal(rewritten.decision, "allow");
    assert.deepEqual(rewritten.overwrite, {
      CommandLine: "cd frontend && fvm dart analyze",
    });

    const disabledStdout = execFileSync(process.execPath, [HOOK_SCRIPT], {
      input: stdinPayload,
      encoding: "utf8",
      env: { ...mockEnv, DISABLE_FVM_HOOK: "1" },
    });

    assert.deepEqual(JSON.parse(disabledStdout), { decision: "allow" });

    const noFvmStdout = execFileSync(process.execPath, [HOOK_SCRIPT], {
      input: stdinPayload,
      encoding: "utf8",
      env: { PATH: "/nonexistent-bin-dir" },
    });

    assert.deepEqual(JSON.parse(noFvmStdout), { decision: "allow" });

    const malformedStdout = execFileSync(process.execPath, [HOOK_SCRIPT], {
      input: "{not-valid-json",
      encoding: "utf8",
      env: mockEnv,
      stdio: ["pipe", "pipe", "ignore"],
    });

    assert.deepEqual(JSON.parse(malformedStdout), { decision: "allow" });
  } finally {
    rmSync(tempBinDir, { recursive: true, force: true });
  }
});
