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
WHERE salary > 50000;

-- Order matters: the first matching WHEN wins, so go from highest to lowest
SELECT first_name, last_name, salary,
CASE
    WHEN salary >= 70000 THEN 'High'
    WHEN salary >= 50000 THEN 'Medium'
    ELSE 'Low'
END AS salary_band
FROM employee_salary;

-- Handling NULL: use a searched CASE, because "CASE dept_id WHEN NULL" never matches
SELECT first_name, last_name, dept_id,
CASE
    WHEN dept_id IS NULL THEN 'No department'
    WHEN dept_id = 1 THEN 'Parks and Recreation'
    ELSE 'Other department'
END AS department_label
FROM employee_salary;

-- Conditional aggregation: turn rows into columns (pivot)
-- No ELSE means NULL, and COUNT ignores NULLs
SELECT gender,
COUNT(CASE WHEN age < 40 THEN 1 END) AS under_40,
COUNT(CASE WHEN age >= 40 THEN 1 END) AS age_40_and_over
FROM employee_demographics
GROUP BY gender;

-- CASE in GROUP BY: count the employees in each salary band
SELECT
CASE
    WHEN salary >= 70000 THEN 'High'
    WHEN salary >= 50000 THEN 'Medium'
    ELSE 'Low'
END AS salary_band,
COUNT(*) AS total_employees,
AVG(salary) AS average_salary
FROM employee_salary
GROUP BY salary_band;

-- CASE in ORDER BY: custom sort, Parks and Recreation first, then by salary
SELECT first_name, last_name, dept_id, salary
FROM employee_salary
ORDER BY CASE WHEN dept_id = 1 THEN 0 ELSE 1 END, salary DESC;

-- IF: MySQL shorthand for a CASE with only two outcomes
SELECT first_name, last_name, salary,
IF(salary > 60000, 'Above 60k', '60k or less') AS salary_check
FROM employee_salary;
