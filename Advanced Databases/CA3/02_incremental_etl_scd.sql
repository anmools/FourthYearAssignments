-- CMPU4003 Advanced Databases — CA3 Task B
-- Student number: 
-- Assigned group (A/B/C): A
-- Submit completed file as 02_incremental_etl_scd.sql.
-- PREPARATION (execute separate supplied files ONCE, in this order):
--   1. CMPU4003-CA3-TaskB-Setup.sql
--   2. CMPU4003-CA3-TaskB-Changes.sql
-- Do not include setup/changes scripts in the submission.
-- Run B1, B2, B3 in order. For B4 rerun B3 ONLY.
SET search_path TO ca3_warehouse, public;

-- ============================================================
-- B1 — SCD TYPE 1: CORRECT RESOURCE NAME ACROSS ALL VERSIONS
-- ============================================================

UPDATE dim_resource d
SET resource_name = o.resource_name
FROM operational_resource o
WHERE d.resource_id = o.resource_id
  AND d.resource_id = 2;

-- Validation: compare operational name with all warehouse versions.
SELECT d.resource_sk,d.resource_id,d.resource_name,
       o.resource_name AS operational_name,
       d.effective_from,d.effective_to,d.is_current
FROM dim_resource d
JOIN operational_resource o ON o.resource_id=d.resource_id
WHERE d.resource_id=2
ORDER BY d.effective_from;
-- Result
-- Resource 2 has one version in dim_resource (resource_sk 2, effective from 2026-01-01, current).
-- Now its name is Portable Data Projector which matches the operational table.
-- No new row was created and the surrogate key and effective dates did not change.
-- This is SCD Type 1

-- ============================================================
-- B2 — SCD TYPE 2: PRESERVE RATE HISTORY
-- ============================================================
-- Rate change resource_id = 1; effective timestamp supplied below.
-- The transaction and unchanged-rate safeguard are PROVIDED.
-- Complete ONLY the missing conditions and mappings.
-- Run the block as a single transaction. The CTE is deliberately
-- structured so a new version is inserted only if a version closes.
BEGIN;
WITH changed_resource AS (
    SELECT o.resource_id,o.resource_name,o.resource_category,
           o.standard_hourly_rate,
           TIMESTAMP '2026-11-02 10:00:00' AS change_at
    FROM operational_resource o
    WHERE o.resource_id=1
),
closed_version AS (
    UPDATE dim_resource d
    SET effective_to=c.change_at,
        is_current=FALSE
    FROM changed_resource c
    WHERE d.resource_id = c.resource_id
      AND d.is_current = TRUE
      AND d.standard_hourly_rate IS DISTINCT FROM c.standard_hourly_rate
    RETURNING d.resource_id
)
INSERT INTO dim_resource
 (resource_id,resource_name,resource_category,standard_hourly_rate,
  effective_from,effective_to,is_current)
SELECT c.resource_id,
       c.resource_name,
       c.resource_category,
       c.standard_hourly_rate,
       c.change_at,
       NULL,TRUE
FROM changed_resource c
JOIN closed_version v ON v.resource_id=c.resource_id;
COMMIT;

-- Validation: historical versions and current-version count.
SELECT resource_sk,resource_id,resource_name,standard_hourly_rate,
       effective_from,effective_to,is_current
FROM dim_resource WHERE resource_id=1
ORDER BY effective_from;
SELECT resource_id,COUNT(*) FILTER (WHERE is_current) AS current_versions
FROM dim_resource WHERE resource_id=1 GROUP BY resource_id;

-- Result
-- Resource 1 now has 2 versions.
-- sk 1: 100.00, from 2026-01-01 00:00 to 2026-11-02 10:00, not current
-- sk 7: 120.00, from 2026-11-02 10:00, no end date, current
-- Has exactly 1 current version which is the second query.
-- This is SCD Type 2. Tthe old rate is kept for history and the new rate gets a new row with a new surrogate key, 7.
-- The intervals are half open and don't overlap.
-- sk 1 ends at exactly the moment sk 7 starts so any timestamp belongs to exactly one version.
-- Existing facts still point to sk 1 so past costs stay linked to the old 100.00 rate.

-- ============================================================
-- B3 — INCREMENTAL ETL: NEW FACTS AND CHANGED FACTS
-- ============================================================
-- The joins and effective-date structure are supplied.
-- Complete TODO conditions, insert mappings and update mappings.
-- IMPORTANT: Preserve existing resource_sk values on modified facts.
-- The transaction advances the watermark only after the ETL statements.
BEGIN;

-- New facts: source records newer than the previous successful load,
-- not already present in fact_resource_usage.
-- Uncomment and complete this statement before execution.
INSERT INTO fact_resource_usage
 (usage_id,resource_sk,event_sk,date_sk,hours_used,recorded_cost,
  usage_status,source_last_updated)
SELECT u.usage_id, r.resource_sk, e.event_sk, d.date_sk,
       u.hours_used, u.recorded_cost, u.usage_status,
       u.last_updated
FROM operational_resource_usage u
JOIN dim_event e ON e.event_id=u.event_id
JOIN dim_date d ON d.full_date=u.usage_date
JOIN dim_resource r ON r.resource_id=u.resource_id
   AND u.usage_date::timestamp >= r.effective_from
   AND (r.effective_to IS NULL OR u.usage_date::timestamp < r.effective_to)
WHERE u.last_updated > (
    SELECT last_successful_load FROM etl_control
    WHERE process_name='resource_usage'
)
  AND NOT EXISTS (
      SELECT 1 FROM fact_resource_usage f
      WHERE f.usage_id = u.usage_id
  );

-- Changed facts: update only measures/status and source timestamp.
-- Never reassign the existing resource_sk for historical facts.
-- Uncomment and complete this statement before execution.
UPDATE fact_resource_usage f
SET hours_used = u.hours_used,
    recorded_cost = u.recorded_cost,
    usage_status = u.usage_status,
    source_last_updated = u.last_updated
FROM operational_resource_usage u
WHERE f.usage_id = u.usage_id
  AND u.last_updated > f.source_last_updated;

-- The watermark statement is provided. It is safe to execute only
-- AFTER both INSERT and UPDATE have been correctly completed.
-- Leave this commented until the ETL statements are complete.
UPDATE etl_control
SET last_successful_load = (
    SELECT GREATEST(
       (SELECT last_successful_load FROM etl_control
        WHERE process_name='resource_usage'),
       COALESCE(MAX(last_updated),TIMESTAMP '1900-01-01')
    ) FROM operational_resource_usage
)
WHERE process_name='resource_usage';
COMMIT;

-- Result:
-- 3 new facts inserted which are usage 61, 62, 63 and the fact count changed from 60 to 63.
-- 2 existing facts updated (usage 2 and 10)
-- The new facts get the resource version that was valid on their usage date through the effective-date join.
-- Usage 61 (2026-10-15) links to the old 100.00 version and usage 62 (2026-11-05) to the new 120.00 version.
-- The UPDATE doesn't change resource_sk so modified facts keep their original historical resource version. 
-- The watermark only moves forward after both statements run while inside the same transaction.


-- ============================================================
-- B4 — VALIDATION AND REPEATABILITY
-- ============================================================
-- Execute these queries AFTER B1–B3 have been completed.
-- B4 repeat-run: rerun ONLY the completed B3 transaction, not setup,
-- changes, B1 or B2. Record before/after counts and measures.

-- Resource 2 name correction across all versions.
SELECT resource_sk,resource_name,effective_from,effective_to
FROM dim_resource WHERE resource_id=2 ORDER BY effective_from;

-- Resource 1 rate history and current-version count.
SELECT resource_sk,resource_id,standard_hourly_rate,
       effective_from,effective_to,is_current
FROM dim_resource WHERE resource_id=1 ORDER BY effective_from;

-- Source vs warehouse fact counts and warehouse measures.
SELECT (SELECT COUNT(*) FROM operational_resource_usage) AS source_count,
       (SELECT COUNT(*) FROM fact_resource_usage) AS fact_count,
       (SELECT SUM(hours_used) FROM fact_resource_usage) AS fact_hours,
       (SELECT SUM(recorded_cost) FROM fact_resource_usage) AS fact_cost;

-- New facts and their historical resource versions.
SELECT f.usage_id,f.resource_sk,r.resource_id,r.standard_hourly_rate,
       f.hours_used,f.recorded_cost,f.usage_status
FROM fact_resource_usage f
JOIN dim_resource r ON r.resource_sk=f.resource_sk
WHERE f.usage_id IN (61,62,63)
ORDER BY f.usage_id;

-- Modified existing facts (resource_sk must remain unchanged).
SELECT usage_id,resource_sk,hours_used,recorded_cost,usage_status,
       source_last_updated
FROM fact_resource_usage
WHERE usage_id IN (2,10)
ORDER BY usage_id;

-- Duplicates (expected zero rows; PK also enforces usage_id uniqueness).
SELECT usage_id,COUNT(*) AS copies FROM fact_resource_usage
GROUP BY usage_id HAVING COUNT(*)>1;

-- ETL watermark.
SELECT * FROM etl_control WHERE process_name='resource_usage';

-- BEFORE rerun:
-- Resource 2 has one version (sk 2) and is named Portable Data Projector.
-- Resource 1 has two versions. sk 1 is 100.00 and closed on 2026-11-02 10:00.
-- sk 7 is 120.00 and is the current version.
-- There are 63 source rows and 63 facts, with 221.00 total hours and 13205.00 total cost.
-- Usage 61 links to sk 1 (100.00), usage 62 links to sk 7 (120.00) and usage 63 links to sk 3 (75.00).
-- Usage 2 now has 5.00 hours, 175.00 cost and is COMPLETED. It still uses sk 2.
-- Usage 10 now has 5.00 hours, 0.00 cost and is CANCELLED. It still uses sk 4.
-- There are no duplicate usage IDs and the watermark is 2026-11-03 11:30:00.

-- B4 repeat run: rerun ONLY the B3 transaction
BEGIN;

-- New facts: source records newer than the previous successful load,
-- not already present in fact_resource_usage.
-- Uncomment and complete this statement before execution.
INSERT INTO fact_resource_usage
 (usage_id,resource_sk,event_sk,date_sk,hours_used,recorded_cost,
  usage_status,source_last_updated)
SELECT u.usage_id, r.resource_sk, e.event_sk, d.date_sk,
       u.hours_used, u.recorded_cost, u.usage_status,
       u.last_updated
FROM operational_resource_usage u
JOIN dim_event e ON e.event_id=u.event_id
JOIN dim_date d ON d.full_date=u.usage_date
JOIN dim_resource r ON r.resource_id=u.resource_id
   AND u.usage_date::timestamp >= r.effective_from
   AND (r.effective_to IS NULL OR u.usage_date::timestamp < r.effective_to)
WHERE u.last_updated > (
    SELECT last_successful_load FROM etl_control
    WHERE process_name='resource_usage'
)
  AND NOT EXISTS (
      SELECT 1 FROM fact_resource_usage f
      WHERE f.usage_id = u.usage_id
  );

-- Changed facts: update only measures/status and source timestamp.
-- Never reassign the existing resource_sk for historical facts.
-- Uncomment and complete this statement before execution.
UPDATE fact_resource_usage f
SET hours_used = u.hours_used,
    recorded_cost = u.recorded_cost,
    usage_status = u.usage_status,
    source_last_updated = u.last_updated
FROM operational_resource_usage u
WHERE f.usage_id = u.usage_id
  AND u.last_updated > f.source_last_updated;

-- The watermark statement is provided. It is safe to execute only
-- AFTER both INSERT and UPDATE have been correctly completed.
-- Leave this commented until the ETL statements are complete.
UPDATE etl_control
SET last_successful_load = (
    SELECT GREATEST(
       (SELECT last_successful_load FROM etl_control
        WHERE process_name='resource_usage'),
       COALESCE(MAX(last_updated),TIMESTAMP '1900-01-01')
    ) FROM operational_resource_usage
)
WHERE process_name='resource_usage';
COMMIT;

-- AFTER rerun checks
SELECT (SELECT COUNT(*) FROM operational_resource_usage) AS source_count,
       (SELECT COUNT(*) FROM fact_resource_usage) AS fact_count,
       (SELECT SUM(hours_used) FROM fact_resource_usage) AS fact_hours,
       (SELECT SUM(recorded_cost) FROM fact_resource_usage) AS fact_cost;

SELECT usage_id,COUNT(*) AS copies FROM fact_resource_usage
GROUP BY usage_id HAVING COUNT(*)>1;

-- AFTER rerun:
-- There are still 63 source rows and 63 facts with 221.00 total hours and 13205.00 total cost.
-- There are no duplicate usage IDs. Nothing changed from before the rerun.
-- The INSERT added nothing because NOT EXISTS skips any usage_id already in the fact table.
-- The watermark (2026-11-03 11:30) is also past every source change so no new rows qualify.
-- The UPDATE changed nothing because it only updates facts where the source is newer and every fact is already up to date.
-- The watermark stayed the same because no source record is newer than it.
-- This shows the incremental ETL is repeatable. Running it again with no new changes doesn't create duplicates or change any results.