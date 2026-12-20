-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
SELECT first_name, last_name , age,
CASE 
    WHEN age > 30 THEN 'Middle-aged'
    WHEN age = 30 THEN 'Young Adult'
    WHEN age < 30 THEN 'Youth'
END AS age_group
FROM employee_demographics;

SELECT first_name, last_name, salary,
CASE
    WHEN salary < 50000 THEN salary * 1.05
    WHEN salary > 50000 THEN salary * 1.07
    ELSE salary * 1.03
END AS new_salary,
CASE dept_id 
    WHEN 6 THEN salary * .10
    ELSE 0
END AS bonus
FROM employee_salary
WHERE salary > 50000