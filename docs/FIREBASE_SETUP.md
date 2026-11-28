# Group khatma backend

The app uses Firebase Authentication anonymous accounts and Cloud Firestore. Configure the four public Firebase client identifiers through `--dart-define` (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID`); do not add service-account credentials or an admin key to this repository. Enable anonymous sign-in in the intended Firebase project and deploy `firestore.rules` only after testing against a staging database. The debug CI build intentionally contains no project configuration; the Khatmas screen reports the missing connection instead of showing pretend participants.

The old November rules are retained in the user's private Library for reference. This implementation uses a new schema with `khatmas/{id}`, `members/{uid}` and `requests/{uid}`. Existing Firestore documents require migration and security review before adopting these rules. Firestore indexes might be required for combined public-room queries.

App functions: create public/private room, join by code (pending request), owner approval or rejection, automatic next-free-part assignment, manual assignment, part completion transaction and owner closure. Deleting a room with descendants, reassignment of already allocated parts, reminders and reading boundary enforcement require further work; closing a room is not deletion.
