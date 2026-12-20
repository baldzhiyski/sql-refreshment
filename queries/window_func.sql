-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
SELECT dem.first_name,dem.last_name,gender,AVG(salary) OVER(PARTITION BY gender) AS avg_salary
FROM employee_demographics AS dem
JOIN employee_salary AS sal ON dem.employee_id = sal.employee_id;

-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
SELECT dem.first_name,dem.last_name,gender,SUM(salary) OVER(PARTITION BY gender ORDER BY dem.employee_id) AS rolling_total_salary
FROM employee_demographics AS dem
JOIN employee_salary AS sal ON dem.employee_id = sal.employee_id;

SELECT dem.first_name,dem.last_name,gender,
ROW_NUMBER() OVER(PARTITION BY gender ORDER BY salary DESC) AS salary_rank,
RANK() OVER(PARTITION BY gender ORDER BY salary DESC) AS salary_rank_with_ties,
DENSE_RANK() OVER(PARTITION BY gender ORDER BY salary DESC) AS dense_salary_rank
FROM employee_demographics AS dem
JOIN employee_salary AS sal ON dem.employee_id = sal.employee_id;

-- LAG / LEAD: read a value from the previous / next row
-- The first row has no previous row and the last has no next row, so they return NULL
SELECT first_name, last_name, salary,
LAG(salary) OVER(ORDER BY salary DESC, employee_id) AS previous_salary,
LEAD(salary) OVER(ORDER BY salary DESC, employee_id) AS next_salary,
LAG(salary) OVER(ORDER BY salary DESC, employee_id) - salary AS gap_to_previous
FROM employee_salary;

-- FIRST_VALUE: compare everyone with the top earner in their department
SELECT first_name, last_name, dept_id, salary,
FIRST_VALUE(first_name) OVER(PARTITION BY dept_id ORDER BY salary DESC, employee_id) AS top_earner,
FIRST_VALUE(salary) OVER(PARTITION BY dept_id ORDER BY salary DESC, employee_id) - salary AS behind_top_earner
FROM employee_salary;

-- LAST_VALUE: needs an explicit frame, because with ORDER BY the default frame
-- stops at the current row instead of going to the end of the partition
SELECT first_name, last_name, dept_id, salary,
LAST_VALUE(first_name) OVER(
    PARTITION BY dept_id ORDER BY salary DESC, employee_id
    ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
) AS lowest_earner
FROM employee_salary;

-- NTILE: split the rows into N groups of (nearly) equal size, here 4 salary quartiles
SELECT first_name, last_name, salary,
NTILE(4) OVER(ORDER BY salary DESC, employee_id) AS salary_quartile
FROM employee_salary;

-- Moving average: the frame covers the previous, current and next row
SELECT first_name, last_name, salary,
AVG(salary) OVER(
    ORDER BY employee_id
    ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING
) AS moving_avg_salary
FROM employee_salary;

-- Percent of total: an empty OVER() uses the whole result set as the window
SELECT first_name, last_name, dept_id, salary,
ROUND(salary * 100 / SUM(salary) OVER(), 2) AS pct_of_company,
ROUND(salary * 100 / SUM(salary) OVER(PARTITION BY dept_id), 2) AS pct_of_department
FROM employee_salary;

-- PERCENT_RANK / CUME_DIST: relative position from 0 to 1
-- PERCENT_RANK = (rank - 1) / (rows - 1), CUME_DIST = share of rows with a salary <= this one
SELECT first_name, last_name, salary,
ROUND(PERCENT_RANK() OVER(ORDER BY salary), 2) AS pct_rank,
ROUND(CUME_DIST() OVER(ORDER BY salary), 2) AS cumulative_dist
FROM employee_salary;

-- Named window: define it once with WINDOW and reuse it
SELECT first_name, last_name, dept_id, salary,
COUNT(*) OVER dept AS dept_size,
MIN(salary) OVER dept AS dept_min,
MAX(salary) OVER dept AS dept_max,
salary - AVG(salary) OVER dept AS diff_from_dept_avg
FROM employee_salary
WINDOW dept AS (PARTITION BY dept_id);

-- Top 2 earners per department: window functions are not allowed in WHERE,
-- so rank in a subquery and filter outside it
SELECT *
FROM (
    SELECT first_name, last_name, dept_id, salary,
    DENSE_RANK() OVER(PARTITION BY dept_id ORDER BY salary DESC) AS salary_rank
    FROM employee_salary
) AS ranked
WHERE salary_rank <= 2;
