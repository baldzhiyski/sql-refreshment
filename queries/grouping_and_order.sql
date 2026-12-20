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

-- COUNT(*) counts rows, COUNT(column) skips NULLs, COUNT(DISTINCT) counts unique values
SELECT COUNT(*) AS all_rows,
COUNT(dept_id) AS with_department,
COUNT(DISTINCT dept_id) AS different_departments
FROM employee_salary;

-- Group by two columns: one row per combination
SELECT dept_id, occupation, COUNT(*) AS total_employees
FROM employee_salary
GROUP BY dept_id, occupation
ORDER BY dept_id, total_employees DESC;

-- Group by an expression: employees per birth decade
SELECT FLOOR(YEAR(birth_date) / 10) * 10 AS birth_decade,
COUNT(*) AS total_employees
FROM employee_demographics
GROUP BY birth_decade
ORDER BY birth_decade;

-- GROUP_CONCAT: list the values of a group in a single string
SELECT dept_id,
GROUP_CONCAT(first_name ORDER BY first_name SEPARATOR ', ') AS employees
FROM employee_salary
GROUP BY dept_id;

-- WITH ROLLUP: adds a grand total row, GROUPING() is 1 only for that row
SELECT IF(GROUPING(gender), 'Total', gender) AS gender_label,
COUNT(*) AS total_employees,
ROUND(AVG(age), 2) AS average_age
FROM employee_demographics
GROUP BY gender WITH ROLLUP;

-- WHERE filters rows before grouping, HAVING filters the groups afterwards
SELECT dept_id, COUNT(*) AS total_employees, SUM(salary) AS total_salary
FROM employee_salary
WHERE salary >= 50000
GROUP BY dept_id
HAVING COUNT(*) >= 2
ORDER BY total_salary DESC;
