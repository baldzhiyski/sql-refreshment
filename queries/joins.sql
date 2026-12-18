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
