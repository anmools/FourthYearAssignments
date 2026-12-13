/* ============================================================
CMPU4003 Advanced Databases
CA1 Task A — Physical Design and Query Performance
Student number:
Variant: A
============================================================ */

SET search_path TO campusevents, public;

/* SUBMISSION AND FORMATTING REQUIREMENTS
   - Add your CREATE INDEX statement only at the marked position for each task.
   - Do not change the supplied SELECT statements or test values.
   - Use uppercase SQL keywords, meaningful indentation and one major clause
     per line. Terminate every SQL statement with a semicolon.
   - Complete the labelled investigation-results blocks provided later in this file.
   - Write inside the block comments so that your explanation remains valid SQL.
   - Enter each investigation and index-size response after its existing label.
   - Use evidence from your own EXPLAIN (ANALYZE, BUFFERS) output.
   - Give exact figures rather than statements such as "the query was faster".
   - Complete every fixed MEASUREMENTS field without renaming or reordering it.
     Enter times as non-negative milliseconds, buffers as non-negative whole
     numbers, and index_used_after as YES or NO. Do not add units to values.
   - Keep each investigation concise: approximately 100–150 words is normally sufficient. This is guidance rather than a required word count.
   - Do not paste screenshots or the complete execution plan into this file.
   - Run the Index Size Investigation at the end of the file and record its
     results in the final comment block.
*/

-- ================================================================
-- A1: Event registration lookup
-- Required index name: idx_ca1_event_lookup
--
-- WORKLOAD INFORMATION
-- The Events Office uses this operational query frequently while managing an
-- individual event. Staff enter an event ID and retrieve registrations whose
-- status is REGISTERED or WAITLISTED. The event ID is highly selective; the
-- status condition identifies two commonly used operational states. The query
-- returns registration details and joins to event for descriptive information.
-- Students should optimise this query as a repeated point-lookup workload.
-- Approximate execution frequency: 150-200 times per day.
-- Relevant write activity: Registration rows are inserted throughout the day;
-- status and attended values are also updated regularly.
-- ================================================================

-- BEFORE: run and retain this plan before creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    r.registration_id, r.student_id, r.event_id, r.status,
    r.registered_at, r.attended, e.title, e.event_date
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
WHERE r.event_id = 10500
  AND r.status IN ('REGISTERED', 'WAITLISTED');

-- Add your CREATE INDEX statement below.
-- It must be named idx_ca1_event_lookup.


CREATE INDEX idx_ca1_event_lookup
ON registration(event_id, status)
INCLUDE(registration_id, student_id, registered_at, attended);

ANALYZE registration;


-- AFTER: run and retain this plan after creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    r.registration_id, r.student_id, r.event_id, r.status,
    r.registered_at, r.attended, e.title, e.event_date
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
WHERE r.event_id = 10500
  AND r.status IN ('REGISTERED', 'WAITLISTED');


-- ================================================================
-- A2: Upcoming-event waiting lists
-- Required index name: idx_ca1_waitlist
-- The index must be a partial index.
--
-- WORKLOAD INFORMATION
-- This report is run regularly when staff review waiting lists for events in a
-- selected future period. Only WAITLISTED registrations are relevant. The date
-- condition applies to event, while registration supplies the student and
-- registration details needed by the report. The query may return registrations
-- for many events and therefore represents a filtered reporting workload rather
-- than a lookup for one event.
-- Approximate execution frequency: 10-20 times per day.
-- Relevant write activity: New registrations are added throughout the day and
-- WAITLISTED rows are regularly changed to REGISTERED or CANCELLED.
-- ================================================================

-- BEFORE: run and retain this plan before creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    e.event_id, e.title, e.event_date,
    s.student_id, s.name, r.registered_at
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
JOIN student AS s ON s.student_id = r.student_id
WHERE r.status = 'WAITLISTED'
  AND e.event_date >= DATE '2026-01-01'
  AND e.event_date < DATE '2026-04-01';

-- Add your CREATE INDEX statement below.
-- It must be named idx_ca1_waitlist.

CREATE INDEX idx_ca1_waitlist
ON registration (event_id)
INCLUDE (student_id, registered_at)
WHERE status = 'WAITLISTED';

ANALYZE registration;


-- AFTER: run and retain this plan after creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    e.event_id, e.title, e.event_date,
    s.student_id, s.name, r.registered_at
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
JOIN student AS s ON s.student_id = r.student_id
WHERE r.status = 'WAITLISTED'
  AND e.event_date >= DATE '2026-01-01'
  AND e.event_date < DATE '2026-04-01';


-- ================================================================
-- A3: Attendance by event category
-- Required index name: idx_ca1_attendance_period
-- The index must use an appropriate partial-index condition.
--
-- WORKLOAD INFORMATION
-- Management runs this analytical query for a reporting period to compare
-- recorded attendance across event categories. Only registrations marked as
-- attended are included. The reporting range uses when a registration was
-- created (registered_at), not when attendance occurred. The query then joins
-- to event and category before aggregating the rows.
-- This is a periodic range-and-aggregation workload rather than a single-row
-- operational lookup.
-- Approximate execution frequency: Once per week.
-- Relevant write activity: Registrations are inserted continuously and attended
-- values are updated after each event.
-- ================================================================

-- BEFORE: run and retain this plan before creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    c.category_id, c.category_name,
    COUNT(*) AS attendance_count
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
JOIN category AS c ON c.category_id = e.category_id
WHERE r.registered_at >= TIMESTAMP '2026-01-01 00:00:00'
  AND r.registered_at < TIMESTAMP '2026-02-01 00:00:00'
  AND r.attended = TRUE
GROUP BY c.category_id, c.category_name
ORDER BY attendance_count DESC;



-- Add your CREATE INDEX statement below.
-- It must be named idx_ca1_attendance_period.
CREATE INDEX idx_ca1_attendance_period
ON registration (registered_at)
INCLUDE (event_id)
WHERE attended = TRUE;

ANALYZE registration;


-- AFTER: run and retain this plan after creating your index.
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    c.category_id, c.category_name,
    COUNT(*) AS attendance_count
FROM registration AS r
JOIN event AS e ON e.event_id = r.event_id
JOIN category AS c ON c.category_id = e.category_id
WHERE r.registered_at >= TIMESTAMP '2026-01-01 00:00:00'
  AND r.registered_at < TIMESTAMP '2026-02-01 00:00:00'
  AND r.attended = TRUE
GROUP BY c.category_id, c.category_name
ORDER BY attendance_count DESC;


-- ================================================================
-- INVESTIGATION RESULTS — complete all three blocks
-- ================================================================

/* A1 MEASUREMENTS
baseline_execution_ms: 4.337
revised_execution_ms: 0.172
baseline_shared_hits: 446
revised_shared_hits: 8
baseline_shared_reads: 0
revised_shared_reads: 0
index_used_after: YES
*/

/* A1 INVESTIGATION RESULTS
Baseline access/scan and join methods: Baseline used a nested loop. Event was accessed through Index Scan on event_pkey & registration through Index Scan on uq_student_event with event_id as its Index Cond. Status was Filter removing 7 rows. Planner estimated 92 rows vs 93 actual.

Baseline execution time and important buffer figures: Execution time was 4.337ms with 446 shared buffer hits and no reads. The first run was 466.934ms with identical buffer hits so the time was different but the work wasn't.

Plan after the index was created: Join remained as nested loop with event still accessed through an Index Scan on event_pkey. Registration was now accessed through an Index Only Scan on idx_ca1_event_lookup with both conditions in the Index Cond and no Filter. Heap Fetches was 0.

After-index execution time and important buffer figures: Execution time was 0.172 ms, with 8 shared buffer hits and no reads. 

Was idx_ca1_event_lookup used? Give evidence: Yes, the plan shows an Index Only Scan using idx_ca1_event_lookup, with event_id and status in the Index Cond.

Explanation of the change, or why little/no change occurred:The new index leads with event_id so the 93 matching entries were stored together and located directly unlike uq_student_event which leads with student_id. The drop from 446 to 8 buffers supports this as the timing difference alone would not be proof of improvement.

Justification for the index columns, their order and any INCLUDE columns: event_id is the equality key and is highly selective by reducing around 100,000 rows to 100 so itt leads. status is second because every execution filters on it which moves it from a Filter to Index Cond. The INCLUDE columns allow an Index Only Scan. Without them 98 buffers, with them 8 buffers. 

One maintenance cost or limitation of this index: Every insert adds an index entry. Because status is a key column and attended is an INCLUDE column, the regular updates to both values must also update the index. These updates can cause heap fetches reducing the benefit of the Index Only Scan.

Final recommendation — retain, revise or remove the index, with reasons: Retain it as the query runs 150–200 times a day and reduced buffers from 446 to 8. Reconsider if the query is run less often or if the measured benefit does not justify the index’s storage and the maintenance cost of the regular status and attended updates.
*/

/* A2 MEASUREMENTS
baseline_execution_ms: 1.315
revised_execution_ms: 1.056
baseline_shared_hits: 1105
revised_shared_hits: 1002
baseline_shared_reads: 0
revised_shared_reads: 0
index_used_after: YES
*/

/* A2 INVESTIGATION RESULTS
Baseline access/scan and join methods: Two nested loops were used. Event used a Seq scan with the date range as a Filter. 90 rows were kept and 922 removed. Registration used an index only scan on idx_ca1_event_lookup with event_id and status in the Index Cond where loops = 90. Student used an Index Scan on student_pkey where loops = 270. Plan estimated 268 vs 270 actual rows.

Baseline execution time and important buffer figures: 1.315 ms with 1105 shared hits and no reads. 11 for event, 284 for registration and 810 for the student lookups.

Plan after the index was created: Same join structure is used where registration now used an Index Only Scan on idx_ca1_waitlist with only event_id in the Index Cond as the index only contains WAITLISTED rows. Heap Fetches was 0.

After-index execution time and important buffer figures: Execution time was 1.056 ms with 1002 shared hits and no reads. Registration buffers fell from 284 to 181 while the student lookups stayed at 810.

Was idx_ca1_waitlist used? Give evidence: Yes, the plan shows an Index Only Scan using idx_ca1_waitlist with event_id in the Index Cond.

Explanation of the change, or why little/no change occurred: The partial index holds only the roughly 3,000 waitlisted rows so it is a lot smaller than idx_ca1_event_lookup and each of the 90 lookups accessed about 2 pages instead of about 3 (284 to 181 registratiobn buffers). The overall gain was small because the A1 index already served this query and the 810 student lookups cannot be reduced by a registration index.

Justification for the partial predicate, index columns, column order and any INCLUDE columns: The predicate status = 'WAITLISTED' matches the query and keeps only about 3000 of 100,061 rows. event_id is the only key column because registration is searched once per event. status is not needed as a key as every entry is waitlisted. student_id for the student join and registered_at which is returned are INCLUDE columns allowing an Index Only Scan.

One maintenance cost or limitation of this index: Inserts of REGISTERED or CANCELLED rows do not affect it but WAITLISTED rows are regularly changed to REGISTERED or CANCELLED and each change removes an entry from the index. It also overlaps with idx_ca1_event_lookup which already serves this query.

Final recommendation — retain, revise or remove the index, with reasons: Retain, as it is small and reduced registration buffers from 284 to 181 for a query run 10–20 times a day. However, as idx_ca1_event_lookup already serves this query, it could be removed if the priority was to minimise the number of indexes and the write cost they add.
*/

/* A3 MEASUREMENTS
baseline_execution_ms: 11.842
revised_execution_ms: 2.173
baseline_shared_hits: 860
revised_shared_hits: 26
baseline_shared_reads: 0
revised_shared_reads: 0
index_used_after: YES
*/

/* A3 INVESTIGATION RESULTS
Baseline access/scan, join and aggregation methods: Registration used a Seq scan with attended and registered_at range as a filter. This kept 1944 row and removed 98117. A Hash Join was used to join to event and then to category using a Nested Loop using category_pkey. Results are cached so only 6 lookups are needed. A HashAggregate then grouped the rows into 6 categories and a quicksort put them in order. Plan estimated 1885 vs 1944 actual rows.

Baseline execution time and important buffer figures: Execution time was 11.842 ms with 860 shared hits and no reads where 834 came from the Seq Scan on registration.

Plan after the index was created:Registration used an Index Only Scan on idx_ca1_attendance_period and the registered_at range in the Index Cond. No Filter and Heap Fetches 0. The category join changed to a Hash Join where the HashAggregate and Sort were unchanged.

After-index execution time and important buffer figures: Execution time was 2.173 ms with 26 shared hits and no reads. Registration buffers dropped from 834 to 11.

Was idx_ca1_attendance_period used? Give evidence:Yes, in the plan it used an Index Only Scan using idx_ca1_attendance_period with the registered_at range in the Index Cond.

Explanation of the change, or why little/no change occurred: The index is sorted by registered_at so PostgreSQL read the January 2026 range only instead of scanning the entire table and removing 98,117 rows. The partial predicate meant only attended rows were stored and the included event_id allowed the join without table visits. This reduced buffers from 860 to 26.

Justification for the partial predicate, index columns, column order and any INCLUDE columns: The predicate was attended = TRUE because the query always needs it while the date range changes each reporting period. The key is registered_at so any time period can be searched as a range. event_id is the only INCLUDE column as it's required for the join which allows an Index Only Scan.

One maintenance cost or limitation of this index: Most of the registrations matched attended = TRUE so the index still keeps most rows. The attended values are updated after each event and each updates to TRUE adds an entry.

Final recommendation — retain, revise or remove the index, with reasons: Remove. Despite the fact the buffers fell from 860 to 26, the query only runs once a week. The baseline of roughly 12ms is acceptable. Since the attendance gets updated after every event, the write cost can outweigh the benefit.
*/

-- ================================================================
-- INDEX SIZE INVESTIGATION — complete after creating all three indexes
-- ================================================================

WITH required_indexes(index_name) AS (
    VALUES
        ('idx_ca1_event_lookup'),
        ('idx_ca1_waitlist'),
        ('idx_ca1_attendance_period')
), index_sizes AS (
    SELECT
        index_name,
        pg_relation_size(to_regclass('campusevents.' || index_name)) AS size_bytes
    FROM required_indexes
)
SELECT index_name, size_bytes, pg_size_pretty(size_bytes) AS readable_size
FROM index_sizes
UNION ALL
SELECT 'TOTAL', SUM(size_bytes), pg_size_pretty(SUM(size_bytes))
FROM index_sizes
ORDER BY index_name;

/* INDEX SIZE RESULTS
idx_ca1_event_lookup size in bytes: 5914624
idx_ca1_waitlist size in bytes: 114688
idx_ca1_attendance_period size in bytes: 1998848
Combined size in bytes: 8028160
Largest index: idx_ca1_event_lookup

Reason for the size differences:idx_ca1_event_lookup holds every registration with two key and four INCLUDE columns. Due to this it's nearly as big as the registration table itself. idx_ca1_attendance_period holds over half of rows because most registrations are attended but each entry only stores two columns. idx_ca1_waitlist holds only the roughly 3,000 WAITLISTED rows so it is the smallest.

Potential overlap or redundancy: Both idx_ca1_event_lookup and idx_ca1_waitlist overlap as the A2 baseline already used idx_ca1_event_lookup so idx_ca1_waitlist only reduced A2 from 1105 to 1002 buffers. idx_ca1_attendance_period does not overlap with the others as it is the only index on registered_at.

Effect on inserts and updates:Each of the inserts adds an entry to idx_ca1_event_lookup and to idx_ca1_waitlist if the row is WAITLISTED. Status updates affect idx_ca1_event_lookup and idx_ca1_waitlist while attended updates affect idx_ca1_event_lookup, as attended is an INCLUDE column, and idx_ca1_attendance_period.

Do the observed benefits justify the storage and maintenance costs?: Yes for idx_ca1_event_lookup. The buffers fell from 446 to 8 on a query run 150–200 times a day. For idx_ca1_waitlist, yes as its 114688 bytes cost little but its gain over the A1 index was small. For idx_ca1_attendance_period, no since although the buffers fell from 860 to 26, for a weekly query its 1,998,848 bytes and the attendance update cost outweigh the benefit.

Final recommendation — which indexes should be retained?: Retain idx_ca1_event_lookup because it's used for the most frequently used query. Retain idx_ca1_waitlist as it is small and cost is negligible. Remove idx_ca1_attendance_period, as a weekly report taking about 12 ms does not justify the second largest index and its continuous attendance update cost.
*/
