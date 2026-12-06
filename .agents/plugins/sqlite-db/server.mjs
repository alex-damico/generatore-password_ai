import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';
import { DatabaseSync } from 'node:sqlite';

const SERVER_INFO = {
  name: 'sqlite-db',
  version: '1.0.0',
};

const SUPPORTED_PROTOCOL_VERSION = '2024-11-05';

const defaultDbPath = path.resolve(
  import.meta.dirname,
  '../../../backend/data/passwords.db'
);
const dbPath = path.resolve(process.argv[2] || defaultDbPath);

const TOOLS = [
  {
    name: 'list_tables',
    description: 'List all user tables in the local SQLite database.',
    inputSchema: {
      type: 'object',
      properties: {},
      additionalProperties: false,
    },
  },
  {
    name: 'describe_table',
    description: 'Return column definitions for a specific SQLite table.',
    inputSchema: {
      type: 'object',
      properties: {
        tableName: {
          type: 'string',
          description: 'Name of the table to inspect.',
        },
      },
      required: ['tableName'],
      additionalProperties: false,
    },
  },
  {
    name: 'read_query',
    description: 'Execute a read-only SQL query (SELECT, PRAGMA, EXPLAIN) against the local SQLite database.',
    inputSchema: {
      type: 'object',
      properties: {
        query: {
          type: 'string',
          description: 'Read-only SQL statement to execute.',
        },
      },
      required: ['query'],
      additionalProperties: false,
    },
  },
  {
    name: 'write_query',
    description: 'Execute a write SQL statement (INSERT, UPDATE, DELETE, CREATE, DROP) against the local SQLite database.',
    inputSchema: {
      type: 'object',
      properties: {
        query: {
          type: 'string',
          description: 'Write SQL statement to execute.',
        },
      },
      required: ['query'],
      additionalProperties: false,
    },
  },
];

function openDatabase({ createIfMissing = false } = {}) {
  if (!fs.existsSync(dbPath)) {
    if (!createIfMissing) {
      return null;
    }
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  return new DatabaseSync(dbPath);
}

function textResult(payload, isError = false) {
  const text = typeof payload === 'string' ? payload : JSON.stringify(payload, null, 2);
  return {
    content: [{ type: 'text', text }],
    ...(isError ? { isError: true } : {}),
  };
}

function handleToolCall(name, args = {}) {
  switch (name) {
    case 'list_tables': {
      const db = openDatabase({ createIfMissing: false });
      if (!db) {
        return textResult({
          databasePath: dbPath,
          exists: false,
          tables: [],
          message: 'Database file does not exist yet. Start the backend to initialize it.',
        });
      }
      try {
        const rows = db
          .prepare(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name"
          )
          .all();
        return textResult({
          databasePath: dbPath,
          exists: true,
          tables: rows.map((row) => row.name),
        });
      } finally {
        db.close();
      }
    }

    case 'describe_table': {
      const tableName = String(args.tableName || '').trim();
      if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(tableName)) {
        return textResult('Invalid table name.', true);
      }
      const db = openDatabase({ createIfMissing: false });
      if (!db) {
        return textResult(`Database file not found at ${dbPath}.`, true);
      }
      try {
        const columns = db.prepare(`PRAGMA table_info("${tableName}")`).all();
        if (columns.length === 0) {
          return textResult(`Table '${tableName}' not found.`, true);
        }
        return textResult({ tableName, columns });
      } finally {
        db.close();
      }
    }

    case 'read_query': {
      const query = String(args.query || '').trim();
      if (!query) {
        return textResult('Query is required.', true);
      }
      if (!/^(SELECT|PRAGMA|EXPLAIN|WITH)\b/i.test(query)) {
        return textResult(
          'Only read-only statements (SELECT, PRAGMA, EXPLAIN, WITH) are allowed in read_query.',
          true
        );
      }
      const db = openDatabase({ createIfMissing: false });
      if (!db) {
        return textResult(`Database file not found at ${dbPath}.`, true);
      }
      try {
        const rows = db.prepare(query).all();
        return textResult({ rowCount: rows.length, rows });
      } catch (error) {
        return textResult(`SQL error: ${error.message}`, true);
      } finally {
        db.close();
      }
    }

    case 'write_query': {
      const query = String(args.query || '').trim();
      if (!query) {
        return textResult('Query is required.', true);
      }
      const db = openDatabase({ createIfMissing: true });
      try {
        const result = db.prepare(query).run();
        return textResult({
          databasePath: dbPath,
          changes: Number(result.changes ?? 0),
          lastInsertRowid: result.lastInsertRowid != null ? Number(result.lastInsertRowid) : null,
        });
      } catch (error) {
        return textResult(`SQL error: ${error.message}`, true);
      } finally {
        db.close();
      }
    }

    default:
      return textResult(`Unknown tool: ${name}`, true);
  }
}

function sendMessage(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}

function sendError(id, code, message) {
  sendMessage({
    jsonrpc: '2.0',
    id,
    error: { code, message },
  });
}

function handleMessage(rawLine) {
  const line = rawLine.trim();
  if (!line) {
    return;
  }

  let message;
  try {
    message = JSON.parse(line);
  } catch (error) {
    sendError(null, -32700, `Parse error: ${error.message}`);
    return;
  }

  const { id, method, params } = message;

  // Notifications have no id and expect no response.
  if (id === undefined || id === null) {
    return;
  }

  switch (method) {
    case 'initialize': {
      const clientProtocolVersion = params?.protocolVersion || SUPPORTED_PROTOCOL_VERSION;
      sendMessage({
        jsonrpc: '2.0',
        id,
        result: {
          protocolVersion: clientProtocolVersion,
          capabilities: {
            tools: {},
          },
          serverInfo: SERVER_INFO,
        },
      });
      return;
    }

    case 'ping': {
      sendMessage({
        jsonrpc: '2.0',
        id,
        result: {},
      });
      return;
    }

    case 'tools/list': {
      sendMessage({
        jsonrpc: '2.0',
        id,
        result: {
          tools: TOOLS,
        },
      });
      return;
    }

    case 'tools/call': {
      const toolName = params?.name;
      const toolArgs = params?.arguments || {};
      const result = handleToolCall(toolName, toolArgs);
      sendMessage({
        jsonrpc: '2.0',
        id,
        result,
      });
      return;
    }

    default:
      sendError(id, -32601, `Method not found: ${method}`);
  }
}

const rl = readline.createInterface({
  input: process.stdin,
  crlfDelay: Infinity,
});

rl.on('line', handleMessage);
