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