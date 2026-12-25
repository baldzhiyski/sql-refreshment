-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
-- VIEWS
-- A view is a saved SELECT with a name. You query it like a table, but it stores NO data:
-- every time you use it, MySQL runs the SELECT behind it, so it always shows the current data.
-- Used for:
--   - hiding a complicated JOIN behind a simple name
--   - security: give someone access to the view, not to the table with the salaries
--   - one shared definition ("what counts as an active employee") instead of copies in every query

USE Parks_and_Recreation;


-- 1. CREATE A VIEW
-- The JOIN from joins.sql, saved once so nobody has to write it again
CREATE OR REPLACE VIEW employee_overview AS
SELECT sal.employee_id,
    sal.first_name,
    sal.last_name,
    dem.age,
    sal.occupation,
    pd.department_name,
    sal.salary
FROM employee_salary AS sal
LEFT JOIN employee_demographics AS dem
    ON sal.employee_id = dem.employee_id
LEFT JOIN parks_departments AS pd
    ON sal.dept_id = pd.department_id;

-- Use it exactly like a table: WHERE, ORDER BY, GROUP BY, JOIN all work
SELECT * FROM employee_overview;

SELECT department_name, COUNT(*) AS employees, AVG(salary) AS avg_salary
FROM employee_overview
GROUP BY department_name
ORDER BY avg_salary DESC;


-- 2. A VIEW ALWAYS SHOWS CURRENT DATA
-- Change the table: the view shows it immediately, because it re-runs its SELECT every time.
-- (Inside a transaction with ROLLBACK, so the real salary isn't changed. See transactions.sql.)
START TRANSACTION;

UPDATE employee_salary SET salary = 80000 WHERE employee_id = 1;

SELECT first_name, salary FROM employee_overview WHERE employee_id = 1;   -- 80000

ROLLBACK;

SELECT first_name, salary FROM employee_overview WHERE employee_id = 1;   -- back to 75000


-- 3. A VIEW FOR SECURITY: SHOW ONLY SOME COLUMNS
-- An HR assistant needs names and departments, but must not see salaries.
-- Give them access to this view only: GRANT SELECT ON Parks_and_Recreation.employee_directory TO 'hr_assistant';
CREATE OR REPLACE VIEW employee_directory AS
SELECT first_name, last_name, department_name
FROM employee_overview;        -- a view can be built on another view

SELECT * FROM employee_directory;


-- 4. UPDATING DATA THROUGH A VIEW
-- A simple view (one table, no GROUP BY, DISTINCT or aggregates) can be used for INSERT/UPDATE/DELETE,
-- and the change goes into the table behind it.
-- WITH CHECK OPTION refuses changes that would make the row drop OUT of the view.
CREATE OR REPLACE VIEW parks_dept_staff AS
SELECT employee_id, first_name, last_name, salary, dept_id
FROM employee_salary
WHERE dept_id = 1
WITH CHECK OPTION;

START TRANSACTION;

-- Works: the row stays in department 1, so it stays in the view
UPDATE parks_dept_staff SET salary = salary + 1000 WHERE employee_id = 4;

SELECT first_name, salary FROM employee_salary WHERE employee_id = 4;      -- April: 26000, in the TABLE

-- FAILS: moving April to department 3 would take her out of the view.
-- Error 1369: CHECK OPTION failed 'Parks_and_Recreation.parks_dept_staff'
UPDATE parks_dept_staff SET dept_id = 3 WHERE employee_id = 4;

ROLLBACK;

-- A view with GROUP BY can't be updated: which of the rows behind an average would you change?


-- 5. VIEW vs CTE vs TEMP TABLE (interview question)
--   View        - a saved query, stored in the database until you DROP it. Usable by everyone, in any query.
--                 Stores no data: runs again each time.
--   CTE (WITH)  - a named query that exists only inside ONE statement (see CTEs.sql).
--   Temp table  - stores a real copy of the data, only for your session, gone when you disconnect
--                 (see temp_table.sql). Good when a slow result is used many times.
-- And unlike a real table, a view never gets out of date, because it holds no copy of the data.


-- 6. LOOK AT AND REMOVE VIEWS
-- Which tables are views?
SHOW FULL TABLES WHERE Table_type = 'VIEW';

-- The SELECT behind a view
SHOW CREATE VIEW employee_directory;

-- DROP the view. The tables and their data are not touched.
-- employee_directory is built on employee_overview, so drop it first, or it breaks.
-- DROP VIEW IF EXISTS employee_directory;
-- DROP VIEW IF EXISTS employee_overview;
-- DROP VIEW IF EXISTS parks_dept_staff;
