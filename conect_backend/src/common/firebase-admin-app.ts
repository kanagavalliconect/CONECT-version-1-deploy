import {
  applicationDefault,
  cert,
  getApps,
  initializeApp,
} from 'firebase-admin/app';

export function getFirebaseAdminApp() {
  const existing = getApps()[0];
  if (existing) return existing;

  const serviceAccountJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  const credential = serviceAccountJson
    ? cert(
        JSON.parse(serviceAccountJson, (_key, value) =>
          typeof value === 'string' && value.includes('\\n')
            ? value.replace(/\\n/g, '\n')
            : value,
        ),
      )
    : applicationDefault();

  return initializeApp({
    credential,
    projectId:
      process.env.FIREBASE_PROJECT_ID ||
      process.env.GCLOUD_PROJECT ||
      'conect-app-9943e',
  });
}
