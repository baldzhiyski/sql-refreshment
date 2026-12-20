-- SQLBook: Code
SELECT LENGTH(first_name) AS name_length
FROM employee_demographics;

SELECT first_name,UPPER(first_name) AS upper_case_name
FROM employee_demographics;

SELECT TRIM(first_name) AS trimmed_name
FROM employee_demographics;

SELECT first_name, LEFT(first_name, 3) AS first_three_letters
FROM employee_demographics;

SELECT SUBSTRING(first_name, 2, 4) AS middle_letters,
SUBSTRING(first_name, -3) AS last_three_letters,
SUBSTRING(birth_date, 1, 4) AS birth_year
FROM employee_demographics;

SELECT SUBSTRING(first_name, 2, 4) AS middle_letters,
REPLACE(first_name, ' ', '') AS no_spaces,
REPLACE(birth_date, '-', '') AS birth_year
FROM employee_demographics;

SELECT first_name,
LOCATE('An', first_name) AS position_of_a,
CONCAT(first_name, ' ', last_name) AS full_name
FROM employee_demographics
HAVING position_of_a > 0;

-- LOWER and CONCAT: build an email address
SELECT first_name, last_name,
LOWER(CONCAT(first_name, '.', last_name, '@example.com')) AS email
FROM employee_demographics;

-- CONCAT_WS: the separator comes first, and NULLs are skipped
-- CONCAT returns NULL as soon as one argument is NULL
SELECT first_name, dept_id,
CONCAT_WS(' - ', first_name, occupation, dept_id) AS with_concat_ws,
CONCAT(first_name, ' - ', occupation, ' - ', dept_id) AS with_concat
FROM employee_salary;

-- LTRIM / RTRIM / TRIM: brackets make the spaces visible
SELECT CONCAT('[', LTRIM('  sql  '), ']') AS left_trimmed,
CONCAT('[', RTRIM('  sql  '), ']') AS right_trimmed,
CONCAT('[', TRIM('  sql  '), ']') AS both_trimmed,
TRIM(BOTH '-' FROM '--sql--') AS dashes_trimmed;

-- LPAD: pad with zeros to a fixed width
SELECT LPAD(employee_id, 4, '0') AS employee_code, first_name
FROM employee_demographics;

-- SUBSTRING_INDEX: everything before the first space, or after the last one
SELECT occupation,
SUBSTRING_INDEX(occupation, ' ', 1) AS first_word,
SUBSTRING_INDEX(occupation, ' ', -1) AS last_word
FROM employee_salary;

-- RIGHT and REVERSE
SELECT first_name,
RIGHT(first_name, 2) AS last_two_letters,
REVERSE(first_name) AS reversed_name
FROM employee_demographics;

-- LENGTH counts bytes, CHAR_LENGTH counts characters
SELECT LENGTH(_utf8mb4 x'C3A9') AS bytes, CHAR_LENGTH(_utf8mb4 x'C3A9') AS characters;

-- REGEXP: first names that start with a vowel
SELECT first_name, last_name
FROM employee_demographics
WHERE first_name REGEXP '^[aeiou]';

-- FORMAT and DATE_FORMAT: turn numbers and dates into readable text
SELECT ed.first_name,
CONCAT('$', FORMAT(es.salary, 2)) AS formatted_salary,
DATE_FORMAT(ed.birth_date, '%d %M %Y') AS formatted_birth_date
FROM employee_demographics AS ed
JOIN employee_salary AS es ON ed.employee_id = es.employee_id;
