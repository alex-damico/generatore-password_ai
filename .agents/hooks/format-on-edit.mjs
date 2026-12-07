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

/**
 * Formats a single modified file according to its project area.
 * Returns `{ formatted: boolean, skippedReason?: string }`.
 *
 * @param {Record<string, any>} payload
 * @param {{
 *   env?: NodeJS.ProcessEnv,
 *   runCommand?: (command: string, args: string[], options: { cwd: string, env: NodeJS.ProcessEnv }) => void,
 *   fileExists?: (path: string) => boolean,
 *   resolveDotnet?: (env: NodeJS.ProcessEnv) => string | null,
 *   resolveDart?: (env: NodeJS.ProcessEnv) => { command: string, prefixArgs: string[] } | null,
 *   resolvePrettier?: (workspaceRoot: string, env: NodeJS.ProcessEnv) => { command: string, prefixArgs: string[] } | null,
 * }} [options]
 */
export function handlePostToolUse(payload, options = {}) {
  const env = options.env ?? process.env;
  if (isStyleHookDisabled(env)) {
    return { formatted: false, skippedReason: "disabled" };
  }

  if (payload?.error) {
    return { formatted: false, skippedReason: "tool_error" };
  }

  const filePath = payload?.toolCall?.args?.Path;
  const workspaceRoot = resolveWorkspaceRoot(payload);
  const classified = classifyProjectFile(filePath, workspaceRoot);
  if (!classified) {
    return { formatted: false, skippedReason: "untracked_file_type" };
  }

  const fileExists = options.fileExists ?? existsSync;
  if (!fileExists(classified.absPath)) {
    return { formatted: false, skippedReason: "file_missing" };
  }

  const runCommand =
    options.runCommand ??
    ((command, args, execOptions) => {
      execFileSync(command, args, {
        cwd: execOptions.cwd,
        env: execOptions.env,
        stdio: "ignore",
        timeout: 15000,
      });
    });

  if (classified.area === "backend") {
    const dotnet = (options.resolveDotnet ?? resolveDotnetBinary)(env);
    if (!dotnet) {
      return { formatted: false, skippedReason: "dotnet_missing" };
    }

    const backendDir = join(workspaceRoot, "backend");
    runCommand(
      dotnet,
      [
        "format",
        "whitespace",
        "--folder",
        backendDir,
        "--include",
        classified.areaRelPath,
      ],
      { cwd: workspaceRoot, env }
    );
    return { formatted: true, area: "backend", file: classified.relPath };
  }

  if (classified.area === "frontend") {
    const dartCmd = (options.resolveDart ?? resolveDartCommand)(env);
    if (!dartCmd) {
      return { formatted: false, skippedReason: "dart_missing" };
    }

    runCommand(
      dartCmd.command,
      [...dartCmd.prefixArgs, "format", classified.absPath],
      { cwd: join(workspaceRoot, "frontend"), env }
    );
    return { formatted: true, area: "frontend", file: classified.relPath };
  }

  if (classified.area === "tests") {
    const prettierCmd = (options.resolvePrettier ?? resolvePrettierCommand)(
      workspaceRoot,
      env
    );
    if (!prettierCmd) {
      return { formatted: false, skippedReason: "prettier_missing" };
    }

    runCommand(
      prettierCmd.command,
      [...prettierCmd.prefixArgs, "--write", classified.absPath],
      {
        cwd: join(workspaceRoot, "tests"),
        env,
      }
    );
    return { formatted: true, area: "tests", file: classified.relPath };
  }

  return { formatted: false, skippedReason: "unsupported_area" };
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
  if (rawInput) {
    try {
      const payload = JSON.parse(rawInput);
      handlePostToolUse(payload);
    } catch (error) {
      // Log diagnostic to stderr and keep the original tool result untouched
      process.stderr.write(`format-on-edit hook warning: ${error.message}\n`);
    }
  }

  process.stdout.write("{}\n");
}

const isDirectExecution =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isDirectExecution) {
  main().catch((error) => {
    process.stderr.write(`format-on-edit hook error: ${error.message}\n`);
    process.stdout.write("{}\n");
  });
}
