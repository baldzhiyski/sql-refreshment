-- SQLBook: Code
SELECT LENGTH(first_name) AS name_length
FROM employee_demographics;

SELECT first_name,UPPER(first_name) AS upper_case_name
FROM employee_demographics;

SELECT TRIM(first_name) AS trimmed_name
FROM employee_demographics;

SELECT first_name, LEFT(first_name, 3) AS first_three_letters
FROM employee_demographics

SELECT SUBSTRING(first_name, 2, 4) AS middle_letters,
SUBSTRING(first_name, -3) AS last_three_letters,
SUBSTRING(birth_date, 1, 4) AS birth_year
FROM employee_demographics

SELECT SUBSTRING(first_name, 2, 4) AS middle_letters,
REPLACE(first_name, ' ', '') AS no_spaces,
REPLACE(birth_date, '-', '') AS birth_year
FROM employee_demographics

SELECT first_name,
LOCATE('An', first_name) AS position_of_a,
CONCAT(first_name, ' ', last_name) AS full_name
FROM employee_demographics
HAVING position_of_a > 0;


