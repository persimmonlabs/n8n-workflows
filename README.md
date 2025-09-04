# n8n Starter Kit — Git‑first, Schema‑guarded, Idempotent

**Goal:** Stop copy‑paste debugging. Make your n8n automations reproducible, testable, and patchable by an LLM without hallucinations.

This kit gives you:
- A contract‑first folder layout (schemas, fixtures, config)
- A router design (Webhook → LLM classify → Schema gate → Switch → Sub‑workflows)
- Idempotency pattern using PostgreSQL (no duplicates; safe retries)
- Error fan‑in workflow (global error handler) + logging schema
- Low‑cost LLM via any *OpenAI‑compatible* endpoint (OpenRouter, Groq, Together, etc.)

---

## 0) Prereqs (your stack)
- **n8n** self‑hosted on DigitalOcean (Docker)
- **PostgreSQL** (available to n8n)
- **GitHub** repo to store configs & workflow JSON
- **Claude Code** (optional but recommended for patching your files, not your running editor)
- **Google APIs** (Sheets/Docs/Tasks) — set up credentials in n8n **once**

Environment variables to add to your n8n Docker compose (or platform env):
```
OPENAI_COMPAT_BASE_URL=https://api.openrouter.ai         # or your provider base
OPENAI_API_KEY=sk-...                                    # your low-cost key
CONFIG_URL=https://raw.githubusercontent.com/<you>/<repo>/main/config/default.json
PG_HOST=<db-host>
PG_DB=<db-name>
PG_USER=<db-user>
PG_PASSWORD=<db-password>
PG_SSL=false
```

> **Why?** LLM + config pulled at runtime means no “click to change” pain. You commit changes; the workflow fetches them.


## 1) Folder Layout
```
n8n-project/
  /workflows/                 # (optional) exported main workflows
  /subworkflows/              # exported sub-workflows
  /contracts/                 # JSON Schemas (I/O contracts)
  /fixtures/                  # sample payloads for tests
  /config/                    # runtime config fetched at start
  /prompts/                   # LLM prompts + eval sets
  /scripts/                   # CLI helpers (curl tests, etc.)
  /db/                        # SQL migrations / DDL
```

This repo (zip) includes working examples for all of the above.


## 2) Database setup (idempotency index + error log)

Run these once on your PostgreSQL (replace schema if you like):

```sql
-- db/001_create_indexes.sql
CREATE TABLE IF NOT EXISTS task_index (
  fingerprint TEXT PRIMARY KEY,
  task_id     TEXT NOT NULL,
  list_id     TEXT NOT NULL,
  title       TEXT NOT NULL,
  due_date    TIMESTAMP NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS doc_index (
  fingerprint TEXT PRIMARY KEY,
  doc_id      TEXT NOT NULL,
  title       TEXT NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sheet_index (
  fingerprint TEXT PRIMARY KEY,
  sheet_id    TEXT NOT NULL,
  row_id      TEXT NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS n8n_error_log (
  id          BIGSERIAL PRIMARY KEY,
  workflow    TEXT NOT NULL,
  node        TEXT NOT NULL,
  message     TEXT NOT NULL,
  payload     JSONB,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);
```
Keep this file in version control and run it as part of provisioning.


## 3) Contracts — classification output
We classify inbound messages into actions **behind a schema gate**. See `contracts/router-output.schema.json` in this zip.

**Allowed actions:**
- `create_task`
- `update_doc`
- `sheet_upsert`


## 4) Prompts — cheap model, deterministic JSON
Use any OpenAI‑compatible endpoint with `temperature: 0` and a system/user prompt pair:
- `prompts/classifier-system.txt`
- `prompts/classifier-user.txt`

**Important:** the prompt demands **pure JSON**. The Code node *rejects* anything else.


## 5) Build the main Router workflow (in n8n editor)
Do this **once** — after that, you’ll edit in Git and re-import as needed.

1. **Webhook** (POST `/inbox`) → receives `{ text: string, images?: string[], meta?: object }`  
2. **HTTP Request** → GET `{{ $env.CONFIG_URL }}` (response: JSON)  
3. **HTTP Request (LLM classify)** → POST `{{ $env.OPENAI_COMPAT_BASE_URL }}/v1/chat/completions`  
   - Headers: `Authorization: Bearer {{$env.OPENAI_API_KEY}}`, `Content-Type: application/json`  
   - Body (example):
```json
{{
  "model": "gpt-4o-mini",
  "temperature": 0,
  "response_format": {{ "type": "json_object" }},
  "messages": [
    {{ "role": "system", "content": "<contents of prompts/classifier-system.txt>" }},
    {{ "role": "user", "content": "<contents of prompts/classifier-user.txt> with {{text}}, {{meta}}, {{images}} interpolated" }}
  ]
}}
```
4. **Code (Validate & Normalize)** → parse the LLM output; **validate** against `contracts/router-output.schema.json` (the code provided below)  
5. **Switch** on `{{$json.action}}` → 3 branches:  
   - `create_task` → **Execute Workflow**: *Upsert Google Task*  
   - `update_doc` → **Execute Workflow**: *Upsert Google Doc*  
   - `sheet_upsert` → **Execute Workflow**: *Upsert Google Sheet Row*  
6. **Respond** to Webhook with final JSON (so your integrations can see the outcome).

> **Note:** Keep *all* Google-specific logic in sub‑workflows. The router is only classification + schema gate + dispatch.


## 6) Sub‑workflows (idempotent patterns)

### A) Upsert Google Task (sub-workflow)
Input (from router):  
```json
{{
  "title": "Buy lab notebook",
  "dueDate": "2025-09-05T22:00:00Z",
  "listId": "YOUR_TASK_LIST_ID",
  "notes": "Chem 101",
  "context": {{ "course": "Chem101", "source": "inbox" }}
}}
```

Steps:
1. **Code (fingerprint)** → compute `sha1(title + dueDate + listId)`  
2. **Postgres (SELECT)** → lookup in `task_index` by fingerprint  
3. **IF exists?**  
   - **Google Tasks → Update Task** (id from DB)  
   - **Postgres (UPDATE)** `updated_at` and mutable fields  
4. **ELSE**  
   - **Google Tasks → Create Task**  
   - **Postgres (INSERT)** new row with `task_id` + `list_id` + fingerprint  
5. **Return** the task JSON.

> If Google Tasks search becomes a bottleneck, keep relying on the DB index — it’s faster and deterministic.


### B) Upsert Google Doc (sub-workflow)
Same pattern with `doc_index` (fingerprint = `sha1(title)`) and Google Docs create/update.


### C) Upsert Google Sheet Row (sub-workflow)
Pattern with `sheet_index`. Use DB to map fingerprint → row id.


## 7) Global Error Handler
Create a new workflow with **Error Trigger** → **Postgres INSERT** into `n8n_error_log`. Keep it simple.

```sql
INSERT INTO n8n_error_log (workflow, node, message, payload)
VALUES ($1, $2, $3, $4::jsonb);
```


## 8) Code you can paste into n8n “Code” nodes

### A) Fingerprint helper (JS)
```js
// Compute a short, stable fingerprint
const crypto = require('crypto');
function fp(...parts) {{ 
  return crypto.createHash('sha1').update(parts.join('|')).digest('hex'); 
}}

return items.map(item => {{
  const d = item.json;
  d.fingerprint = fp(d.title || '', d.dueDate || '', d.listId || '');
  return item;
}});
```

### B) Schema validation for classifier output (JS)
Paste this into the **Validate & Normalize** Code node (Router). It enforces contract without external libs:

```js
function assert(cond, msg) {{ if (!cond) throw new Error(msg); }}

// Expect the previous node to have put a JSON-string in json.output or json.choices[0].message.content
const raw = $json.output ?? ($json.choices?.[0]?.message?.content ?? $json);
let parsed;
try {{
  parsed = (typeof raw === 'string') ? JSON.parse(raw) : raw;
}} catch (e) {{
  throw new Error('LLM did not return valid JSON: ' + e.message);
}}

// Minimal schema gate
const allowed = new Set(['create_task','update_doc','sheet_upsert']);
assert(typeof parsed === 'object' && parsed !== null, 'Output must be an object');
assert(allowed.has(parsed.action), `Invalid action: ${{parsed.action}}`);
assert(parsed.fields && typeof parsed.fields === 'object', 'Missing fields object');

// Normalize
return [{{ json: {{ action: parsed.action, fields: parsed.fields }} }}];
```


## 9) Test locally with fixtures

- `fixtures/sample_reminder.json` → task
- `fixtures/sample_note.json` → doc
- `scripts/test_webhook.sh` → curl utility

Example:
```bash
bash scripts/test_webhook.sh https://n8n.persimmonlabs.cc/webhook/inbox fixtures/sample_reminder.json
```


## 10) Your daily dev loop (no screenshots, no context dumping)

1. Edit router/sub‑workflow JSON & config **in Git**.  
2. Import workflow (from file or URL) into n8n dev environment.  
3. Run **fixtures** via the test script and confirm outputs.  
4. Promote by merging and importing into stage/prod.  
5. If Claude Code helps: let it modify files in repo (prompts, schemas, code stubs) — **not** your live editor.


## 11) Common pitfalls (and how we avoided them)
- **Hallucinated nodes** → We never ask an LLM to generate node types; we patch files in Git and you import.  
- **Disappearing context** → Contracts + fixtures + config-in-Git are the context.  
- **Sheet as config** → Not anymore; Sheets are outputs only.  
- **Duplicates** → DB-backed idempotent upsert pattern.  
- **“LLM broke routing”** → Schema gate rejects anything off‑contract.

---

**Generated:** 2025-09-04T18:35:20.600929Z
