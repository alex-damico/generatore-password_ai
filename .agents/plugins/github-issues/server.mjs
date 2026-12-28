import path from 'node:path';
import readline from 'node:readline';

import {
  createPullRequest,
  DEFAULT_ALLOWED_OWNER,
  DEFAULT_REPO,
  DEFAULT_TRIGGER_KEYWORD,
  getIssueDetails,
  markAiTaskHandled,
  pollAiTasks,
} from './github-issues-client.mjs';

const SERVER_INFO = {
  name: 'github-issues',
  version: '1.0.0',
};

const SUPPORTED_PROTOCOL_VERSION = '2024-11-05';

const defaultStatePath = path.resolve(
  import.meta.dirname,
  '../../../.local/github-issues-state.json'
);
const stateFilePath = path.resolve(process.env.GITHUB_ISSUES_STATE_PATH || defaultStatePath);

const TOOLS = [
  {
    name: 'poll_ai_tasks',
    description:
      `Poll open GitHub issues on ${DEFAULT_REPO} for new unhandled comments containing "${DEFAULT_TRIGGER_KEYWORD}" authored strictly by ${DEFAULT_ALLOWED_OWNER}. Uses HTTP ETag caching to preserve rate limit.`,
    inputSchema: {
      type: 'object',
      properties: {},
      additionalProperties: false,
    },
  },
  {
    name: 'get_issue_details',
    description:
      `Fetch full details and comments for a specific GitHub issue number on ${DEFAULT_REPO}.`,
    inputSchema: {
      type: 'object',
      properties: {
        issueNumber: {
          type: 'integer',
          description: 'Positive GitHub issue number to inspect.',
        },
      },
      required: ['issueNumber'],
      additionalProperties: false,
    },
  },
  {
    name: 'mark_ai_task_handled',
    description:
      'Persistently mark an owner-approved ai-task trigger comment as accepted, declined, or completed in .local/github-issues-state.json so it is not proposed again.',
    inputSchema: {
      type: 'object',
      properties: {
        issueNumber: {
          type: 'integer',
          description: 'GitHub issue number.',
        },
        commentId: {
          type: 'integer',
          description: 'GitHub comment ID returned by poll_ai_tasks.',
        },
        status: {
          type: 'string',
          enum: ['accepted', 'declined', 'completed'],
          description: 'Resolution status for the trigger comment.',
        },
      },
      required: ['issueNumber', 'commentId', 'status'],
      additionalProperties: false,
    },
  },
  {
    name: 'create_pull_request',
    description:
      `Generate a pre-filled 1-click GitHub Pull Request creation URL on ${DEFAULT_REPO} targeting base branch (default "main") without requiring any GITHUB_TOKEN. Automatically appends "Closes #<issueNumber>" when issueNumber is provided.`,
    inputSchema: {
      type: 'object',
      properties: {
        branch: {
          type: 'string',
          description: 'Head feature branch already pushed to origin (e.g. "feat/issue-5-export-csv").',
        },
        title: {
          type: 'string',
          description: 'Pull Request title (max 256 characters).',
        },
        body: {
          type: 'string',
          description: 'Optional Markdown summary of changes, test results, and reviewer verdict.',
        },
        base: {
          type: 'string',
          description: 'Target base branch (defaults to "main").',
        },
        issueNumber: {
          type: 'integer',
          description: 'Optional GitHub issue number to auto-link with "Closes #<n>".',
        },
      },
      required: ['branch', 'title'],
      additionalProperties: false,
    },
  },
];

function textResult(payload, isError = false) {
  const text = typeof payload === 'string' ? payload : JSON.stringify(payload, null, 2);
  return {
    content: [{ type: 'text', text }],
    ...(isError ? { isError: true } : {}),
  };
}

async function handleToolCall(name, args) {
  try {
    switch (name) {
      case 'poll_ai_tasks': {
        const result = await pollAiTasks({ stateFilePath });
        return textResult(result);
      }

      case 'get_issue_details': {
        const result = await getIssueDetails({ issueNumber: args?.issueNumber });
        return textResult(result);
      }

      case 'mark_ai_task_handled': {
        const result = markAiTaskHandled({
          issueNumber: args?.issueNumber,
          commentId: args?.commentId,
          status: args?.status,
          stateFilePath,
        });
        return textResult(result);
      }

      case 'create_pull_request': {
        const result = createPullRequest({
          branch: args?.branch,
          title: args?.title,
          body: args?.body,
          base: args?.base,
          issueNumber: args?.issueNumber,
        });
        return textResult(result);
      }

      default:
        return textResult(`Unknown tool: ${name}`, true);
    }
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return textResult(`Tool "${name}" failed: ${message}`, true);
  }
}

function sendMessage(payload) {
  process.stdout.write(`${JSON.stringify(payload)}\n`);
}

function sendError(id, code, message) {
  sendMessage({
    jsonrpc: '2.0',
    id,
    error: { code, message },
  });
}

async function handleMessage(rawLine) {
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

  // JSON-RPC notifications have no id and expect no response.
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
      const result = await handleToolCall(toolName, toolArgs);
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

// Process requests sequentially to avoid concurrent writes to the local state file.
let queue = Promise.resolve();
rl.on('line', (line) => {
  queue = queue.then(() => handleMessage(line)).catch((error) => {
    process.stderr.write(`github-issues MCP error: ${error.message}\n`);
  });
});
