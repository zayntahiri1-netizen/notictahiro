# Google Play Data Safety — LIVE FORM vs. WHAT THE APP DOES

Version: **1.12.0** · checked against the Play Console CSV export on
**28 Nov 2026** (`data_safety_export_3.csv`, 782 rows)

> ⚠️ The previous version of this file described the form from memory and
> claimed it answered "Audio files: No" and "Financial info: No". The first
> was wrong. The live form **does** declare audio recordings. A compliance
> violation was reported from this file that did not exist in the Console.
> Everything below is read out of the export, not assumed.

## What the live form actually declares

| Category | Declared | Collected | Shared | Ephemeral | Purpose |
|---|---|---|---|---|---|
| Audio → Voice recordings | ✅ | ✅ | — | No | App functionality |
| Audio → Music files | ✅ | ✅ | — | No | App functionality |
| Audio → Other audio files | ✅ | ✅ | — | No | App functionality |
| Photos | ✅ | ✅ | — | No | App functionality |
| Videos | ✅ | ✅ | — | No | App functionality |
| Files and docs | ✅ | ✅ | — | No | App functionality |
| App activity → App interactions | ✅ | ✅ | ✅ | No | Analytics |
| App info → Crash logs | ✅ | ✅ | ✅ | No | Analytics |
| Device or other IDs | ✅ | ✅ | ✅ | No | Advertising |
| **Financial → Other financial info** | ❌ | ❌ | ❌ | ❌ | **the one gap** |
| Personal info · Contacts · Location · Health · Messages · Calendar | not declared | — | — | — | not accessed |

Also on file and correct: account creation method **none**
(`PSL_ACM_NONE`), encryption in transit **yes**, data deletion **yes** with
the URL `https://notictahiro.web.app/delete-data`.

## The one thing to add

**Financial info → Other financial info.** The debt, transaction and budget
entries live on the device, but an AI action can include them as context in
the prompt sent to the Edge Function and on to Gemini. The moment that can
happen, the data leaves the device and the answer is Yes.

Set it to:

- Collected: **Yes**
- Shared: **No** (Gemini is a service provider, not a third party)
- Processed ephemerally: **Yes**
- Required or optional: **Optional** (only when the user taps an AI action)
- Purpose: **App functionality**

## Two inaccuracies that are not violations

**Over-declaration.** Music files, Other audio files and Videos are
declared as collected. Nothing in the code collects them — the only audio
the app handles is voice notes it records itself, and there is no video
path at all. Over-declaring is not a policy breach, but it makes the store
page tell users the app collects things it does not, which costs trust for
nothing. Worth trimming to Voice recordings, Photos and Files and docs.

**No ephemeral tick anywhere.** Google's guidance says off-device data
processed ephemerally "needs to be included in your form response" but
"will not be disclosed in your app's Data safety section on Google Play."
Leaving the tick off is the more conservative choice and is allowed — it
just means audio and files appear publicly on the store page when they need
not. Ticking it for Voice recordings, Files and docs and Other financial
info is accurate and shortens the public list.

## One answer that depends on shipping 1.12.0

`DATA_DELETION_YES` is on file, and that answer only became truthful in
**1.11.2**. Before it, the delete button cleared `localStorage` and
`sessionStorage` only, leaving behind every backup (a full JSON copy of the
same data), the `voice-notes` folder, Capacitor `Preferences`, and every
scheduled notification. The in-app deletion now covers all of those behind
a two-step confirmation.

**If a release older than 1.11.2 is still live in production, that
deletion answer is inaccurate right now.**

## Why each shared entry is shared

Only **Device or other IDs**, **App interactions** and **Crash logs** are
shared, all with Google: the Advertising ID for AdMob, and interaction and
crash data for Analytics. Analytics is initialized in two layers — the
native `firebase-analytics` library added by
`android-patches/apply-firebase.sh`, and the web SDK in
`src/utils/firebase.ts`. Removing it means both places.

Gemini is reached through our own Edge Function, on our instructions, for
the single purpose of answering the user's request. That is a service
provider under Google's definition, so AI processing is declared under
collection, never under sharing.

## Not collected, and worth stating plainly

- **Backups** never leave the device. `autoBackup.ts` writes them to the
  app's private storage by default; the user may opt in to the public
  Documents folder, which is still device-local. Android Auto Backup
  excludes the backup and voice-notes folders
  (`android-patches/apply-backup-rules.sh`).
- **IP address hash** — the Edge Function logs a salted hash for rate
  limiting. The salt is fixed, so this is **pseudonymous, not anonymous**,
  and the privacy policy says so. Retained only as long as abuse
  prevention and quota enforcement require.
- **Age signals** — `com.google.android.play:age-signals` returns an age
  range used only to set `tagForUnderAgeOfConsent` and the ad content cap.
  Google's API terms forbid using it "for any other purpose including ...
  advertising, marketing, user profiling, or analytics," and forbid
  long-term storage. Nothing persists it: the snapshot lives in a module
  variable for the session and is never written to disk or sent anywhere.
  It is therefore not collected data and is not declared on this form.

## Still to do by hand in Play Console

1. Add **Other financial info** as above.
2. Optionally trim the over-declared categories and tick ephemeral.
3. **App content → Privacy policy**: `https://notictahiro.web.app/privacy`
4. **Ads**: declare *Contains ads*.
5. **Foreground service** (`specialUse`, the floating bubble): confirm the
   declaration and demo video are on file.
6. **Trader status** (DSA): complete the declaration.
7. `app-ads.txt` must be reachable at the developer website set in AdMob.

## Keep in sync

If Firebase Auth or cloud sync is ever added, declare user IDs and
user-generated content as **collected and stored**, drop the ephemeral tick
for anything persisted server-side, and keep the encryption and deletion
answers truthful.
