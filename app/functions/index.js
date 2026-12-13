'use strict';
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const core = require('./core');
const { firestoreStore } = require('./store');

initializeApp();
// Admin panel ham shu hududni ishlatadi (docs/admin/index.html: FUNCTIONS_REGION).
const options = { region: 'us-central1', maxInstances: 2, timeoutSeconds: 300 };

const wrap = (fn) => onCall(options, async (request) => {
  try {
    return await fn(request, firestoreStore(getFirestore()));
  } catch (e) {
    if (e instanceof core.PushError) throw new HttpsError(e.code, e.message);
    console.error('push error', e.code || e.name); // token/matn logga yozilmaydi
    throw new HttpsError('internal', 'Server xatosi');
  }
});

exports.listPushRecipients = wrap(async (r, store) => ({
  items: await core.listRecipients({ auth: r.auth, store }),
}));
exports.sendPush = wrap((r, store) =>
  core.sendPush({ auth: r.auth, data: r.data, store, messaging: getMessaging() }));
