# n8n Workflow Development Plan

## Objective
Transform n8n workflow development from UI click-ops to a Git-based, contract-first, testable system with Claude Code integration.

## Core Principles
1. **Git as Source of Truth** - All workflows stored as JSON in version control
2. **Contract-First Design** - Define schemas before building workflows  
3. **Idempotent Operations** - Use Postgres indexes to prevent duplicates
4. **LLM for Classification Only** - Deterministic routing for side effects
5. **Testable & Reproducible** - Fixtures and automated testing

## Implementation Tasks

### 1. Repository Structure
- [x] Create folder structure for workflows, contracts, configs
- [ ] Set up .env.example with required variables
- [ ] Initialize Git with proper .gitignore

### 2. Database Layer
- [ ] Create Postgres schema for idempotent indexes
- [ ] Add error logging table structure
- [ ] Document migration commands

### 3. Contracts & Validation
- [ ] Define router output JSON schema
- [ ] Create validation code for LLM outputs
- [ ] Set up prompt templates for classification

### 4. Core Workflows
- [ ] Router workflow (webhook → LLM → validation → routing)
- [ ] Google Task upsert sub-workflow
- [ ] Google Doc upsert sub-workflow  
- [ ] Google Sheets upsert sub-workflow
- [ ] Global error handler workflow

### 5. Testing Infrastructure
- [ ] Webhook testing scripts (bash/PowerShell)
- [ ] JSON schema validation script
- [ ] Sample fixtures for each workflow type

### 6. Configuration Management
- [ ] Runtime config fetched from GitHub
- [ ] Environment variable documentation
- [ ] Docker deployment notes

## Allowed n8n Node Types (First Pass)
- Webhook
- HTTP Request
- Code (JavaScript)
- Switch
- Set
- IF
- Execute Workflow
- Postgres
- Respond to Webhook

## File Changes
1. **Create**: `.env.example`, `.gitignore`
2. **Create**: `db/001_create_indexes.sql`, `db/README.md`
3. **Create**: `contracts/router-output.schema.json`
4. **Create**: `prompts/classifier-system.txt`, `prompts/classifier-user.txt`
5. **Create**: `workflows/router_inbox.workflow.json`
6. **Create**: `subworkflows/upsert_google_task.workflow.json`
7. **Create**: `subworkflows/upsert_google_doc.workflow.json`
8. **Create**: `subworkflows/upsert_sheet_row.workflow.json`
9. **Create**: `workflows/error_handler.workflow.json`
10. **Create**: `scripts/test_webhook.sh`, `scripts/test_webhook.ps1`
11. **Create**: `scripts/validate_output.js`
12. **Create**: `config/default.json`
13. **Update**: `README.md`

## Acceptance Criteria
✅ All workflows import cleanly into n8n without errors
✅ Router validates LLM output against schema (fail closed)
✅ Idempotent operations via Postgres fingerprinting
✅ Test scripts demonstrate no duplicate creation
✅ No hallucinated n8n node types
✅ Complete documentation for setup and usage