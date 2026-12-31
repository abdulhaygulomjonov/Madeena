import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, deleteDoc, serverTimestamp, writeBatch, increment,
} from 'firebase/firestore';

const rulesPath = path.resolve(process.cwd(), '../../firestore.rules');
const rules = fs.readFileSync(rulesPath, 'utf8');

let testEnv;

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'madeena-rules-test',
    firestore: { rules },
  });
});

test.after(async () => {
  await testEnv.cleanup();
});

test.beforeEach(async () => {
  await testEnv.clearFirestore();
});

test('egasi o‘z users/{uid}/tasks hujjatini yozadi, o‘qiydi va o‘chiradi', async () => {
  const db = testEnv.authenticatedContext('userA').firestore();
  const ref = doc(db, 'users/userA/tasks/t1');
  await assertSucceeds(setDoc(ref, {
    id: 't1',
    updatedAt: serverTimestamp(),
    deletedAt: null,
    deviceId: 'dev-1',
    schemaVersion: 1,
    lastOpId: 'op-1',
    payload: { title: 'Bomdod' },
  }));
  const snap = await assertSucceeds(getDoc(ref));
  assert.equal(snap.exists(), true);
  await assertSucceeds(deleteDoc(ref));
});

test('boshqa foydalanuvchi o‘zga users/{uid} ma‘lumotini o‘qiy olmaydi va yoza olmaydi', async () => {
  const dbA = testEnv.authenticatedContext('userA').firestore();
  const dbB = testEnv.authenticatedContext('userB').firestore();
  const refA = doc(dbA, 'users/userA/tasks/t1');
  await assertSucceeds(setDoc(refA, {
    id: 't1',
    updatedAt: serverTimestamp(),
    deletedAt: null,
    deviceId: 'dev-1',
    schemaVersion: 1,
    lastOpId: 'op-1',
    payload: { title: 'Maxfiy' },
  }));

  await assertFails(getDoc(doc(dbB, 'users/userA/tasks/t1')));
  await assertFails(setDoc(doc(dbB, 'users/userA/tasks/t1'), {
    id: 't1',
    updatedAt: serverTimestamp(),
    deletedAt: null,
    deviceId: 'dev-b',
    schemaVersion: 1,
    lastOpId: 'op-2',
    payload: { title: 'Buzildi' },
  }));
});

test('mehmon (unauthenticated) users/{uid} ga kira olmaydi', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'users/userA/tasks/t1')));
  await assertFails(setDoc(doc(db, 'users/userA/tasks/t1'), {
    id: 't1',
    updatedAt: serverTimestamp(),
    deviceId: 'dev-1',
    schemaVersion: 1,
  }));
});

test('ruxsatsiz kolleksiya, noto‘g‘ri maydon va PIN (tracker-auth) rad etiladi', async () => {
  const db = testEnv.authenticatedContext('userA').firestore();
  await assertFails(setDoc(doc(db, 'users/userA/secrets/s1'), {
    id: 's1',
    updatedAt: serverTimestamp(),
    deviceId: 'dev-1',
    schemaVersion: 1,
    payload: {},
  }));
  await assertFails(setDoc(doc(db, 'users/userA/prefs/tracker-auth'), {
    id: 'tracker-auth',
    updatedAt: serverTimestamp(),
    deviceId: 'dev-1',
    schemaVersion: 1,
    payload: { hash: 'secret' },
  }));
  await assertFails(setDoc(doc(db, 'users/userA/tasks/t2'), {
    id: 't2',
    updatedAt: serverTimestamp(),
    deviceId: 'dev-1',
    schemaVersion: 1,
    extraField: 'taqiqlangan',
    payload: {},
  }));
});

test('juda katta payload rad etiladi', async () => {
  const db = testEnv.authenticatedContext('userA').firestore();
  const record = (j) => ({
    id: 'meta1',
    updatedAt: serverTimestamp(),
    deviceId: 'dev-1',
    schemaVersion: 1,
    payload: { j },
  });
  await assertSucceeds(setDoc(doc(db, 'users/userA/meta/meta1'), record('x'.repeat(1000))));
  await assertFails(setDoc(doc(db, 'users/userA/meta/meta1'), record('x'.repeat(900001))));
});

test('hadis qoralamasi yashirin, e‘lon qilingani ochiq, oddiy foydalanuvchi yoza olmaydi', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    // ctx.firestore() faqat bir marta chaqiriladi: qayta chaqirish sozlamalarni
    // ishga tushgan Firestore'ga yana qo'llab, failed-precondition beradi.
    const adminDb = ctx.firestore();
    await setDoc(doc(adminDb, 'hadiths/draft'), { published: false });
    await setDoc(doc(adminDb, 'hadiths/pub'), { published: true });
  });
  const db = testEnv.authenticatedContext('userA').firestore();
  await assertFails(getDoc(doc(db, 'hadiths/draft')));
  await assertSucceeds(getDoc(doc(db, 'hadiths/pub')));
  await assertFails(setDoc(doc(db, 'hadiths/pub'), { published: false }));
});

test('oddiy foydalanuvchi promo kod yarata olmaydi', async () => {
  const db = testEnv.authenticatedContext('userA').firestore();
  await assertFails(setDoc(doc(db, 'promos/BEPUL'), { uses: 0, active: true }));
});

test('xato hisoboti: noto‘g‘ri ID rad etiladi, o‘qish yopiq', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  const report = {
    appVersion: '1.0.0', platform: 'android', where: 'test', message: 'x', at: serverTimestamp(),
  };
  const day = Math.floor(Date.now() / 86400000);
  await assertSucceeds(setDoc(doc(db, `crash_reports/${day}_1`), report));
  await assertFails(setDoc(doc(db, `crash_reports/${day}_200`), report));
  await assertFails(getDoc(doc(db, `crash_reports/${day}_1`)));
});

test('promo kodni faqat emaili tasdiqlangan foydalanuvchi ishlata oladi', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'promos/SOVGA'), {
      active: true, uses: 0, reward: { stars: 5 }, onlyEmail: 'a@b.uz',
    });
  });
  const redeem = (verified) => {
    const db = testEnv
      .authenticatedContext('userA', { email: 'a@b.uz', email_verified: verified })
      .firestore();
    const batch = writeBatch(db);
    batch.set(doc(db, 'redemptions/SOVGA_userA'), {
      uid: 'userA', code: 'SOVGA', email: 'a@b.uz', reward: { stars: 5 }, at: serverTimestamp(),
    });
    batch.update(doc(db, 'promos/SOVGA'), { uses: increment(1) });
    return batch.commit();
  };
  await assertFails(redeem(false));
  await assertSucceeds(redeem(true));
});
