'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const core = require('../core');

const NOW = 1_800_000_000_000;
const admin = { uid: 'a', token: { email: core.ADMIN_EMAIL, email_verified: true } };
const dev = (uid, token, updatedAt = NOW) => ({ uid, token, updatedAt });

function fakes(devices, badTokens = {}) {
  const msgs = new Map();
  const sent = [];
  const store = {
    devices: [...devices],
    async allDevices() { return [...this.devices]; },
    async deleteDevices(list) { this.devices = this.devices.filter((d) => !list.includes(d)); },
    async nicks() { return new Map([['u1', 'Ali'], ['u2', 'x@mail.com']]); },
    async claim(id, doc) { if (msgs.has(id)) return msgs.get(id); msgs.set(id, doc); return null; },
    async finish(id, result) { Object.assign(msgs.get(id), { status: 'done', result }); },
  };
  const messaging = {
    async sendEachForMulticast(m) {
      sent.push(m);
      const responses = m.tokens.map((t) => badTokens[t]
        ? { success: false, error: { code: badTokens[t] } } : { success: true });
      const failureCount = responses.filter((r) => !r.success).length;
      return { responses, failureCount, successCount: responses.length - failureCount };
    },
  };
  return { store, messaging, sent };
}
const msg = (extra) => ({ requestId: 'req-0000-0000-0001', title: 'Salom', body: 'Matn', ...extra });
const send = (f, data, auth = admin) => core.sendPush({ auth, data, ...f, now: NOW });
const three = () => [dev('u1', 't1'), dev('u2', 't2'), dev('u3', 't3')];

test('oddiy, tasdiqlanmagan va kirmagan foydalanuvchi rad etiladi', async () => {
  const bad = [null,
    { token: { email: 'user@mail.com', email_verified: true } },
    { token: { email: core.ADMIN_EMAIL, email_verified: false } }];
  for (const auth of bad) {
    const f = fakes(three());
    await assert.rejects(send(f, msg({ all: true }), auth), core.PushError);
    await assert.rejects(core.listRecipients({ auth, store: f.store }), core.PushError);
    assert.equal(f.sent.length, 0);
  }
});

test('bitta foydalanuvchi', async () => {
  const f = fakes(three());
  const r = await send(f, msg({ recipients: ['u2'] }));
  assert.deepEqual(f.sent[0].tokens, ['t2']);
  assert.equal(r.success, 1);
});

test('bir nechta foydalanuvchi', async () => {
  const f = fakes(three());
  await send(f, msg({ recipients: ['u3', 'u1', 'u1'] }));
  assert.deepEqual(f.sent[0].tokens.sort(), ['t1', 't3']);
});

test('barcha obunachilar, 500 tadan bo‘lib', async () => {
  const f = fakes(Array.from({ length: 1201 }, (_, i) => dev(`u${i}`, `t${i}`)));
  const r = await send(f, msg({ all: true }));
  assert.deepEqual(f.sent.map((m) => m.tokens.length), [500, 500, 201]);
  assert.equal(r.success, 1201);
});

test('bo‘sh recipient va uzun matn rad etiladi', async () => {
  const f = fakes(three());
  await assert.rejects(send(f, msg({ recipients: [] })), /Qabul qiluvchi/);
  await assert.rejects(send(f, msg({ all: true, title: 'x'.repeat(66) })), /Sarlavha/);
  await assert.rejects(send(f, msg({ all: true, body: '  ' })), /Matn/);
  assert.equal(f.sent.length, 0);
});

test('opt-out qilgan (tokeni yo‘q) foydalanuvchiga yuborilmaydi', async () => {
  const f = fakes([dev('u1', 't1')]);
  const r = await send(f, msg({ recipients: ['u2'] }));
  assert.equal(f.sent.length, 0);
  assert.equal(r.skipped, 1);
  assert.equal(r.devices, 0);
});

test('yaroqsiz token tozalanadi, vaqtinchalik xato tozalanmaydi', async () => {
  const f = fakes(three(), {
    t1: 'messaging/registration-token-not-registered',
    t2: 'messaging/internal-error',
  });
  const r = await send(f, msg({ all: true }));
  assert.equal(r.failure, 2);
  assert.deepEqual(f.store.devices.map((d) => d.token), ['t2', 't3']);
});

test('takroriy so‘rov qayta yubormaydi', async () => {
  const f = fakes(three());
  await send(f, msg({ all: true }));
  const again = await send(f, msg({ all: true }));
  assert.equal(again.duplicate, true);
  assert.equal(again.success, 3);
  assert.equal(f.sent.length, 1);
  await assert.rejects(send(f, msg({ all: true, body: 'boshqa' })), /requestId/);
});

test('bir token faqat eng yangi egasiga; eskirgan token o‘chadi', async () => {
  const f = fakes([dev('old', 't1', NOW - 1000), dev('new', 't1'),
    dev('stale', 't9', NOW - core.STALE_MS - 1)]);
  const r = await send(f, msg({ all: true }));
  assert.deepEqual(f.sent[0].tokens, ['t1']);
  assert.equal(r.recipients, 1);
  assert.deepEqual(f.store.devices.map((d) => d.uid), ['new']);
});

test('ro‘yxatda email va uid ko‘rinmaydi', async () => {
  const f = fakes(three());
  const items = await core.listRecipients({ auth: admin, store: f.store, now: NOW });
  const names = items.map((i) => i.name).join('|');
  assert.ok(names.includes('Ali'));
  assert.ok(!names.includes('@'));
  assert.ok(items.every((i) => !i.name.includes(i.id)));
});
