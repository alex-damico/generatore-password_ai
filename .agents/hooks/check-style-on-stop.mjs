#!/usr/bin/env node

import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

import {
  classifyProjectFile,
  isStyleHookDisabled,
  resolveDartCommand,
  resolveDotnetBinary,
  resolvePrettierCommand,
  resolveWorkspaceRoot,
} from "./style-utils.mjs";

const MAX_OUTPUT_CHARS = 600;
const DEFAULT_TOTAL_TIMEOUT_MS = 80000;
const MAX_SINGLE_CHECK_TIMEOUT_MS = 25000;
const MIN_REMAINING_BUDGET_MS = 1000;

/**
 * Parses `git status --porcelain -z` NUL-delimited output into workspace-relative
 * file paths (handling renames/copies, spaces, and non-ASCII names safely while
 * skipping deleted entries).
 *
 * @param {string} porcelainZOutput
 * @returns {string[]}
 */
export function parseGitStatusFiles(porcelainZOutput) {
  if (typeof porcelainZOutput !== "string" || porcelainZOutput.length === 0) {
    return [];
  }

  const tokens = porcelainZOutput.split("\0");
  const files = [];

  for (let index = 0; index < tokens.length; index += 1) {
    const entry = tokens[index];
    if (entry.length < 4) {
      continue;
    }

    const statusX = entry[0];
    const statusY = entry[1];
    const filePath = entry.slice(3);

    // In `-z` format, renames (`R`) and copies (`C`) are followed by a second
    // NUL-terminated token containing the original path; skip that extra token.
    const isRenameOrCopy =
      statusX === "R" || statusX === "C" || statusY === "R" || statusY === "C";
    if (isRenameOrCopy) {
      index += 1;
    }

    // Skip deleted files
    if (statusX === "D" || statusY === "D") {
      continue;
    }

    if (filePath) {
      files.push(filePath);
    }
  }

  return files;
}

function summarizeOutput(text) {
  const cleaned = String(text ?? "").trim();
  if (cleaned.length <= MAX_OUTPUT_CHARS) {
    return cleaned;
  }
  return `${cleaned.slice(0, MAX_OUTPUT_CHARS)}...`;
}

function defaultRunCheck(command, args, execOptions) {
  try {
    execFileSync(command, args, {
      cwd: execOptions.cwd,
      env: execOptions.env,
      encoding: "utf8",
      stdio: ["ignore", "pipe", "pipe"],
      timeout: execOptions.timeoutMs ?? MAX_SINGLE_CHECK_TIMEOUT_MS,
    });
    return { ok: true, output: "" };
  } catch (error) {
    const combined = [error.stdout, error.stderr, error.message]
      .filter(Boolean)
      .join("\n");
    return { ok: false, output: summarizeOutput(combined) };
  }
}

function defaultGetChangedFiles(workspaceRoot, env) {
  try {
    const output = execFileSync(
      "git",
      ["status", "--porcelain", "-z", "--untracked-files=all"],
      {
        cwd: workspaceRoot,
        env,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "ignore"],
        timeout: 5000,
      }
    );
    return parseGitStatusFiles(output);
  } catch {
    return [];
  }
}

/**
 * Evaluates the `Stop` hook by verifying formatting & lint rules on modified files
 * across backend (.cs), frontend (.dart), and tests (JS/JSON).
 *
 * @param {Record<string, any>} payload
 * @param {{
 *   env?: NodeJS.ProcessEnv,
 *   totalTimeoutMs?: number,
 *   now?: () => number,
 *   getChangedFiles?: (workspaceRoot: string, env: NodeJS.ProcessEnv) => string[],
 *   fileExists?: (path: string) => boolean,
 *   runCheck?: (command: string, args: string[], options: { cwd: string, env: NodeJS.ProcessEnv, timeoutMs: number }) => { ok: boolean, output: string },
 *   resolveDotnet?: (env: NodeJS.ProcessEnv) => string | null,
 *   resolveDart?: (env: NodeJS.ProcessEnv) => { command: string, prefixArgs: string[] } | null,
 *   resolvePrettier?: (workspaceRoot: string, env: NodeJS.ProcessEnv) => { command: string, prefixArgs: string[] } | null,
 * }} [options]
 */
export function evaluateStopHook(payload, options = {}) {
  const env = options.env ?? process.env;

  if (isStyleHookDisabled(env)) {
    return { decision: "allow" };
  }

  // Prevent infinite continuation loops
  if (payload?.continuationActive === true) {
    return { decision: "allow" };
  }

  // Only gate normal turn completions, never cancellations or errors
  if (
    payload?.terminationReason &&
    payload.terminationReason !== "NO_TOOL_CALL"
  ) {
    return { decision: "allow" };
  }

  const workspaceRoot = resolveWorkspaceRoot(payload);
  const getChangedFiles = options.getChangedFiles ?? defaultGetChangedFiles;
  const fileExists = options.fileExists ?? existsSync;
  const runCheck = options.runCheck ?? defaultRunCheck;
  const now = options.now ?? Date.now;
  const deadlineMs = now() + (options.totalTimeoutMs ?? DEFAULT_TOTAL_TIMEOUT_MS);

  const grouped = {
    backend: [],
    frontend: [],
    tests: [],
  };
  const seenAbsPaths = new Set();

  for (const relPath of getChangedFiles(workspaceRoot, env)) {
    const classified = classifyProjectFile(relPath, workspaceRoot);
    if (
      classified &&
      !seenAbsPaths.has(classified.absPath) &&
      fileExists(classified.absPath)
    ) {
      seenAbsPaths.add(classified.absPath);
      grouped[classified.area].push(classified);
    }
  }

  const runWithBudget = (command, args, cwd) => {
    const remainingMs = deadlineMs - now();
    if (remainingMs < MIN_REMAINING_BUDGET_MS) {
      return { ok: true, output: "", skippedByBudget: true };
    }
    const timeoutMs = Math.min(MAX_SINGLE_CHECK_TIMEOUT_MS, remainingMs);
    return runCheck(command, args, { cwd, env, timeoutMs });
  };

  const failures = [];

  if (grouped.backend.length > 0) {
    const dotnet = (options.resolveDotnet ?? resolveDotnetBinary)(env);
    if (dotnet) {
      const backendDir = join(workspaceRoot, "backend");
      const includeArgs = grouped.backend.flatMap((file) => [
        "--include",
        file.areaRelPath,
      ]);
      const result = runWithBudget(
        dotnet,
        [
          "format",
          "whitespace",
          "--folder",
          backendDir,
          "--verify-no-changes",
          ...includeArgs,
        ],
        workspaceRoot
      );
      if (!result.ok) {
        failures.push(
          `- Backend formatting (dotnet format whitespace): ${result.output || "formatting mismatch detected"}`
        );
      }
    }
  }

  if (grouped.frontend.length > 0) {
    const dartCmd = (options.resolveDart ?? resolveDartCommand)(env);
    if (dartCmd) {
      const frontendDir = join(workspaceRoot, "frontend");
      const dartFiles = grouped.frontend.map((file) => file.absPath);

      const formatResult = runWithBudget(
        dartCmd.command,
        [
          ...dartCmd.prefixArgs,
          "format",
          "--output=none",
          "--set-exit-if-changed",
          ...dartFiles,
        ],
        frontendDir
      );
      if (!formatResult.ok) {
        failures.push(
          `- Frontend formatting (dart format): ${formatResult.output || "formatting mismatch detected"}`
        );
      }

      const analyzeResult = runWithBudget(
        dartCmd.command,
        [...dartCmd.prefixArgs, "analyze", "--fatal-infos", ...dartFiles],
        frontendDir
      );
      if (!analyzeResult.ok) {
        failures.push(
          `- Frontend lint (dart analyze --fatal-infos): ${analyzeResult.output || "lint issues found"}`
        );
      }
    }
  }

  if (grouped.tests.length > 0) {
    const prettierCmd = (options.resolvePrettier ?? resolvePrettierCommand)(
      workspaceRoot,
      env
    );
    if (prettierCmd) {
      const testFiles = grouped.tests.map((file) => file.absPath);
      const result = runWithBudget(
        prettierCmd.command,
        [...prettierCmd.prefixArgs, "--check", ...testFiles],
        join(workspaceRoot, "tests")
      );
      if (!result.ok) {
        failures.push(
          `- Tests formatting (prettier --check): ${result.output || "formatting mismatch detected"}`
        );
      }
    }
  }

  if (failures.length > 0) {
    return {
      decision: "continue",
      reason: [
        "Coding style verification failed on modified files:",
        ...failures,
        "Please fix the formatting/lint issues above before finishing.",
      ].join("\n"),
    };
  }

  return { decision: "allow" };
}

async function readStdin() {
  const chunks = [];
  for await (const chunk of process.stdin) {
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString("utf8").trim();
}

async function main() {
  const rawInput = await readStdin();
  let payload = {};
  if (rawInput) {
    try {
      payload = JSON.parse(rawInput);
    } catch (error) {
      process.stderr.write(`check-style-on-stop hook warning: ${error.message}\n`);
      process.stdout.write(JSON.stringify({ decision: "allow" }) + "\n");
      return;
    }
  }
  const result = evaluateStopHook(payload);
  process.stdout.write(JSON.stringify(result) + "\n");
}

const isDirectExecution =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isDirectExecution) {
  main().catch((error) => {
    process.stderr.write(`check-style-on-stop hook error: ${error.message}\n`);
    process.stdout.write(JSON.stringify({ decision: "allow" }) + "\n");
  });
}
