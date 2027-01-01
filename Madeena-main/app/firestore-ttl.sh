#!/usr/bin/env bash
set -euo pipefail

# Firestore TTL policy is configured separately from security rules.
# Requires: gcloud auth login, an active project, and Firestore admin permissions.
: "${GOOGLE_CLOUD_PROJECT:?Set GOOGLE_CLOUD_PROJECT to the Firebase/GCP project ID}"

for collection in tasks tables dates timeline blocks memos prefs meta counters; do
  echo "Enabling Firestore TTL: collectionGroup=${collection}, field=expireAt"
  gcloud firestore fields ttls update expireAt \
    --collection-group="${collection}" \
    --enable-ttl \
    --database='(default)' \
    --project="${GOOGLE_CLOUD_PROJECT}"
done
