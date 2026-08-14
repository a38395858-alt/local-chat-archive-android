const elements = Object.fromEntries([
  'loginShell', 'loginForm', 'password', 'loginError', 'appShell', 'saveStatus',
  'refreshButton', 'saveButton', 'logoutButton', 'accountAvatarButton',
  'accountAvatarInput', 'accountAvatar', 'accountName', 'conversationCount',
  'addConversationButton', 'conversationList', 'emptyState', 'conversationEditor',
  'contactAvatarButton', 'contactAvatarInput', 'contactAvatar', 'contactName',
  'conversationTime', 'deleteConversationButton', 'messageCount', 'addTimeButton',
  'addMessageButton', 'messages', 'conversationItemTemplate', 'messageTemplate', 'toast',
].map((id) => [id, document.getElementById(id)]));

let archive = null;
let version = null;
let selectedConversationId = null;
let dirty = false;
let toastTimer = null;

start();

async function start() {
  bindEvents();
  try {
    const session = await api('/api/admin/session');
    if (session.authenticated) return showApp();
  } catch {}
  showLogin();
}

function bindEvents() {
  elements.loginForm.addEventListener('submit', login);
  elements.refreshButton.addEventListener('click', () => loadArchive(true));
  elements.saveButton.addEventListener('click', saveArchive);
  elements.logoutButton.addEventListener('click', logout);
  elements.accountName.addEventListener('input', () => { archive.accountName = elements.accountName.value; markDirty(); });
  elements.accountAvatarButton.addEventListener('click', () => elements.accountAvatarInput.click());
  elements.accountAvatarInput.addEventListener('change', (event) => uploadAvatar(event, 'account'));
  elements.contactAvatarButton.addEventListener('click', () => elements.contactAvatarInput.click());
  elements.contactAvatarInput.addEventListener('change', (event) => uploadAvatar(event, 'contact'));
  elements.contactName.addEventListener('input', () => {
    const conversation = selectedConversation();
    if (!conversation) return;
    conversation.name = elements.contactName.value;
    markDirty();
    renderConversationList();
  });
  elements.conversationTime.addEventListener('input', () => {
    const conversation = selectedConversation();
    if (!conversation) return;
    conversation.time = elements.conversationTime.value;
    markDirty();
    renderConversationList();
  });
  elements.addConversationButton.addEventListener('click', addConversation);
  elements.deleteConversationButton.addEventListener('click', deleteConversation);
  elements.addMessageButton.addEventListener('click', () => addMessage(false));
  elements.addTimeButton.addEventListener('click', () => addMessage(true));
  window.addEventListener('beforeunload', (event) => {
    if (!dirty) return;
    event.preventDefault();
    event.returnValue = '';
  });
}

async function login(event) {
  event.preventDefault();
  elements.loginError.textContent = '';
  const button = elements.loginForm.querySelector('button');
  button.disabled = true;
  try {
    await api('/api/admin/login', { method: 'POST', body: { password: elements.password.value } });
    elements.password.value = '';
    await showApp();
  } catch (error) {
    elements.loginError.textContent = error.message;
  } finally {
    button.disabled = false;
  }
}

function showLogin() {
  elements.appShell.hidden = true;
  elements.loginShell.hidden = false;
  elements.password.focus();
}

async function showApp() {
  elements.loginShell.hidden = true;
  elements.appShell.hidden = false;
  await loadArchive(false);
}

async function logout() {
  if (dirty && !confirm('还有未保存的修改，确定退出吗？')) return;
  await api('/api/admin/logout', { method: 'POST' });
  archive = null;
  dirty = false;
  showLogin();
}

async function loadArchive(confirmDirty) {
  if (confirmDirty && dirty && !confirm('刷新会丢弃未保存的修改，确定继续吗？')) return;
  setBusy(true, '正在读取服务器数据…');
  try {
    const result = await api('/api/admin/archive');
    archive = result.archive;
    version = result.version;
    dirty = false;
    selectedConversationId = archive.conversations[0]?.id || null;
    elements.accountName.value = archive.accountName || '';
    setImage(elements.accountAvatar, archive.accountAvatar || '/assets/chat_media/my_avatar.png');
    renderConversationList();
    renderSelectedConversation();
    updateSaveStatus();
  } catch (error) {
    if (error.status === 401) return showLogin();
    toast(error.message);
  } finally {
    setBusy(false);
  }
}

async function saveArchive() {
  normalizeArchive();
  const validation = validateArchive();
  if (validation) return toast(validation);
  setBusy(true, '正在发布更新…');
  try {
    const result = await api('/api/admin/archive', {
      method: 'PUT',
      body: { expectedVersion: version, archive },
    });
    version = result.version;
    archive.remoteVersion = result.version;
    archive.remoteUpdatedAt = result.updatedAt;
    dirty = false;
    updateSaveStatus();
    toast('已保存并发布，手机现在可以同步');
  } catch (error) {
    toast(error.message);
    if (error.status === 409) elements.saveStatus.textContent = '服务器已有新版本，请刷新后再修改';
  } finally {
    setBusy(false);
  }
}

function addConversation() {
  const id = `conversation-${Date.now()}`;
  archive.conversations.unshift({
    id,
    name: '新联系人',
    preview: '新会话',
    time: currentTime(),
    avatarColor: '#6D8F78',
    unread: 0,
    messages: [{ id: `message-${Date.now()}`, time: currentTime(), kind: 'text', content: '新消息', isMine: false }],
  });
  selectedConversationId = id;
  markDirty();
  renderConversationList();
  renderSelectedConversation();
  elements.contactName.select();
}

function deleteConversation() {
  const conversation = selectedConversation();
  if (!conversation || !confirm(`确定删除“${conversation.name}”及其全部消息吗？`)) return;
  archive.conversations = archive.conversations.filter((item) => item.id !== conversation.id);
  selectedConversationId = archive.conversations[0]?.id || null;
  markDirty();
  renderConversationList();
  renderSelectedConversation();
}

function addMessage(system) {
  const conversation = selectedConversation();
  if (!conversation) return;
  conversation.messages.push({
    id: `message-${Date.now()}-${Math.random().toString(16).slice(2)}`,
    time: system ? currentDateTimeLabel() : currentTime(),
    kind: system ? 'system' : 'text',
    content: system ? '' : '新消息',
    isMine: false,
  });
  markDirty();
  renderMessages();
  elements.messages.lastElementChild?.scrollIntoView({ behavior: reduceMotion() ? 'auto' : 'smooth', block: 'center' });
}

function renderConversationList() {
  elements.conversationList.replaceChildren();
  elements.conversationCount.textContent = `${archive.conversations.length} 个会话`;
  for (const conversation of archive.conversations) {
    const fragment = elements.conversationItemTemplate.content.cloneNode(true);
    const button = fragment.querySelector('button');
    const image = fragment.querySelector('img');
    const strong = fragment.querySelector('strong');
    const small = fragment.querySelector('small');
    const time = fragment.querySelector('time');
    button.classList.toggle('selected', conversation.id === selectedConversationId);
    strong.textContent = conversation.name || '未命名会话';
    small.textContent = previewFor(conversation.messages.at(-1));
    time.textContent = conversation.time || '';
    setImage(image, conversation.avatarAsset, conversation.name);
    button.addEventListener('click', () => {
      selectedConversationId = conversation.id;
      renderConversationList();
      renderSelectedConversation();
    });
    elements.conversationList.append(fragment);
  }
}

function renderSelectedConversation() {
  const conversation = selectedConversation();
  elements.emptyState.hidden = Boolean(conversation);
  elements.conversationEditor.hidden = !conversation;
  if (!conversation) return;
  elements.contactName.value = conversation.name || '';
  elements.conversationTime.value = conversation.time || '';
  setImage(elements.contactAvatar, conversation.avatarAsset, conversation.name);
  renderMessages();
}

function renderMessages() {
  const conversation = selectedConversation();
  if (!conversation) return;
  elements.messages.replaceChildren();
  elements.messageCount.textContent = `${conversation.messages.length} 条记录`;
  conversation.messages.forEach((message, index) => {
    const fragment = elements.messageTemplate.content.cloneNode(true);
    const card = fragment.querySelector('.message-card');
    const direction = fragment.querySelector('.message-direction');
    const time = fragment.querySelector('.message-time');
    const kind = fragment.querySelector('.message-kind');
    const content = fragment.querySelector('.message-content');
    const mediaRow = fragment.querySelector('.media-row');
    const mediaPreview = fragment.querySelector('.message-media-preview');
    const mediaInput = fragment.querySelector('.message-media-input');
    const mediaButton = fragment.querySelector('.upload-message-media');
    const currentDirection = message.kind === 'system' ? 'system' : message.isMine ? 'mine' : 'other';
    direction.value = currentDirection;
    time.value = message.time || '';
    kind.value = message.kind === 'system' ? 'text' : message.kind || 'text';
    content.value = message.content || '';
    updateCardState(card, message);
    if (message.kind === 'image') {
      mediaRow.hidden = false;
      setImage(mediaPreview, message.mediaAsset);
    }
    direction.addEventListener('change', () => {
      if (direction.value === 'system') {
        message.kind = 'system'; message.content = ''; message.isMine = false;
      } else {
        if (message.kind === 'system') message.kind = 'text';
        message.isMine = direction.value === 'mine';
      }
      markDirty(); renderMessages(); renderConversationList();
    });
    time.addEventListener('input', () => { message.time = time.value; markDirty(); });
    kind.addEventListener('change', () => {
      message.kind = kind.value;
      if (message.kind === 'image' && !message.content) message.content = '图片';
      markDirty(); renderMessages(); renderConversationList();
    });
    content.addEventListener('input', () => {
      message.content = content.value;
      markDirty();
      if (index === conversation.messages.length - 1) renderConversationList();
    });
    fragment.querySelector('.delete-message').addEventListener('click', () => {
      if (conversation.messages.length === 1) return toast('每个会话至少需要保留一条消息');
      conversation.messages.splice(index, 1); markDirty(); renderMessages(); renderConversationList();
    });
    fragment.querySelector('.move-up').addEventListener('click', () => moveMessage(index, -1));
    fragment.querySelector('.move-down').addEventListener('click', () => moveMessage(index, 1));
    mediaButton.addEventListener('click', () => mediaInput.click());
    mediaInput.addEventListener('change', async () => {
      if (!mediaInput.files[0]) return;
      try {
        message.mediaAsset = await uploadFile(mediaInput.files[0]);
        message.kind = 'image'; message.content ||= '图片'; markDirty(); renderMessages();
      } catch (error) { toast(error.message); }
    });
    elements.messages.append(fragment);
  });
}

function moveMessage(index, delta) {
  const messages = selectedConversation().messages;
  const target = index + delta;
  if (target < 0 || target >= messages.length) return;
  [messages[index], messages[target]] = [messages[target], messages[index]];
  markDirty(); renderMessages(); renderConversationList();
}

async function uploadAvatar(event, target) {
  const file = event.target.files[0];
  event.target.value = '';
  if (!file) return;
  try {
    const mediaPath = await uploadFile(file);
    if (target === 'account') {
      archive.accountAvatar = mediaPath;
      setImage(elements.accountAvatar, mediaPath);
    } else {
      const conversation = selectedConversation();
      if (!conversation) return;
      conversation.avatarAsset = mediaPath;
      setImage(elements.contactAvatar, mediaPath);
      renderConversationList();
    }
    markDirty();
    toast('图片已上传，点击“保存并发布”后手机可同步');
  } catch (error) { toast(error.message); }
}

async function uploadFile(file) {
  if (file.size > 8 * 1024 * 1024) throw new Error('图片不能超过 8 MB');
  const data = await fileAsDataUrl(file);
  const result = await api('/api/admin/media', { method: 'POST', body: { mimeType: file.type, data } });
  return result.path;
}

function selectedConversation() {
  return archive?.conversations.find((item) => item.id === selectedConversationId) || null;
}

function normalizeArchive() {
  archive.accountName = String(archive.accountName || '').trim();
  for (const conversation of archive.conversations) {
    conversation.name = String(conversation.name || '').trim();
    const latest = conversation.messages.at(-1);
    conversation.preview = previewFor(latest);
    if (!conversation.time) conversation.time = latest?.time || '';
    for (const message of conversation.messages) {
      message.content = String(message.content || '').trim();
      message.time = String(message.time || '').trim();
    }
  }
}

function validateArchive() {
  if (!archive.accountName) return '请填写个人名字';
  if (!archive.conversations.length) return '至少需要一个会话';
  for (const conversation of archive.conversations) {
    if (!conversation.name) return '联系人或群聊名字不能为空';
    if (!conversation.messages.length) return `会话“${conversation.name}”至少需要一条消息`;
    for (const message of conversation.messages) {
      if (message.kind !== 'system' && !message.content) return `会话“${conversation.name}”中有空消息`;
      if (message.kind === 'image' && !message.mediaAsset) return `会话“${conversation.name}”中有图片尚未上传`;
    }
  }
  return null;
}

function updateCardState(card, message) {
  card.classList.toggle('mine', message.isMine && message.kind !== 'system');
  card.classList.toggle('system', message.kind === 'system');
}

function previewFor(message) {
  if (!message) return '';
  if (message.kind === 'image') return '[图片]';
  if (message.kind === 'file') return `[文件] ${message.content || ''}`;
  if (message.kind === 'voice') return '[语音]';
  if (message.kind === 'system') return '聊天记录';
  return message.content || '';
}

function markDirty() { dirty = true; updateSaveStatus(); }
function updateSaveStatus() {
  elements.saveStatus.textContent = dirty
    ? `有未保存的修改 · 当前服务器版本 ${version ?? '-'}`
    : `已发布版本 ${version ?? '-'} · ${formatDate(archive?.remoteUpdatedAt)}`;
}

function setBusy(busy, message) {
  elements.saveButton.disabled = busy;
  elements.refreshButton.disabled = busy;
  if (message) elements.saveStatus.textContent = message;
}

function setImage(image, value, fallbackText = '聊') {
  if (!value) {
    image.src = placeholderAvatar(fallbackText);
  } else if (String(value).startsWith('assets/')) {
    image.src = `/bundled-assets/${value}`;
  } else {
    image.src = value;
  }
  image.onerror = () => { image.onerror = null; image.src = placeholderAvatar(fallbackText); };
}

function placeholderAvatar(text) {
  const glyph = [...String(text || '聊')][0];
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><rect width="96" height="96" rx="9" fill="#6d8f78"/><text x="48" y="61" text-anchor="middle" font-family="sans-serif" font-size="38" fill="white">${escapeXml(glyph)}</text></svg>`;
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
}

async function api(url, options = {}) {
  const headers = { ...(options.headers || {}) };
  const init = { method: options.method || 'GET', headers, credentials: 'same-origin' };
  if (options.body !== undefined) {
    headers['Content-Type'] = 'application/json';
    init.body = JSON.stringify(options.body);
  }
  const response = await fetch(url, init);
  const value = response.status === 204 ? null : await response.json().catch(() => ({}));
  if (!response.ok) throw Object.assign(new Error(value.error || `请求失败（${response.status}）`), { status: response.status });
  return value;
}

function toast(message) {
  elements.toast.textContent = message;
  elements.toast.classList.add('visible');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => elements.toast.classList.remove('visible'), 2800);
}

function fileAsDataUrl(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.onerror = () => reject(new Error('无法读取图片'));
    reader.readAsDataURL(file);
  });
}

function currentTime() { return new Intl.DateTimeFormat('zh-CN', { hour: '2-digit', minute: '2-digit', hour12: false }).format(new Date()); }
function currentDateTimeLabel() { return new Intl.DateTimeFormat('zh-CN', { year: 'numeric', month: 'long', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false }).format(new Date()); }
function formatDate(value) { return value ? new Date(value).toLocaleString('zh-CN', { hour12: false }) : '尚未保存'; }
function reduceMotion() { return matchMedia('(prefers-reduced-motion: reduce)').matches; }
function escapeXml(value) { return value.replace(/[<>&'\"]/g, (character) => ({ '<': '&lt;', '>': '&gt;', '&': '&amp;', "'": '&apos;', '"': '&quot;' })[character]); }
