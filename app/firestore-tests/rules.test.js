const test = require('node:test');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, deleteDoc, getDocs, collection, collectionGroup, serverTimestamp } =
  require('firebase/firestore');

let env;
test.before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-madeena',
    firestore: { rules: readFileSync(path.join(__dirname, '../firestore.rules'), 'utf8') },
  });
});
test.after(() => env.cleanup());

const DEV = 'device-0000-0000-0001';
const db = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.uz`, email_verified: true }).firestore();
const ref = (d, uid) => doc(d, `push_users/${uid}/push_devices/${DEV}`);
const data = () => ({ token: 't'.repeat(40), platform: 'android', updatedAt: serverTimestamp() });

test('egasi yozadi, o‘qiydi, o‘chiradi', async () => {
  const d = db('alice');
  await assertSucceeds(setDoc(ref(d, 'alice'), data()));
  await assertSucceeds(getDoc(ref(d, 'alice')));
  await assertSucceeds(deleteDoc(ref(d, 'alice')));
});

test('boshqa foydalanuvchi va mehmon token bilan ishlay olmaydi', async () => {
  await assertSucceeds(setDoc(ref(db('alice'), 'alice'), data()));
  for (const d of [db('bob'), env.unauthenticatedContext().firestore()]) {
    await assertFails(getDoc(ref(d, 'alice')));
    await assertFails(setDoc(ref(d, 'alice'), data()));
    await assertFails(deleteDoc(ref(d, 'alice')));
  }
});

test('ro‘yxat va jurnal client uchun yopiq', async () => {
  const d = db('alice');
  await assertFails(getDocs(collection(d, 'push_users/alice/push_devices')));
  await assertFails(getDocs(collectionGroup(d, 'push_devices')));
  await assertFails(getDoc(doc(d, 'push_messages/x')));
  await assertFails(setDoc(doc(d, 'push_messages/x'), { status: 'done' }));
});

test('ortiqcha maydon yoki soxta vaqt rad etiladi', async () => {
  const d = db('alice');
  await assertFails(setDoc(ref(d, 'alice'), { ...data(), email: 'a@x.uz' }));
  await assertFails(setDoc(ref(d, 'alice'), { ...data(), updatedAt: new Date(0) }));
});
