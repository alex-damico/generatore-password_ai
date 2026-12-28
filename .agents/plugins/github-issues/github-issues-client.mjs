import fs from 'node:fs';
import path from 'node:path';

export const DEFAULT_REPO = 'alex-damico/generatore-password_ai';
export const DEFAULT_ALLOWED_OWNER = 'alex-damico';
export const DEFAULT_TRIGGER_KEYWORD = 'ai-task';
export const GITHUB_API_BASE = 'https://api.github.com';
export const REQUEST_TIMEOUT_MS = 10000;

const REPO_NAME_PATTERN = /^[A-Za-z0-9_.-]+$/;
const LOGIN_PATTERN = /^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$/;
const PR_COMMENT_URL_PATTERN = /\/pull\/\d+(?:#|$)/;
const BRANCH_SEGMENT_PATTERN = /^[A-Za-z0-9._-]+$/;
const VALID_STATUSES = new Set(['accepted', 'declined', 'completed']);
const MAX_PR_TITLE_LENGTH = 256;
const MAX_PR_BODY_URL_LENGTH = 4000;

function isPlainObject(value) {
  return Boolean(value) && typeof value === 'object' && !Array.isArray(value);
}

/**
 * Validates and normalizes repository identifier ("owner/repo"), rejecting traversal segments.
 */
export function validateRepo(repo) {
  if (typeof repo !== 'string') {
    throw new Error(`Invalid GitHub repository format: "${repo}". Expected "owner/repo".`);
  }
  const trimmed = repo.trim();
  const parts = trimmed.split('/');
  if (parts.length !== 2) {
    throw new Error(`Invalid GitHub repository format: "${repo}". Expected "owner/repo".`);
  }
  const [owner, repoName] = parts;
  if (
    !LOGIN_PATTERN.test(owner) ||
    !REPO_NAME_PATTERN.test(repoName) ||
    repoName === '.' ||
    repoName === '..'
  ) {
    throw new Error(`Invalid GitHub repository format: "${repo}". Expected "owner/repo".`);
  }
  return `${owner}/${repoName}`;
}

/**
 * Validates GitHub username allowed to authorize ai-task comments.
 */
export function validateOwnerLogin(login) {
  if (typeof login !== 'string' || !LOGIN_PATTERN.test(login.trim())) {
    throw new Error(`Invalid GitHub login: "${login}".`);
  }
  return login.trim();
}

/**
 * Builds a case-insensitive whole-token matcher for the trigger keyword
 * (matches "ai-task", "/ai-task", "schedula questa issue con ai-task", etc.).
 */
export function matchesTriggerKeyword(body, keyword = DEFAULT_TRIGGER_KEYWORD) {
  if (typeof body !== 'string' || !body.trim()) {
    return false;
  }
  const escaped = keyword.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const pattern = new RegExp(`(^|[\\s/(\\[{"'])${escaped}(?=$|[\\s.,:;!?)\\]}"'])`, 'i');
  return pattern.test(body);
}

/**
 * Checks whether a GitHub issue comment is an authorized trigger from the repository owner.
 */
export function isAuthorizedTriggerComment(
  comment,
  { allowedOwner = DEFAULT_ALLOWED_OWNER, triggerKeyword = DEFAULT_TRIGGER_KEYWORD } = {}
) {
  if (!isPlainObject(comment)) {
    return false;
  }
  const authorLogin = comment?.user?.login;
  if (typeof authorLogin !== 'string') {
    return false;
  }
  if (authorLogin.toLowerCase() !== allowedOwner.toLowerCase()) {
    return false;
  }
  return matchesTriggerKeyword(comment.body, triggerKeyword);
}

/**
 * Returns true when a comment html_url clearly belongs to a Pull Request.
 */
export function isPullRequestCommentUrl(htmlUrl) {
  return typeof htmlUrl === 'string' && PR_COMMENT_URL_PATTERN.test(htmlUrl);
}

/**
 * Extracts the issue number from a GitHub issue_url (e.g. ".../issues/42").
 */
export function extractIssueNumber(issueUrl) {
  if (typeof issueUrl !== 'string') {
    return null;
  }
  const match = issueUrl.match(/\/issues\/(\d+)$/);
  if (!match) {
    return null;
  }
  const issueNumber = Number.parseInt(match[1], 10);
  return Number.isSafeInteger(issueNumber) && issueNumber > 0 ? issueNumber : null;
}

/**
 * Loads the persisted polling state from disk, returning a safe default if missing/corrupt.
 */
export function loadState(stateFilePath) {
  const defaultState = {
    commentsEtag: null,
    cachedComments: [],
    handledComments: {},
    issueCache: {},
  };

  if (!fs.existsSync(stateFilePath)) {
    return defaultState;
  }

  try {
    const raw = fs.readFileSync(stateFilePath, 'utf8');
    const parsed = JSON.parse(raw);
    if (!isPlainObject(parsed)) {
      return defaultState;
    }
    return {
      commentsEtag: typeof parsed.commentsEtag === 'string' ? parsed.commentsEtag : null,
      cachedComments: Array.isArray(parsed.cachedComments) ? parsed.cachedComments : [],
      handledComments: isPlainObject(parsed.handledComments) ? parsed.handledComments : {},
      issueCache: isPlainObject(parsed.issueCache) ? parsed.issueCache : {},
    };
  } catch {
    return defaultState;
  }
}

/**
 * Persists polling state atomically inside the parent directory.
 */
export function saveState(stateFilePath, state) {
  fs.mkdirSync(path.dirname(stateFilePath), { recursive: true });
  const tempPath = `${stateFilePath}.tmp-${process.pid}`;
  fs.writeFileSync(tempPath, `${JSON.stringify(state, null, 2)}\n`, 'utf8');
  fs.renameSync(tempPath, stateFilePath);
}

function buildHeaders({ etag } = {}) {
  const headers = {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'generatore-password-ai-mcp/1.0.0',
    'X-GitHub-Api-Version': '2022-11-28',
  };
  if (typeof etag === 'string' && etag.trim().length > 0) {
    headers['If-None-Match'] = etag.trim();
  }
  return headers;
}

async function fetchGitHubJson(url, { fetchImpl = fetch, etag } = {}) {
  const response = await fetchImpl(url, {
    method: 'GET',
    headers: buildHeaders({ etag }),
    signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
  });

  const rateLimitRemainingHeader = response.headers?.get?.('x-ratelimit-remaining');
  const rateLimitRemaining =
    rateLimitRemainingHeader !== null && rateLimitRemainingHeader !== undefined
      ? Number.parseInt(rateLimitRemainingHeader, 10)
      : null;

  if (response.status === 304) {
    await response.body?.cancel?.();
    return {
      status: 304,
      etag: response.headers?.get?.('etag') || etag || null,
      rateLimitRemaining,
      data: null,
    };
  }

  const rawBody = await response.text();
  if (!response.ok) {
    let errorDetail = rawBody.slice(0, 200);
    try {
      const parsedError = JSON.parse(rawBody);
      if (parsedError && typeof parsedError.message === 'string') {
        errorDetail = parsedError.message;
      }
    } catch {
      // Keep raw excerpt when response body is not JSON.
    }
    throw new Error(`GitHub API HTTP ${response.status}: ${errorDetail}`);
  }

  return {
    status: response.status,
    etag: response.headers?.get?.('etag') || null,
    rateLimitRemaining,
    data: rawBody ? JSON.parse(rawBody) : null,
  };
}

function toCachedIssueSnapshot(issue) {
  return {
    number: issue.number,
    state: issue.state,
    pull_request: Boolean(issue.pull_request),
    title: issue.title,
    body: issue.body || '',
    user: issue.user ? { login: issue.user.login } : null,
    html_url: issue.html_url,
    labels: Array.isArray(issue.labels)
      ? issue.labels.map((label) => (typeof label === 'string' ? label : label?.name)).filter(Boolean)
      : [],
    created_at: issue.created_at,
  };
}

/**
 * Polls GitHub for open issues (excluding PRs) with an unhandled trigger comment
 * authored strictly by `allowedOwner`.
 */
export async function pollAiTasks({
  repo = process.env.GITHUB_REPO || DEFAULT_REPO,
  allowedOwner = process.env.GITHUB_ALLOWED_OWNER || DEFAULT_ALLOWED_OWNER,
  triggerKeyword = process.env.GITHUB_TRIGGER_KEYWORD || DEFAULT_TRIGGER_KEYWORD,
  stateFilePath,
  fetchImpl = fetch,
} = {}) {
  const validRepo = validateRepo(repo);
  const validOwner = validateOwnerLogin(allowedOwner);

  const state = stateFilePath
    ? loadState(stateFilePath)
    : {
        commentsEtag: null,
        cachedComments: [],
        handledComments: {},
        issueCache: {},
      };

  let stateDirty = false;

  const commentsUrl = `${GITHUB_API_BASE}/repos/${validRepo}/issues/comments?sort=created&direction=desc&per_page=30`;
  const commentsResponse = await fetchGitHubJson(commentsUrl, {
    fetchImpl,
    etag: state.commentsEtag,
  });

  const fromCache = commentsResponse.status === 304;
  const comments = fromCache
    ? state.cachedComments
    : Array.isArray(commentsResponse.data)
      ? commentsResponse.data
      : [];

  if (!fromCache) {
    state.commentsEtag = commentsResponse.etag;
    state.cachedComments = comments.map((comment) => ({
      id: comment.id,
      body: comment.body,
      created_at: comment.created_at,
      html_url: comment.html_url,
      issue_url: comment.issue_url,
      user: comment.user ? { login: comment.user.login } : null,
    }));
    stateDirty = true;
  }

  // Filter strictly to authorized owner comments on non-PR issues.
  // Because comments are ordered newest-first, only inspect the latest authorized comment per issue:
  // if that newest comment is already handled, older superseded comments on the same issue are ignored.
  const seenIssues = new Set();
  const latestTriggerByIssue = new Map();
  for (const comment of comments) {
    if (!isAuthorizedTriggerComment(comment, { allowedOwner: validOwner, triggerKeyword })) {
      continue;
    }
    if (isPullRequestCommentUrl(comment.html_url)) {
      continue;
    }
    const issueNumber = extractIssueNumber(comment.issue_url);
    if (!issueNumber || seenIssues.has(issueNumber)) {
      continue;
    }
    seenIssues.add(issueNumber);

    const commentId = String(comment?.id ?? '');
    if (!commentId || Object.hasOwn(state.handledComments, commentId)) {
      continue;
    }

    latestTriggerByIssue.set(issueNumber, {
      commentId: Number(comment.id),
      commentBody: comment.body,
      commentAuthor: comment.user.login,
      commentCreatedAt: comment.created_at,
      commentUrl: comment.html_url,
    });
  }

  // Prune stale entries from issueCache that are no longer referenced by candidate triggers.
  const activeIssueKeys = new Set(Array.from(latestTriggerByIssue.keys(), String));
  for (const cachedKey of Object.keys(state.issueCache)) {
    if (!activeIssueKeys.has(cachedKey)) {
      delete state.issueCache[cachedKey];
      stateDirty = true;
    }
  }

  let latestRateLimitRemaining = commentsResponse.rateLimitRemaining;
  const newTasks = [];

  for (const [issueNumber, trigger] of latestTriggerByIssue.entries()) {
    const cacheKey = String(issueNumber);
    const cachedEntry = isPlainObject(state.issueCache[cacheKey])
      ? state.issueCache[cacheKey]
      : null;

    const issueUrl = `${GITHUB_API_BASE}/repos/${validRepo}/issues/${issueNumber}`;
    const issueResponse = await fetchGitHubJson(issueUrl, {
      fetchImpl,
      etag: cachedEntry?.etag || null,
    });

    if (issueResponse.rateLimitRemaining !== null) {
      latestRateLimitRemaining = issueResponse.rateLimitRemaining;
    }

    let issue;
    if (issueResponse.status === 304 && isPlainObject(cachedEntry?.issue)) {
      issue = cachedEntry.issue;
    } else if (issueResponse.data) {
      issue = toCachedIssueSnapshot(issueResponse.data);
      state.issueCache[cacheKey] = {
        etag: issueResponse.etag,
        issue,
      };
      stateDirty = true;
    } else {
      continue;
    }

    // Defense in depth: skip closed issues and Pull Requests.
    if (!issue || issue.state !== 'open' || issue.pull_request) {
      continue;
    }

    newTasks.push({
      issueNumber: issue.number,
      title: issue.title,
      body: issue.body || '',
      issueAuthor: issue.user?.login || 'unknown',
      issueUrl: issue.html_url,
      labels: Array.isArray(issue.labels) ? issue.labels : [],
      createdAt: issue.created_at,
      trigger,
    });
  }

  if (stateDirty && stateFilePath) {
    saveState(stateFilePath, state);
  }

  return {
    repo: validRepo,
    allowedOwner: validOwner,
    triggerKeyword,
    checkedAt: new Date().toISOString(),
    fromCache,
    rateLimitRemaining: latestRateLimitRemaining,
    newTasks,
  };
}

/**
 * Fetches full details and comments for a specific open or closed GitHub issue.
 */
export async function getIssueDetails({
  issueNumber,
  repo = process.env.GITHUB_REPO || DEFAULT_REPO,
  fetchImpl = fetch,
} = {}) {
  const validRepo = validateRepo(repo);
  if (!Number.isSafeInteger(issueNumber) || issueNumber <= 0) {
    throw new Error('issueNumber must be a positive integer.');
  }

  const issueUrl = `${GITHUB_API_BASE}/repos/${validRepo}/issues/${issueNumber}`;
  const commentsUrl = `${GITHUB_API_BASE}/repos/${validRepo}/issues/${issueNumber}/comments?per_page=50`;

  const [issueRes, commentsRes] = await Promise.all([
    fetchGitHubJson(issueUrl, { fetchImpl }),
    fetchGitHubJson(commentsUrl, { fetchImpl }),
  ]);

  const issue = issueRes.data;
  const comments = Array.isArray(commentsRes.data) ? commentsRes.data : [];

  return {
    repo: validRepo,
    issueNumber: issue.number,
    state: issue.state,
    isPullRequest: Boolean(issue.pull_request),
    title: issue.title,
    body: issue.body || '',
    author: issue.user?.login || 'unknown',
    url: issue.html_url,
    createdAt: issue.created_at,
    updatedAt: issue.updated_at,
    comments: comments.map((comment) => ({
      id: comment.id,
      author: comment.user?.login || 'unknown',
      body: comment.body || '',
      createdAt: comment.created_at,
      url: comment.html_url,
    })),
  };
}

/**
 * Marks an authorized trigger comment as handled in the local gitignored state file.
 */
export function markAiTaskHandled({
  issueNumber,
  commentId,
  status = 'accepted',
  stateFilePath,
} = {}) {
  if (!Number.isSafeInteger(issueNumber) || issueNumber <= 0) {
    throw new Error('issueNumber must be a positive integer.');
  }
  if (!Number.isSafeInteger(commentId) || commentId <= 0) {
    throw new Error('commentId must be a positive integer.');
  }
  if (!VALID_STATUSES.has(status)) {
    throw new Error(`Invalid status "${status}". Expected one of: accepted, declined, completed.`);
  }
  if (!stateFilePath) {
    throw new Error('stateFilePath is required.');
  }

  const state = loadState(stateFilePath);
  const record = {
    issueNumber,
    commentId,
    status,
    updatedAt: new Date().toISOString(),
  };
  state.handledComments[String(commentId)] = record;
  saveState(stateFilePath, state);

  return {
    saved: true,
    record,
  };
}

/**
 * Validates a Git branch name (disallows path traversal, spaces, and malformed segments).
 */
export function validateBranchName(branch, fieldName = 'branch') {
  if (typeof branch !== 'string') {
    throw new Error(`${fieldName} must be a non-empty string.`);
  }
  const trimmed = branch.trim();
  if (!trimmed || trimmed.length > 120 || trimmed.startsWith('/') || trimmed.endsWith('/')) {
    throw new Error(`Invalid ${fieldName}: "${branch}".`);
  }
  if (trimmed.includes('..') || trimmed.endsWith('.lock')) {
    throw new Error(`Invalid ${fieldName}: "${branch}".`);
  }
  const segments = trimmed.split('/');
  for (const segment of segments) {
    if (
      !segment ||
      segment === '.' ||
      segment === '..' ||
      segment.startsWith('.') ||
      segment.endsWith('.') ||
      !BRANCH_SEGMENT_PATTERN.test(segment)
    ) {
      throw new Error(`Invalid ${fieldName}: "${branch}".`);
    }
  }
  return trimmed;
}

function encodeBranchPath(branch) {
  return branch
    .split('/')
    .map((segment) => encodeURIComponent(segment))
    .join('/');
}

/**
 * Builds a pre-filled 1-click GitHub Pull Request creation URL (tokenless, works with SSH-pushed branches).
 */
export function createPullRequest({
  branch,
  title,
  body = '',
  base = 'main',
  issueNumber,
  repo = process.env.GITHUB_REPO || DEFAULT_REPO,
} = {}) {
  const validRepo = validateRepo(repo);
  const validHead = validateBranchName(branch, 'branch');
  const validBase = validateBranchName(base, 'base');

  if (validHead === validBase) {
    throw new Error(`Head branch "${validHead}" must be different from base branch "${validBase}".`);
  }

  if (typeof title !== 'string' || !title.trim()) {
    throw new Error('title must be a non-empty string.');
  }
  const trimmedTitle = title.trim();
  if (trimmedTitle.length > MAX_PR_TITLE_LENGTH) {
    throw new Error(`title must not exceed ${MAX_PR_TITLE_LENGTH} characters.`);
  }

  if (typeof body !== 'string') {
    throw new Error('body must be a string.');
  }

  let finalBody = body.trim();
  if (issueNumber !== undefined && issueNumber !== null) {
    if (!Number.isSafeInteger(issueNumber) || issueNumber <= 0) {
      throw new Error('issueNumber must be a positive integer when provided.');
    }
    const closesPattern = new RegExp(`\\b(?:closes|fixes|resolves)\\s+#${issueNumber}\\b`, 'i');
    if (!closesPattern.test(finalBody)) {
      finalBody = finalBody ? `${finalBody}\n\nCloses #${issueNumber}` : `Closes #${issueNumber}`;
    }
  }

  const urlBody =
    finalBody.length > MAX_PR_BODY_URL_LENGTH
      ? `${finalBody.slice(0, MAX_PR_BODY_URL_LENGTH - 3)}...`
      : finalBody;

  const params = new URLSearchParams({
    quick_pull: '1',
    title: trimmedTitle,
  });
  if (urlBody) {
    params.set('body', urlBody);
  }

  const pullRequestUrl = `https://github.com/${validRepo}/compare/${encodeBranchPath(validBase)}...${encodeBranchPath(validHead)}?${params.toString()}`;

  return {
    repo: validRepo,
    base: validBase,
    head: validHead,
    title: trimmedTitle,
    body: finalBody,
    mode: 'compare_url',
    pullRequestUrl,
  };
}
