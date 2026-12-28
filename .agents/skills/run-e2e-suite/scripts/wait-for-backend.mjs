#!/usr/bin/env node

/**
 * Polls the local .NET backend readiness endpoint until it responds with HTTP 200
 * or the timeout expires. Restricts requests to localhost/loopback addresses.
 *
 * Usage:
 *   node wait-for-backend.mjs [--url http://localhost:5000/saved-passwords] [--timeout 30000] [--interval 500]
 */

import process from 'node:process';
import { setTimeout as delay } from 'node:timers/promises';

const DEFAULT_URL = 'http://localhost:5000/saved-passwords';
const DEFAULT_TIMEOUT_MS = 30000;
const DEFAULT_INTERVAL_MS = 500;
const REQUEST_TIMEOUT_MS = 2000;
const ALLOWED_HOSTS = new Set(['localhost', '127.0.0.1', '[::1]']);

function parsePositiveInt(rawValue, flagName) {
  const parsed = Number.parseInt(rawValue, 10);
  if (!Number.isFinite(parsed) || parsed <= 0 || String(parsed) !== String(rawValue).trim()) {
    throw new Error(`Invalid value for ${flagName}: expected a positive integer, got "${rawValue}".`);
  }
  return parsed;
}

function validateLocalUrl(rawUrl) {
  let parsedUrl;
  try {
    parsedUrl = new URL(rawUrl);
  } catch {
    throw new Error(`Invalid URL: "${rawUrl}".`);
  }

  if (parsedUrl.protocol !== 'http:' && parsedUrl.protocol !== 'https:') {
    throw new Error(`Unsupported protocol "${parsedUrl.protocol}". Only http: and https: are allowed.`);
  }

  if (parsedUrl.username || parsedUrl.password) {
    throw new Error('Refusing URL containing embedded credentials.');
  }

  if (!ALLOWED_HOSTS.has(parsedUrl.hostname)) {
    throw new Error(`Refusing non-loopback host "${parsedUrl.hostname}". Allowed hosts: localhost, 127.0.0.1, [::1].`);
  }

  return parsedUrl.toString();
}

function parseArgs(argv) {
  let url = DEFAULT_URL;
  let timeoutMs = DEFAULT_TIMEOUT_MS;
  let intervalMs = DEFAULT_INTERVAL_MS;

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--url') {
      if (i + 1 >= argv.length) {
        throw new Error('Missing value for --url.');
      }
      url = argv[i + 1];
      i += 1;
    } else if (arg === '--timeout') {
      if (i + 1 >= argv.length) {
        throw new Error('Missing value for --timeout.');
      }
      timeoutMs = parsePositiveInt(argv[i + 1], '--timeout');
      i += 1;
    } else if (arg === '--interval') {
      if (i + 1 >= argv.length) {
        throw new Error('Missing value for --interval.');
      }
      intervalMs = parsePositiveInt(argv[i + 1], '--interval');
      i += 1;
    } else if (arg === '--help' || arg === '-h') {
      console.log(
        'Usage: node wait-for-backend.mjs [--url http://localhost:5000/saved-passwords] [--timeout 30000] [--interval 500]'
      );
      process.exit(0);
    } else {
      throw new Error(`Unknown argument: "${arg}".`);
    }
  }

  return {
    url: validateLocalUrl(url),
    timeoutMs,
    intervalMs,
  };
}

async function waitForBackend({ url, timeoutMs, intervalMs }) {
  const deadline = Date.now() + timeoutMs;
  let lastError = 'no response yet';

  while (Date.now() <= deadline) {
    const remainingMs = Math.max(1, deadline - Date.now());
    const perRequestTimeoutMs = Math.min(REQUEST_TIMEOUT_MS, remainingMs);

    try {
      const response = await fetch(url, {
        method: 'GET',
        redirect: 'manual',
        signal: AbortSignal.timeout(perRequestTimeoutMs),
      });

      await response.body?.cancel();

      if (response.status === 200) {
        console.log(`Backend is ready at ${url} (HTTP ${response.status}).`);
        return;
      }

      lastError = `HTTP ${response.status}`;
    } catch (error) {
      lastError = error instanceof Error ? error.message : String(error);
    }

    const sleepMs = Math.min(intervalMs, Math.max(0, deadline - Date.now()));
    if (sleepMs <= 0) {
      break;
    }
    await delay(sleepMs);
  }

  throw new Error(`Timed out after ${timeoutMs}ms waiting for ${url} (last error: ${lastError}).`);
}

try {
  const options = parseArgs(process.argv.slice(2));
  await waitForBackend(options);
} catch (error) {
  const message = error instanceof Error ? error.message : String(error);
  console.error(message);
  process.exit(1);
}
