# Firestore rules tests

Run `npm i` once, then `JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 npx firebase-tools emulators:exec --only firestore --project demo-chores "node rules.test.mjs"` from this folder; the emulator needs Java 21 and the script exits non-zero if any case fails.
