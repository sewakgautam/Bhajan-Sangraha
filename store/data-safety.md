# Data safety answers for Play Console

For version 1.0.2 (26) and later. They match https://bhajansangraha.org/privacy
as updated on 23 December 2026. If either changes, change both.

Play Console → Policy and programs → App content → Data safety.

## Data collection and security

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes |
| Which methods of account creation does your app support? | OAuth (Google) |
| Delete account URL | `https://bhajansangraha.org/privacy#delete-account` |
| Can users request that some or all of their data is deleted, without deleting their account? | Yes. URL: the same address |

## Data types

Tick only these. For every one: collected, and **not** processed ephemerally.

| Category | Type | Shared? | Required or optional | Why collected | Why shared |
|---|---|---|---|---|---|
| Location | Approximate location | Yes | Required | Advertising; Analytics; Fraud prevention | The same three |
| Personal info | Name | No | Optional | App functionality; Account management | |
| Personal info | Email address | No | Optional | Account management | |
| Personal info | User IDs | No | Required | App functionality; Analytics; Account management | |
| Personal info | Other info | No | Optional | Account management | |
| App activity | App interactions | Yes | Required | App functionality; Analytics; Advertising; Fraud prevention | Advertising; Analytics; Fraud prevention |
| App activity | Other user-generated content | No | Optional | App functionality | |
| App info and performance | Crash logs | Yes | Required | Analytics; Advertising; Fraud prevention | Advertising; Analytics; Fraud prevention |
| App info and performance | Diagnostics | Yes | Required | Analytics; Advertising; Fraud prevention | Advertising; Analytics; Fraud prevention |
| Device or other IDs | Device or other IDs | Yes | Required | App functionality; Analytics; Developer communications; Advertising; Fraud prevention | Advertising; Analytics; Fraud prevention |

"Fraud prevention" is Play's "Fraud prevention, security, and compliance";
"Advertising" is "Advertising or marketing".

## Where each answer comes from

- **Everything marked shared** is shared by the AdMob SDK, following Google's
  own list: IP address (from which it estimates a rough location), taps and
  video views, crash and performance data, and the advertising ID.
- **Name**: the Google profile name, and the name typed into a mandali.
- **User IDs**: the Firebase account ID. Every installation gets one, so it is
  required even for people who never sign in.
- **Other info**: the link to the Google profile picture.
- **App interactions**: feature counts, reads per bhajan, bookmarks.
- **Other user-generated content**: mandali names, house names, kirtans,
  attendance answers, feedback messages.
- **Crash logs, Diagnostics**: Crashlytics, AdMob, and Google's QR scanner.
- **Device or other IDs**: the notification token, Firebase installation ID,
  Crashlytics ID and advertising ID.
- **Mandali details are not "shared"** in Play's sense: people enter them for
  the others in the mandali to see. Firebase is a service provider, which Play
  does not count as sharing either.

## Leave unticked

Precise location, phone number, address, financial info, health, emails, SMS,
other in-app messages, photos and videos, audio, files, calendar, contacts,
in-app search history (searches stay on the phone), installed apps, web
browsing history.

The camera only reads a mandali's QR code, on the phone; no picture is kept or
sent.

## Also in App content

- **Advertising ID**: yes, the app uses it. Purposes: Advertising or marketing;
  Analytics; Fraud prevention, security, and compliance.
- **Ads**: yes, the app contains ads.
- **Privacy policy**: `https://bhajansangraha.org/privacy`

## Order

1. Deploy the `deleteAccount` function. Without it the button in the app can
   only say that deletion failed.
2. Publish the website, so that the deletion address works.
3. Submit these answers together with the new version.
