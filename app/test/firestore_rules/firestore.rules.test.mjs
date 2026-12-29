import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, deleteDoc, serverTimestamp } from 'firebase/firestore';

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
