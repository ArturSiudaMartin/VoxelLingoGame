# Google sign-in and online progress

People can sign in with Google on Android, and their progress follows them to
a new phone. It runs on a Firebase project that you own. The free Spark plan
is enough to start with and needs no card.

Until `lib/services/cloud/cloud_config.dart` is filled in, the Google button
and the "Your progress" card in Settings stay hidden.

## Setting it up

1. **Get your signing fingerprint.** In PowerShell:

   ```powershell
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android
   ```

   Copy the line that starts with `SHA1:`.
2. **Make the project.** At <https://console.firebase.google.com>, create a
   project called Voxel Lingo. You can turn Google Analytics off.
3. **Add the Android app.** Package name `com.voxellingo.voxel_lingo`, and
   paste the SHA-1. Skip the steps about editing Gradle files.
4. **Turn on Google.** In Authentication → Sign-in method, enable Google and
   choose your support email.
5. **Make the database.** In Firestore Database, create one in production
   mode. Choose a location near your learners, because it can't be changed
   later. On the Rules tab, replace everything with `firestore.rules` from
   this project and press Publish.
6. **Download the settings.** In Project settings → Your apps, download
   `google-services.json`. Do this after step 4, or the last value is missing.
7. **Copy five values** into `lib/services/cloud/cloud_config.dart`:

   | In `cloud_config.dart` | In `google-services.json` |
   |---|---|
   | `projectId` | `project_info` → `project_id` |
   | `messagingSenderId` | `project_info` → `project_number` |
   | `androidAppId` | `client_info` → `mobilesdk_app_id` |
   | `androidApiKey` | `api_key` → `current_key` |
   | `googleWebClientId` | the `client_id` next to `"client_type": 3` |

These values are inside every copy of the app, so they aren't secret. The
rules from step 5 are what keep people's progress private.

## If it doesn't work

- **The account picker closes and nothing happens:** the SHA-1 or package name
  in Firebase doesn't match the app, or `googleWebClientId` isn't the
  `client_type` 3 one.
- **"Couldn't reach your saved progress":** the phone is offline, the database
  hasn't been made, or the rules weren't published.

## What is stored

One document per person: display name, character, settings, level, finished
conversations with their scores, and badges. Firebase keeps the Google name
and email address with the sign-in. What people say in conversations is not
sent there. "Delete online copy" in Settings removes both the document and the
sign-in.

The phone always keeps its own copy, so the app works offline. When two phones
differ, stations, badges and clothes add up, and the latest change to the
language, character or settings wins.
