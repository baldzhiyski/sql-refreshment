-- SQLBook: Code

SELECT *
FROM employee_demographics
JOIN employee_salary
ON employee_demographics.employee_id = employee_salary.employee_id;

SELECT ed.age, es.salary, ed.gender, es.occupation
FROM employee_demographics AS ed
INNER JOIN employee_salary AS es
ON ed.employee_id = es.employee_id;

SELECT *
FROM employee_demographics AS ed
RIGHT OUTER JOIN employee_salary AS es
ON ed.employee_id = es.employee_id;

SELECT *
FROM employee_salary AS es
JOIN employee_salary AS es2
ON es.employee_id + 1 = es2.employee_id
WHERE es.salary > 50000;

SELECT ed.age, es.salary, ed.gender, es.occupation , pdp.department_name 
FROM employee_demographics AS ed
JOIN employee_salary AS es ON ed.employee_id = es.employee_id
JOIN parks_departments AS pdp ON es .dept_id = pdp.department_id
WHERE ed.age > 30 AND es.salary < 60000;

-- LEFT JOIN: keep every employee, even without a department (department_name is NULL)
SELECT es.first_name, es.last_name, pdp.department_name
FROM employee_salary AS es
LEFT JOIN parks_departments AS pdp ON es.dept_id = pdp.department_id;

-- Anti join: departments that have no employees
SELECT pdp.department_id, pdp.department_name
FROM parks_departments AS pdp
LEFT JOIN employee_salary AS es ON es.dept_id = pdp.department_id
WHERE es.employee_id IS NULL;

-- USING: shorter than ON when the column has the same name in both tables
SELECT employee_id, ed.first_name, ed.age, es.salary
FROM employee_demographics AS ed
JOIN employee_salary AS es USING (employee_id);

-- Join and aggregate: COUNT(es.employee_id) gives 0 for empty departments, COUNT(*) would give 1
SELECT pdp.department_name,
COUNT(es.employee_id) AS total_employees,
COALESCE(SUM(es.salary), 0) AS total_salary
FROM parks_departments AS pdp
LEFT JOIN employee_salary AS es ON es.dept_id = pdp.department_id
GROUP BY pdp.department_id, pdp.department_name
ORDER BY total_salary DESC;

-- Self join: pairs of employees with the same salary
-- "<" stops people pairing with themselves and stops each pair appearing twice
SELECT a.first_name AS employee_1, b.first_name AS employee_2, a.salary
FROM employee_salary AS a
JOIN employee_salary AS b
ON a.salary = b.salary AND a.employee_id < b.employee_id;

-- Filter in ON or in WHERE: in ON, every department stays and only the matches are limited
-- Moving the salary condition to WHERE would remove the departments without a match
SELECT pdp.department_name, es.first_name, es.salary
FROM parks_departments AS pdp
LEFT JOIN employee_salary AS es
ON es.dept_id = pdp.department_id AND es.salary > 60000;

-- CROSS JOIN: every combination of both sides
SELECT g.gender, pdp.department_name
FROM (SELECT DISTINCT gender FROM employee_demographics) AS g
CROSS JOIN parks_departments AS pdp
ORDER BY g.gender, pdp.department_name;
