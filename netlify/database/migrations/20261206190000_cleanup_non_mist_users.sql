-- One-time data cleanup: keep only accounts whose email starts with "mist"
-- (mistg2req, mistg2app, mistg2rev, mistg2adm) and the data tied to them.
-- Every other app user is removed, along with the agreements they submitted
-- and everything hanging off those agreements.
--
-- Note: audit_events is append-only for the app role. This migration runs as
-- the table owner, so it can remove the audit rows that would otherwise block
-- deleting users (audit_events.actor_id has no ON DELETE action).

BEGIN;

CREATE TEMP TABLE keep_users ON COMMIT DROP AS
  SELECT id FROM app_users WHERE email ILIKE 'mist%';

CREATE TEMP TABLE keep_agreements ON COMMIT DROP AS
  SELECT id FROM agreements WHERE submitted_by IN (SELECT id FROM keep_users);

-- Audit rows written by other users, or tied to agreements being removed.
DELETE FROM audit_events
 WHERE actor_id NOT IN (SELECT id FROM keep_users)
    OR (agreement_id IS NOT NULL AND agreement_id NOT IN (SELECT id FROM keep_agreements));

-- Findings go before their classification runs (NO ACTION foreign key).
DELETE FROM findings
 WHERE agreement_id NOT IN (SELECT id FROM keep_agreements);

-- Cascades to agreement_documents, agreement_ingestions and classification_runs.
DELETE FROM agreements
 WHERE id NOT IN (SELECT id FROM keep_agreements);

-- Cascades to user_roles and user_permissions; granted_by columns become NULL.
DELETE FROM app_users
 WHERE id NOT IN (SELECT id FROM keep_users);

COMMIT;
