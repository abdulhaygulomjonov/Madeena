'use strict';
// Sof mantiq: Firestore va FCM tashqaridan beriladi, shuning uchun emulatorsiz test qilinadi.
const crypto = require('node:crypto');

const ADMIN_EMAIL = 'abdulkhay.gulomjonov@gmail.com';
const MAX_TITLE = 65;
const MAX_BODY = 500;
const MAX_SELECTED = 1000;
const BATCH = 500; // FCM multicast chegarasi
const STALE_MS = 270 * 24 * 3600 * 1000; // FCM eskirgan token muddati
const DEAD = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

class PushError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}

function assertAdmin(auth) {
  if (!auth) throw new PushError('unauthenticated', 'Avval kiring');
  const t = auth.token || {};
  if (t.email_verified !== true || t.email !== ADMIN_EMAIL) {
    throw new PushError('permission-denied', 'Faqat admin uchun');
  }
}

function text(value, max, name) {
  const s = typeof value === 'string' ? value.trim() : '';
  if (!s || [...s].length > max) {
    throw new PushError('invalid-argument', `${name}: 1–${max} belgi bo‘lishi kerak`);
  }
  return s;
}

function validate(data) {
  const d = data || {};
  if (typeof d.requestId !== 'string' || !/^[A-Za-z0-9-]{16,64}$/.test(d.requestId)) {
    throw new PushError('invalid-argument', 'requestId yaroqsiz');
  }
  const out = {
    requestId: d.requestId,
    title: text(d.title, MAX_TITLE, 'Sarlavha'),
    body: text(d.body, MAX_BODY, 'Matn'),
    all: d.all === true,
    recipients: [],
  };
  if (!out.all) {
    const r = Array.isArray(d.recipients) ? d.recipients : [];
    if (!r.length || r.length > MAX_SELECTED ||
        !r.every((x) => typeof x === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(x))) {
      throw new PushError('invalid-argument', `Qabul qiluvchi tanlang (ko‘pi bilan ${MAX_SELECTED})`);
    }
    out.recipients = [...new Set(r)].sort();
  }
  return out;
}

/** Eskirganlarni ajratadi va bir xil tokenning faqat eng yangisini qoldiradi. */
function splitDevices(devices, now) {
  const live = new Map();
  const dead = [];
  for (const d of [...devices].sort((a, b) => b.updatedAt - a.updatedAt)) {
    if (now - d.updatedAt > STALE_MS || live.has(d.token)) dead.push(d);
    else live.set(d.token, d);
  }
  return { live: [...live.values()], dead };
}

function safeName(uid, nick) {
  const n = String(nick || '').trim();
  // Laqab o'rniga email yoki telefon yozilgan bo'lsa ko'rsatilmaydi.
  if (n && !n.includes('@') && !/(\d[\s()+-]*){7,}/.test(n)) return n.slice(0, 24);
  const h = crypto.createHash('sha256').update(uid).digest('hex').slice(0, 6).toUpperCase();
  return `Foydalanuvchi ${h}`;
}

async function listRecipients({ auth, store, now = Date.now() }) {
  assertAdmin(auth);
  const { live, dead } = splitDevices(await store.allDevices(), now);
  if (dead.length) await store.deleteDevices(dead);
  const uids = [...new Set(live.map((d) => d.uid))];
  const nicks = await store.nicks(uids);
  return uids
    .map((uid) => ({ id: uid, name: safeName(uid, nicks.get(uid)) }))
    .sort((a, b) => a.name.localeCompare(b.name));
}

async function sendPush({ auth, data, store, messaging, now = Date.now() }) {
  assertAdmin(auth);
  const req = validate(data);
  const hash = crypto.createHash('sha256')
    .update(JSON.stringify([req.title, req.body, req.all, req.recipients])).digest('hex');

  // Atomik "band qilish": takroriy chaqiruv hech qachon qayta yubormaydi.
  const prev = await store.claim(req.requestId, { hash, status: 'sending', createdAt: now });
  if (prev) {
    if (prev.hash !== hash) throw new PushError('already-exists', 'Bu requestId boshqa xabarga ishlatilgan');
    return { duplicate: true, status: prev.status, ...(prev.result || {}) };
  }

  const wanted = new Set(req.recipients);
  const all = await store.allDevices();
  const { live, dead } = splitDevices(all, now);
  const targets = req.all ? live : live.filter((d) => wanted.has(d.uid));
  const reached = new Set(targets.map((d) => d.uid));
  const result = {
    recipients: reached.size,
    skipped: req.all ? 0 : req.recipients.filter((u) => !reached.has(u)).length,
    devices: targets.length,
    success: 0,
    failure: 0,
  };

  for (let i = 0; i < targets.length; i += BATCH) {
    const part = targets.slice(i, i + BATCH);
    try {
      const res = await messaging.sendEachForMulticast({
        tokens: part.map((d) => d.token),
        notification: { title: req.title, body: req.body },
        data: { mid: req.requestId, title: req.title, body: req.body },
        android: {
          priority: 'high',
          notification: { channelId: 'push', tag: req.requestId, icon: 'ic_stat' },
        },
      });
      result.success += res.successCount;
      result.failure += res.failureCount;
      res.responses.forEach((r, j) => {
        if (!r.success && DEAD.has(r.error && r.error.code)) dead.push(part[j]);
      });
    } catch (_) {
      result.failure += part.length;
    }
  }
  await store.finish(req.requestId, result);
  if (dead.length) await store.deleteDevices(dead).catch(() => {});
  return { duplicate: false, status: 'done', ...result };
}

module.exports = {
  ADMIN_EMAIL, MAX_TITLE, MAX_BODY, BATCH, STALE_MS,
  PushError, assertAdmin, validate, safeName, listRecipients, sendPush,
};
