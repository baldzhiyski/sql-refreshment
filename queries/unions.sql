-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation

SELECT first_name,last_name
FROM employee_demographics
UNION  ALL
SELECT first_name,last_name 
FROM employee_salary;

SELECT first_name,last_name , 'Old' AS LABEL
FROM employee_demographics
WHERE age > 55 AND gender = 'Male'
UNION  ALL
SELECT first_name,last_name , 'Rich' AS LABEL
FROM employee_salary
WHERE salary > 50000;

-- UNION without ALL removes duplicates: compare the row count with the first query
SELECT first_name, last_name
FROM employee_demographics
UNION
SELECT first_name, last_name
FROM employee_salary;

-- ORDER BY goes at the end and sorts the combined result
SELECT first_name, last_name, 'Old' AS label
FROM employee_demographics
WHERE age > 40
UNION ALL
SELECT first_name, last_name, 'Highly paid' AS label
FROM employee_salary
WHERE salary >= 70000
ORDER BY last_name, label;

-- Parentheses: needed when each part has its own ORDER BY and LIMIT
(SELECT first_name, salary, 'Top 2' AS label
FROM employee_salary
ORDER BY salary DESC, employee_id
LIMIT 2)
UNION ALL
(SELECT first_name, salary, 'Bottom 2' AS label
FROM employee_salary
ORDER BY salary ASC, employee_id
LIMIT 2);

-- Total row: the columns must match in number, so fill the gaps with NULL or text
SELECT first_name, occupation, salary
FROM employee_salary
UNION ALL
SELECT 'TOTAL', NULL, SUM(salary)
FROM employee_salary;

-- FULL OUTER JOIN: MySQL does not have one, so combine a LEFT JOIN with the unmatched right rows
SELECT es.first_name, pdp.department_name
FROM employee_salary AS es
LEFT JOIN parks_departments AS pdp ON es.dept_id = pdp.department_id
UNION ALL
SELECT es.first_name, pdp.department_name
FROM employee_salary AS es
RIGHT JOIN parks_departments AS pdp ON es.dept_id = pdp.department_id
WHERE es.employee_id IS NULL;

-- INTERSECT: rows in both results (MySQL 8.0.31+)
SELECT employee_id FROM employee_demographics
INTERSECT
SELECT employee_id FROM employee_salary;

-- EXCEPT: rows in the first result but not in the second (MySQL 8.0.31+)
SELECT first_name, last_name FROM employee_salary
EXCEPT
SELECT first_name, last_name FROM employee_demographics;
