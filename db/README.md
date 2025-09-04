# Database Setup

## Prerequisites
- PostgreSQL installed and running
- Access to your n8n database

## Apply Migrations

### Using psql (command line)
```bash
# Connect to your database
psql -h localhost -U n8n -d n8n -f 001_create_indexes.sql

# Or with environment variables
PGHOST=localhost PGUSER=n8n PGDATABASE=n8n psql -f 001_create_indexes.sql
```

### Using Docker exec
```bash
# Copy SQL file to container
docker cp 001_create_indexes.sql n8n-postgres:/tmp/

# Execute in container
docker exec -it n8n-postgres psql -U n8n -d n8n -f /tmp/001_create_indexes.sql
```

### For Digital Ocean Managed Database
```bash
# Use connection string from DO dashboard
psql "postgresql://user:password@host:port/database?sslmode=require" -f 001_create_indexes.sql
```

## Tables Created

### task_index
Tracks Google Tasks to prevent duplicates
- `fingerprint`: SHA1 hash of title+due_date+list_id
- `task_id`: Google Task ID after creation
- `metadata`: Additional task properties

### doc_index
Tracks Google Docs to prevent duplicates
- `fingerprint`: SHA1 hash of title+doc_type+folder_id
- `doc_id`: Google Doc ID after creation
- `metadata`: Additional doc properties

### sheet_index
Maps data to Google Sheets rows
- `fingerprint`: SHA1 hash of key columns
- `row_number`: Physical row in sheet
- `key_columns`: JSON of identifying data

### n8n_error_log
Central error tracking
- `workflow_id`: Which workflow failed
- `error_message`: What went wrong
- `input_data`: Data that caused error
- `severity`: ERROR, WARNING, INFO

## Verify Installation
```sql
-- Check tables exist
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN ('task_index', 'doc_index', 'sheet_index', 'n8n_error_log');

-- Check indexes
SELECT indexname FROM pg_indexes 
WHERE schemaname = 'public' 
AND tablename IN ('task_index', 'doc_index', 'sheet_index', 'n8n_error_log');
```