-- SQLBook: Code
USE `Parks_and_Recreation`;

SELECT * FROM employee_demographics;

SELECT first_name, last_name , age, age + 10 AS second_age FROM employee_demographics LIMIT 3;

SELECT DISTINCT first_name, last_name, gender FROM employee_demographics;

SELECT * 
FROM employee_demographics
WHERE age > 30 AND first_name = 'Ron';

SELECT *
FROM employee_salary
WHERE salary > 50000;

SELECT *
FROM employee_demographics
WHERE age > 30 AND gender = 'Male';

SELECT * 
FROM employee_demographics
WHERE age > 30 AND gender = 'Male'
AND birth_date < '1980-01-01';

SELECT *
FROM employee_demographics
WHERE first_name LIKE 'A%';

SELECT *
FROM employee_demographics
WHERE first_name LIKE 'a__';


SELECT *
FROM employee_demographics
WHERE birth_date LIKE '19__-__-__';

-- ORDER BY with two keys: highest salary first, ties broken alphabetically
SELECT first_name, last_name, salary
FROM employee_salary
ORDER BY salary DESC, last_name ASC;

-- LIMIT with OFFSET: skip the first 3 rows and return the next 3 (pagination)
SELECT first_name, last_name, salary
FROM employee_salary
ORDER BY salary DESC, employee_id
LIMIT 3 OFFSET 3;

-- BETWEEN: includes both ends of the range
SELECT first_name, last_name, age
FROM employee_demographics
WHERE age BETWEEN 35 AND 40;

-- IN: shorter than several ORs
SELECT first_name, last_name, occupation
FROM employee_salary
WHERE occupation IN ('Office Manager', 'Nurse', 'City Manager');

-- IS NULL: NULL is never equal to anything, so "= NULL" would return no rows
SELECT first_name, last_name, dept_id
FROM employee_salary
WHERE dept_id IS NULL;

-- <> also skips NULLs: employees without a department are missing here
SELECT first_name, last_name, dept_id
FROM employee_salary
WHERE dept_id <> 1;

-- Parentheses matter: AND is evaluated before OR
SELECT first_name, last_name, age, gender
FROM employee_demographics
WHERE gender = 'Female' AND (age < 30 OR age > 45);

-- NOT LIKE: everyone whose first name does not start with A
SELECT first_name, last_name
FROM employee_demographics
WHERE first_name NOT LIKE 'A%';

-- Date functions: filter and sort by parts of a date
SELECT first_name, birth_date, YEAR(birth_date) AS birth_year, MONTHNAME(birth_date) AS birth_month
FROM employee_demographics
WHERE YEAR(birth_date) >= 1985
ORDER BY birth_date;
