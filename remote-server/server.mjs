import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.dirname(fileURLToPath(import.meta.url));
const publicRoot = path.join(root, 'public');
const dataRoot = path.resolve(process.env.CHAT_ADMIN_DATA_DIR || path.join(root, 'data'));
const mediaRoot = path.join(dataRoot, 'media');
const backupRoot = path.join(dataRoot, 'backups');
const archivePath = path.join(dataRoot, 'archive.json');
const settingsPath = path.join(dataRoot, 'settings.json');
const initialArchivePath = path.join(root, '..', 'assets', 'imports', 'leiguangguang-chat-record.json');
const bundledAssetsRoot = path.join(root, '..');
const port = numberInRange(process.env.PORT, 8787, 1, 65535);
const host = process.env.HOST || '127.0.0.1';
const sessions = new Map();
const attempts = new Map();
const maxBodyBytes = 12 * 1024 * 1024;

const bootstrapCredentials = bootstrap();
const settings = readJson(settingsPath);

const server = http.createServer(async (request, response) => {
  try {
    setSecurityHeaders(response);
    const url = new URL(request.url || '/', `http://${request.headers.host || 'localhost'}`);
    if (request.method === 'OPTIONS') return send(response, 204, '');

    if (url.pathname === '/health') {
      return json(response, 200, { ok: true, service: 'local-chat-remote-admin' });
    }
    if (url.pathname === '/api/admin/login' && request.method === 'POST') {
      return adminLogin(request, response);
    }
    if (url.pathname === '/api/admin/logout' && request.method === 'POST') {
      sessions.delete(sessionToken(request));
      return send(response, 204, '', { 'Set-Cookie': expiredCookie() });
    }
    if (url.pathname === '/api/admin/session' && request.method === 'GET') {
      return json(response, 200, { authenticated: isAdmin(request) });
    }
    if (url.pathname === '/api/admin/archive') {
      if (!isAdmin(request)) return json(response, 401, { error: '请先登录' });
      if (request.method === 'GET') return getAdminArchive(response);
      if (request.method === 'PUT') return putAdminArchive(request, response);
    }
    if (url.pathname === '/api/admin/media' && request.method === 'POST') {
      if (!isAdmin(request)) return json(response, 401, { error: '请先登录' });
      return uploadMedia(request, response);
    }
    if (url.pathname === '/api/admin/backups' && request.method === 'GET') {
      if (!isAdmin(request)) return json(response, 401, { error: '请先登录' });
      return json(response, 200, { backups: listBackups() });
    }
    if (url.pathname === '/api/sync/archive' && request.method === 'GET') {
      if (!isDevice(request)) return json(response, 401, { error: '设备同步密钥无效' });
      const archive = readJson(archivePath);
      const etag = `"${archive.remoteVersion}"`;
      if (request.headers['if-none-match'] === etag) return send(response, 304, '');
      return json(response, 200, syncEnvelope(archive), { ETag: etag, 'Cache-Control': 'no-store' });
    }
    if (url.pathname.startsWith('/media/') && request.method === 'GET') {
      if (!isAdmin(request) && !isDevice(request)) {
        return json(response, 401, { error: '无权读取媒体文件' });
      }
      return serveMedia(url.pathname, response);
    }
    if (url.pathname.startsWith('/bundled-assets/assets/') && request.method === 'GET') {
      if (!isAdmin(request)) return json(response, 401, { error: '请先登录' });
      return serveBundledAsset(url.pathname, response);
    }
    if (url.pathname.startsWith('/api/')) return json(response, 404, { error: '接口不存在' });
    return servePublic(url.pathname, response);
  } catch (error) {
    const status = error.statusCode || 500;
    if (status >= 500) console.error(error);
    return json(response, status, { error: status >= 500 ? '服务器处理失败' : error.message });
  }
});

server.listen(port, host, () => {
  console.log(`远程聊天管理后台：http://${host === '0.0.0.0' ? '127.0.0.1' : host}:${port}`);
  console.log(`管理密码：${bootstrapCredentials?.adminPassword || '已由环境变量配置或沿用现有设置'}`);
  console.log(`设备同步密钥：${bootstrapCredentials?.deviceToken || '已由环境变量配置或沿用现有设置'}`);
  if (bootstrapCredentials) {
    console.log('首次登录后请妥善保存以上凭据；重启不会改变。');
  }
});

function bootstrap() {
  for (const directory of [dataRoot, mediaRoot, backupRoot]) fs.mkdirSync(directory, { recursive: true });
  if (!fs.existsSync(archivePath)) {
    const initial = readJson(initialArchivePath);
    initial.remoteVersion = 1;
    initial.remoteUpdatedAt = new Date().toISOString();
    writeJsonAtomic(archivePath, initial);
  }
  if (!fs.existsSync(settingsPath)) {
    const adminPassword = process.env.ADMIN_PASSWORD || randomSecret(15);
    const deviceToken = process.env.DEVICE_TOKEN || randomSecret(32);
    writeJsonAtomic(settingsPath, {
      adminPasswordHash: hashSecret(adminPassword),
      deviceTokenHash: hashSecret(deviceToken),
      createdAt: new Date().toISOString(),
    });
    return { adminPassword, deviceToken };
  }
  return null;
}

async function adminLogin(request, response) {
  const client = request.socket.remoteAddress || 'unknown';
  const current = attempts.get(client) || { count: 0, blockedUntil: 0 };
  if (Date.now() < current.blockedUntil) return json(response, 429, { error: '尝试次数过多，请稍后再试' });
  const body = await readBodyJson(request);
  const valid = verifySecret(String(body.password || ''), process.env.ADMIN_PASSWORD
    ? hashSecret(process.env.ADMIN_PASSWORD)
    : settings.adminPasswordHash);
  if (!valid) {
    current.count += 1;
    if (current.count >= 6) {
      current.blockedUntil = Date.now() + 10 * 60 * 1000;
      current.count = 0;
    }
    attempts.set(client, current);
    return json(response, 401, { error: '管理密码错误' });
  }
  attempts.delete(client);
  const token = randomSecret(32);
  sessions.set(token, { expiresAt: Date.now() + 12 * 60 * 60 * 1000 });
  return json(response, 200, { ok: true }, { 'Set-Cookie': sessionCookie(token, request) });
}

function getAdminArchive(response) {
  const archive = readJson(archivePath);
  return json(response, 200, {
    archive,
    version: archive.remoteVersion,
    updatedAt: archive.remoteUpdatedAt,
  });
}

async function putAdminArchive(request, response) {
  const body = await readBodyJson(request);
  const incoming = body.archive;
  validateArchive(incoming);
  const previous = readJson(archivePath);
  if (body.expectedVersion != null && Number(body.expectedVersion) !== Number(previous.remoteVersion)) {
    return json(response, 409, { error: '服务器数据已被其他页面修改，请刷新后重试' });
  }
  const now = new Date();
  const next = structuredClone(incoming);
  next.schemaVersion = 1;
  next.remoteVersion = Number(previous.remoteVersion || 0) + 1;
  next.remoteUpdatedAt = now.toISOString();
  const backupName = `${timestampName(now)}-v${previous.remoteVersion || 1}.json`;
  writeJsonAtomic(path.join(backupRoot, backupName), previous);
  writeJsonAtomic(archivePath, next);
  return json(response, 200, { ok: true, version: next.remoteVersion, updatedAt: next.remoteUpdatedAt });
}

async function uploadMedia(request, response) {
  const body = await readBodyJson(request);
  const mimeType = String(body.mimeType || '').toLowerCase();
  const extensions = {
    'image/jpeg': '.jpg',
    'image/png': '.png',
    'image/webp': '.webp',
    'image/gif': '.gif',
  };
  const extension = extensions[mimeType];
  if (!extension) throw clientError('仅支持 JPG、PNG、WebP 或 GIF 图片');
  const encoded = String(body.data || '').replace(/^data:[^;]+;base64,/, '');
  const bytes = Buffer.from(encoded, 'base64');
  if (!bytes.length || bytes.length > 8 * 1024 * 1024) throw clientError('图片为空或超过 8 MB');
  const id = `${Date.now()}-${crypto.randomBytes(8).toString('hex')}${extension}`;
  fs.writeFileSync(path.join(mediaRoot, id), bytes, { flag: 'wx' });
  return json(response, 201, { path: `/media/${id}`, bytes: bytes.length, mimeType });
}

function validateArchive(archive) {
  if (!archive || typeof archive !== 'object' || Array.isArray(archive)) throw clientError('archive 必须是对象');
  if (!Array.isArray(archive.conversations) || archive.conversations.length > 500) {
    throw clientError('conversations 必须是数组且不能超过 500 个');
  }
  if (String(archive.accountName || '').trim().length > 80) throw clientError('个人名字过长');
  let messageCount = 0;
  for (const [index, conversation] of archive.conversations.entries()) {
    if (!conversation || typeof conversation !== 'object') throw clientError(`第 ${index + 1} 个会话无效`);
    if (!String(conversation.name || '').trim()) throw clientError(`第 ${index + 1} 个会话缺少名字`);
    if (!Array.isArray(conversation.messages) || !conversation.messages.length) {
      throw clientError(`会话“${conversation.name}”至少需要一条消息`);
    }
    messageCount += conversation.messages.length;
    for (const message of conversation.messages) {
      if (!message || typeof message !== 'object') throw clientError(`会话“${conversation.name}”包含无效消息`);
      const kind = String(message.kind || 'text');
      if (!['text', 'image', 'voice', 'file', 'system'].includes(kind)) throw clientError(`不支持的消息类型：${kind}`);
      if (kind !== 'system' && !String(message.content || '').trim()) throw clientError('普通消息内容不能为空');
    }
  }
  if (messageCount > 200000) throw clientError('消息总数不能超过 200000 条');
}

function syncEnvelope(archive) {
  return {
    version: archive.remoteVersion,
    updatedAt: archive.remoteUpdatedAt,
    archive,
  };
}

function listBackups() {
  return fs.readdirSync(backupRoot)
    .filter((name) => name.endsWith('.json'))
    .sort().reverse().slice(0, 50)
    .map((name) => ({ name, bytes: fs.statSync(path.join(backupRoot, name)).size }));
}

function serveMedia(urlPath, response) {
  const name = path.basename(decodeURIComponent(urlPath));
  const file = path.join(mediaRoot, name);
  if (!fs.existsSync(file)) return json(response, 404, { error: '媒体文件不存在' });
  const type = mimeFor(file);
  response.writeHead(200, { 'Content-Type': type, 'Content-Length': fs.statSync(file).size, 'Cache-Control': 'private, max-age=86400' });
  fs.createReadStream(file).pipe(response);
}

function serveBundledAsset(urlPath, response) {
  const relative = decodeURIComponent(urlPath).replace(/^\/bundled-assets\//, '');
  const file = path.resolve(bundledAssetsRoot, relative);
  const allowedRoot = path.resolve(bundledAssetsRoot, 'assets');
  if (!file.startsWith(allowedRoot + path.sep) || !fs.existsSync(file)) {
    return json(response, 404, { error: '内置资源不存在' });
  }
  response.writeHead(200, {
    'Content-Type': mimeFor(file),
    'Content-Length': fs.statSync(file).size,
    'Cache-Control': 'private, max-age=3600',
  });
  fs.createReadStream(file).pipe(response);
}

function servePublic(urlPath, response) {
  const relative = urlPath === '/' ? 'index.html' : decodeURIComponent(urlPath).replace(/^\/+/, '');
  const file = path.resolve(publicRoot, relative);
  if (!file.startsWith(publicRoot + path.sep) && file !== path.join(publicRoot, 'index.html')) return json(response, 403, { error: '禁止访问' });
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) return send(response, 404, 'Not Found');
  response.writeHead(200, { 'Content-Type': mimeFor(file), 'Content-Length': fs.statSync(file).size, 'Cache-Control': 'no-store' });
  fs.createReadStream(file).pipe(response);
}

function isAdmin(request) {
  const token = sessionToken(request);
  const session = sessions.get(token);
  if (!session || session.expiresAt < Date.now()) {
    if (token) sessions.delete(token);
    return false;
  }
  session.expiresAt = Date.now() + 12 * 60 * 60 * 1000;
  return true;
}

function isDevice(request) {
  const value = String(request.headers.authorization || '').replace(/^Bearer\s+/i, '');
  const expectedHash = process.env.DEVICE_TOKEN ? hashSecret(process.env.DEVICE_TOKEN) : settings.deviceTokenHash;
  return value.length >= 20 && verifySecret(value, expectedHash);
}

function sessionToken(request) {
  const cookie = String(request.headers.cookie || '').split(';').map((item) => item.trim());
  return cookie.find((item) => item.startsWith('chat_admin_session='))?.split('=')[1] || '';
}

function sessionCookie(token, request) {
  const secure = String(request.headers['x-forwarded-proto'] || '').toLowerCase() === 'https';
  return `chat_admin_session=${token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=43200${secure ? '; Secure' : ''}`;
}

function expiredCookie() {
  return 'chat_admin_session=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0';
}

async function readBodyJson(request) {
  const chunks = [];
  let total = 0;
  for await (const chunk of request) {
    total += chunk.length;
    if (total > maxBodyBytes) throw Object.assign(new Error('请求内容过大'), { statusCode: 413 });
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}');
  } catch {
    throw clientError('JSON 格式不正确');
  }
}

function setSecurityHeaders(response) {
  response.setHeader('X-Content-Type-Options', 'nosniff');
  response.setHeader('X-Frame-Options', 'DENY');
  response.setHeader('Referrer-Policy', 'no-referrer');
  response.setHeader('Content-Security-Policy', "default-src 'self'; img-src 'self' data: blob:; style-src 'self'; script-src 'self'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'");
}

function send(response, status, body, headers = {}) {
  if (response.headersSent) return;
  response.writeHead(status, headers);
  response.end(body);
}

function json(response, status, value, headers = {}) {
  const body = JSON.stringify(value);
  send(response, status, body, { 'Content-Type': 'application/json; charset=utf-8', 'Content-Length': Buffer.byteLength(body), ...headers });
}

function hashSecret(value) {
  const salt = crypto.createHash('sha256').update('local-chat-remote-admin-v1').digest();
  return crypto.scryptSync(String(value), salt, 32).toString('hex');
}

function verifySecret(value, expectedHash) {
  const actual = Buffer.from(hashSecret(value), 'hex');
  const expected = Buffer.from(String(expectedHash || ''), 'hex');
  return actual.length === expected.length && crypto.timingSafeEqual(actual, expected);
}

function randomSecret(bytes) {
  return crypto.randomBytes(bytes).toString('base64url');
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

function writeJsonAtomic(file, value) {
  const temporary = `${file}.${process.pid}.${Date.now()}.tmp`;
  fs.writeFileSync(temporary, `${JSON.stringify(value, null, 2)}\n`, { encoding: 'utf8', mode: 0o600 });
  fs.renameSync(temporary, file);
}

function timestampName(date) {
  return date.toISOString().replace(/[:.]/g, '-');
}

function numberInRange(value, fallback, minimum, maximum) {
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed >= minimum && parsed <= maximum ? parsed : fallback;
}

function clientError(message) {
  return Object.assign(new Error(message), { statusCode: 400 });
}

function mimeFor(file) {
  const extension = path.extname(file).toLowerCase();
  return ({
    '.html': 'text/html; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png',
    '.webp': 'image/webp', '.gif': 'image/gif', '.svg': 'image/svg+xml',
  })[extension] || 'application/octet-stream';
}

export { server };
