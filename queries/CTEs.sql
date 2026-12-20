-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
WITH CTE_EXAMPLE AS (
    SELECT gender,AVG(age) AS average_age,MAX(age) AS max_age,MIN(age) AS min_age
    FROM employee_demographics
    GROUP BY gender
)
SELECT average_age,max_age,min_age FROM CTE_EXAMPLE;

-- Column names can be listed after the CTE name instead of using aliases inside
WITH gender_stats (gender, total_employees, average_age) AS (
    SELECT gender, COUNT(*), AVG(age)
    FROM employee_demographics
    GROUP BY gender
)
SELECT * FROM gender_stats;

-- Join a CTE back to the table: compare each employee with their department average
WITH dept_avg AS (
    SELECT dept_id, AVG(salary) AS average_salary
    FROM employee_salary
    GROUP BY dept_id
)
SELECT es.first_name, es.last_name, es.salary, da.average_salary,
es.salary - da.average_salary AS difference
FROM employee_salary AS es
JOIN dept_avg AS da ON es.dept_id = da.dept_id
ORDER BY difference DESC;

-- Multiple CTEs: one WITH, separated by commas
WITH over_35 AS (
    SELECT employee_id, first_name, age
    FROM employee_demographics
    WHERE age > 35
),
well_paid AS (
    SELECT employee_id, occupation, salary
    FROM employee_salary
    WHERE salary >= 60000
)
SELECT o.first_name, o.age, w.occupation, w.salary
FROM over_35 AS o
JOIN well_paid AS w ON o.employee_id = w.employee_id;

-- Chained CTEs: a later CTE can read from an earlier one, like steps in a recipe
WITH dept_totals AS (
    SELECT dept_id, SUM(salary) AS total_salary
    FROM employee_salary
    WHERE dept_id IS NOT NULL
    GROUP BY dept_id
),
overall AS (
    SELECT AVG(total_salary) AS average_total
    FROM dept_totals
)
SELECT pdp.department_name, dt.total_salary, o.average_total
FROM dept_totals AS dt
CROSS JOIN overall AS o
JOIN parks_departments AS pdp ON pdp.department_id = dt.dept_id
WHERE dt.total_salary > o.average_total;

-- Use the same CTE twice: a subquery in FROM would have to be written out twice
WITH gender_avg AS (
    SELECT ed.gender, AVG(es.salary) AS average_salary
    FROM employee_demographics AS ed
    JOIN employee_salary AS es ON ed.employee_id = es.employee_id
    GROUP BY ed.gender
)
SELECT m.average_salary AS male_average, f.average_salary AS female_average,
m.average_salary - f.average_salary AS difference
FROM gender_avg AS m
JOIN gender_avg AS f ON m.gender = 'Male' AND f.gender = 'Female';

-- CTE with a window function: the top earner of each department
-- The rank is calculated in the CTE because window functions are not allowed in WHERE
WITH ranked AS (
    SELECT first_name, last_name, dept_id, salary,
    ROW_NUMBER() OVER(PARTITION BY dept_id ORDER BY salary DESC, employee_id) AS row_num
    FROM employee_salary
)
SELECT first_name, last_name, dept_id, salary
FROM ranked
WHERE row_num = 1;

-- Finding duplicates: salaries shared by more than one employee
WITH salary_counts AS (
    SELECT first_name, last_name, salary,
    COUNT(*) OVER(PARTITION BY salary) AS same_salary_count
    FROM employee_salary
)
SELECT first_name, last_name, salary
FROM salary_counts
WHERE same_salary_count > 1
ORDER BY salary, first_name;

-- Recursive CTE: the first SELECT is the start, the second repeats using the previous rows
-- It stops when the second SELECT returns no rows, so never forget the WHERE
WITH RECURSIVE numbers AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1
    FROM numbers
    WHERE n < 10
)
SELECT n, n * n AS squared FROM numbers;

-- Recursive CTE to fill gaps: employee_ids that are missing from employee_demographics
WITH RECURSIVE ids AS (
    SELECT 1 AS id
    UNION ALL
    SELECT id + 1
    FROM ids
    WHERE id < (SELECT MAX(employee_id) FROM employee_salary)
)
SELECT ids.id AS missing_id
FROM ids
LEFT JOIN employee_demographics AS ed ON ed.employee_id = ids.id
WHERE ed.employee_id IS NULL;

-- Recursive CTE for dates: every month of the year, including months without birthdays
WITH RECURSIVE months AS (
    SELECT DATE('2024-01-01') AS month_start
    UNION ALL
    SELECT month_start + INTERVAL 1 MONTH
    FROM months
    WHERE month_start < '2024-12-01'
)
SELECT MONTHNAME(m.month_start) AS birth_month,
COUNT(ed.employee_id) AS birthdays
FROM months AS m
LEFT JOIN employee_demographics AS ed ON MONTH(ed.birth_date) = MONTH(m.month_start)
GROUP BY m.month_start
ORDER BY m.month_start;

-- Recursive CTE for a hierarchy: who reports to whom
-- The tables have no manager column, so the "reports" CTE holds made-up example data
WITH RECURSIVE reports (employee_id, manager_id) AS (
    SELECT 2, NULL
    UNION ALL SELECT 1, 2
    UNION ALL SELECT 4, 2
    UNION ALL SELECT 3, 1
    UNION ALL SELECT 5, 1
    UNION ALL SELECT 6, 1
),
org_chart AS (
    SELECT r.employee_id, 1 AS org_level, CAST(es.first_name AS CHAR(200)) AS chain
    FROM reports AS r
    JOIN employee_salary AS es ON es.employee_id = r.employee_id
    WHERE r.manager_id IS NULL
    UNION ALL
    SELECT r.employee_id, oc.org_level + 1, CONCAT(oc.chain, ' > ', es.first_name)
    FROM org_chart AS oc
    JOIN reports AS r ON r.manager_id = oc.employee_id
    JOIN employee_salary AS es ON es.employee_id = r.employee_id
)
SELECT org_level, chain
FROM org_chart
ORDER BY chain;
