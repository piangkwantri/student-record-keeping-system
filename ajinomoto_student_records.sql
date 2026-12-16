-- ============================================================
-- STUDENT RECORD KEEPING SYSTEM  (Group: Ajinomoto+)
-- Course: SCIM252 Database Management
-- File: ajinomoto_student_records.sql   (one script, final submission)
-- DBMS: PostgreSQL
--
-- HOW TO RUN
--   Create an empty database (e.g. student_performance_db), open the
--   Query Tool on it, and run this whole file from start to finish.
--   The script runs without stopping:
--     * every use case runs inside BEGIN ... ROLLBACK, so the sample
--       data stays the same for the next part;
--     * every constraint test is wrapped in a DO block that catches the
--       expected error and prints "PASSED ..." in the Messages tab.
--
-- ORDER
--   Part 1  Schema: 6 tables (3NF) + audit trigger
--   Part 2  Sample data
--   Part 3  Rules the database enforces (constraint tests)
--   Part 4  Use cases: data entry (insert)
--   Part 5  Use cases: data modification (update) and deletion
--   Part 6  Business questions Q1 - Q7
--   Part 7  Trigger tests and Q8 (history of mark changes)
-- ============================================================


-- ########################################################################
-- PART 1  SCHEMA: 6 TABLES (3NF) + AUDIT TRIGGER
-- ########################################################################

-- ============================================================
-- STUDENT RECORD KEEPING SYSTEM
-- File: 01_schema.sql
-- Description: Creates all tables (normalized to 3NF)
-- Database: student_performance_db (PostgreSQL)
-- ============================================================

-- Create the database first (pgAdmin: right-click Databases > Create > Database,
-- name it student_performance_db), then connect to it and run everything below.

-- ---------------------------------------------------------------------------
-- Reset (safe to re-run)
-- Drops in reverse dependency order
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS marks_audit;
DROP TABLE IF EXISTS enrollments  CASCADE;
DROP TABLE IF EXISTS courses      CASCADE;
DROP TABLE IF EXISTS students     CASCADE;
DROP TABLE IF EXISTS instructors  CASCADE;
DROP TABLE IF EXISTS departments  CASCADE;

-- ---------------------------------------------------------------------------
-- Table 1: Departments
-- One row per department, so the name is typed only once
-- ---------------------------------------------------------------------------
CREATE TABLE departments (
    department_id   SERIAL       PRIMARY KEY,
    department_name VARCHAR(50)  NOT NULL UNIQUE
);

-- ---------------------------------------------------------------------------
-- Table 2: Instructors
-- Replaces the free-text courses.instructor column
-- ---------------------------------------------------------------------------
CREATE TABLE instructors (
    instructor_id   SERIAL       PRIMARY KEY,
    instructor_name VARCHAR(100) NOT NULL,
    email           VARCHAR(100) NOT NULL UNIQUE,
    department_id   INT          NOT NULL,
    FOREIGN KEY (department_id) REFERENCES departments(department_id)
);

-- ---------------------------------------------------------------------------
-- Table 3: Students
-- department (text) -> department_id (FK)
-- ---------------------------------------------------------------------------
CREATE TABLE students (
    student_id      SERIAL       PRIMARY KEY,
    first_name      VARCHAR(50)  NOT NULL,
    last_name       VARCHAR(50)  NOT NULL,
    email           VARCHAR(100) NOT NULL UNIQUE,
    department_id   INT          NOT NULL,
    year_of_study   INT          NOT NULL CHECK (year_of_study BETWEEN 1 AND 4),
    date_of_birth   DATE,
    enrolled_on     DATE         DEFAULT CURRENT_DATE,
    FOREIGN KEY (department_id) REFERENCES departments(department_id)
);

-- -------------------------
-- Table 4: Courses
-- department (text)  -> department_id (FK)
-- instructor (text)  -> instructor_id (FK)
-- -------------------------
CREATE TABLE courses (
    course_id       SERIAL       PRIMARY KEY,
    course_code     VARCHAR(10)  NOT NULL UNIQUE,
    course_name     VARCHAR(100) NOT NULL,
    department_id   INT          NOT NULL,
    credits         INT          NOT NULL CHECK (credits BETWEEN 1 AND 6),
    instructor_id   INT          NOT NULL,
    FOREIGN KEY (department_id) REFERENCES departments(department_id),
    FOREIGN KEY (instructor_id) REFERENCES instructors(instructor_id)
);

-- ---------------------------------------------------------------------------
-- Table 5: Enrollments
-- marks_obtained is NULL until the instructor enters the score
-- ---------------------------------------------------------------------------
CREATE TABLE enrollments (
    enrollment_id   SERIAL        PRIMARY KEY,
    student_id      INT           NOT NULL,
    course_id       INT           NOT NULL,
    semester        VARCHAR(20)   NOT NULL,
    academic_year   VARCHAR(10)   NOT NULL,
    marks_obtained  DECIMAL(5,2)  CHECK (marks_obtained BETWEEN 0 AND 100),
    FOREIGN KEY (student_id) REFERENCES students(student_id),
    FOREIGN KEY (course_id)  REFERENCES courses(course_id),
    UNIQUE (student_id, course_id, semester, academic_year)
);


-- ============================================================
-- STUDENT RECORD KEEPING SYSTEM
-- File: 02_sample_data.sql
-- Description: Inserts sample data (run AFTER 01_schema.sql)
-- Insert order matters (FK dependencies):
--   departments -> instructors -> students -> courses -> enrollments
-- ============================================================

-- ---------------------------------------------------------------------------
-- Departments (3 records)
-- 1 = Computer Science, 2 = Data Science, 3 = Electronics

-- ----------------------------------------------------------------------------
-- 1. CREATE AUDIT TABLE (marks_audit)
-- Stores historical records whenever marks_obtained in enrollments changes
-- ----------------------------------------------------------------------------
CREATE TABLE marks_audit (
    audit_id SERIAL PRIMARY KEY,
    enrollment_id INTEGER NOT NULL REFERENCES enrollments(enrollment_id) ON DELETE CASCADE,
    old_marks NUMERIC(5,2),
    new_marks NUMERIC(5,2),
    changed_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 2. CREATE TRIGGER FUNCTION
-- Inserts a row into marks_audit capturing OLD and NEW marks_obtained
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_log_marks_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO marks_audit (
        enrollment_id,
        old_marks,
        new_marks,
        changed_at
    )
    VALUES (
        NEW.enrollment_id,
        OLD.marks_obtained,
        NEW.marks_obtained,
        NOW()
    );
    RETURN NULL;  -- AFTER trigger: return value is ignored
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. CREATE TRIGGER
-- Fires AFTER UPDATE of marks_obtained ONLY when the value actually changes
-- ----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_audit_marks_update ON enrollments;

CREATE TRIGGER trg_audit_marks_update
AFTER UPDATE OF marks_obtained ON enrollments
FOR EACH ROW
WHEN (OLD.marks_obtained IS DISTINCT FROM NEW.marks_obtained)
EXECUTE FUNCTION fn_log_marks_change();


-- ########################################################################
-- PART 2  SAMPLE DATA
-- ########################################################################

-- ---------------------------------------------------------------------------
INSERT INTO departments (department_name) VALUES
('Computer Science'),
('Data Science'),
('Electronics');

-- ---------------------------------------------------------------------------
-- Instructors (8 records)
-- instructor_id follows the order below (1-8)
-- ---------------------------------------------------------------------------
INSERT INTO instructors (instructor_name, email, department_id) VALUES
('Dr. Ramesh Kumar',   'ramesh.kumar@college.edu',   1),  -- 1
('Prof. Sunita Patel', 'sunita.patel@college.edu',   1),  -- 2
('Dr. Anjali Menon',   'anjali.menon@college.edu',   2),  -- 3
('Prof. Vijay Nair',   'vijay.nair@college.edu',     2),  -- 4
('Dr. Pradeep Sharma', 'pradeep.sharma@college.edu', 3),  -- 5
('Prof. Meera Iyer',   'meera.iyer@college.edu',     1),  -- 6
('Dr. Kavitha Rao',    'kavitha.rao@college.edu',    2),  -- 7
('Prof. Sunil Joshi',  'sunil.joshi@college.edu',    3);  -- 8

-- ---------------------------------------------------------------------------
-- Students (15 records)
-- ---------------------------------------------------------------------------
INSERT INTO students (first_name, last_name, email, department_id, year_of_study, date_of_birth) VALUES
('Aarav',   'Sharma', 'aarav.sharma@college.edu',  1, 3, '2003-04-12'),  -- 1
('Priya',   'Reddy',  'priya.reddy@college.edu',   1, 3, '2003-07-22'),  -- 2
('Kiran',   'Mehta',  'kiran.mehta@college.edu',   2, 2, '2004-01-15'),  -- 3
('Neha',    'Gupta',  'neha.gupta@college.edu',    2, 2, '2004-03-08'),  -- 4
('Rohit',   'Verma',  'rohit.verma@college.edu',   3, 1, '2005-09-19'),  -- 5
('Sneha',   'Iyer',   'sneha.iyer@college.edu',    1, 4, '2002-11-30'),  -- 6
('Arjun',   'Nair',   'arjun.nair@college.edu',    3, 3, '2003-06-25'),  -- 7
('Divya',   'Pillai', 'divya.pillai@college.edu',  2, 1, '2005-02-14'),  -- 8
('Vikram',  'Singh',  'vikram.singh@college.edu',  1, 2, '2004-08-01'),  -- 9
('Lakshmi', 'Rao',    'lakshmi.rao@college.edu',   2, 4, '2002-05-17'),  -- 10
('Manish',  'Joshi',  'manish.joshi@college.edu',  1, 1, '2005-12-03'),  -- 11
('Ananya',  'Das',    'ananya.das@college.edu',    3, 2, '2004-10-28'),  -- 12
('Suresh',  'Kumar',  'suresh.kumar@college.edu',  2, 3, '2003-03-09'),  -- 13
('Pooja',   'Mishra', 'pooja.mishra@college.edu',  1, 4, '2002-07-21'),  -- 14
('Rahul',   'Pandey', 'rahul.pandey@college.edu',  3, 1, '2005-04-16');  -- 15 (no enrollments)

-- ---------------------------------------------------------------------------
-- Courses (8 records)
-- ---------------------------------------------------------------------------
INSERT INTO courses (course_code, course_name, department_id, credits, instructor_id) VALUES
('CS101', 'Introduction to Programming',   1, 4, 1),  -- 1
('CS201', 'Data Structures & Algorithms',  1, 4, 2),  -- 2
('DS101', 'Statistics for Data Science',   2, 3, 3),  -- 3
('DS201', 'Machine Learning Fundamentals', 2, 4, 4),  -- 4
('EC101', 'Basic Electronics',             3, 3, 5),  -- 5
('CS301', 'Database Management Systems',  1, 4, 6),  -- 6
('DS301', 'Data Visualization',            2, 3, 7),  -- 7
('EC201', 'Digital Circuits',              3, 4, 8);  -- 8

-- ---------------------------------------------------------------------------
-- Enrollments (35 records)
-- 30 completed enrollments with marks + 5 current-semester (2025-26)
-- enrollments with no marks yet (marks_obtained = NULL): ids 31-35
-- ---------------------------------------------------------------------------
INSERT INTO enrollments (student_id, course_id, semester, academic_year, marks_obtained) VALUES
(1, 1, 'Semester 1', '2023-24', 88),  -- 1
(1, 2, 'Semester 2', '2023-24', 76),  -- 2
(1, 6, 'Semester 1', '2024-25', 91),  -- 3
(2, 1, 'Semester 1', '2023-24', 95),  -- 4
(2, 2, 'Semester 2', '2023-24', 89),  -- 5
(2, 6, 'Semester 1', '2024-25', 84),  -- 6
(3, 3, 'Semester 1', '2023-24', 72),  -- 7
(3, 4, 'Semester 2', '2023-24', 65),  -- 8
(3, 7, 'Semester 1', '2024-25', 78),  -- 9
(4, 3, 'Semester 1', '2023-24', 90),  -- 10
(4, 4, 'Semester 2', '2023-24', 85),  -- 11
(4, 7, 'Semester 1', '2024-25', 80),  -- 12
(5, 5, 'Semester 1', '2024-25', 55),  -- 13
(5, 8, 'Semester 2', '2024-25', 60),  -- 14
(6, 1, 'Semester 1', '2020-21', 92),  -- 15
(6, 2, 'Semester 2', '2020-21', 88),  -- 16
(6, 6, 'Semester 1', '2021-22', 94),  -- 17
(7, 5, 'Semester 1', '2023-24', 70),  -- 18
(7, 8, 'Semester 2', '2023-24', 68),  -- 19
(8, 3, 'Semester 1', '2024-25', 82),  -- 20
(8, 7, 'Semester 2', '2024-25', 75),  -- 21
(9, 1, 'Semester 1', '2023-24', 63),  -- 22
(9, 2, 'Semester 2', '2023-24', 58),  -- 23
(10, 3, 'Semester 1', '2020-21', 96),  -- 24
(10, 4, 'Semester 2', '2020-21', 91),  -- 25
(10, 7, 'Semester 1', '2021-22', 87),  -- 26
(11, 1, 'Semester 1', '2024-25', 50),  -- 27
(12, 5, 'Semester 1', '2023-24', 73),  -- 28
(13, 3, 'Semester 1', '2023-24', 66),  -- 29
(14, 6, 'Semester 1', '2020-21', 88),  -- 30
-- current semester (2025-26): not graded yet
(8, 4, 'Semester 1', '2025-26', NULL),  -- 31
(9, 6, 'Semester 1', '2025-26', NULL),  -- 32
(11, 2, 'Semester 1', '2025-26', NULL),  -- 33
(12, 8, 'Semester 1', '2025-26', NULL),  -- 34
(15, 5, 'Semester 1', '2025-26', NULL);  -- 35


-- ---------------------------------------------------------------------------
-- Quick check: expected counts 3 / 8 / 15 / 8 / 35
-- ---------------------------------------------------------------------------
SELECT 'departments' AS table_name, COUNT(*) AS row_count FROM departments
UNION ALL
SELECT 'instructors', COUNT(*) FROM instructors
UNION ALL
SELECT 'students',    COUNT(*) FROM students
UNION ALL
SELECT 'courses',     COUNT(*) FROM courses
UNION ALL
SELECT 'enrollments', COUNT(*) FROM enrollments;


-- ########################################################################
-- PART 3  RULES THE DATABASE ENFORCES (CONSTRAINT TESTS)
-- Each test tries to save wrong data on purpose. The database must reject it.
-- PASSED in the Messages tab = the rule worked. Nothing is saved.
-- (PRIMARY KEY uniqueness is covered by SERIAL ids and the FK tests.)
-- ########################################################################

-- B1: Delete a student who still has enrollments
-- Expected error: update or delete on table "students" violates foreign key constraint "enrollments_student_id_fkey"
DO $$
BEGIN
    DELETE FROM students
    WHERE student_id = 1;
    RAISE EXCEPTION 'TEST FAILED: B1: Delete a student who still has enrollments was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED B1: Delete a student who still has enrollments: %', SQLERRM;
END $$;

-- B2: Delete a course that students are enrolled in
-- Expected error: update or delete on table "courses" violates foreign key constraint "enrollments_course_id_fkey"
DO $$
BEGIN
    DELETE FROM courses
    WHERE course_code = 'CS101';
    RAISE EXCEPTION 'TEST FAILED: B2: Delete a course that students are enrolled in was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED B2: Delete a course that students are enrolled in: %', SQLERRM;
END $$;

-- B3: Delete a department that still has instructors, students and courses
-- Expected error: update or delete on table "departments" violates foreign key constraint "instructors_department_id_fkey" also point to this department)
DO $$
BEGIN
    DELETE FROM departments
    WHERE department_name = 'Data Science';
    RAISE EXCEPTION 'TEST FAILED: B3: Delete a department that still has instructors, students and courses was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED B3: Delete a department that still has instructors, students and courses: %', SQLERRM;
END $$;

-- B4: Delete an instructor who still teaches a course
-- Expected error: update or delete on table "instructors" violates foreign key constraint "courses_instructor_id_fkey"
DO $$
BEGIN
    DELETE FROM instructors
    WHERE instructor_id = 1;
    RAISE EXCEPTION 'TEST FAILED: B4: Delete an instructor who still teaches a course was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED B4: Delete an instructor who still teaches a course: %', SQLERRM;
END $$;

-- C1: Duplicate student email
-- Expected error: duplicate key value violates unique constraint "students_email_key"
DO $$
BEGIN
    INSERT INTO students (first_name, last_name, email, department_id, year_of_study)
    VALUES ('Test', 'Student', 'aarav.sharma@college.edu', 1, 1);
    RAISE EXCEPTION 'TEST FAILED: C1: Duplicate student email was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C1: Duplicate student email: %', SQLERRM;
END $$;

-- C2: Duplicate course code
-- Expected error: duplicate key value violates unique constraint "courses_course_code_key"
DO $$
BEGIN
    INSERT INTO courses (course_code, course_name, department_id, credits, instructor_id)
    VALUES ('CS101', 'Another Programming Course', 1, 3, 1);
    RAISE EXCEPTION 'TEST FAILED: C2: Duplicate course code was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C2: Duplicate course code: %', SQLERRM;
END $$;

-- C3: Same student, same course, same semester and academic year
-- Expected error: duplicate key value violates unique constraint "enrollments_student_id_course_id_semester_academic_year_key"
DO $$
BEGIN
    INSERT INTO enrollments (student_id, course_id, semester, academic_year)
    VALUES (1, 1, 'Semester 1', '2023-24');
    RAISE EXCEPTION 'TEST FAILED: C3: Same student, same course, same semester and academic year was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C3: Same student, same course, same semester and academic year: %', SQLERRM;
END $$;

-- C4a: Year of study 5 (must be 1 to 4)
-- Expected error: new row for relation "students" violates check constraint "students_year_of_study_check"
DO $$
BEGIN
    INSERT INTO students (first_name, last_name, email, department_id, year_of_study)
    VALUES ('Test', 'Year5', 'test.year5@college.edu', 1, 5);
    RAISE EXCEPTION 'TEST FAILED: C4a: Year of study 5 (must be 1 to 4) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C4a: Year of study 5 (must be 1 to 4): %', SQLERRM;
END $$;

-- C4b: Year of study 0
-- Expected error: same as C4a
DO $$
BEGIN
    INSERT INTO students (first_name, last_name, email, department_id, year_of_study)
    VALUES ('Test', 'Year0', 'test.year0@college.edu', 1, 0);
    RAISE EXCEPTION 'TEST FAILED: C4b: Year of study 0 was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C4b: Year of study 0: %', SQLERRM;
END $$;

-- C5: Credits 7 (must be 1 to 6)
-- Expected error: new row for relation "courses" violates check constraint "courses_credits_check"
DO $$
BEGIN
    INSERT INTO courses (course_code, course_name, department_id, credits, instructor_id)
    VALUES ('CS999', 'Too Many Credits', 1, 7, 1);
    RAISE EXCEPTION 'TEST FAILED: C5: Credits 7 (must be 1 to 6) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C5: Credits 7 (must be 1 to 6): %', SQLERRM;
END $$;

-- C6a: Marks 101 (must be 0 to 100)
-- Expected error: new row for relation "enrollments" violates check constraint "enrollments_marks_obtained_check"
DO $$
BEGIN
    UPDATE enrollments
    SET marks_obtained = 101
    WHERE enrollment_id = 1;
    RAISE EXCEPTION 'TEST FAILED: C6a: Marks 101 (must be 0 to 100) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C6a: Marks 101 (must be 0 to 100): %', SQLERRM;
END $$;

-- C6b: Marks -1
-- Expected error: same as C6a
DO $$
BEGIN
    UPDATE enrollments
    SET marks_obtained = -1
    WHERE enrollment_id = 1;
    RAISE EXCEPTION 'TEST FAILED: C6b: Marks -1 was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C6b: Marks -1: %', SQLERRM;
END $$;

-- C7: Student without a first name
-- Expected error: null value in column "first_name" of relation "students" violates not-null constraint
DO $$
BEGIN
    INSERT INTO students (first_name, last_name, email, department_id, year_of_study)
    VALUES (NULL, 'NoName', 'no.name@college.edu', 1, 1);
    RAISE EXCEPTION 'TEST FAILED: C7: Student without a first name was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C7: Student without a first name: %', SQLERRM;
END $$;

-- C8: Enroll in a course that does not exist (course_id 999)
-- Expected error: insert or update on table "enrollments" violates foreign key constraint "enrollments_course_id_fkey"
DO $$
BEGIN
    INSERT INTO enrollments (student_id, course_id, semester, academic_year)
    VALUES (1, 999, 'Semester 1', '2025-26');
    RAISE EXCEPTION 'TEST FAILED: C8: Enroll in a course that does not exist (course_id 999) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C8: Enroll in a course that does not exist (course_id 999): %', SQLERRM;
END $$;

-- C9: Enroll a student who does not exist (student_id 999)
-- Expected error: insert or update on table "enrollments" violates foreign key constraint "enrollments_student_id_fkey"
DO $$
BEGIN
    INSERT INTO enrollments (student_id, course_id, semester, academic_year)
    VALUES (999, 1, 'Semester 1', '2025-26');
    RAISE EXCEPTION 'TEST FAILED: C9: Enroll a student who does not exist (student_id 999) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C9: Enroll a student who does not exist (student_id 999): %', SQLERRM;
END $$;

-- C10: Duplicate department name
-- Expected error: duplicate key value violates unique constraint "departments_department_name_key"
DO $$
BEGIN
    INSERT INTO departments (department_name)
    VALUES ('Data Science');
    RAISE EXCEPTION 'TEST FAILED: C10: Duplicate department name was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C10: Duplicate department name: %', SQLERRM;
END $$;

-- C11: Duplicate instructor email
-- Expected error: duplicate key value violates unique constraint "instructors_email_key"
DO $$
BEGIN
    INSERT INTO instructors (instructor_name, email, department_id)
    VALUES ('Dr. Copy', 'ramesh.kumar@college.edu', 1);
    RAISE EXCEPTION 'TEST FAILED: C11: Duplicate instructor email was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C11: Duplicate instructor email: %', SQLERRM;
END $$;

-- C12: Student in a department that does not exist (department_id 99)
-- Expected error: insert or update on table "students" violates foreign key constraint "students_department_id_fkey"
DO $$
BEGIN
    INSERT INTO students (first_name, last_name, email, department_id, year_of_study)
    VALUES ('Test', 'NoDept', 'test.nodept@college.edu', 99, 1);
    RAISE EXCEPTION 'TEST FAILED: C12: Student in a department that does not exist (department_id 99) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C12: Student in a department that does not exist (department_id 99): %', SQLERRM;
END $$;

-- C13: Course taught by an instructor who does not exist (instructor_id 99)
-- Expected error: insert or update on table "courses" violates foreign key constraint "courses_instructor_id_fkey"
DO $$
BEGIN
    INSERT INTO courses (course_code, course_name, department_id, credits, instructor_id)
    VALUES ('CS998', 'Ghost Course', 1, 3, 99);
    RAISE EXCEPTION 'TEST FAILED: C13: Course taught by an instructor who does not exist (instructor_id 99) was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED C13: Course taught by an instructor who does not exist (instructor_id 99): %', SQLERRM;
END $$;

-- U1: Update year of study to 5
-- Expected error: check constraint "students_year_of_study_check"
DO $$
BEGIN
    UPDATE students
    SET year_of_study = 5
    WHERE student_id = 6;
    RAISE EXCEPTION 'TEST FAILED: U1: Update year of study to 5 was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED U1: Update year of study to 5: %', SQLERRM;
END $$;

-- U2: Update marks to 105
-- Expected error: check constraint "enrollments_marks_obtained_check"
DO $$
BEGIN
    UPDATE enrollments
    SET marks_obtained = 105
    WHERE enrollment_id = 1;
    RAISE EXCEPTION 'TEST FAILED: U2: Update marks to 105 was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED U2: Update marks to 105: %', SQLERRM;
END $$;

-- U3: Update email to the email of another student
-- Expected error: unique constraint "students_email_key"
DO $$
BEGIN
    UPDATE students
    SET email = (SELECT email FROM students WHERE student_id = 2)
    WHERE student_id = 1;
    RAISE EXCEPTION 'TEST FAILED: U3: Update email to the email of another student was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED U3: Update email to the email of another student: %', SQLERRM;
END $$;

-- U4: Update to a department that does not exist
-- Expected error: foreign key constraint "students_department_id_fkey"
DO $$
BEGIN
    UPDATE students
    SET department_id = 999
    WHERE student_id = 1;
    RAISE EXCEPTION 'TEST FAILED: U4: Update to a department that does not exist was accepted';
EXCEPTION
    WHEN unique_violation OR check_violation OR not_null_violation OR foreign_key_violation THEN
        RAISE NOTICE 'PASSED U4: Update to a department that does not exist: %', SQLERRM;
END $$;


-- ########################################################################
-- PART 4  USE CASES: DATA ENTRY (INSERT)
-- ########################################################################

-- ============================================================
-- STUDENT RECORD KEEPING SYSTEM
-- File: 04_insert.sql
-- Data Entry Use Cases
-- Database: student_performance_db (PostgreSQL)
-- ============================================================

-- Each use case is placed inside BEGIN ... ROLLBACK
-- so that it can be demonstrated repeatedly without
-- permanently changing the sample data.

-- ============================================================
-- USE CASE 1: ADD A NEW STUDENT
-- ============================================================

BEGIN;

-- BEFORE
-- Expected result: 0 rows
SELECT *
FROM students
WHERE email = 'nina.sharma@college.edu';


-- Add a new Computer Science student.
-- department_id = 1 is Computer Science.
INSERT INTO students (
    first_name,
    last_name,
    email,
    department_id,
    year_of_study,
    date_of_birth
)
VALUES (
    'Nina',
    'Sharma',
    'nina.sharma@college.edu',
    1,
    1,
    '2007-05-15'
);


-- AFTER
-- Expected result: 1 row
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.email,
    d.department_name,
    s.year_of_study,
    s.date_of_birth,
    s.enrolled_on
FROM students AS s
JOIN departments AS d
    ON s.department_id = d.department_id
WHERE s.email = 'nina.sharma@college.edu';

ROLLBACK;


-- ============================================================
-- USE CASE 2: ADD A NEW DEPARTMENT
-- ============================================================

BEGIN;

-- BEFORE
-- Expected result: 0 rows
SELECT *
FROM departments
WHERE department_name = 'Artificial Intelligence';


-- Add a new department.
INSERT INTO departments (
    department_name
)
VALUES (
    'Artificial Intelligence'
);


-- AFTER
-- Expected result: 1 row
SELECT *
FROM departments
WHERE department_name = 'Artificial Intelligence';

ROLLBACK;


-- ============================================================
-- USE CASE 3: ADD A NEW INSTRUCTOR
-- ============================================================

BEGIN;

-- Add the new department first because
-- instructors.department_id is a foreign key.
INSERT INTO departments (
    department_name
)
VALUES (
    'Artificial Intelligence'
);


-- BEFORE
-- Expected result: 0 rows
SELECT *
FROM instructors
WHERE email = 'maya.patel@college.edu';


-- Add a new instructor to the new department.
INSERT INTO instructors (
    instructor_name,
    email,
    department_id
)
VALUES (
    'Dr. Maya Patel',
    'maya.patel@college.edu',
    (
        SELECT department_id
        FROM departments
        WHERE department_name = 'Artificial Intelligence'
    )
);


-- AFTER
-- Expected result: 1 row
SELECT
    i.instructor_id,
    i.instructor_name,
    i.email,
    d.department_name
FROM instructors AS i
JOIN departments AS d
    ON i.department_id = d.department_id
WHERE i.email = 'maya.patel@college.edu';

ROLLBACK;


-- ============================================================
-- USE CASE 4: ADD A NEW COURSE
-- ============================================================

BEGIN;

-- BEFORE
-- Expected result: 0 rows
SELECT *
FROM courses
WHERE course_code = 'CS401';


-- Add a new course.
-- department_id = 1 is Computer Science.
-- instructor_id = 1 is Dr. Ramesh Kumar.
INSERT INTO courses (
    course_code,
    course_name,
    department_id,
    credits,
    instructor_id
)
VALUES (
    'CS401',
    'Cloud Computing',
    1,
    3,
    1
);


-- AFTER
-- Expected result: 1 row
SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    d.department_name,
    c.credits,
    i.instructor_name
FROM courses AS c
JOIN departments AS d
    ON c.department_id = d.department_id
JOIN instructors AS i
    ON c.instructor_id = i.instructor_id
WHERE c.course_code = 'CS401';

ROLLBACK;


-- ============================================================
-- USE CASE 5: ENROLL A STUDENT IN A COURSE
-- ============================================================

BEGIN;

-- Create a new student for this demonstration.
INSERT INTO students (
    first_name,
    last_name,
    email,
    department_id,
    year_of_study,
    date_of_birth
)
VALUES (
    'Nina',
    'Sharma',
    'nina.sharma@college.edu',
    1,
    1,
    '2007-05-15'
);


-- BEFORE
-- Nina should have no enrollment yet.
SELECT
    s.first_name,
    s.last_name,
    c.course_code,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
WHERE s.email = 'nina.sharma@college.edu';


-- Enroll Nina in CS101.
-- marks_obtained is NULL because the course
-- has not been graded yet.
INSERT INTO enrollments (
    student_id,
    course_id,
    semester,
    academic_year,
    marks_obtained
)
VALUES (
    (
        SELECT student_id
        FROM students
        WHERE email = 'nina.sharma@college.edu'
    ),
    (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS101'
    ),
    'Semester 1',
    '2026-27',
    NULL
);


-- AFTER
-- Expected result: Nina is enrolled in CS101
-- and marks_obtained is NULL.
SELECT
    s.first_name,
    s.last_name,
    c.course_code,
    c.course_name,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
WHERE s.email = 'nina.sharma@college.edu';

ROLLBACK;


-- ============================================================
-- USE CASE 6: INSTRUCTOR ENTERS MARKS FOR THE FIRST TIME
-- ============================================================

BEGIN;

-- Create Nina again because the previous transaction
-- was rolled back.
INSERT INTO students (
    first_name,
    last_name,
    email,
    department_id,
    year_of_study,
    date_of_birth
)
VALUES (
    'Nina',
    'Sharma',
    'nina.sharma@college.edu',
    1,
    1,
    '2007-05-15'
);


-- Enroll Nina in CS101 with no marks yet.
INSERT INTO enrollments (
    student_id,
    course_id,
    semester,
    academic_year,
    marks_obtained
)
VALUES (
    (
        SELECT student_id
        FROM students
        WHERE email = 'nina.sharma@college.edu'
    ),
    (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS101'
    ),
    'Semester 1',
    '2026-27',
    NULL
);


-- BEFORE
-- marks_obtained should be NULL.
SELECT
    s.first_name,
    s.last_name,
    c.course_code,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
WHERE s.email = 'nina.sharma@college.edu'
  AND c.course_code = 'CS101'
  AND e.semester = 'Semester 1'
  AND e.academic_year = '2026-27';


-- Instructor enters the mark for the first time.
-- NULL -> 85
UPDATE enrollments
SET marks_obtained = 85
WHERE student_id = (
    SELECT student_id
    FROM students
    WHERE email = 'nina.sharma@college.edu'
)
AND course_id = (
    SELECT course_id
    FROM courses
    WHERE course_code = 'CS101'
)
AND semester = 'Semester 1'
AND academic_year = '2026-27';


-- AFTER
-- marks_obtained should now be 85.
SELECT
    s.first_name,
    s.last_name,
    c.course_code,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
WHERE s.email = 'nina.sharma@college.edu'
  AND c.course_code = 'CS101'
  AND e.semester = 'Semester 1'
  AND e.academic_year = '2026-27';

ROLLBACK;


-- ########################################################################
-- PART 5  USE CASES: DATA MODIFICATION (UPDATE) AND DELETION
-- ########################################################################

-- 05_update.sql
-- Ajinomoto+ / SCIM252
-- Use case: data modification (update)
-- each block ends with ROLLBACK, so the sample data does not change


-- check data first
SELECT
    s.student_id,
    s.first_name,
    s.email,
    d.department_name,
    s.year_of_study
FROM students AS s
JOIN departments AS d ON s.department_id = d.department_id
ORDER BY s.student_id;

SELECT
    c.course_id,
    c.course_code,
    c.credits,
    i.instructor_name
FROM courses AS c
JOIN instructors AS i ON c.instructor_id = i.instructor_id
ORDER BY c.course_id;


-- 1) change student email
BEGIN;

SELECT student_id, first_name, email
FROM students
WHERE student_id = 1;

UPDATE students
SET email = 'new.email.test@college.edu'
WHERE student_id = 1;

SELECT student_id, first_name, email
FROM students
WHERE student_id = 1;

ROLLBACK;


-- 2) student changes department
BEGIN;

UPDATE students
SET department_id = 2
WHERE student_id = 1;

SELECT
    s.student_id,
    s.first_name,
    d.department_name
FROM students AS s
JOIN departments AS d ON s.department_id = d.department_id
WHERE s.student_id = 1;

ROLLBACK;


-- 3) new academic year -> move everyone up 1 year
-- year 4 is not updated because max is 4
BEGIN;

SELECT
    year_of_study,
    COUNT(*) AS num_students
FROM students
GROUP BY year_of_study
ORDER BY year_of_study;

UPDATE students
SET year_of_study = year_of_study + 1
WHERE year_of_study < 4;

SELECT
    year_of_study,
    COUNT(*) AS num_students
FROM students
GROUP BY year_of_study
ORDER BY year_of_study;

ROLLBACK;


-- 4) instructor entered wrong marks (76 -> 80)
-- grade is not stored, it comes from marks so it changes too
-- the trigger records this change in marks_audit (undone by ROLLBACK here; see Part 7)
BEGIN;

SELECT enrollment_id, student_id, course_id, marks_obtained
FROM enrollments
WHERE enrollment_id = 2;

UPDATE enrollments
SET marks_obtained = 80
WHERE enrollment_id = 2;

SELECT
    e.enrollment_id,
    s.first_name,
    c.course_code,
    e.marks_obtained,
    CASE
        WHEN e.marks_obtained >= 90 THEN 'A+'
        WHEN e.marks_obtained >= 80 THEN 'A'
        WHEN e.marks_obtained >= 70 THEN 'B'
        WHEN e.marks_obtained >= 60 THEN 'C'
        ELSE 'D'
    END AS grade
FROM enrollments AS e
JOIN students AS s ON e.student_id = s.student_id
JOIN courses AS c ON e.course_id = c.course_id
WHERE e.enrollment_id = 2;

ROLLBACK;


-- 5) change instructor of a course
BEGIN;

UPDATE courses
SET instructor_id = 7
WHERE course_id = 1;

SELECT
    c.course_code,
    c.course_name,
    i.instructor_name
FROM courses AS c
JOIN instructors AS i ON c.instructor_id = i.instructor_id
WHERE c.course_id = 1;

ROLLBACK;


-- 6) change credits of a course (3 -> 4)
BEGIN;

UPDATE courses
SET credits = 4
WHERE course_id = 3;

SELECT course_code, course_name, credits
FROM courses
WHERE course_id = 3;

ROLLBACK;

-- ============================================================
-- PART A: DELETIONS THAT SHOULD WORK
-- ============================================================

-- ------------------------------------------------------------
-- A1: A student drops one course (delete one enrollment row)
-- Example: Vikram Singh (student 9) drops CS301 in 2025-26 (enrollment 32)
-- Expected: 3 rows before, 2 rows after
-- ------------------------------------------------------------
BEGIN;

-- before
SELECT
    e.enrollment_id,
    c.course_code,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN courses AS c ON e.course_id = c.course_id
WHERE e.student_id = 9;

DELETE FROM enrollments
WHERE enrollment_id = 32;

-- after
SELECT
    e.enrollment_id,
    c.course_code,
    e.semester,
    e.academic_year,
    e.marks_obtained
FROM enrollments AS e
JOIN courses AS c ON e.course_id = c.course_id
WHERE e.student_id = 9;

ROLLBACK;  -- real use: COMMIT;


-- ------------------------------------------------------------
-- A2: Delete a whole student (children first, then the parent)
-- Example: Pooja Mishra (student 14) leaves the college
-- Order: enrollments -> students (marks_audit rows are removed by ON DELETE CASCADE)
-- Expected: the last two SELECTs return 0 rows
-- ------------------------------------------------------------
BEGIN;

-- before
SELECT student_id, first_name, last_name FROM students WHERE student_id = 14;
SELECT enrollment_id, course_id, marks_obtained FROM enrollments WHERE student_id = 14;

-- step 1: delete the student's enrollments (child rows)
DELETE FROM enrollments
WHERE student_id = 14;

-- step 2: delete the student (parent row)
DELETE FROM students
WHERE student_id = 14;

-- after
SELECT student_id, first_name, last_name FROM students WHERE student_id = 14;
SELECT enrollment_id, course_id, marks_obtained FROM enrollments WHERE student_id = 14;

ROLLBACK;  -- real use: COMMIT;


-- ########################################################################
-- PART 6  BUSINESS QUESTIONS Q1 - Q7 (SELECT only)
-- ########################################################################

-- ============================================================
-- STUDENT RECORD KEEPING SYSTEM  (Group: Ajinomoto+)
-- File: 03_reports.sql
-- Description: Business questions Q1 - Q7 on the 3NF schema.
-- Run 01_02_schema_and_sample_data.sql first.
-- All queries are SELECT only (safe to run in any order, any number of times).
-- (Q8 lives in 07_trigger.sql because it needs the marks_audit table.)
-- ============================================================


-- ============================================================
-- ##### Q1 #####
-- ============================================================

-- ============================================================
-- Q1: Which students are top performers (average marks >= 85)?
-- Expected: 6 rows (Sneha, Lakshmi, Priya, Pooja, Aarav, Neha)
-- ============================================================
SELECT
    s.student_id,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    d.department_name                      AS department,
    s.year_of_study,
    ROUND(AVG(e.marks_obtained), 2)        AS average_marks,
    COUNT(e.marks_obtained)                AS graded_courses,
    CASE
        WHEN AVG(e.marks_obtained) >= 90 THEN 'Outstanding'
        WHEN AVG(e.marks_obtained) >= 80 THEN 'Excellent'
        WHEN AVG(e.marks_obtained) >= 70 THEN 'Good'
        ELSE 'Average'
    END                                    AS performance_category
FROM students AS s
JOIN departments AS d ON s.department_id = d.department_id
JOIN enrollments AS e ON s.student_id = e.student_id
WHERE e.marks_obtained IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, d.department_name, s.year_of_study
HAVING AVG(e.marks_obtained) >= 85
ORDER BY average_marks DESC;


-- ============================================================
-- ##### Q2 #####
-- ============================================================

-- ============================================================
-- Q2: What are the average, highest and lowest marks of each course?
-- Joins: courses -> departments (department name)
--        courses -> instructors (instructor name)
--        courses -> enrollments (marks)
-- ============================================================
SELECT
    c.course_code,
    c.course_name,
    d.department_name,
    i.instructor_name,
    COUNT(e.marks_obtained)                AS graded_students,
    ROUND(AVG(e.marks_obtained), 2)        AS avg_marks,
    MAX(e.marks_obtained)                  AS highest_marks,
    MIN(e.marks_obtained)                  AS lowest_marks,
    SUM(CASE WHEN e.marks_obtained >= 85 THEN 1 ELSE 0 END) AS students_85_plus
FROM courses AS c
JOIN departments AS d ON c.department_id = d.department_id
JOIN instructors AS i ON c.instructor_id = i.instructor_id
JOIN enrollments AS e ON c.course_id     = e.course_id
WHERE e.marks_obtained IS NOT NULL
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    d.department_name,
    i.instructor_name
ORDER BY avg_marks DESC, c.course_code;


-- ============================================================
-- ##### Q3 #####
-- ============================================================

-- ============================================================
-- Q3: What is the overall performance summary of each student,
--     including an overall letter grade and rank within the department?
-- Letter grade rule: 90-100 A+ | 80-89 A | 70-79 B | 60-69 C | 0-59 D
-- dept_rank: window function runs after GROUP BY, so it ranks
--            each student's AVG within their department (Ch.9 rule 4).
--            RANK() gives tied students the same rank.
-- ============================================================
SELECT
    s.student_id,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    d.department_name,
    s.year_of_study,
    COUNT(e.marks_obtained)                AS graded_courses,
    ROUND(AVG(e.marks_obtained), 2)        AS overall_avg,
    MAX(e.marks_obtained)                  AS best_score,
    MIN(e.marks_obtained)                  AS lowest_score,
    SUM(CASE WHEN e.marks_obtained >= 80 THEN 1 ELSE 0 END) AS distinctions,   -- A or A+
    CASE
        WHEN AVG(e.marks_obtained) >= 90 THEN 'A+'
        WHEN AVG(e.marks_obtained) >= 80 THEN 'A'
        WHEN AVG(e.marks_obtained) >= 70 THEN 'B'
        WHEN AVG(e.marks_obtained) >= 60 THEN 'C'
        ELSE 'D'
    END                                    AS overall_grade,
    RANK() OVER (
        PARTITION BY d.department_name
        ORDER BY AVG(e.marks_obtained) DESC
    )                                      AS dept_rank
FROM students AS s
JOIN departments AS d ON s.department_id = d.department_id
JOIN enrollments AS e ON s.student_id    = e.student_id
WHERE e.marks_obtained IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    d.department_name,
    s.year_of_study
ORDER BY d.department_name, dept_rank, s.student_id;


-- ============================================================
-- ##### Q4 #####
-- ============================================================

-- ============================================================
-- Q4: How does each department perform, and how many marks are below 60?
-- Expected: 3 rows (CS 81.23, DS 80.58, Electronics 65.20)
-- ============================================================
SELECT
    d.department_name                      AS department,
    COUNT(DISTINCT s.student_id)           AS total_students,
    COUNT(e.marks_obtained)                AS graded_enrollments,
    ROUND(AVG(e.marks_obtained), 2)        AS dept_avg_marks,
    SUM(CASE WHEN e.marks_obtained >= 85 THEN 1 ELSE 0 END) AS marks_85_plus,
    SUM(CASE WHEN e.marks_obtained < 60  THEN 1 ELSE 0 END) AS marks_below_60
FROM students AS s
JOIN departments AS d ON s.department_id = d.department_id
JOIN enrollments AS e ON s.student_id = e.student_id
WHERE e.marks_obtained IS NOT NULL
GROUP BY d.department_id, d.department_name
ORDER BY dept_avg_marks DESC;


-- ============================================================
-- ##### Q5 #####
-- ============================================================

-- ============================================================================
-- STUDENT RECORD KEEPING SYSTEM
-- File: Q5.sql
-- Business Question 5: Which enrollments have no marks recorded yet,
-- and which instructor still needs to enter them?
-- Database: student_performance_db (PostgreSQL)
-- ============================================================================

SELECT
    e.enrollment_id AS enrollment_id,
    s.student_id AS student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code AS course_code,
    c.course_name AS course_name,
    e.semester AS semester,
    e.academic_year AS academic_year,
    i.instructor_name AS instructor_name,
    i.email AS instructor_email
FROM enrollments AS e
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
JOIN instructors AS i
    ON c.instructor_id = i.instructor_id
WHERE e.marks_obtained IS NULL
ORDER BY
    i.instructor_name,
    c.course_code,
    s.student_id;


-- ============================================================
-- ##### Q6 #####
-- ============================================================

-- ============================================================
-- Q 6
-- What is each student's credit-weighted average,
-- and how many credits have they completed
-- and are still taking?
-- ============================================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,

    -- Credit-weighted average:
    -- SUM(mark * credits) / SUM(completed credits)
    ROUND(
        SUM(
            CASE
                WHEN e.marks_obtained IS NOT NULL
                THEN e.marks_obtained * c.credits
                ELSE 0
            END
        )
        /
        NULLIF(
            SUM(
                CASE
                    WHEN e.marks_obtained IS NOT NULL
                    THEN c.credits
                    ELSE 0
                END
            ),
            0
        ),
        2
    ) AS credit_weighted_average,

    -- Credits from courses that already have marks.
    COALESCE(
        SUM(
            CASE
                WHEN e.marks_obtained IS NOT NULL
                THEN c.credits
                ELSE 0
            END
        ),
        0
    ) AS completed_credits,

    -- Credits from courses that do not have marks yet.
    COALESCE(
        SUM(
            CASE
                WHEN e.marks_obtained IS NULL
                     AND e.enrollment_id IS NOT NULL
                THEN c.credits
                ELSE 0
            END
        ),
        0
    ) AS credits_still_taking

FROM students AS s

LEFT JOIN enrollments AS e
    ON s.student_id = e.student_id

LEFT JOIN courses AS c
    ON e.course_id = c.course_id

GROUP BY
    s.student_id,
    s.first_name,
    s.last_name

ORDER BY
    s.student_id;


-- ============================================================
-- ##### Q7 #####
-- ============================================================

-- Q7: running average of each student across semesters
-- term_marks = total marks + number of courses in each semester
-- then add them up from the first semester to now and divide
WITH term_marks AS (
    SELECT
        s.student_id,
        s.first_name,
        e.academic_year,
        e.semester,
        COUNT(e.marks_obtained) AS num_courses,
        SUM(e.marks_obtained) AS total_marks,
        ROUND(AVG(e.marks_obtained), 2) AS term_avg
    FROM students AS s
    JOIN enrollments AS e ON s.student_id = e.student_id
    WHERE e.marks_obtained IS NOT NULL
    GROUP BY s.student_id, s.first_name, e.academic_year, e.semester
)
SELECT
    student_id,
    first_name,
    academic_year,
    semester,
    num_courses,
    term_avg,
    ROUND(
        SUM(total_marks) OVER (PARTITION BY student_id
                               ORDER BY academic_year, semester
                               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
        / SUM(num_courses) OVER (PARTITION BY student_id
                                 ORDER BY academic_year, semester
                                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
    , 2) AS running_avg
FROM term_marks
ORDER BY student_id, academic_year, semester;


-- ########################################################################
-- PART 7  TRIGGER TESTS AND Q8
-- ########################################################################

-- ----------------------------------------------------------------------------
-- 4. TEST CASES FOR TRIGGER (Wrapped in transactions to keep sample data clean)
-- Note: Check your actual enrollment_id values in enrollments before running
-- ----------------------------------------------------------------------------

-- Test Case 1: Updating existing marks (e.g., 76 -> 80) -> SHOULD record in marks_audit
BEGIN;
    UPDATE enrollments
    SET marks_obtained = 80
    WHERE enrollment_id = 2; -- Change ID to a row that currently has marks (e.g., 76)

    SELECT * FROM marks_audit;
ROLLBACK;

-- Test Case 2: Entering marks for the first time (NULL -> 72) -> SHOULD record in marks_audit
BEGIN;
    UPDATE enrollments
    SET marks_obtained = 72
    WHERE enrollment_id = 35; -- Change ID to a row where marks_obtained IS NULL

    SELECT * FROM marks_audit;
ROLLBACK;

-- Test Case 3: Updating with the exact same value (e.g., 80 -> 80) -> SHOULD NOT record
BEGIN;
    -- First set to 80
    UPDATE enrollments SET marks_obtained = 80 WHERE enrollment_id = 2;
    -- Clear audit table for clean test observation
    DELETE FROM marks_audit;

    -- Now update to 80 again (no actual change)
    UPDATE enrollments SET marks_obtained = 80 WHERE enrollment_id = 2;

    -- Result should be 0 rows
    SELECT * FROM marks_audit;
ROLLBACK;

-- The two changes below are COMMITTED on purpose, after Q1 - Q7,
-- so that Q8 has history to show. Q1 - Q7 above used the original data.

-- 7.1 Instructor corrects a wrong mark: Aarav, CS201 (enrollment 2), 76 -> 80
UPDATE enrollments
SET marks_obtained = 80
WHERE enrollment_id = 2;

-- 7.2 Instructor enters a mark for the first time: Rahul, EC101 (enrollment 35), NULL -> 72
UPDATE enrollments
SET marks_obtained = 72
WHERE enrollment_id = 35;

-- 7.3 Same value again (80 -> 80): the trigger must NOT record this
UPDATE enrollments
SET marks_obtained = 80
WHERE enrollment_id = 2;

-- Check: marks_audit should now have exactly 2 rows
SELECT *
FROM marks_audit
ORDER BY audit_id;

-- ----------------------------------------------------------------------------
-- 5. QUERY Q8: Marks Change History Report
-- Business Question: Which courses have had marks modified, from what to what,
-- did the letter grade change, and who is the instructor?
-- ----------------------------------------------------------------------------
SELECT
    ma.audit_id AS audit_id,
    s.student_id AS student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code AS course_code,
    c.course_name AS course_name,
    i.instructor_name AS instructor_name,
    e.semester AS semester,
    e.academic_year AS academic_year,
    ma.old_marks AS old_marks,
    CASE
        WHEN ma.old_marks IS NULL THEN 'Pending'
        WHEN ma.old_marks >= 90 THEN 'A+'
        WHEN ma.old_marks >= 80 THEN 'A'
        WHEN ma.old_marks >= 70 THEN 'B'
        WHEN ma.old_marks >= 60 THEN 'C'
        ELSE 'D'
    END AS old_grade,
    ma.new_marks AS new_marks,
    CASE
        WHEN ma.new_marks IS NULL THEN 'Pending'
        WHEN ma.new_marks >= 90 THEN 'A+'
        WHEN ma.new_marks >= 80 THEN 'A'
        WHEN ma.new_marks >= 70 THEN 'B'
        WHEN ma.new_marks >= 60 THEN 'C'
        ELSE 'D'
    END AS new_grade,
    CASE
        WHEN ma.old_marks IS NULL THEN 'Initial Entry'
        WHEN (
            CASE
                WHEN ma.old_marks >= 90 THEN 'A+'
                WHEN ma.old_marks >= 80 THEN 'A'
                WHEN ma.old_marks >= 70 THEN 'B'
                WHEN ma.old_marks >= 60 THEN 'C'
                ELSE 'D'
            END
        ) <> (
            CASE
                WHEN ma.new_marks >= 90 THEN 'A+'
                WHEN ma.new_marks >= 80 THEN 'A'
                WHEN ma.new_marks >= 70 THEN 'B'
                WHEN ma.new_marks >= 60 THEN 'C'
                ELSE 'D'
            END
        ) THEN 'Yes'
        ELSE 'No'
    END AS grade_changed,
    ma.changed_at AS changed_at
FROM marks_audit AS ma
JOIN enrollments AS e
    ON ma.enrollment_id = e.enrollment_id
JOIN students AS s
    ON e.student_id = s.student_id
JOIN courses AS c
    ON e.course_id = c.course_id
JOIN instructors AS i
    ON c.instructor_id = i.instructor_id
ORDER BY ma.changed_at DESC;
