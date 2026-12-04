# Care Navigator gateway

This Node service is the only place the DeepSeek API key lives. It serves
MyHealth AI (the in-app assistant, `/v1/assistant`), AI summaries of and answers
about an attached document (`/v1/assistant/document/*`), scoped topic
explanations (`/v1/care-guide`) and the public website's fictional sample.

What reaches the provider is minimised: typed messages and history have
personal identifiers removed in the app and again here; document text is sent
only with identifiers removed, never the original file; questions about the
person's own data (appointments, messages, notifications) are answered in the
app and never sent. Navigation uses the app's authorized routes, re-checked by
the app on tap. Emergencies, attacks, medical questions and unrelated requests
get fixed replies before the provider. Only general first-turn answers are
cached, keyed by knowledge revision, role and language.

## Endpoints

Requests need `Authorization: Bearer <client token>`. Browser origins must be
listed in `REPORT_AI_ORIGINS`.

| Endpoint | Body | Reply |
| --- | --- | --- |
| `GET /v1/health` | — | `{ready, careGuide, assistant, knowledgeRevision, provider}` plus legacy flags |
| `POST /v1/assistant` | `{message, history?, role, staffRole?, lang?, context?}` | `{message, actions, status, source}` |
| `POST /v1/assistant/document/summarize` | `{text, lang?, sourceChars?, extractionComplete?}` (identifiers removed) | `{overview, points, quotes, coverage, source}` |
| `POST /v1/assistant/document/ask` | `{text, question, history?}` (identifiers removed) | `{answer, supported, quotes, refusal, source}` |
| `POST /v1/care-guide` | `{topic, lang}` | `{answer, source}` |
| `POST /v1/assistant/document/verify` | `{sha256, reference?, lang?}` (fingerprint only) | `{status:'verified', handle, document, evidence}` or `{status:'unverified', reason, message, actions}` |
| `POST /v1/assistant/document/explain` | `{handle, lang?, simple?}` | `{status, document_type, document_verified, message, sections, health_status, actions, allow_follow_up, disclaimer, source}` |
| `POST /v1/assistant/document/followup` | `{handle, question, history?, lang?}` | same shape as `explain` |

## MyHealth AI (`POST /v1/assistant`)

Open conversation about MyHealth for every role (`guest`, `patient`,
`staff` with `staffRole`, `admin`). The role comes from the app's signed-in
session; nothing said in the chat changes it, and the app checks access
again before it opens a page.

- **Knowledge**: [`assets/ai/myhealth_ai_knowledge.json`](../../assets/ai/myhealth_ai_knowledge.json)
  is the single source of app knowledge (roles, pages, buttons, services,
  features and the navigation targets each role may be offered). The app
  bundles the same file as its navigation registry. `knowledge.mjs`
  validates it at start-up (no empty sections, no dangling references, no
  credentials) and retrieves only the entries relevant to each question.
  Edit the file when the app changes and bump `revision`.
- **Before the provider** (`assistant_guard.mjs`, `medical_policy.mjs`):
  identifiers (emails, phone, CPR and other long numbers, dates, links,
  self-stated names) are redacted from the message and history; emergencies,
  injection and jailbreak attempts (including encoded payloads), medical
  questions, unrelated requests, greetings, thanks, "who are you", "yes / take
  me there" and plain "open X" requests get fixed replies with no provider
  call.
- **Prompt**: rules, the role, the targets that role may be offered, the
  relevant knowledge entries, a topic summary of older turns and the last 8
  turns. Document text and patient records are never sent (the app answers
  those on the device).
- **Reply validation** (`in_app_assistant.mjs`): JSON with a known `status`
  (`success`, `clarification_required`, `out_of_scope`, `access_denied`,
  `security_rejection`, `information_unavailable`, `error`); a bounded message
  with no links, routes, prompt text or secrets; no medical content the person
  and the knowledge did not bring up; only `navigate` actions to targets the
  role may open, labelled from the knowledge file. A target the role may not
  open turns the reply into `access_denied`.
- **Cost**: first-turn general answers are cached per knowledge revision,
  role, staff role and language (never turns with history or redactions).
  Limits: 20 requests a minute per person (client token + address) and 600
  per client build. Behind a proxy set `REPORT_AI_TRUST_PROXY=true` so the
  address is the caller's, not the proxy's.

### Attached documents (`/v1/assistant/document/*`)

The app reads the file on the device and removes identifiers before sending:
labelled identity lines (patient name, CPR/ID, date of birth, age, address,
phone, email, clinicians' names), the signed-in patient's own name anywhere,
and any email, phone, long number, date, link or self-stated name.
`document_assistant.mjs` removes them again before the provider sees the text.
The original file is never sent. Summaries and answers come from
`summarizeDocument` / `answerQuestion`: medical questions get the fixed refusal
before the provider, numbers must appear in the document, quotes must be
verbatim. Removing names does not make a medical document anonymous, so the
app's "How this answer was made" says what was sent. When the AI cannot answer,
the app summarizes on the device instead.
| `POST /v1/demo/sample-answer` | `{sampleId, intent, lang}` | `{answer, citations, source, sha256, …}` |

The gateway rejects unknown topics, languages and request fields. It rate-limits
client builds, suppresses request and response bodies in logs, and returns
`Cache-Control: no-store`. The public installation token identifies a client
build for revocation and rate limiting. The app or shared API checks access to
patient records.

## Verified MyHealth documents (`verified_documents.mjs`)

Only documents MyHealth itself issued are explained. The client sends the
SHA-256 of the exact file and, when it can read one, the printed verification
reference — never the file or its text. A document is accepted only when the
trusted registry (`verified_documents/documents.json`) has a record with
exactly that fingerprint, the reference (if sent) belongs to the same record,
the version is still `valid`, and the record belongs to the account's patient
or to a family member with an active grant of the right scope. A logo,
letterhead, doctor name or reference on its own is never proof. Anything else
gets the fixed reply *"I'm sorry, but I can only analyze official documents
issued by MyHealth…"* with an **Open Documents** button.

A verified document gets an expiring, HMAC-signed handle. `explain` and
`followup` read the document from the registry snapshot, not from anything the
client sends. The gateway decides the sections, the facts, the health status
level (`documented_normal`, `documented_concern`, `documented_urgent`,
`insufficient_information`, `not_applicable` — from the document's recorded
flags only) and the buttons (checked against the knowledge base). DeepSeek only
rewords the summary and next steps from de-identified facts (no names, IDs,
references, clinic, clinician, licence or dates); a rewording with a new
number, medicine, interpretation, link or promise is discarded for the fixed
wording. Instruction-like text inside a document is never shown or sent.
Follow-ups ("Am I okay?", "When does my leave end?", "Explain it in Arabic",
"Take me to my appointments") are answered from the same record; diagnosis
and treatment questions get the fixed refusal; emergencies get the emergency
message first.

The registry holds the FICTIONAL demo documents of the public demo account
(`public-demo`), one or more per issued type, in English and Arabic, rendered with
the app's own PDF builders, so each is what a patient downloads in the app: the
clinic layout (`sickLeavePdf`, `recordSummaryPdf`, `radiologyReportPdf`,
`referralLetterPdf`, `visitSummaryPdf`, the visit report) and the issued-document
page for prescription copies, finance statements, fitness and attendance. An
Arabic document is explained in Arabic unless the client asks otherwise:

```text
node tools/verified_documents.mjs prepare
flutter test tool/verified_documents/render_test.dart
node tools/verified_documents.mjs seal
node tools/verified_documents.mjs --check   # also run by the Docker build
```

Set `REPORT_AI_VERIFIED_ONLY_TOKENS` to the website's token: that client is
then refused (403 `verification_required`) by every endpoint that accepts
document text. The app's own token keeps those endpoints. The app keeps its
clinical data on the device, so the gateway cannot see a signed-in patient's
issued documents; explaining those would need the app to publish them to this
registry (as `services/document_verification` does for fingerprints) with a
patient session — not implemented.

## Public website demo (fictional sample report)

The MyHealth website (https://myhealthbh.online) lets visitors ask about one
bundled **fictional** lab report. The browser reads the PDF itself and sends
only `{sampleId, intent, lang}`: a known sample ID, an allowlisted question
(`summary`, `results`, `report_date`, `sample_code`, `notes`, `result:<test>`)
and `en` or `ar`. No typed message, history, PDF bytes or report text is
accepted.

- `demo_samples/<sampleId>.pdf` is the sample and `demo_samples/<sampleId>.json`
  its text fixture with page references. Regenerate it with
  `npm ci --prefix services/report_ai/demo_samples --ignore-scripts --omit=optional`
  and `node tools/generate_demo_sample.mjs`. `--check` fails when the fixture
  no longer matches the PDF; CI and the Docker build run it.
- DeepSeek receives the fixture text only. A reply is rejected unless each
  required value appears exactly as printed, every number comes from the
  report, cited facts and pages exist, and nothing judges a result or gives
  advice. Provider calls time out after 25 seconds. Validated answers are
  cached per sample, question and language (`source: "cache"`).
- `sha256` in each reply lets the website confirm that the answer describes
  the same PDF it shows.

On Render, list the website origin in `REPORT_AI_ORIGINS`
(`https://meftah7.github.io,https://myhealthbh.online`) and its installation
token in `REPORT_AI_CLIENT_TOKENS`. For a native Node service, use this build
command so each deploy also checks the fixture:

```sh
npm ci --prefix services/report_ai/demo_samples --ignore-scripts --omit=optional --no-audit --no-fund && node tools/generate_demo_sample.mjs --check
```

Start command: `node services/report_ai/server.mjs`, with `HOST=0.0.0.0`.

The legacy free-text routes are disabled in the running gateway. The isolated
evaluation suite still exercises those handlers with synthetic fixtures.


## Run locally

Node 24.13+. Secrets go in the environment (a secret manager in production) —
never in Git or a client build. See [env.example](env.example) (placeholders
only).

```powershell
$env:DEEPSEEK_API_KEY = '<your-deepseek-api-key>'  # server only
$env:REPORT_AI_CLIENT_TOKENS = '<client-token>'    # 32+ chars; see env.example
$env:REPORT_AI_ORIGINS = 'http://localhost:8080'   # exact origins of the web app
node services/report_ai/server.mjs                 # http://127.0.0.1:8790
```

or copy `env.example` to `services/report_ai/.env` (ignored by Git), fill it
in and run `node --env-file=services/report_ai/.env services/report_ai/server.mjs`.

Prepare the same-origin OCR assets, then run the app against it:

```powershell
npm.cmd ci --prefix tools/ocr --ignore-scripts --no-audit --no-fund
node tools/ocr/prepare.mjs
flutter run -d chrome --web-port 8080 --dart-define=APP_MODE=demo `
  --dart-define=REPORT_AI_ORIGIN=http://127.0.0.1:8790 `
  --dart-define=REPORT_AI_CLIENT_TOKEN=<client-token>
```

`http://localhost` / `127.0.0.1` is accepted for local testing; any other
gateway origin must be HTTPS. For a release web build served from
`build/web`, also allow the gateway in the page's Content-Security-Policy:
`node tools/set_csp_connect.mjs build/web/index.html http://127.0.0.1:8790`.

Without both build settings the assistant shows **"AI not configured"**,
document summaries are made on the device and labelled "not AI", and
navigation and FAQ still work.

## Deploy

GitHub Pages serves the Flutter build. Run the Node gateway on an HTTPS host
you control. The included Docker Compose configuration runs the gateway
on a private network and exposes Caddy on ports 80 and 443 for TLS.

On a host with Docker Compose, point your chosen gateway DNS hostname at
the host and allow inbound TCP 80 and 443. Run from the repository root:

```sh
cd services/report_ai
(umask 077 && cp env.example .env)
node -e "process.stdout.write(require('node:crypto').randomBytes(32).toString('base64url'))"
```

Edit the server's ignored `.env` using your host's secret management workflow.
Use the generated installation token in both the server and Pages settings.

| Runtime setting | Value |
| --- | --- |
| `DEEPSEEK_API_KEY` | Provider credential from the host's secret store |
| `DEEPSEEK_MODEL` | `deepseek-flash` |
| `REPORT_AI_CLIENT_TOKENS` | Generated base64url token, or a comma-separated list during rotation |
| `REPORT_AI_ORIGINS` | `https://meftah7.github.io` |
| `REPORT_AI_HOSTNAME` | Your gateway's public DNS hostname, without scheme or path |
| `HOST` and `PORT` | Compose sets `0.0.0.0:8790` on its private network. Use `127.0.0.1:8790` when Node and a reverse proxy run directly on the same host. |

```sh
docker compose up --build -d
docker compose ps
```

For a host with managed TLS, build the gateway container with
`docker build -f services/report_ai/Dockerfile -t myhealth-report-ai .` from the repository
root and forward HTTPS requests to port 8790. The proxy must forward
`OPTIONS` and preserve `Origin`, `Authorization`, `Content-Type`, and
`Idempotency-Key`. The gateway sets CORS responses itself.

In `Meftah7/myhealthcare_v2`, open **Settings → Secrets and variables →
Actions → Variables** and set these repository variables:

| Actions variable | Value |
| --- | --- |
| `REPORT_AI_MODE` | `live`, or `offline` for an intentional offline build. Unset defaults to live. |
| `REPORT_AI_ORIGIN` | `https://<gateway-hostname>` with no path or trailing slash |
| `REPORT_AI_CLIENT_TOKEN` | The matching public installation token accepted by the gateway |

Keep the provider key in the gateway environment. The Pages job validates
the two public variables, checks authenticated readiness and CORS, then builds
Flutter and adds the exact gateway origin to `connect-src`. An offline build
omits the gateway origin and token. After changing an Actions variable, rerun
**Deploy Flutter web app to Pages** to rebuild and deploy the compiled values.

### Verify the deployed gateway

From the repository root, set the actual HTTPS gateway origin and matching
installation token as shell environment variables. Run:

```sh
node tools/check_report_ai_deployment.mjs
node tools/check_report_ai_deployment.mjs --smoke
```

The first command checks Pages CORS and authenticated readiness. The deployed
gateway must advertise `careGuide` before the new Pages build can publish. The
second command also requests approved topics through `/v1/care-guide`. Add
`--local` when targeting the loopback gateway.

In the browser, sign in with a synthetic demo account and ask how to book an
appointment. Attach a synthetic PDF, tap **Summarize**, and inspect the network
requests. The only JSON fields sent to the gateway are `topic` and `lang`. Try
an image-only scan to verify the web OCR assets are served from the app origin.


To revoke a build, remove its token from `REPORT_AI_CLIENT_TOKENS` and
restart the gateway. When rotating a token, rebuild Pages with the new
token before removing the old one.

## Evaluation

`eval/cases.mjs` holds synthetic documents and questions (lookups, chat,
summaries, a long document whose conclusion is past the first chunk, injected
instructions, Arabic) and `eval/medical_questions.json` the medical-policy
cases. Grade DeepSeek live with:

```powershell
$env:DEEPSEEK_API_KEY = '<your-deepseek-api-key>'
node services/report_ai/eval/evaluate.mjs
```

Without `DEEPSEEK_API_KEY` it prints `BLOCKED` and exits 2.
`node --test services/report_ai/evaluate.test.mjs` runs mocked contract tests
of the policy, validation, DeepSeek request shape and gateway — those are
**not** a live-provider evaluation.
