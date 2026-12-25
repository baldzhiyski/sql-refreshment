-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@world_layoffs
-- INDEXES AND EXPLAIN
-- An index is like the index at the back of a book: instead of reading every page (a "full table scan"),
-- MySQL looks the value up in a sorted list and jumps straight to the matching rows.
-- MySQL's indexes are B-trees: a sorted tree, so finding a value takes a few steps even in millions of rows.
--
-- The trade-off:
--   + reads with WHERE / JOIN / ORDER BY on the indexed column get much faster
--   - every INSERT, UPDATE and DELETE gets a bit slower (the index has to be updated too)
--   - indexes take disk space
-- So index the columns you search, join and sort by. Not every column.
--
-- Works on world_layoffs: run data_cleaning.sql first.

USE world_layoffs;


-- 0. A BIGGER TABLE TO TEST ON
-- With 1995 rows everything is fast anyway. Make 100 copies of the cleaned data: 199,500 rows.
-- The recursive CTE makes the numbers 1..100, and the CROSS JOIN repeats every row once per number.
DROP TABLE IF EXISTS layoffs_big;

CREATE TABLE layoffs_big (
    id INT AUTO_INCREMENT PRIMARY KEY
)
SELECT l.*
FROM layoffs_staging2 AS l
CROSS JOIN (
    WITH RECURSIVE numbers AS (
        SELECT 1 AS n
        UNION ALL
        SELECT n + 1 FROM numbers WHERE n < 100
    )
    SELECT n FROM numbers
) AS copies;

SELECT COUNT(*) FROM layoffs_big;


-- 1. EXPLAIN: HOW WILL MYSQL RUN THIS QUERY?
-- Put EXPLAIN in front of a SELECT. It doesn't run the query, it shows the plan. The columns to read:
--   type   - ALL = full table scan (slow on big tables), ref = index lookup, range = index range, const = 1 row by key
--   key    - the index MySQL chose (NULL = no index used)
--   rows   - how many rows MySQL expects to look at
--   Extra  - "Using index" = answered from the index alone (best), "Using filesort" = had to sort itself
EXPLAIN SELECT * FROM layoffs_big WHERE company = 'Google';
-- -> type ALL, key NULL, rows ~200000 (rows is MySQL's estimate): it reads EVERY row to find Google's 100

-- EXPLAIN ANALYZE really runs the query and shows the actual time (ms) of every step
EXPLAIN ANALYZE SELECT * FROM layoffs_big WHERE company = 'Google';
-- -> "Table scan on layoffs_big ... rows=199500", around 60-70 ms


-- 2. CREATE AN INDEX AND COMPARE
CREATE INDEX idx_company ON layoffs_big (company);

EXPLAIN SELECT * FROM layoffs_big WHERE company = 'Google';
-- -> type ref, key idx_company, rows 100: it goes straight to the 100 Google rows

EXPLAIN ANALYZE SELECT * FROM layoffs_big WHERE company = 'Google';
-- -> "Index lookup on layoffs_big using idx_company", well under 1 ms: hundreds of times faster

-- All indexes on a table. The PRIMARY KEY is always an index too.
-- Cardinality = roughly how many different values: the higher, the more useful the index.
SHOW INDEX FROM layoffs_big;


-- 3. WHEN AN INDEX CAN'T BE USED (interview favourite)

-- LIKE with the wildcard at the END can use the index: the list is sorted, so 'Goo...' names sit together
EXPLAIN SELECT * FROM layoffs_big WHERE company LIKE 'Goo%';
-- -> type range, key idx_company

-- LIKE with the wildcard at the START can't: '...gle' names are spread all over the sorted list
EXPLAIN SELECT * FROM layoffs_big WHERE company LIKE '%gle';
-- -> type ALL, key NULL

-- A function on the column hides it from the index: the index holds company, not UPPER(company)
EXPLAIN SELECT * FROM layoffs_big WHERE UPPER(company) = 'GOOGLE';
-- -> type ALL, key NULL

-- The same with dates. Index the date column:
CREATE INDEX idx_date ON layoffs_big (`date`);

-- YEAR(`date`) = 2021 wraps the column in a function, so: full scan
EXPLAIN SELECT * FROM layoffs_big WHERE YEAR(`date`) = 2021;
-- -> type ALL

-- Same question written as a range on the bare column: the index works
EXPLAIN SELECT * FROM layoffs_big WHERE `date` >= '2021-01-01' AND `date` < '2022-01-01';
-- -> type range, key idx_date, rows ~3500
-- Rule: keep the indexed column alone on one side of the comparison.
-- (MySQL 8 can also index an expression: CREATE INDEX idx_year ON layoffs_big ((YEAR(`date`)));)


-- 4. COMPOSITE INDEX: SEVERAL COLUMNS IN ONE INDEX
-- Sorted by country first, then by industry inside each country (like a phone book: last name, then first name)
CREATE INDEX idx_country_industry ON layoffs_big (country, industry);

-- Both columns: uses the index (ref const,const)
EXPLAIN SELECT * FROM layoffs_big WHERE country = 'Germany' AND industry = 'Retail';

-- Only the FIRST column: still uses the index
EXPLAIN SELECT * FROM layoffs_big WHERE country = 'Germany';

-- Only the SECOND column: can't use it, full scan. A phone book doesn't help you find everyone called "John".
-- This is the "leftmost prefix" rule: an index on (a, b) helps a, and a + b, but not b alone.
EXPLAIN SELECT * FROM layoffs_big WHERE industry = 'Retail';
-- -> type ALL

-- COVERING INDEX: when the index has every column the query needs, MySQL never reads the table itself
EXPLAIN SELECT country, industry FROM layoffs_big WHERE country = 'Germany';
-- -> Extra: "Using index"


-- 5. INDEXES ON JOINS
-- Index the columns you JOIN on. A foreign key gets an index automatically in MySQL (see constraints.sql).
-- Without one, MySQL may have to scan the joined table once for every row of the other table.
EXPLAIN
SELECT big.company, big.total_laid_off, s.stage
FROM layoffs_staging2 AS s
JOIN layoffs_big AS big
    ON big.company = s.company
WHERE s.country = 'Germany';
-- -> layoffs_big is found through idx_company (type ref) instead of being scanned for every German row


-- 6. REMOVE AN INDEX
DROP INDEX idx_date ON layoffs_big;

SHOW INDEX FROM layoffs_big;


-- CLEAN UP (optional): the big test table
-- DROP TABLE IF EXISTS layoffs_big;
