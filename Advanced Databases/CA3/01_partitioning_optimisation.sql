-- CMPU4003 Advanced Databases — CA3 Task A
-- Student number:
-- Assigned group (A/B/C): A
-- Complete TODOs; submit as 01_partitioning_optimisation.sql.
-- Prerequisite: existing Week 11 operational tables (do NOT rerun
-- CMPU4003-W11-setup.sql if they are already populated).
-- Use the exact TWO supplied queries for your group in TaskA-Queries.sql.
-- Do not submit that supplied query file separately.

-- ============================================================
-- A1 — BASELINE QUERY PERFORMANCE (ORIGINAL TABLE)
-- ============================================================
SELECT COUNT(*) AS resource_count FROM campusevents.resource;
SELECT COUNT(*) AS usage_count FROM campusevents.event_resource_usage;

-- A1 Query 1: paste your group's first supplied query below and prefix
-- with EXPLAIN (ANALYZE, BUFFERS).
-- A1 Query 1 (A-Q1: 2025 quarterly resource usage)
EXPLAIN (ANALYZE, BUFFERS)
SELECT date_trunc('quarter', usage_date)::date AS usage_quarter,
       COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage
WHERE usage_date >= DATE '2025-01-01'
  AND usage_date < DATE '2026-01-01'
GROUP BY date_trunc('quarter', usage_date)::date
ORDER BY usage_quarter;

-- A1-Q1 findings:
-- Execution time: 86.481 ms
-- Shared hits: 5018
-- Shared reads: 0
-- The main operations are a parallel sequential scan of the whole table. The table is then grouped into quarters then there is a small quicksort and the results 
-- are combined.
-- Most of the time is spent on scanning the table because PostgreSQL has to read all 500,000 just to find about 130,000 from 2025 and throws the rest away.
-- Grouping and sorting are cheap because there are only quarters in the result.
-- All data came from a memory so the cost is from checking the rows rather than from the disk.

-- A1 Query 2: repeat for the second supplied query.
EXPLAIN (ANALYZE, BUFFERS)
SELECT resource_id, COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage
WHERE usage_date >= DATE '2026-01-01'
  AND usage_date < DATE '2026-04-01'
GROUP BY resource_id
ORDER BY total_cost DESC, resource_id;

-- A1 -Q2 findings:
-- Execution time: 38.870 ms  
-- Shared hits: 5020
-- Shared reads: 0
-- The main operations are a parallel sequential scan of of the table. The table is then grouped by resource, then a quicksort by resource_id to merge the results from the two processes, combining them then a final quicksort by total cost.
-- The scan i sthe main cost of the process as it takes up roughly 26 of 31 ms per process. 
-- PostgreSQL reads all 500,000 rows to find only roughly 32,000 from January to March 2026 so most of the work is wasted.
-- Grouping 150 resources and sorting 150 rows is cheap. 
-- The buffer use is the same as Q1 because regardless of how small the date range is, the whole table has to be read.

-- ============================================================
-- A2 — PARTITIONING DESIGN AND IMPLEMENTATION
-- ============================================================

-- Remove the partitioned table if it already exists.
-- CASCADE also removes its associated partitions.
DROP TABLE IF EXISTS campusevents.event_resource_usage_part CASCADE;

-- PARTITION BY RANGE (usage_date): both Group A queries filter on a
-- usage_date range, so rows are divided into partitions by date.
--
-- The partition key (usage_date) must be included in the primary key
-- because PostgreSQL requires all partitioning columns to be included
-- in a primary key or unique constraint. usage_id alone is therefore
-- not enforced as unique across partitions (checked by validation below).
CREATE TABLE campusevents.event_resource_usage_part (
    usage_id BIGINT NOT NULL,
    event_id INTEGER NOT NULL REFERENCES campusevents.event(event_id),
    resource_id INTEGER NOT NULL REFERENCES campusevents.resource(resource_id),
    usage_date DATE NOT NULL,
    hours_used NUMERIC(5,2) NOT NULL CHECK (hours_used > 0),
    recorded_cost NUMERIC(10,2) NOT NULL CHECK (recorded_cost >= 0),
    usage_status VARCHAR(20) NOT NULL
        CHECK (usage_status IN ('COMPLETED','PLANNED','CANCELLED')),
    last_updated TIMESTAMP NOT NULL,
    PRIMARY KEY (usage_id, usage_date)
) PARTITION BY RANGE (usage_date);

CREATE TABLE campusevents.usage_before_2023
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM (MINVALUE) TO ('2023-01-01');

-- 2023 quarters
CREATE TABLE campusevents.usage_2023_q1
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2023-01-01') TO ('2023-04-01');

CREATE TABLE campusevents.usage_2023_q2
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2023-04-01') TO ('2023-07-01');

CREATE TABLE campusevents.usage_2023_q3
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2023-07-01') TO ('2023-10-01');

CREATE TABLE campusevents.usage_2023_q4
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2023-10-01') TO ('2024-01-01');

-- 2024 quarters
CREATE TABLE campusevents.usage_2024_q1
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2024-01-01') TO ('2024-04-01');

CREATE TABLE campusevents.usage_2024_q2
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2024-04-01') TO ('2024-07-01');

CREATE TABLE campusevents.usage_2024_q3
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2024-07-01') TO ('2024-10-01');

CREATE TABLE campusevents.usage_2024_q4
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2024-10-01') TO ('2025-01-01');

-- 2025 quarters
CREATE TABLE campusevents.usage_2025_q1
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2025-01-01') TO ('2025-04-01');

CREATE TABLE campusevents.usage_2025_q2
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2025-04-01') TO ('2025-07-01');

CREATE TABLE campusevents.usage_2025_q3
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2025-07-01') TO ('2025-10-01');

CREATE TABLE campusevents.usage_2025_q4
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2025-10-01') TO ('2026-01-01');

-- 2026 quarters
CREATE TABLE campusevents.usage_2026_q1
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2026-01-01') TO ('2026-04-01');

CREATE TABLE campusevents.usage_2026_q2
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2026-04-01') TO ('2026-07-01');

CREATE TABLE campusevents.usage_2026_q3
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2026-07-01') TO ('2026-10-01');

CREATE TABLE campusevents.usage_2026_q4
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2026-10-01') TO ('2027-01-01');

CREATE TABLE campusevents.usage_2027_onwards
PARTITION OF campusevents.event_resource_usage_part
FOR VALUES FROM ('2027-01-01') TO (MAXVALUE);

-- Population template

INSERT INTO campusevents.event_resource_usage_part
    (usage_id, event_id, resource_id, usage_date,
     hours_used, recorded_cost, usage_status, last_updated)
SELECT usage_id, event_id, resource_id, usage_date,
       hours_used, recorded_cost, usage_status, last_updated
FROM campusevents.event_resource_usage;

ANALYZE campusevents.event_resource_usage_part;

-- Rows per partition (boundary partitions expected to be empty)
SELECT tableoid::regclass AS partition, COUNT(*) AS rows
FROM campusevents.event_resource_usage_part
GROUP BY 1 ORDER BY 1;

-- Result: 16 quarterly partitions, each has roughly 32,100-32,900 rows except for 2026 Q4 which has 11,071 (data ends on 2026-10-31).
-- Totals per year:
-- 2023 = 130,369,
-- 2024 = 130,719
-- 2025 = 130,348
-- 2026 = 108,564
-- Total = 500,000. This matches the original table
--No rows in the usage_before_2023 or usage_2027_onwards boundary partitions so every row fell within a quarterly range.

-- Provided comparison templates; run after populating partitioned table.
SELECT 'original' AS source, COUNT(*) AS rows,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage
UNION ALL
SELECT 'partitioned', COUNT(*), SUM(recorded_cost)
FROM campusevents.event_resource_usage_part;
-- Result: original = 500,000 rows, total_cost = 65375480.54
-- Partitioned = 500,000 rows, total_cost = 65375480.54 (identical)

-- Missing usage IDs (expected zero):
SELECT COUNT(*) AS missing_usage_ids
FROM campusevents.event_resource_usage o
WHERE NOT EXISTS (
    SELECT 1 FROM campusevents.event_resource_usage_part p
    WHERE p.usage_id = o.usage_id
);
-- Result: 0 missing usage IDs.

-- Duplicate usage IDs (expected no rows):
SELECT usage_id, COUNT(*) AS copies
FROM campusevents.event_resource_usage_part
GROUP BY usage_id HAVING COUNT(*) > 1;
-- Result: no rows returned so there aren't any duplicate usage IDs.

-- A2 justification:
-- I used RANGE partitioning on usage_date because both Group A queries filter on date ranges so PostgreSQL can skip partitions outside the WHERE clause.
-- I went with quarters instead of years so Q2 (Jan-Mar 2026) only has to read one partition and Q1 reads four. 
-- 16 quarterly partitions cover the whole data range and the MINVALUE/MAXVALUE boundary partitions catch any other dates.
-- The PK has to be (usage_id, usage_date) because PostgreSQL needs the partition key in the PK so I checked for duplicate usage_ids above.
-- Trade off: if a usage_date changes to a different quarter, the row has to move partitions, which is slower than a normal update. That shouldn't
-- happen much with past records. Queries that don't filter on date won't benefit at all.


-- ============================================================
-- A3 — PARTITION PRUNING AND PERFORMANCE COMPARISON
-- ============================================================
-- Use the SAME two queries as A1, changing only the table reference
-- to campusevents.event_resource_usage_part.
-- A3 Query 1
EXPLAIN (ANALYZE, BUFFERS)
SELECT date_trunc('quarter', usage_date)::date AS usage_quarter,
       COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage_part
WHERE usage_date >= DATE '2025-01-01'
  AND usage_date < DATE '2026-01-01'
GROUP BY date_trunc('quarter', usage_date)::date
ORDER BY usage_quarter;
-- Comparison
-- Original ms: 86.481
-- Partition ms: 65.495
-- Original hits: 5018
-- Partition hits: 1317
-- Original reads: 0
-- Partition reads: 0
-- Partitions/Pruning: 4 of 18, yes.
-- Q1 was about 24% faster and the buffer hits dropped by about 74% because PostgreSQL pruned everything except the four partitions for 2025.
-- Instead of having one Parallel Seq Scan of the whole table, the plan now has a parallel Append over four small partition scans.
-- Since every row in the partitions were from 2025, no rows were thrown away.
-- The improvement is smaller than is suggested by the buffer drop since the query has to group and sum all 130,000 rows from 2025.
-- This isn't changed with partitioning.

-- A3 Query 2
EXPLAIN (ANALYZE, BUFFERS)
SELECT resource_id, COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage_part
WHERE usage_date >= DATE '2026-01-01'
  AND usage_date < DATE '2026-04-01'
GROUP BY resource_id
ORDER BY total_cost DESC, resource_id;
-- Comparison
-- Original ms: 38.870
-- Partition ms: 16.151
-- Original hits: 5020
-- Partition hits: 329
-- Original reads: 0
-- Partition reads: 0
-- Partitions/Pruning: 1 of 18, yes.
-- Q2 was about 58% faster and used 93% fewer buffers becuase pruning left only the 2026 Q1 partition.
-- This meant it matched the date range of the query exactly.
-- The plan required a single Seq Scan, HashAggregate and Sort with no parallel workers which made it simpler.
-- PostgreSQL decided that it wasn't worth using parallel seq scan as the parititon was small. 
-- Because of this the Gather Merge and partial/finalize aggregation steps from A1 are gone.
-- Partitioning here was useful because the query only needed 6% of the table and and quarterly partitions let it read just that 6%.


-- ============================================================
-- A4 — ADDITIONAL OPTIMISATION INVESTIGATION
-- ============================================================
-- Choose ONE query from your group and ONE technique from Week 11:
-- pg_prewarm, work_mem, materialized view or parallel execution.
-- Do NOT use indexing as the A4 technique.

-- Parallel execution will be applied to A-Q1 on the partitioned table.
-- A-Q1 still reads about 130,000 rows in four partitions and does a lot of grouping and summing so splitting the work across workers would help.
-- PostgreSQL chose one worker in A3.
-- There would be nothing to compare in A-Q2 becuase it ran without parallelism as it only read a small partition.
-- Here we can compare the query with parallel workers turned off against it being turned on to see how much the workers actually help.

-- Before, parallel workers disabled
SET max_parallel_workers_per_gather = 0;

EXPLAIN (ANALYZE, BUFFERS)
SELECT date_trunc('quarter', usage_date)::date AS usage_quarter,
       COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage_part
WHERE usage_date >= DATE '2025-01-01'
  AND usage_date < DATE '2026-01-01'
GROUP BY date_trunc('quarter', usage_date)::date
ORDER BY usage_quarter;
-- Results: 
-- Execution time: 113.908 ms
-- Shared hits: 1312
-- Reads: 0
-- Plan: one process scans the four 2025 partitions (130,348 rows), groups them into 4 quarters, then sorts the result.
-- Operations: Append, Seq Scan, HashAggregate, Sort (quicksort)

-- After,  parallel workers
RESET max_parallel_workers_per_gather;

EXPLAIN (ANALYZE, BUFFERS)
SELECT date_trunc('quarter', usage_date)::date AS usage_quarter,
       COUNT(*) AS usage_count,
       SUM(hours_used) AS total_hours,
       SUM(recorded_cost) AS total_cost
FROM campusevents.event_resource_usage_part
WHERE usage_date >= DATE '2025-01-01'
  AND usage_date < DATE '2026-01-01'
GROUP BY date_trunc('quarter', usage_date)::date
ORDER BY usage_quarter;
-- Results:
-- Execution Time: 110.128 ms 
-- Shared hits: 1317
-- Reads: 0
-- Plan: the work is split between the leader and 1 worker. Each one scans some of the 2025 partitions and groups its rows then the two results are merged into the final 4 quarters.
-- Operations: Parallel Append, Partial HashAggregate, Sort, Gather Merge,
-- Finalize GroupAggregate

-- Comparison:
-- Parallel execution only saved about 4 ms so performance stayed just about the same.
-- The buffer results were almost the same (1312 vs 1317) because the same four partitions are read either way.
-- While using parallel seq scans,  the work is split into partial aggregates that are merged at the end
-- (Gather Merge, Finalize GroupAggregate). 
-- With the parallelism off, one process does it all.
-- It didn't help much because PostgreSQL launched 1 worker since the partition was small and the cost of starting the worker and merging results cancelled most of the gain
-- Limitations: the benefit depends on table size and CPU cores and a roughly 4 ms difference is within normal variation between runs.
-- The reporting result is unchanged and has the same 4 quarterly totals since parallelism only changes how the work is split and doesn't change the query.