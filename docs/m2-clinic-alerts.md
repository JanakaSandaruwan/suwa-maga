# M2 design — clinic alerts

Draft, 5 Dec 2026. M2, after the hackathon: designed now, not built for the 10 December submission. Builds on the M1 [architecture](architecture.md) and stays on Google technology, except the SMS gateway (Google has no SMS sending service). Requirement ids refer to [requirements-and-ux.md](requirements-and-ux.md).

## The idea

A clinic clerk presses one of four buttons. Within seconds, everyone following that clinic gets a fixed, pre-translated message in their own language, by push or by SMS. No one types anything, and no message is ever written at send time (S4, W3).

Which clinics a person follows stays on their phone. A chronic clinic's name can reveal a health condition, so the server never holds a list of who follows what. The one exception is the SMS path, which needs a phone number and is a separate opt-in.

## Components

```mermaid
flowchart LR
  subgraph Staff["Hospital or MOH office: shared desktop"]
    WEB["Staff web app<br/>Flutter web on Firebase Hosting<br/>clerks · regional office · content owner"]
  end

  subgraph Phone["Patient's phone: Flutter app"]
    FOLLOW[("Followed clinics<br/>on the phone only")]
    PUSH["Push handler<br/>firebase_messaging"]
    REMIND["Day-before reminders<br/>local notifications"]
  end

  subgraph Google["Google Cloud project, same as M1"]
    AUTH["Firebase Auth<br/>staff roles as custom claims"]
    ALERTS["Cloud Run: alerts service<br/>publish · SMS opt-in · reports"]
    FS[("Firestore<br/>clinics · status · publish log<br/>SMS opt-ins · reports")]
    FCM["Firebase Cloud Messaging<br/>a topic per clinic per language"]
    TASKS["Cloud Tasks<br/>SMS send queue"]
    SCHED["Cloud Scheduler<br/>weekly"]
    DENGUE["Cloud Run job: dengue<br/>Gemini reads the MOH list"]
  end

  SMS["SMS gateway<br/>Sri Lankan provider"]

  WEB <-->|"sign in"| AUTH
  WEB -->|"four actions, approvals<br/>+ ID token"| ALERTS
  ALERTS --> FS
  ALERTS -->|"fixed template<br/>in three languages"| FCM
  ALERTS --> TASKS
  TASKS --> SMS
  SCHED --> DENGUE
  DENGUE -->|"draft for approval"| FS
  FCM --> PUSH
  PUSH --> REMIND
  FOLLOW -->|"subscribe, unsubscribe"| FCM
  Phone -->|"read clinic status"| FS
```

| Piece | Technology | Carries |
| --- | --- | --- |
| Staff web app | Flutter web on Firebase Hosting, sharing strings and templates with the app | W1–W6, F6 |
| Staff sign-in | Firebase Auth (phone number or Google account); role and facilities as custom claims; session ends when the tab closes | W1, W6 |
| Alerts service | Cloud Run, Python, Firebase Admin SDK; the only thing that writes to Firestore or sends alerts | S3, S4, S5, W4, F5 |
| Live clinic data | Firestore: public read for schedules and status, no client writes | S3, W5 |
| Push | Firebase Cloud Messaging topics, one per clinic per language | S1, S3, S8 |
| SMS | Cloud Tasks queue, then a Sri Lankan SMS gateway called from Cloud Run | S5 |
| Reminders | Local notifications scheduled on the phone, no server | S6 |
| Dengue alerts | Cloud Scheduler, a Cloud Run job, Gemini on Vertex AI to read the published list, a person approves | S7 |
| Templates | `content/alerts/templates.yaml`, human-translated, versioned in the repo | S4, L5 |

## Publishing an update

```mermaid
sequenceDiagram
  actor C as Clinic clerk
  participant W as Staff web app
  participant A as Cloud Run alerts service
  participant F as Firestore
  participant M as Firebase Cloud Messaging
  participant Q as Cloud Tasks
  participant P as Follower's phone

  C->>W: Tap Cancelled on today's clinic
  W-->>C: Preview of the exact message in Sinhala, Tamil and English
  C->>W: Confirm
  W->>A: Clinic id, date, action, ID token
  A->>A: Check the clerk's role covers this facility
  A->>F: Write the new status and a publish-log entry
  A->>M: Send the template to the clinic's three language topics
  A->>Q: Queue one SMS per opted-in number
  M-->>P: Notification naming the hospital and date, not the clinic type
  P->>F: Read the full status when opened
  A-->>W: Published, with the time
  W-->>C: The row shows what was sent and when (W5)
```

**The clerk's page (W1–W3, W5):**
- After sign-in, one page lists this week's clinics for the clerk's facility. A regional office account sees a facility picker first (W6).
- Each row has exactly four buttons: **Normal**, **Cancelled**, **Moved**, **Doctor changed** (W2).
- **Moved** opens pickers for the new date, time and room. There is no text box anywhere (W3).
- Before sending, a preview shows the exact message in all three languages, so the clerk sees what followers will get.
- After sending, the row shows the action and the time it went out (W5).
- Target: sign-in to sent in about fifteen seconds, with no training.

**On a shared desktop:** the sign-in lasts only for the browser tab and ends after 15 idle minutes. Every publish-log entry records which staff account sent it.

## The patient's side

**Following a clinic (S1, S2, A6):**
- The directory screen gets a **Follow this clinic** button. Following needs an account, so a user who isn't signed in is asked to sign in at that moment, with one line saying why (A6).
- The app stores the follow on the phone (attached to a profile once profiles exist, S2) and subscribes to that clinic's FCM topic in the app's language.
- Changing language moves every subscription to the new language's topics.

**Receiving an alert (S3, S8):**
- Phones are shared, so the lock-screen text names the hospital and the date only, never the clinic type. Opening it shows the full update.
- Every alert carries **Stop these alerts**: one tap unsubscribes from that clinic's topic (S8).
- The app reads the clinic's current status from Firestore when opened, so a missed push is corrected.

**Day-before reminders (S6):** the app already has the clinic's schedule and what to bring. It schedules a local notification for the evening before, with no server involved, so it works offline. A cancelled or moved push reschedules or removes it.

**Clinic tips (H5):** tips are already in the content bundle. The app filters them by followed clinic on the phone; no server needed.

## SMS for phones without data (S5)

- A separate opt-in on the follow screen: "Also send me an SMS". It asks for the phone number (pre-filled if the user signed in by phone) and states that the number will be stored for this purpose only.
- The alerts service stores the number, clinic and language in Firestore. This is the only follower data the server holds.
- On publish, the service queues one Cloud Tasks job per number, so the gateway is called at a steady rate and failed sends retry.
- The SMS uses the same fixed template, with "STOP" instructions to unsubscribe (S8).
- Google has no SMS sending service, so this one piece uses a Sri Lankan SMS gateway. The provider and cost per message are still to be chosen.

## Dengue risk alerts (S7)

1. Cloud Scheduler starts a Cloud Run job each week.
2. The job takes the latest published MOH-area dengue list. If it's a PDF or a table image, Gemini on Vertex AI reads it into rows: MOH area, cases, week.
3. The job saves the rows to Firestore as a **draft**, flagging areas over the alert threshold.
4. The content owner reviews the draft in the staff web app and approves it. Nothing goes out on model output alone.
5. On approval, the alerts service sends the fixed dengue template to each flagged area's topics.

Users opt in by choosing their MOH area from a list, never from GPS.

## Reporting wrong information (F5, F6)

- Every schedule row and tip in the app gets **Report wrong information**, with an optional short note.
- The report goes to the alerts service, which stores the row id, content version and note in Firestore, with no user id.
- The named content owner for that facility or tip sees it in the staff web app and marks it fixed (F6).

## Data and retention

M2 adds the first server-side data. Each collection has a written retention rule, enforced by Firestore TTL policies or a scheduled clean-up job (X4).

| Collection | Holds | Written by | Readable by | Kept for |
| --- | --- | --- | --- | --- |
| `facilities`, `clinics` | Facility details and the weekly clinic schedule | Content owner, through the service | Everyone | Until replaced |
| `clinic_status` | Status per clinic per date, with the moved-to details | Alerts service | Everyone | 90 days after the clinic date |
| `publications` | Who published what, when, and which template | Alerts service | Staff for that facility | 1 year |
| `sms_optins` | Phone number, clinic id, language, consent time | Alerts service | Alerts service only | Until unsubscribe, then deleted at once |
| `dengue_drafts` | Extracted MOH-area rows and approval | Dengue job, content owner | Staff | 1 year |
| `reports` | Row id, content version, note | Alerts service | Content owner | 30 days after it's marked fixed |

Firestore security rules allow public reads of `facilities`, `clinics` and `clinic_status` only. Every write goes through the alerts service.

## Templates (S4)

`content/alerts/templates.yaml` holds one entry per action, each in Sinhala, Tamil and English, human-translated and reviewed like other safety-critical strings (L5, L6). Placeholders are filled only from structured fields: facility name, clinic date, and for **Moved** the new date, time and room. **Doctor changed** never names a doctor. Rendering a template and filling its placeholders is the only text work at send time; nothing is composed.

## Deployment

M2 is the first time the project runs its own code in the cloud and stores real people's data, so it moves to two projects: `suwa-maga-dev` for building and testing, `suwa-maga-prod` for real users. Each holds the same set of services.

```mermaid
flowchart LR
  subgraph GH["GitHub: suwa-maga repo"]
    SRC["server/alerts · server/dengue<br/>web/staff · content/alerts"]
  end

  subgraph Prod["Google Cloud project: suwa-maga-prod"]
    CB["Cloud Build<br/>builds and deploys on a release tag"]
    AR[("Artifact Registry<br/>container images")]
    RUN["Cloud Run: alerts service"]
    JOB["Cloud Run job: dengue"]
    SCHED["Cloud Scheduler<br/>weekly"]
    TASKS["Cloud Tasks<br/>SMS queue"]
    FS[("Firestore")]
    SM[("Secret Manager<br/>SMS gateway key")]
    HOST["Firebase Hosting<br/>staff web app"]
    FCM["Firebase Cloud Messaging"]
    VAI["Vertex AI<br/>Gemini"]
    MON["Cloud Logging + Monitoring<br/>error and delivery alerts"]
  end

  SMS["SMS gateway<br/>Sri Lankan provider"]

  SRC -->|"release tag"| CB
  CB --> AR
  AR --> RUN
  AR --> JOB
  CB -->|"firebase deploy"| HOST
  SCHED --> JOB
  JOB --> VAI
  JOB --> FS
  RUN --> FS
  RUN --> FCM
  RUN --> TASKS
  TASKS -->|"one call per SMS"| RUN
  RUN --> SMS
  SM -.-> RUN
  RUN --> MON
  JOB --> MON
```

| Component | Runs on | Region | Notes |
| --- | --- | --- | --- |
| Alerts service | Cloud Run | `asia-south1` (Mumbai) | Scales to zero; allows only signed-in staff and Cloud Tasks to call it |
| Dengue job | Cloud Run job, started by Cloud Scheduler | `asia-south1` | Runs weekly; its output waits for a person to approve it |
| SMS queue | Cloud Tasks | `asia-south1` | Calls the alerts service once per SMS, at a steady rate, with retries |
| Data | Firestore | `asia-south1` | Security rules: public reads of schedules and status only; TTL policies for retention |
| Staff web app | Firebase Hosting | Global CDN | Flutter web build |
| Push | Firebase Cloud Messaging | Google-managed | iPhone delivery needs an APNs key, so a paid Apple Developer account |
| SMS gateway key | Secret Manager | — | Read by the alerts service at start-up; never in the repo |
| Container images | Artifact Registry | `asia-south1` | Written by Cloud Build |
| Monitoring | Cloud Logging and Monitoring | — | Alerts the team when publishes fail or SMS sends keep retrying |

**Releasing:** a release tag in GitHub starts Cloud Build, which builds the alerts service and the dengue job, pushes the images to Artifact Registry, deploys them to Cloud Run and deploys the staff web app to Firebase Hosting. The same pipeline deploys to `suwa-maga-dev` from the main branch, so every change runs there first.

**Service accounts:** the alerts service, the dengue job and Cloud Build each run as their own service account with only the roles they need (for example, only the dengue job may call Vertex AI, and only the alerts service may read the SMS gateway secret).

## What M1 already provides

- The Google Cloud project, Firebase Auth and App Check. The alerts service is the project's first Cloud Run service.
- The directory rows in `content/directory/`, which become the starting `facilities` and `clinics` data.
- The `AuthService` interface, reused for staff sign-in.
- Flutter `.arb` strings and the content bundle, shared by the staff web app.

## Open questions

- Which SMS gateway, and who pays per message.
- Who issues staff accounts and confirms that a clerk really works at a facility.
- Who the named content owner is for each facility and for tips (F6).
- Whether follows should survive a phone change. That would mean storing them on the server, which this design deliberately avoids.
- Push on iPhone needs an APNs key, which needs a paid Apple Developer account.
- Where the weekly dengue list is published, in what format, and what case count counts as high risk.
- Google Cloud has no region in Sri Lanka; the nearest is Mumbai. Check Sri Lanka's Personal Data Protection Act rules on storing personal data abroad before SMS opt-ins (phone numbers) go into Firestore there.
