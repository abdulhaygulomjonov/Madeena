'use strict';
function firestoreStore(db) {
  return {
    async allDevices() {
      const snap = await db.collectionGroup('push_devices').get();
      return snap.docs.map((d) => ({
        uid: d.ref.parent.parent.id,
        ref: d.ref,
        version: d.updateTime,
        token: d.get('token'),
        updatedAt: d.get('updatedAt')?.toMillis() ?? 0,
      }));
    },
    async deleteDevices(list) {
      // Shu orada qayta ro'yxatdan o'tgan hujjat o'chirilmaydi (lastUpdateTime sharti).
      await Promise.allSettled(list.map((d) => d.ref.delete({ lastUpdateTime: d.version })));
    },
    async nicks(uids) {
      const out = new Map();
      for (let i = 0; i < uids.length; i += 300) {
        const refs = uids.slice(i, i + 300).map((u) => db.doc(`leaderboard/${u}`));
        for (const s of await db.getAll(...refs)) if (s.exists) out.set(s.id, s.get('nick'));
      }
      return out;
    },
    async claim(id, doc) {
      const ref = db.doc(`push_messages/${id}`);
      return db.runTransaction(async (tx) => {
        const snap = await tx.get(ref);
        if (snap.exists) return snap.data();
        tx.create(ref, doc);
        return null;
      });
    },
    async finish(id, result) {
      await db.doc(`push_messages/${id}`).update({ status: 'done', result });
    },
  };
}
module.exports = { firestoreStore };
