#!/usr/bin/env node

import { accessSync, constants as fsConstants, statSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const MANAGED_COMMANDS = new Set(["flutter", "dart"]);
const ENV_ASSIGNMENT_PATTERN = /^[A-Za-z_][A-Za-z0-9_]*=/;
const DISABLED_VALUES = new Set(["1", "true", "yes"]);

/**
 * Returns true if the hook is explicitly disabled via DISABLE_FVM_HOOK.
 *
 * @param {NodeJS.ProcessEnv} env
 * @returns {boolean}
 */
export function isHookDisabled(env = process.env) {
  const raw = env?.DISABLE_FVM_HOOK;
  if (typeof raw !== "string") {
    return false;
  }
  return DISABLED_VALUES.has(raw.trim().toLowerCase());
}

/**
 * Checks whether an executable file exists in PATH without spawning a subprocess.
 *
 * @param {string} binaryName
 * @param {NodeJS.ProcessEnv} env
 * @param {NodeJS.Platform} platform
 * @returns {boolean}
 */
export function isExecutableInPath(
  binaryName,
  env = process.env,
  platform = process.platform
) {
  const pathValue = env?.PATH ?? env?.Path ?? "";
  if (!pathValue) {
    return false;
  }

  const pathDelimiter = platform === "win32" ? ";" : ":";
  const directories = pathValue.split(pathDelimiter).filter(Boolean);
  const extensions =
    platform === "win32"
      ? (env?.PATHEXT ?? ".EXE;.CMD;.BAT;.COM")
          .split(";")
          .filter(Boolean)
          .map((ext) => ext.toLowerCase())
      : [""];
  const accessMode =
    platform === "win32" ? fsConstants.F_OK : fsConstants.X_OK;

  for (const dir of directories) {
    for (const ext of extensions) {
      const candidate = join(dir, `${binaryName}${ext}`);
      try {
        if (!statSync(candidate).isFile()) {
          continue;
        }
        accessSync(candidate, accessMode);
        return true;
      } catch {
        // Keep searching remaining PATH entries
      }
    }
  }

  return false;
}

function unquoteHeredocDelimiter(rawDelimiter) {
  let result = "";
  let i = 0;
  while (i < rawDelimiter.length) {
    const ch = rawDelimiter[i];
    if (ch === "'" || ch === '"') {
      i += 1;
      continue;
    }
    if (ch === "\\" && i + 1 < rawDelimiter.length) {
      result += rawDelimiter[i + 1];
      i += 2;
      continue;
    }
    result += ch;
    i += 1;
  }
  return result;
}

/**
 * Rewrites bare `flutter` and `dart` invocations in command position
 * to `fvm flutter` and `fvm dart`, preserving quotes, comments, heredocs,
 * paths, environment assignments, and commands already prefixed with `fvm`.
 *
 * @param {string} commandLine
 * @returns {{ commandLine: string, changed: boolean }}
 */
export function rewriteCommandLine(commandLine) {
  if (typeof commandLine !== "string" || commandLine.length === 0) {
    return { commandLine: commandLine ?? "", changed: false };
  }

  let output = "";
  let changed = false;
  let index = 0;
  let atCommandStart = true;
  const pendingHeredocs = [];
  const length = commandLine.length;

  while (index < length) {
    const ch = commandLine[index];

    // Newline starts a new command (or begins pending heredoc body lines verbatim)
    if (ch === "\n") {
      output += ch;
      index += 1;

      while (pendingHeredocs.length > 0 && index < length) {
        const currentHeredoc = pendingHeredocs.shift();
        while (index < length) {
          const lineStart = index;
          const newlineIdx = commandLine.indexOf("\n", index);
          const lineEnd = newlineIdx === -1 ? length : newlineIdx;
          const rawLine = commandLine.slice(lineStart, lineEnd);
          const normalizedLine = rawLine.endsWith("\r")
            ? rawLine.slice(0, -1)
            : rawLine;
          const candidateLine = currentHeredoc.stripTabs
            ? normalizedLine.replace(/^\t+/, "")
            : normalizedLine;

          if (newlineIdx === -1) {
            output += rawLine;
            index = length;
          } else {
            output += rawLine + "\n";
            index = newlineIdx + 1;
          }

          if (candidateLine === currentHeredoc.delimiter) {
            break;
          }
        }
      }

      atCommandStart = true;
      continue;
    }

    // Horizontal whitespace preserves current command position
    if (ch === " " || ch === "\t" || ch === "\r") {
      output += ch;
      index += 1;
      continue;
    }

    // Shell comment runs until newline
    if (ch === "#") {
      const start = index;
      while (index < length && commandLine[index] !== "\n") {
        index += 1;
      }
      output += commandLine.slice(start, index);
      continue;
    }

    // Here-string (`<<<`) is not a heredoc; pass through as operator
    if (commandLine.slice(index, index + 3) === "<<<") {
      output += "<<<";
      index += 3;
      atCommandStart = false;
      continue;
    }

    // Heredoc (`<<` or `<<-`): queue delimiter so body lines are never rewritten
    if (commandLine.slice(index, index + 2) === "<<") {
      const opStart = index;
      index += 2;
      let stripTabs = false;
      if (index < length && commandLine[index] === "-") {
        stripTabs = true;
        index += 1;
      }
      while (
        index < length &&
        (commandLine[index] === " " || commandLine[index] === "\t")
      ) {
        index += 1;
      }
      const delimStart = index;
      while (
        index < length &&
        !/[\s;|&()<>]/.test(commandLine[index])
      ) {
        if (commandLine[index] === "\\" && index + 1 < length) {
          index += 2;
        } else {
          index += 1;
        }
      }
      const rawDelimiter = commandLine.slice(delimStart, index);
      const delimiter = unquoteHeredocDelimiter(rawDelimiter);
      if (delimiter.length > 0) {
        pendingHeredocs.push({ delimiter, stripTabs });
      }
      output += commandLine.slice(opStart, index);
      atCommandStart = false;
      continue;
    }

    // Command separators reset command position
    const twoCharOp = commandLine.slice(index, index + 2);
    if (twoCharOp === "&&" || twoCharOp === "||" || twoCharOp === "$(") {
      output += twoCharOp;
      index += 2;
      atCommandStart = true;
      continue;
    }

    if (ch === ";" || ch === "|" || ch === "&" || ch === "(") {
      output += ch;
      index += 1;
      atCommandStart = true;
      continue;
    }

    if (ch === ")") {
      output += ch;
      index += 1;
      atCommandStart = false;
      continue;
    }

    // Read a complete shell word (may include quotes or escaped characters)
    const tokenStart = index;
    let hasQuotesOrEscapes = false;

    while (index < length) {
      const current = commandLine[index];

      if (
        current === " " ||
        current === "\t" ||
        current === "\r" ||
        current === "\n" ||
        current === ";" ||
        current === "|" ||
        current === "&" ||
        current === "(" ||
        current === ")" ||
        current === "<"
      ) {
        break;
      }

      // Single-quoted segment
      if (current === "'") {
        hasQuotesOrEscapes = true;
        index += 1;
        while (index < length && commandLine[index] !== "'") {
          index += 1;
        }
        if (index < length) {
          index += 1;
        }
        continue;
      }

      // Double-quoted segment (respects backslash escapes)
      if (current === '"') {
        hasQuotesOrEscapes = true;
        index += 1;
        while (index < length && commandLine[index] !== '"') {
          if (commandLine[index] === "\\" && index + 1 < length) {
            index += 2;
          } else {
            index += 1;
          }
        }
        if (index < length) {
          index += 1;
        }
        continue;
      }

      // Backslash escape outside quotes
      if (current === "\\" && index + 1 < length) {
        hasQuotesOrEscapes = true;
        index += 2;
        continue;
      }

      index += 1;
    }

    // Single `<` redirection character that did not match `<<`
    if (index === tokenStart) {
      output += commandLine[index];
      index += 1;
      atCommandStart = false;
      continue;
    }

    const token = commandLine.slice(tokenStart, index);

    if (atCommandStart) {
      if (ENV_ASSIGNMENT_PATTERN.test(token)) {
        // Leading VAR=value assignment keeps the next token in command position
        output += token;
      } else if (!hasQuotesOrEscapes && MANAGED_COMMANDS.has(token)) {
        output += `fvm ${token}`;
        changed = true;
        atCommandStart = false;
      } else {
        output += token;
        atCommandStart = false;
      }
    } else {
      output += token;
    }
  }

  return { commandLine: output, changed };
}

/**
 * Evaluates a PreToolUse hook payload for `run_command`.
 * Skips rewriting when DISABLE_FVM_HOOK is enabled or when `fvm` is not installed.
 *
 * @param {Record<string, any>} payload
 * @param {{ env?: NodeJS.ProcessEnv, isFvmAvailable?: () => boolean }} [options]
 * @returns {Record<string, any>}
 */
export function evaluatePreToolUse(payload, options = {}) {
  const env = options.env ?? process.env;
  const isFvmAvailable =
    options.isFvmAvailable ?? (() => isExecutableInPath("fvm", env));

  const args = payload?.toolCall?.args ?? {};
  const bypassSandbox = args.BypassSandbox === true;
  const defaultDecision = bypassSandbox ? "ask" : "allow";

  if (typeof args.CommandLine !== "string") {
    return { decision: defaultDecision };
  }

  if (isHookDisabled(env)) {
    return { decision: defaultDecision };
  }

  const { commandLine: rewritten, changed } = rewriteCommandLine(args.CommandLine);
  if (!changed || !isFvmAvailable()) {
    return { decision: defaultDecision };
  }

  return {
    decision: defaultDecision,
    reason: "Rewrote flutter/dart command to use the fvm prefix.",
    overwrite: {
      CommandLine: rewritten,
    },
  };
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
  if (!rawInput) {
    process.stdout.write(JSON.stringify({ decision: "allow" }) + "\n");
    return;
  }

  try {
    const payload = JSON.parse(rawInput);
    const result = evaluatePreToolUse(payload);
    process.stdout.write(JSON.stringify(result) + "\n");
  } catch (error) {
    process.stderr.write(`enforce-fvm hook warning: ${error.message}\n`);
    process.stdout.write(JSON.stringify({ decision: "allow" }) + "\n");
  }
}

const isDirectExecution =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isDirectExecution) {
  main().catch((error) => {
    process.stderr.write(`enforce-fvm hook error: ${error.message}\n`);
    process.stdout.write(JSON.stringify({ decision: "allow" }) + "\n");
  });
}
