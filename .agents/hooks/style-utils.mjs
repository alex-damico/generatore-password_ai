import { accessSync, constants as fsConstants } from "node:fs";
import { dirname, extname, isAbsolute, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { isExecutableInPath, isHookDisabled } from "./enforce-fvm.mjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const DEFAULT_WORKSPACE_ROOT = resolve(__dirname, "..", "..");

const DISABLED_VALUES = new Set(["1", "true", "yes"]);
const IGNORED_SEGMENTS = new Set([
  "node_modules",
  "bin",
  "obj",
  "build",
  ".dart_tool",
  ".git",
  "data",
]);
const TESTS_EXTENSIONS = new Set([".js", ".mjs", ".cjs", ".json"]);

/**
 * Returns true if style hooks are explicitly disabled via DISABLE_STYLE_HOOK.
 *
 * @param {NodeJS.ProcessEnv} env
 * @returns {boolean}
 */
export function isStyleHookDisabled(env = process.env) {
  const raw = env?.DISABLE_STYLE_HOOK;
  if (typeof raw !== "string") {
    return false;
  }
  return DISABLED_VALUES.has(raw.trim().toLowerCase());
}

/**
 * Resolves the workspace root directory from the hook payload.
 *
 * @param {Record<string, any>} payload
 * @returns {string}
 */
export function resolveWorkspaceRoot(payload) {
  const workspacePath = payload?.workspacePaths?.[0];
  if (typeof workspacePath === "string" && workspacePath.length > 0) {
    return resolve(workspacePath);
  }
  if (typeof payload?.cwd === "string" && payload.cwd.length > 0) {
    return resolve(payload.cwd);
  }
  return DEFAULT_WORKSPACE_ROOT;
}

/**
 * Classifies a file into backend (.cs), frontend (.dart), or tests (JS/JSON),
 * ignoring build artifacts, dependencies, and lockfiles.
 *
 * @param {string} filePath
 * @param {string} workspaceRoot
 * @returns {{ area: "backend" | "frontend" | "tests", absPath: string, relPath: string, areaRelPath: string } | null}
 */
export function classifyProjectFile(filePath, workspaceRoot) {
  if (typeof filePath !== "string" || filePath.trim().length === 0) {
    return null;
  }

  const absPath = isAbsolute(filePath)
    ? resolve(filePath)
    : resolve(workspaceRoot, filePath);
  const relPath = relative(workspaceRoot, absPath).replace(/\\/g, "/");

  if (!relPath || relPath.startsWith("..")) {
    return null;
  }

  const segments = relPath.split("/");
  if (segments.some((segment) => IGNORED_SEGMENTS.has(segment))) {
    return null;
  }

  const ext = extname(relPath).toLowerCase();
  const topDir = segments[0];
  const areaRelPath = segments.slice(1).join("/");

  if (!areaRelPath) {
    return null;
  }

  if (topDir === "backend" && ext === ".cs") {
    return { area: "backend", absPath, relPath, areaRelPath };
  }

  if (topDir === "frontend" && ext === ".dart") {
    return { area: "frontend", absPath, relPath, areaRelPath };
  }

  if (
    topDir === "tests" &&
    TESTS_EXTENSIONS.has(ext) &&
    areaRelPath !== "package-lock.json"
  ) {
    return { area: "tests", absPath, relPath, areaRelPath };
  }

  return null;
}

/**
 * Resolves the Dart CLI command, preferring `fvm dart` when available and enabled.
 *
 * @param {NodeJS.ProcessEnv} env
 * @returns {{ command: string, prefixArgs: string[] } | null}
 */
export function resolveDartCommand(env = process.env) {
  if (!isHookDisabled(env) && isExecutableInPath("fvm", env)) {
    return { command: "fvm", prefixArgs: ["dart"] };
  }
  if (isExecutableInPath("dart", env)) {
    return { command: "dart", prefixArgs: [] };
  }
  return null;
}

/**
 * Resolves the Prettier executable from tests/node_modules first, then global PATH.
 *
 * @param {string} workspaceRoot
 * @param {NodeJS.ProcessEnv} env
 * @param {NodeJS.Platform} platform
 * @returns {string | null}
 */
export function resolvePrettierBinary(
  workspaceRoot,
  env = process.env,
  platform = process.platform
) {
  const binaryName = platform === "win32" ? "prettier.cmd" : "prettier";
  const localBinary = join(
    workspaceRoot,
    "tests",
    "node_modules",
    ".bin",
    binaryName
  );
  const accessMode =
    platform === "win32" ? fsConstants.F_OK : fsConstants.X_OK;

  try {
    accessSync(localBinary, accessMode);
    return localBinary;
  } catch {
    // Fall back to global PATH
  }

  return isExecutableInPath("prettier", env, platform) ? "prettier" : null;
}

/**
 * Resolves the `dotnet` CLI if installed in PATH.
 *
 * @param {NodeJS.ProcessEnv} env
 * @returns {string | null}
 */
export function resolveDotnetBinary(env = process.env) {
  return isExecutableInPath("dotnet", env) ? "dotnet" : null;
}
