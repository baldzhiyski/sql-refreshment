-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
SELECT COUNT(*) AS total_employees, gender
FROM employee_demographics
GROUP BY gender;

SELECT ROUND(AVG(age), 2) AS average_age, gender
FROM employee_demographics
GROUP BY gender;

SELECT occupation, COUNT(*) AS total_employees,
MAX(salary) AS highest_salary,
MIN(salary) AS lowest_salary,
AVG(salary) AS average_salary
FROM employee_salary
GROUP BY occupation;

SELECT occupation, COUNT(*) AS total_employees,
MAX(salary) AS highest_salary,
MIN(salary) AS lowest_salary,
AVG(salary) AS average_salary
FROM employee_salary
GROUP BY occupation
ORDER BY average_salary DESC;

SELECT gender,AVG(age)
FROM employee_demographics
GROUP BY gender
HAVING AVG(age) > 30;

SELECT occupation,
AVG(salary) AS average_salary,
COUNT(*) AS total_employees
FROM employee_salary
WHERE occupation LIKE '%Manager%'
GROUP BY occupation
HAVING average_salary > 50000
ORDER BY average_salary DESC;