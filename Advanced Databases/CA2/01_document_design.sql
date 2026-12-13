/* ============================================================
   CMPU4003 Advanced Databases
   CA2 Task A — Document Data Modelling and Querying
   Student number:
   Variant: A
   ============================================================ */

/* INSTRUCTIONS
   - Submit this file as 01_document_design.sql.
   - Run the supplied Campus Events setup and your variant's source_data.sql first.
   - Keep all headings and labels unchanged; replace TODOs with your own SQL.
   - Represent ALL 50 main source records and ALL associated supporting records.
   - Insert at least 12 JSONB documents; do not use only 12 source records.
   - All OP1–OP5 queries/updates must operate on ca2_documents, not source tables.
   - Statements must run in order; include verification immediately after updates.
   - Record EXPLAIN output as SQL comments in the designated sections.
   - Do not submit the source_data.sql file or example solutions.
*/

-- ============================================================
-- PART_1: DOCUMENT DESIGN AND IMPLEMENTATION
-- ============================================================

DROP TABLE IF EXISTS ca2_documents;
CREATE TABLE ca2_documents (
    document_id TEXT PRIMARY KEY,
    document_data JSONB NOT NULL
);

-- DESIGN_REQUIREMENTS
-- Variant A: Represent feedback submissions and their question responses; event and student relationships; different question types.
-- Choose document granularity, nesting, embedding, referencing and/or selective duplication.
-- Preserve source identifiers and required relationships.
-- You may use joins and jsonb_build_object/jsonb_agg or valid JSONB literals.

-- DOCUMENT_IMPLEMENTATION

INSERT into ca2_documents(document_id, document_data)
SELECT
   f.feedback_id,
   jsonb_build_object(
   'feedback_id', f.feedback_id,
   'event', f.event_title,
   'event_id', f.event_id,
   'student_id', f.student_id,
   'overall_rating', f.overall_rating,
   'submitted_on',  f.submitted_on,
   'comment', f.comment,
   'answers', (
      SELECT jsonb_object_agg(
         r.question_id,
         jsonb_build_object(
         'question_text', r.question_text,
         'response_type', r.response_type,
         'value', CASE r.response_type
            WHEN 'rating' THEN to_jsonb(r.response_value::INTEGER)
            WHEN 'boolean' THEN to_jsonb(r.response_value::BOOLEAN)
            ELSE to_jsonb(r.response_value)
         END
         )
      )
      FROM campusevents.ca2_feedback_responses r
      WHERE r.feedback_id = f.feedback_id
   )
)
FROM campusevents.ca2_feedback f;

/* DESIGN_EXPLANATION 
ANSWER: 
Each of the documents represent one feedback submision with the feedback_id as a key e.g. FB001
Responses are embedded in an answers object with the key question_id. Since the source is text, the responses are converted to their specified type e.g. ratings are converted to numbers, booleans converted to true/false.
event_id and student_id are kept as references to the Campus Events event and students tables. The event title is duplicated so that feedback is displayed with the event's name without needing a join.
The top level event_id and overall_rating fields support filtering (OP1 and OP2) and the fixed answer paths allow reading, updating and adding responses(OP3, OP4 and OP5).
The trade off is that the duplicated event won't need a join however if the event were to be renamed, it would show the old name unless every document is updated. 
This tradeoff is justified since feedback is given after the event has actually happened so the title of the event is unlikely to change.
*/

-- ============================================================
-- PART_2: POSTGRESQL JSONB OPERATIONS
-- ============================================================

-- OP1: Retrieve feedback for a selected event.
SELECT
   document_id,
   document_data ->> 'feedback_id' AS feedback_id,
   document_data ->> 'event' AS event_title,
   document_data ->> 'overall_rating' AS overall_rating
FROM ca2_documents
WHERE document_data ->> 'event_id' = '1';

-- OP2: Find feedback with an overall rating above a specified value.
SELECT
   document_id,
   document_data ->> 'feedback_id' AS feedback_id,
   document_data ->> 'event' AS event_title,
   document_data ->> 'overall_rating' AS overall_rating
FROM ca2_documents
WHERE (document_data ->> 'overall_rating')::INTEGER > 3;

-- OP3: Retrieve responses to a selected evaluation question across feedback submissions.
SELECT
   document_id,
   document_data ->> 'feedback_id' AS feedback_id,
   document_data #>> '{answers, Q01, question_text}' AS question,
   document_data #>> '{answers, Q01, value}' AS answer
FROM ca2_documents
WHERE document_data -> 'answers'?'Q01';

-- OP4: Modify an existing response.
UPDATE ca2_documents
SET document_data = jsonb_set(
   document_data,
   '{answers,Q01,value}', 
   '3'::jsonb,
   false
)
WHERE document_id = 'FB001';

-- OP4_VERIFY
SELECT
   document_id,
   document_data #>> '{answers, Q01, value}' AS q1_changed_answer,
   document_data #>> '{answers, Q02, value}' AS q2_unchanged_answer,
   document_data ->> 'overall_rating' AS unchanged_rating,
   document_data ->> 'comment' AS comment
FROM ca2_documents
WHERE document_id = 'FB001';

-- OP5: Add a response to an additional question.
UPDATE ca2_documents
SET document_data = jsonb_set(
document_data,
'{answers}',
(document_data -> 'answers')
|| '{"Q06": {"question_text": "Attended before?", "response_type": "boolean", "value":true}}'::jsonb
)
WHERE document_id = 'FB001';

-- OP5_VERIFY
SELECT
   document_id,
   document_data #>> '{answers, Q06, value}' AS q6_added,
   document_data #>> '{answers, Q01, value}' AS q1_from_op4,
   document_data #>> '{answers, Q03, value}' AS q3_answer_unchanged,
   document_data ->> 'comment' AS comment_unchanged,
   (SELECT COUNT(*) 
   FROM jsonb_object_keys(document_data -> 'answers')) 
   AS answer_count
FROM ca2_documents
WHERE document_id = 'FB001';

/* OPERATIONS_EXPLANATION 
ANSWER:
OP1: I used the ->> operator to filter on event_id 1.

OP2: I used the ->> operator to extract the overall_rating then used ::INTEGER to comapre it to the number 3 numerically.

OP3: I used ? to keep only the documents whose answers contained the selected question and the #>> operator with the path '{answers, Q01, value}' to access the nested value.

OP4: I used jsonb_set() and the path '{answers, Q01, value}' to change FB001's Q01 answer from 2 to 3. 'false' stops it from creating an answer if it doesn't exist.

OP4 Verification: The #>> operator extracts the changed answer to Q01 and also extracts the answer to Q02 to show that it didn't affect other anwers.

OP5: I used the UPDATE and SET query and used the || operator to add a new question and answer into answers. I used jsonb_set() to put the updated answers back.

OP5 Verification: The #>> operator shows Q06 added. Q01 and Q03's answers unchanged. Count of all the answers to show it has changed from 3 to 4.
*/

-- ============================================================
-- PART_2: POSTGRESQL INDEX INVESTIGATION
-- ============================================================

-- INDEX_BEFORE
EXPLAIN (ANALYZE, BUFFERS)
SELECT document_id
FROM ca2_documents
WHERE document_data ->> 'event_id' = '1';

/* QUERY PLAN
Seq Scan on ca2_documents  (cost=0.00..23.20 rows=4 width=32) (actual time=1.230..2.311 rows=5 loops=1)
Filter: ((document_data ->> 'event_id'::text) = '1'::text)
Rows Removed by Filter: 45
Buffers: shared hit=5
Planning:
Buffers: shared hit=64
Planning Time: 0.499 ms
Execution Time: 2.391 ms
*/                                                                             

-- INDEX_CREATE
CREATE INDEX idx_ca2_event_id
ON ca2_documents((document_data ->> 'event_id'));

-- INDEX_AFTER
EXPLAIN (ANALYZE, BUFFERS)
SELECT document_id
FROM ca2_documents
WHERE document_data ->> 'event_id' = '1';

/* QUERY PLAN
Index Scan using idx_ca2_event_id on ca2_documents  (cost=0.14..2.36 rows=1 width=32) (actual time=0.946..0.955 rows=5 loops=1)
Index Cond: ((document_data ->> 'event_id'::text) = '1'::text)
Buffers: shared hit=4 read=1
Planning:
Buffers: shared hit=77 read=1
Planning Time: 0.522 ms
Execution Time: 1.027 ms
*/

/* INDEX_EVALUATION 
ANSWER:
I selected OP1 to filter on document_data ->> 'event_id' = '1' and created the index idx_ca2_event_id on that expression because an index only helps if it matches what the query it searches by and a B-tree suits = checks. 
Without the index, PostgreSQL read all 50 documents and threw away 45 documents (Seq Scan, cost 23.20, 2.391 ms). 
With the index, PostgreSQL went straight to the 5 matches (Index Scan, cost 2.36, 1.027 ms). 
It chose to use the index as it judged it to be cheaper than without but since there are only 50 documents the time saved is quite small. 
*/

-- END_OF_SQL_SUBMISSION
