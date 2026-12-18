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
WHERE salary > 50000 

SELECT *
FROM employee_demographics
WHERE age > 30 AND gender = 'Male';

SELECT * 
FROM employee_demographics
WHERE age > 30 AND gender = 'Male'
AND birth_date < '1980-01-01';

SELECT *
FROM employee_demographics
WHERE first_name LIKE 'A%' 

SELECT *
FROM employee_demographics
WHERE first_name LIKE 'a__';


SELECT *
FROM employee_demographics
WHERE birth_date LIKE '19__-__-__';