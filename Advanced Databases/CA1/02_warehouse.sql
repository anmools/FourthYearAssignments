/* ============================================================
CMPU4003 Advanced Databases
CA1 Task B - Dimensional Modelling and Data Warehouse Design
Student number: 
============================================================ */

-- Dimensional Model

-- Business process: A student registers for a campus event. The system records the registration status and attendance where applicable.

-- Fact-table grain: In fact_registration, one student's registration for one event is represented by one row.

-- Dimensions: dim_date (when the registration was created), dim_student (who registered including the programme), dim_event (what event including the category, venue, building and capacities).

-- Measures: registration_count, This will always 1 on each row, and attendance_count, This will be either 0 or 1 on each row.
CREATE SCHEMA IF NOT EXISTS ca1_warehouse;

DROP TABLE IF EXISTS ca1_warehouse.fact_registration;
DROP TABLE IF EXISTS ca1_warehouse.dim_date;
DROP TABLE IF EXISTS ca1_warehouse.dim_student;
DROP TABLE IF EXISTS ca1_warehouse.dim_event;

-- Dimension Tables

CREATE TABLE ca1_warehouse.dim_date (
  date_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_date DATE NOT NULL UNIQUE,
  day_number SMALLINT NOT NULL,
  day_name VARCHAR(9) NOT NULL,
  month_number SMALLINT NOT NULL,
  month_name VARCHAR(9) NOT NULL,
  quarter_number SMALLINT NOT NULL
    CHECK (quarter_number IN (1, 2, 3, 4)),
  year_number SMALLINT NOT NULL
);

CREATE TABLE ca1_warehouse.dim_student (
  student_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_student_id INTEGER NOT NULL UNIQUE,
  student_name  VARCHAR(100) NOT NULL,
  programme VARCHAR(50) NOT NULL
);

CREATE TABLE ca1_warehouse.dim_event (
  event_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_event_id INTEGER NOT NULL UNIQUE,
  event_title VARCHAR(150) NOT NULL,
  event_date TIMESTAMP NOT NULL,
  category_name VARCHAR(50) NOT NULL,
  venue_name VARCHAR(100) NOT NULL,
  building VARCHAR(100) NOT NULL,
  event_capacity INTEGER NOT NULL
  CHECK (event_capacity > 0),
  venue_capacity   INTEGER NOT NULL
  CHECK (venue_capacity > 0)
);

-- Fact Table

CREATE TABLE ca1_warehouse.fact_registration (
  registration_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_registration_id INTEGER NOT NULL UNIQUE,
  date_key INTEGER NOT NULL
  REFERENCES ca1_warehouse.dim_date (date_key),
  student_key INTEGER NOT NULL
  REFERENCES ca1_warehouse.dim_student (student_key),
  event_key INTEGER NOT NULL
  REFERENCES ca1_warehouse.dim_event (event_key),
  registration_status VARCHAR(20) NOT NULL
  CHECK (
    registration_status IN
    ('REGISTERED', 'WAITLISTED', 'CANCELLED')
  ),
  registration_count SMALLINT NOT NULL
  CHECK (registration_count = 1),
  attendance_count SMALLINT NOT NULL
  CHECK (attendance_count IN (0, 1)),

  CONSTRAINT uq_fact_student_event
    UNIQUE (student_key, event_key),

  CONSTRAINT check_cancelled_not_attended
    CHECK (NOT (registration_status = 'CANCELLED' AND attendance_count = 1))
);


/*
Design Justification

1. Why you selected your fact-table grain; I chose this grain because the management questions count or filter individual registrations by programme, category, building, month or status. The most detailed it can get is one row per registration so it can be added up to a total. You can't group registrations by programme if the grain was a summary grain as it would lose which student registered.

2. How each dimension supports the analytical requirements; To support the analytical requirements, dim_date allows management to analyse registrations by month_number and year_number so we're not combining the same month in different years. dim_student allows the registrations to be grouped by programme. dim_event allows the registrations to be grouped by event, category, venue and building.

3. Why category, venue and building information is located where you placed it; This is since each event has only a single category and isn't in multiple venues at once. If we keep them in dim_event only one join is needed by the analysis instead of another category and venue table. The downside of this is that category and venue names can be repeated in other events.

4. Why registration status is located where you placed it; It's in the fact tbale because it is used to filter. It describes a single registration and not the student themself as a the same student is able to be registered for one event and cancelled for another so this can't go in dim_student.

5. Which values in your fact table are measures, and whether those measures are additive at the declared grain; registration_count, which is always 1, and attendance_count, which could be 0 or 1, are the measures in this case. The sum of them gives the total registrations or total attendences so both are attitive at this grain. It would be meaningless to sum the capacity in registration rows because the capacity belongs to the event and not each registration.

6. Why the warehouse uses surrogate keys while also retaining source identifiers; The warehouse generates the surrogate keys to link the tables so the warehouse isn't depending on the source system ID. The Source IDs are NOT NULL UNIQUE so each row can be traced back to the operational database and avoids the same record being loaded multiple times.

7. One design decision you made to protect the meaning of the fact table through a database constraint; One design decision I took to protect the meaning of the fact table through a database constraint is the CHECK(registration count = 1). I have this as one row should be one registration so in every row registration_count must be 1 which allows SUM(registration_count) to correctly count them. If I didn;t have this CHECK a registration_count of higher than 1 could be added which would mean that row is acting as multiple registrations. This would contradict the grain and the total would be incorrect. Since we have that check, PostgreSQL will reject the rogue row so the meaning of each row will stay protected.
*/