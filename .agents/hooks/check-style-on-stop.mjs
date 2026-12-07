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
  resolvePrettierBinary,
  resolveWorkspaceRoot,
} from "./style-utils.mjs";

const MAX_OUTPUT_CHARS = 600;

/**
 * Parses `git status --porcelain` output into workspace-relative file paths
 * (skipping deleted entries).
 *
 * @param {string} porcelainOutput
 * @returns {string[]}
 */
export function parseGitStatusFiles(porcelainOutput) {
  if (typeof porcelainOutput !== "string" || porcelainOutput.length === 0) {
    return [];
  }

  const files = [];
  for (const line of porcelainOutput.split(/\r?\n/)) {
    if (line.length < 4) {
      continue;
    }

    const status = line.slice(0, 2);
    // Skip deleted files
    if (status.includes("D")) {
      continue;
    }

    let pathPart = line.slice(3).trim();
    // Handle renames: "old/path -> new/path"
    const renameSeparator = " -> ";
    if (pathPart.includes(renameSeparator)) {
      pathPart = pathPart.split(renameSeparator).pop().trim();
    }

    // Unquote git-quoted paths if needed
    if (pathPart.startsWith('"') && pathPart.endsWith('"')) {
      pathPart = pathPart.slice(1, -1);
    }

    if (pathPart) {
      files.push(pathPart);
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
      timeout: 25000,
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
    const output = execFileSync("git", ["status", "--porcelain", "--untracked-files=all"], {
      cwd: workspaceRoot,
      env,
      encoding: "utf8",
      stdio: ["ignore", "pipe", "ignore"],
      timeout: 5000,
    });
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
 *   getChangedFiles?: (workspaceRoot: string, env: NodeJS.ProcessEnv) => string[],
 *   fileExists?: (path: string) => boolean,
 *   runCheck?: (command: string, args: string[], options: { cwd: string, env: NodeJS.ProcessEnv }) => { ok: boolean, output: string },
 *   resolveDotnet?: (env: NodeJS.ProcessEnv) => string | null,
 *   resolveDart?: (env: NodeJS.ProcessEnv) => { command: string, prefixArgs: string[] } | null,
 *   resolvePrettier?: (workspaceRoot: string, env: NodeJS.ProcessEnv) => string | null,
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

  const grouped = {
    backend: [],
    frontend: [],
    tests: [],
  };

  for (const relPath of getChangedFiles(workspaceRoot, env)) {
    const classified = classifyProjectFile(relPath, workspaceRoot);
    if (classified && fileExists(classified.absPath)) {
      grouped[classified.area].push(classified);
    }
  }

  const failures = [];

  if (grouped.backend.length > 0) {
    const dotnet = (options.resolveDotnet ?? resolveDotnetBinary)(env);
    if (dotnet) {
      const backendDir = join(workspaceRoot, "backend");
      const includeArgs = grouped.backend.flatMap((file) => [
        "--include",
        file.areaRelPath,
      ]);
      const result = runCheck(
        dotnet,
        [
          "format",
          "whitespace",
          "--folder",
          backendDir,
          "--verify-no-changes",
          ...includeArgs,
        ],
        { cwd: workspaceRoot, env }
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

      const formatResult = runCheck(
        dartCmd.command,
        [
          ...dartCmd.prefixArgs,
          "format",
          "--output=none",
          "--set-exit-if-changed",
          ...dartFiles,
        ],
        { cwd: frontendDir, env }
      );
      if (!formatResult.ok) {
        failures.push(
          `- Frontend formatting (dart format): ${formatResult.output || "formatting mismatch detected"}`
        );
      }

      const analyzeResult = runCheck(
        dartCmd.command,
        [...dartCmd.prefixArgs, "analyze", ...dartFiles],
        { cwd: frontendDir, env }
      );
      if (!analyzeResult.ok) {
        failures.push(
          `- Frontend lint (dart analyze): ${analyzeResult.output || "lint issues found"}`
        );
      }
    }
  }

  if (grouped.tests.length > 0) {
    const prettier = (options.resolvePrettier ?? resolvePrettierBinary)(
      workspaceRoot,
      env
    );
    if (prettier) {
      const testFiles = grouped.tests.map((file) => file.absPath);
      const result = runCheck(prettier, ["--check", ...testFiles], {
        cwd: join(workspaceRoot, "tests"),
        env,
      });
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
  const payload = rawInput ? JSON.parse(rawInput) : {};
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
