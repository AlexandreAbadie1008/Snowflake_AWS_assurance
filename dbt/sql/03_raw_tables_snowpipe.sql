USE ROLE R_INGEST;
USE SCHEMA INSURANCE_DEMO.RAW;

CREATE TABLE IF NOT EXISTS MEMBERS (
  member_id STRING, birth_date DATE, region STRING, email STRING,
  _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(), _file STRING);
CREATE TABLE IF NOT EXISTS CONTRACTS (
  contract_id STRING, member_id STRING, plan STRING, start_date DATE, monthly_premium NUMBER(10,2),
  _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(), _file STRING);
CREATE TABLE IF NOT EXISTS CLAIMS (
  claim_id STRING, contract_id STRING, act_type STRING, claim_date DATE,
  billed_amount NUMBER(12,2), reimbursed_amount NUMBER(12,2),
  _loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(), _file STRING);

-- ON_ERROR = SKIP_FILE : un fichier en erreur n'est pas chargé partiellement, il reste traçable dans COPY_HISTORY
CREATE PIPE IF NOT EXISTS PIPE_MEMBERS AUTO_INGEST = TRUE AS
  COPY INTO MEMBERS (member_id, birth_date, region, email, _file)
  FROM (SELECT $1,$2,$3,$4, METADATA$FILENAME FROM @STG_CLAIMS/members/)
  ON_ERROR = SKIP_FILE;
CREATE PIPE IF NOT EXISTS PIPE_CONTRACTS AUTO_INGEST = TRUE AS
  COPY INTO CONTRACTS (contract_id, member_id, plan, start_date, monthly_premium, _file)
  FROM (SELECT $1,$2,$3,$4,$5, METADATA$FILENAME FROM @STG_CLAIMS/contracts/)
  ON_ERROR = SKIP_FILE;
CREATE PIPE IF NOT EXISTS PIPE_CLAIMS AUTO_INGEST = TRUE AS
  COPY INTO CLAIMS (claim_id, contract_id, act_type, claim_date, billed_amount, reimbursed_amount, _file)
  FROM (SELECT $1,$2,$3,$4,$5,$6, METADATA$FILENAME FROM @STG_CLAIMS/claims/)
  ON_ERROR = SKIP_FILE;

-- Audit d'ingestion : fichiers chargés, lignes, erreurs (14 derniers jours)
CREATE OR REPLACE VIEW AUDIT_LOAD_HISTORY AS
SELECT table_name, file_name, last_load_time, row_count, row_parsed,
       error_count, first_error_message, status
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
  TABLE_NAME => 'CLAIMS',
  START_TIME => DATEADD('day', -14, CURRENT_TIMESTAMP())))
UNION ALL
SELECT table_name, file_name, last_load_time, row_count, row_parsed,
       error_count, first_error_message, status
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
  TABLE_NAME => 'CONTRACTS',
  START_TIME => DATEADD('day', -14, CURRENT_TIMESTAMP())))
UNION ALL
SELECT table_name, file_name, last_load_time, row_count, row_parsed,
       error_count, first_error_message, status
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
  TABLE_NAME => 'MEMBERS',
  START_TIME => DATEADD('day', -14, CURRENT_TIMESTAMP())));

-- Contrôle : fichiers en erreur (doit retourner 0 ligne après chargement nominal)
SELECT * FROM AUDIT_LOAD_HISTORY WHERE status <> 'Loaded';

-- Récupérer notification_channel (ARN SQS) et le configurer dans les event notifications du bucket
SHOW PIPES;
SELECT SYSTEM$PIPE_STATUS('PIPE_CLAIMS');
