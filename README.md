# Student Record Keeping System (PostgreSQL)

A relational database management system designed and normalized to **Third Normal Form (3NF)** using **PostgreSQL (pgAdmin)** for the **Database Management** course. This system centralizes student records, courses, and enrollments to eliminate data duplication and enforce strict data integrity constraints.

## My Contribution (Group: Ajinomoto+)
* **Role:** Database Developer
* **Responsibilities:** 
  * Designed and implemented the **Audit Logging System** (`marks_audit` table, `fn_log_marks_change()` trigger function, and `trg_audit_marks_update` trigger) to automatically track historical changes whenever student marks are entered or modified.
  * Developed **Business Question 8 (Q8)** (`Marks Change History Report`) to identify modified course marks, track original vs. updated scores, evaluate whether the letter grade changed (`CASE` logic), and link the records to the responsible instructor across 5 joined tables.
  * Wrote comprehensive **Trigger Test Cases** using `BEGIN ... ROLLBACK` transactions to verify updates, initial entries, and duplicate-value filtering (`IS DISTINCT FROM`).

## Project Files
* **Complete SQL Script (Schema, Sample Data, Constraint Tests, Queries & Triggers):** [View SQL Script](./Student_keeping_records.sql)
* **Project Proposal:** [View Proposal (PDF)](./Student%20records%20keeping%20system%20proposal.pdf)
* **Presentation Slides:** [View Presentation (PDF)](./student%20records%20keeping%20system%20slides.pdf)

## Database Architecture & Highlights
* **3NF Schema (6 Tables):** `departments`, `instructors`, `students`, `courses`, `enrollments`, and `marks_audit`.
* **Data Integrity & Constraints:** Enforces `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE` (preventing duplicate emails, course codes, and duplicate semester enrollments), `CHECK` (year 1–4, credits 1–6, marks 0–100), and `NOT NULL` rules, verified by 23 automated constraint tests inside `DO` blocks.
* **Dynamic Letter Grading:** Letter grades (`A+`, `A`, `B`, `C`, `D`) are dynamically derived via `CASE` statements rather than stored as static columns to prevent data inconsistency.
* **Analytical Queries (Q1–Q8):** Covers top performers, course statistics, department rankings (`RANK()`), missing marks tracking, credit-weighted averages, cumulative semester running averages (`SUM() OVER`), and mark modification audit logs.

## Tools Used
* **DBMS:** PostgreSQL
* **Administration & ERD:** pgAdmin 4
