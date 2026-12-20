-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation

SELECT * FROM employee_demographics
WHERE employee_id IN (
    SELECT
    employee_id
    FROM employee_salary
    WHERE dept_id=1 
)

SELECT first_name, last_name,
(SELECT AVG(salary)FROM employee_salary) AS average_salary 
FROM employee_salary


SELECT *
FROM employee_demographics
WHERE employee_id IN (
    SELECT employee_id
    FROM employee_salary
    WHERE salary > (SELECT AVG(salary) FROM employee_salary)
)

SELECT AVG(max_age) AS avg_max_age
FROM (
    SELECT gender, AVG(age) AS average_age, MAX(age) AS max_age, MIN(age) AS min_age
    FROM employee_demographics
    GROUP BY gender
) AS subquery;

