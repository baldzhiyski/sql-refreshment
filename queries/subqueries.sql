-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation

SELECT * FROM employee_demographics
WHERE employee_id IN (
    SELECT
    employee_id
    FROM employee_salary
    WHERE dept_id=1 
);

SELECT first_name, last_name,
(SELECT AVG(salary)FROM employee_salary) AS average_salary 
FROM employee_salary;


SELECT *
FROM employee_demographics
WHERE employee_id IN (
    SELECT employee_id
    FROM employee_salary
    WHERE salary > (SELECT AVG(salary) FROM employee_salary)
);

SELECT AVG(max_age) AS avg_max_age
FROM (
    SELECT gender, AVG(age) AS average_age, MAX(age) AS max_age, MIN(age) AS min_age
    FROM employee_demographics
    GROUP BY gender
) AS subquery;

-- Correlated subquery: runs per outer row, here comparing with the employee's own department
SELECT es.first_name, es.last_name, es.dept_id, es.salary
FROM employee_salary AS es
WHERE es.salary > (
    SELECT AVG(es2.salary)
    FROM employee_salary AS es2
    WHERE es2.dept_id = es.dept_id
);

-- EXISTS: departments with at least one employee
SELECT pdp.department_name
FROM parks_departments AS pdp
WHERE EXISTS (
    SELECT 1
    FROM employee_salary AS es
    WHERE es.dept_id = pdp.department_id
);

-- NOT EXISTS: employees with a salary but no demographics row
SELECT es.first_name, es.last_name
FROM employee_salary AS es
WHERE NOT EXISTS (
    SELECT 1
    FROM employee_demographics AS ed
    WHERE ed.employee_id = es.employee_id
);

-- NOT IN with NULLs: without "IS NOT NULL" this returns no rows at all,
-- because one employee has a NULL dept_id
SELECT department_name
FROM parks_departments
WHERE department_id NOT IN (
    SELECT dept_id
    FROM employee_salary
    WHERE dept_id IS NOT NULL
);

-- ALL: salary higher than every salary in department 1
SELECT first_name, last_name, salary
FROM employee_salary
WHERE salary > ALL (
    SELECT salary
    FROM employee_salary
    WHERE dept_id = 1
);

-- Row subquery: the top earner of each department, matching two columns at once
SELECT first_name, last_name, dept_id, salary
FROM employee_salary
WHERE (dept_id, salary) IN (
    SELECT dept_id, MAX(salary)
    FROM employee_salary
    GROUP BY dept_id
);

-- Second highest salary
SELECT MAX(salary) AS second_highest_salary
FROM employee_salary
WHERE salary < (SELECT MAX(salary) FROM employee_salary);

-- CTE: a named subquery written before the main query, easier to read than nesting
WITH dept_stats AS (
    SELECT dept_id, AVG(salary) AS average_salary, COUNT(*) AS total_employees
    FROM employee_salary
    GROUP BY dept_id
)
SELECT pdp.department_name, ds.average_salary, ds.total_employees
FROM dept_stats AS ds
JOIN parks_departments AS pdp ON pdp.department_id = ds.dept_id
ORDER BY ds.average_salary DESC;
