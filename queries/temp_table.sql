-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation

-- Temporary tables exist only in your current connection and disappear when it closes
-- DROP ... IF EXISTS comes first in each example so it can be run again and again
-- The word TEMPORARY in the DROP makes sure a real table can never be deleted by mistake

-- Create an empty temp table by listing the columns, then insert rows
DROP TEMPORARY TABLE IF EXISTS favorite_movies;
CREATE TEMPORARY TABLE favorite_movies (
    first_name VARCHAR(50),
    movie VARCHAR(100),
    rating INT
);
INSERT INTO favorite_movies (first_name, movie, rating)
VALUES ('Leslie', 'Legally Blonde', 9),
('Ron', 'The Bridge on the River Kwai', 10),
('Andy', 'Die Hard', 10);
SELECT * FROM favorite_movies;

-- Create from a SELECT: the columns and types come from the query
DROP TEMPORARY TABLE IF EXISTS salary_over_50k;
CREATE TEMPORARY TABLE salary_over_50k AS
SELECT employee_id, first_name, last_name, salary
FROM employee_salary
WHERE salary > 50000;
SELECT * FROM salary_over_50k;

-- Reuse it in a later statement: a CTE would already be gone after its own ";"
SELECT ed.gender, COUNT(*) AS total_employees, AVG(s.salary) AS average_salary
FROM salary_over_50k AS s
JOIN employee_demographics AS ed ON ed.employee_id = s.employee_id
GROUP BY ed.gender;

-- Copy the structure with LIKE, then fill it: LIKE also copies the primary key and indexes
-- CREATE ... AS SELECT does not copy them
DROP TEMPORARY TABLE IF EXISTS demographics_copy;
CREATE TEMPORARY TABLE demographics_copy LIKE employee_demographics;
INSERT INTO demographics_copy
SELECT * FROM employee_demographics
WHERE age >= 40;
SELECT * FROM demographics_copy;

-- Safe practice for UPDATE and DELETE: the real employee_salary table is not changed
DROP TEMPORARY TABLE IF EXISTS salary_sandbox;
CREATE TEMPORARY TABLE salary_sandbox AS
SELECT * FROM employee_salary;
UPDATE salary_sandbox SET salary = salary * 1.10 WHERE dept_id = 1;
DELETE FROM salary_sandbox WHERE dept_id IS NULL;

-- Compare the sandbox with the real table (Andy was deleted, so new_salary is NULL)
SELECT es.first_name, es.salary AS old_salary, sb.salary AS new_salary,
sb.salary - es.salary AS raise
FROM employee_salary AS es
LEFT JOIN salary_sandbox AS sb ON sb.employee_id = es.employee_id;

-- Build a report in steps: create the summary, add a column, then fill it
DROP TEMPORARY TABLE IF EXISTS dept_report;
CREATE TEMPORARY TABLE dept_report AS
SELECT pdp.department_id, pdp.department_name,
COUNT(es.employee_id) AS total_employees,
COALESCE(SUM(es.salary), 0) AS total_salary
FROM parks_departments AS pdp
LEFT JOIN employee_salary AS es ON es.dept_id = pdp.department_id
GROUP BY pdp.department_id, pdp.department_name;
ALTER TABLE dept_report ADD COLUMN dept_size VARCHAR(10);
UPDATE dept_report
SET dept_size = CASE
    WHEN total_employees = 0 THEN 'Empty'
    WHEN total_employees < 5 THEN 'Small'
    ELSE 'Large'
END;
SELECT * FROM dept_report ORDER BY total_salary DESC;

-- Add a primary key and an index: useful when a big temp table is joined many times
DROP TEMPORARY TABLE IF EXISTS indexed_salary;
CREATE TEMPORARY TABLE indexed_salary (
    PRIMARY KEY (employee_id),
    INDEX idx_dept (dept_id)
) AS
SELECT employee_id, dept_id, salary
FROM employee_salary;
SHOW INDEX FROM indexed_salary;

-- MySQL limit: a temp table can not be used twice in the same query
-- This fails with error 1137 "Can't reopen table":
-- SELECT * FROM salary_over_50k AS a JOIN salary_over_50k AS b ON a.salary = b.salary;
-- Workaround: make a second copy, or use a CTE instead
DROP TEMPORARY TABLE IF EXISTS salary_over_50k_copy;
CREATE TEMPORARY TABLE salary_over_50k_copy AS
SELECT * FROM salary_over_50k;
SELECT a.first_name AS employee_1, b.first_name AS employee_2, a.salary
FROM salary_over_50k AS a
JOIN salary_over_50k_copy AS b
ON a.salary = b.salary AND a.employee_id < b.employee_id;

-- Clean up early instead of waiting for the connection to close
DROP TEMPORARY TABLE IF EXISTS favorite_movies, salary_over_50k, salary_over_50k_copy,
demographics_copy, salary_sandbox, dept_report, indexed_salary;
