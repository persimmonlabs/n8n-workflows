# Router - Inbox Classifier Workflow

## Overview
Main entry point that classifies incoming messages and routes them to appropriate sub-workflows.

## Webhook Endpoint
`POST /webhook/inbox`

## Input Format
```json
{
  "text": "Remind me to review the Q4 report tomorrow",
  "meta": {
    "source": "email",
    "user": "user@example.com"
  },
  "images": ["https://example.com/image.png"]
}
```

## Output Format
```json
{
  "action": "create_task",
  "fields": {
    "title": "Review Q4 report",
    "due_date": "2025-01-25T09:00:00Z",
    "priority": "medium"
  },
  "confidence": 0.95,
  "fingerprint": "a3f2b1c4d5e6",
  "processedAt": "2025-01-24T14:30:00Z"
}
```

## Workflow Steps

1. **Webhook Inbox** - Receives POST requests
2. **Fetch Config** - Loads runtime configuration from GitHub
3. **LLM Classify** - Sends to OpenAI-compatible API for classification
4. **Validate & Normalize** - Validates JSON schema, adds fingerprint
5. **Switch on Action** - Routes based on classification:
   - `create_task` → Execute Task Workflow
   - `update_doc` → Execute Doc Workflow
   - `sheet_upsert` → Execute Sheet Workflow
   - `unknown` → Error response
6. **Respond to Webhook** - Returns final result

## Environment Variables Required
- `CONFIG_URL` - URL to fetch configuration JSON
- `OPENAI_COMPAT_BASE_URL` - LLM API base URL
- `OPENAI_API_KEY` - API key for LLM service

## Sub-workflow IDs
Update these in the Execute Workflow nodes after importing:
- Task workflow ID
- Doc workflow ID  
- Sheet workflow ID

## Testing
```bash
curl -X POST https://n8n.persimmonlabs.cc/webhook/inbox \
  -H "Content-Type: application/json" \
  -d '{
    "text": "Add milk to shopping list"
  }'
```

## Error Handling
- Invalid JSON from LLM → Returns `unknown` action
- Missing required fields → Returns error with details
- Sub-workflow failures → Logged to error workflow

## Idempotency
Each classification gets a SHA1 fingerprint based on:
- Title
- Action type
- Timestamp

This prevents duplicate processing when retrying.