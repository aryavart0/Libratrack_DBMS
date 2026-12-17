# LibraTrack Library Management System (MySQL)

**Student Name:** Aryavart Sharma  
**Roll Number:** 2510993197  
**Section:** 3G11  
**Domain:** Library & Learning Resource Management  

---

## Project Abstract
**LibraTrack Library Management System** addresses the data redundancy, manual tracking overhead, and concurrency bottlenecks inherent in spreadsheet-based library administration. Designed as a relational database solution in MySQL, LibraTrack models members, librarians, membership plans, payments, structured reading curricula, library sessions, and personal reading goals across **15 Boyce-Codd Normal Form (BCNF)** tables to guarantee data integrity and eliminate update anomalies.

Beyond static storage, the system automates operational workflows directly inside the database engine through **8 stored programs** and **2 audit log tables**—including cursors for batch expiration and goal evaluation, transactional stored procedures with row-level locking (`FOR UPDATE`) and `SQLEXCEPTION` rollbacks, scalar analytical functions, and row-level triggers enforcing eligibility guards and automatic milestone progress logging.

---

## Repository Structure
* `01_schema_and_data.sql` — DDL for all 15 BCNF normalized relations (`PK`, `FK`, `UNIQUE`, `CHECK` constraints) and sample data inserts.
* `02_queries.sql` — Lossless-join verification and multi-table analytical queries (`INNER JOIN` / `LEFT JOIN`).
* `03_stored_programs.sql` — 2 audit log tables (`MembershipRenewalLog`, `GoalEvaluationAudit`) and all 8 MySQL stored programs.

---

## Applied Stored Programs Summary

| Component | Program Name | Target Tables | Automation Role |
| :--- | :--- | :--- | :--- |
| **Cursor 1** | `sp_process_expired_memberships` | `Membership`, `MembershipPlan`, `MembershipRenewalLog` | Row-by-row expiration & auto-renewal processor |
| **Cursor 2** | `sp_evaluate_reading_goals` | `ReadingGoal`, `ReadingProgress`, `GoalEvaluationAudit` | Row-by-row reading goal achievement evaluator |
| **Procedure 1** | `sp_enroll_member_membership` | `Member`, `MembershipPlan`, `Membership`, `Payment` | Atomic member enrollment & payment recording |
| **Procedure 2** | `sp_record_session_attendance` | `LibrarySession`, `Attendance` | Capacity-checked workshop check-in with `FOR UPDATE` lock |
| **Function 1** | `fn_get_plan_total_minutes` | `ReadingPlan`, `PlanBook` | Calculates total study minutes for a reading plan |
| **Function 2** | `fn_member_goal_completion_pct` | `ReadingGoal`, `ReadingProgress` | Computes real-time goal completion percentage (0–100%) |
| **Trigger 1** | `trg_before_attendance_insert` | `Attendance`, `Member`, `Membership`, `LibrarySession` | Pre-insert eligibility & room capacity guard (`SIGNAL SQLSTATE '45000'`) |
| **Trigger 2** | `trg_after_member_plan_update` | `MemberReadingPlan`, `PlanBook`, `ReadingProgress` | Automatically logs milestone progress upon plan completion |

---

## How to Run
Execute the SQL scripts in order in MySQL 8.0+:
1. `SOURCE 01_schema_and_data.sql;`
2. `SOURCE 02_queries.sql;`
3. `SOURCE 03_stored_programs.sql;`
