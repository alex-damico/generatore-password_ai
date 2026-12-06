const { spawn } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const readline = require('node:readline');

const MCP_PROTOCOL_VERSION = '2024-11-05';
const DEFAULT_TIMEOUT_MS = 10000;

/**
 * Resolves the path to the local sqlite-db MCP server script.
 * @returns {string}
 */
function resolveMcpServerPath() {
  const candidates = [
    process.env.SQLITE_MCP_SERVER_PATH,
    path.resolve(__dirname, '../../../.agents/plugins/sqlite-db/server.mjs'),
  ].filter(Boolean);

  const serverPath = candidates.find((candidate) => fs.existsSync(candidate));
  if (!serverPath) {
    throw new Error(
      `sqlite-db MCP server not found. Checked: ${candidates.join(', ')}`
    );
  }

  return serverPath;
}

/**
 * Sends a JSON-RPC 2.0 request to the sqlite-db MCP server over stdio,
 * performing the MCP initialize handshake before invoking the requested method.
 *
 * @param {string} method - MCP JSON-RPC method (e.g. 'tools/list', 'tools/call')
 * @param {Record<string, unknown>} [params={}] - JSON-RPC params payload
 * @param {{ timeoutMs?: number }} [options={}]
 * @returns {Promise<unknown>}
 */
function sendMcpRequest(method, params = {}, { timeoutMs = DEFAULT_TIMEOUT_MS } = {}) {
  return new Promise((resolve, reject) => {
    const serverPath = resolveMcpServerPath();
    const args = ['--no-warnings', serverPath];
    if (process.env.SQLITE_DB_PATH) {
      args.push(process.env.SQLITE_DB_PATH);
    }

    const child = spawn(process.execPath, args, {
      stdio: ['pipe', 'pipe', 'pipe'],
    });

    const stderrChunks = [];
    let settled = false;
    let initialized = false;

    const cleanup = () => {
      clearTimeout(timer);
      rl.close();
      if (!child.killed) {
        child.kill();
      }
    };

    const fail = (error) => {
      if (settled) {
        return;
      }
      settled = true;
      cleanup();
      reject(error);
    };

    const succeed = (value) => {
      if (settled) {
        return;
      }
      settled = true;
      cleanup();
      resolve(value);
    };

    const timer = setTimeout(() => {
      fail(new Error(`MCP request "${method}" timed out after ${timeoutMs}ms.`));
    }, timeoutMs);

    child.stderr.on('data', (chunk) => {
      stderrChunks.push(chunk.toString('utf8'));
    });

    child.on('error', (error) => {
      fail(new Error(`Failed to start sqlite-db MCP server: ${error.message}`));
    });

    child.on('exit', (code) => {
      if (!settled) {
        const stderrOutput = stderrChunks.join('').trim();
        fail(
          new Error(
            `sqlite-db MCP server exited unexpectedly with code ${code}` +
              (stderrOutput ? `: ${stderrOutput}` : '')
          )
        );
      }
    });

    const rl = readline.createInterface({
      input: child.stdout,
      crlfDelay: Infinity,
    });

    const sendLine = (payload) => {
      child.stdin.write(`${JSON.stringify(payload)}\n`);
    };

    rl.on('line', (line) => {
      const trimmed = line.trim();
      if (!trimmed) {
        return;
      }

      let message;
      try {
        message = JSON.parse(trimmed);
      } catch (error) {
        fail(new Error(`Invalid JSON-RPC response from sqlite-db MCP server: ${error.message}`));
        return;
      }

      if (message.id === 1) {
        if (message.error) {
          fail(new Error(`MCP initialize failed: ${message.error.message}`));
          return;
        }
        initialized = true;
        sendLine({
          jsonrpc: '2.0',
          method: 'notifications/initialized',
        });
        sendLine({
          jsonrpc: '2.0',
          id: 2,
          method,
          params,
        });
        return;
      }

      if (message.id === 2) {
        if (!initialized) {
          fail(new Error('Received MCP response before initialization completed.'));
          return;
        }
        if (message.error) {
          fail(new Error(`MCP "${method}" failed: ${message.error.message}`));
          return;
        }
        succeed(message.result);
      }
    });

    sendLine({
      jsonrpc: '2.0',
      id: 1,
      method: 'initialize',
      params: {
        protocolVersion: MCP_PROTOCOL_VERSION,
        capabilities: {},
        clientInfo: {
          name: 'cypress-e2e-mcp-client',
          version: '1.0.0',
        },
      },
    });
  });
}

/**
 * Invokes an MCP tool on the sqlite-db server and parses its JSON text payload.
 *
 * @param {string} name - Tool name ('list_tables' | 'describe_table' | 'read_query' | 'write_query')
 * @param {Record<string, unknown>} [args={}]
 * @returns {Promise<unknown>}
 */
async function callMcpTool(name, args = {}) {
  const result = await sendMcpRequest('tools/call', {
    name,
    arguments: args,
  });

  const textContent = result?.content?.find((item) => item.type === 'text')?.text ?? '';

  if (result?.isError) {
    throw new Error(`MCP tool "${name}" returned an error: ${textContent}`);
  }

  try {
    return JSON.parse(textContent);
  } catch {
    return textContent;
  }
}

/**
 * Lists all tools exposed by the sqlite-db MCP server.
 */
async function listMcpTools() {
  const result = await sendMcpRequest('tools/list', {});
  return result?.tools ?? [];
}

/**
 * Lists all user tables in the SQLite database via MCP.
 */
function mcpListTables() {
  return callMcpTool('list_tables', {});
}

/**
 * Describes columns of a SQLite table via MCP.
 * @param {string} tableName
 */
function mcpDescribeTable(tableName) {
  return callMcpTool('describe_table', { tableName });
}

/**
 * Executes a read-only SQL query via MCP.
 * @param {string} query
 */
function mcpReadQuery(query) {
  return callMcpTool('read_query', { query });
}

/**
 * Executes a write SQL query via MCP.
 * @param {string} query
 */
function mcpWriteQuery(query) {
  return callMcpTool('write_query', { query });
}

module.exports = {
  listMcpTools,
  mcpListTables,
  mcpDescribeTable,
  mcpReadQuery,
  mcpWriteQuery,
};
