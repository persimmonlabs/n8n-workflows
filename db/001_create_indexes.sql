-- n8n Workflow Idempotency and Logging Schema
-- Run this on your PostgreSQL database

-- Task index for Google Tasks idempotency
CREATE TABLE IF NOT EXISTS task_index (
  fingerprint VARCHAR(64) PRIMARY KEY,
  task_id     TEXT,
  list_id     TEXT,
  title       TEXT NOT NULL,
  due_date    TIMESTAMP NULL,
  status      VARCHAR(50),
  metadata    JSONB,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_task_fingerprint ON task_index(fingerprint);
CREATE INDEX IF NOT EXISTS idx_task_created ON task_index(created_at DESC);

-- Document index for Google Docs idempotency
CREATE TABLE IF NOT EXISTS doc_index (
  fingerprint VARCHAR(64) PRIMARY KEY,
  doc_id      TEXT,
  title       TEXT NOT NULL,
  doc_type    VARCHAR(100),
  folder_id   VARCHAR(255),
  metadata    JSONB,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_doc_fingerprint ON doc_index(fingerprint);
CREATE INDEX IF NOT EXISTS idx_doc_type ON doc_index(doc_type);

-- Sheet index for Google Sheets row mapping
CREATE TABLE IF NOT EXISTS sheet_index (
  fingerprint VARCHAR(64) PRIMARY KEY,
  sheet_id    TEXT NOT NULL,
  sheet_name  VARCHAR(255),
  row_number  INTEGER,
  key_columns JSONB,
  metadata    JSONB,
  created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sheet_fingerprint ON sheet_index(fingerprint);
CREATE INDEX IF NOT EXISTS idx_sheet_id ON sheet_index(sheet_id, sheet_name);

-- Error log for debugging
CREATE TABLE IF NOT EXISTS n8n_error_log (
  id          BIGSERIAL PRIMARY KEY,
  workflow_id VARCHAR(255),
  workflow_name VARCHAR(255),
  execution_id VARCHAR(255),
  error_message TEXT,
  error_stack TEXT,
  node_name   VARCHAR(255),
  node_type   VARCHAR(100),
  input_data  JSONB,
  config_snapshot JSONB,
  severity    VARCHAR(20) DEFAULT 'ERROR',
  created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_error_workflow ON n8n_error_log(workflow_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_error_severity ON n8n_error_log(severity, created_at DESC);

-- Update trigger for updated_at columns
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_task_index_updated_at BEFORE UPDATE ON task_index
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_doc_index_updated_at BEFORE UPDATE ON doc_index
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_sheet_index_updated_at BEFORE UPDATE ON sheet_index
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
