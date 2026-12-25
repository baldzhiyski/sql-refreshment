-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@world_layoffs
-- DATA CLEANING: world layoffs (2020-2023)
-- Steps: 1 import, 2 profile, 3 duplicates, 4 standardize, 5 nulls/blanks,
--        6 sanity checks, 7 remove unusable rows, 8 drop helper columns, 9 final check
-- Every step is safe to run again: tables are rebuilt with DROP TABLE IF EXISTS / IF NOT EXISTS.

CREATE DATABASE IF NOT EXISTS world_layoffs;

USE world_layoffs;


-- 1. IMPORT THE CSV
-- docker cp init/layoffs.csv local-mysql:/var/lib/mysql-files/layoffs.csv
-- Create the layoffs table: date and percentage stay TEXT for now, converting them is part of the cleaning
CREATE TABLE IF NOT EXISTS layoffs (
    company VARCHAR(100),
    location VARCHAR(100),
    industry VARCHAR(100),
    total_laid_off INT,
    percentage_laid_off TEXT,
    `date` TEXT,
    stage VARCHAR(50),
    country VARCHAR(100),
    funds_raised_millions DECIMAL(10, 4)
);

-- Empty the table first, so running LOAD DATA again doesn't load every row twice
TRUNCATE TABLE layoffs;

-- Load the CSV: skip the header row and turn the word 'NULL' into a real NULL
LOAD DATA INFILE '/var/lib/mysql-files/layoffs.csv'
INTO TABLE layoffs
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(company, location, @industry, @total, @percentage, @date, @stage, country, @funds)
SET industry = NULLIF(@industry, 'NULL'),
    total_laid_off = NULLIF(@total, 'NULL'),
    percentage_laid_off = NULLIF(@percentage, 'NULL'),
    `date` = NULLIF(@date, 'NULL'),
    stage = NULLIF(@stage, 'NULL'),
    funds_raised_millions = NULLIF(@funds, 'NULL');

-- Check
SELECT * FROM layoffs LIMIT 10;

-- Never clean the raw table: work on a copy (staging), so the original is always there to go back to
DROP TABLE IF EXISTS layoffs_staging;

CREATE TABLE layoffs_staging
LIKE layoffs;

INSERT INTO layoffs_staging
SELECT * FROM layoffs;


-- 2. PROFILE THE DATA
-- Before changing anything, measure what's missing. Gives 2361 rows here.
-- `col IS NULL` is 1 (true) or 0 (false), so SUM() counts the rows where it's true.
SELECT COUNT(*) AS total_rows,
    SUM(company IS NULL OR company = '') AS company_missing,
    SUM(location IS NULL OR location = '') AS location_missing,
    SUM(industry IS NULL OR industry = '') AS industry_missing,
    SUM(total_laid_off IS NULL) AS total_missing,
    SUM(percentage_laid_off IS NULL OR percentage_laid_off = '') AS percentage_missing,
    SUM(`date` IS NULL OR `date` = '') AS date_missing,
    SUM(stage IS NULL OR stage = '') AS stage_missing,
    SUM(country IS NULL OR country = '') AS country_missing,
    SUM(funds_raised_millions IS NULL) AS funds_missing
FROM layoffs_staging;

-- How many different values each text column has: a short list is easy to scan for typos by eye
SELECT COUNT(DISTINCT company) AS companies,
    COUNT(DISTINCT location) AS locations,
    COUNT(DISTINCT industry) AS industries,
    COUNT(DISTINCT stage) AS stages,
    COUNT(DISTINCT country) AS countries
FROM layoffs_staging;


-- 3. REMOVE DUPLICATES
-- ROW_NUMBER() restarts at 1 for every group of identical rows, so row_num >= 2 marks a copy
WITH duplicate_cte AS (
SELECT company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions,
ROW_NUMBER() OVER (PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions ORDER BY `date` DESC) AS row_num
FROM layoffs_staging
)
SELECT * FROM duplicate_cte
WHERE row_num >= 2;

-- MySQL can't DELETE from a CTE, so copy the rows with their row_num into a new table
DROP TABLE IF EXISTS layoffs_staging2;

CREATE TABLE layoffs_staging2 (
    company VARCHAR(100),
    location VARCHAR(100),
    industry VARCHAR(100),
    total_laid_off INT,
    percentage_laid_off TEXT,
    `date` TEXT,
    stage VARCHAR(50),
    country VARCHAR(100),
    funds_raised_millions DECIMAL(10, 4),
    row_num INT
);

INSERT INTO layoffs_staging2
SELECT *,
ROW_NUMBER() OVER (PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions ORDER BY `date` DESC) AS row_num
FROM layoffs_staging;

-- Check the duplicates before deleting (5 rows)
SELECT * FROM layoffs_staging2
WHERE row_num >= 2;

DELETE FROM layoffs_staging2
WHERE row_num >= 2;

-- Should return no rows now
SELECT * FROM layoffs_staging2
WHERE row_num >= 2;


-- 4. STANDARDIZE THE DATA
-- Pattern for every step: SELECT first to see what would change, then UPDATE.

-- 4a. Extra spaces at the start or end of the text
-- TRIM removes them. Finds 11 companies here, e.g. 'WeWork ' and ' Included Health'.
SELECT company, TRIM(company)
FROM layoffs_staging2
WHERE company <> TRIM(company);

-- Trim every text column in one go (before 4f/4g turn `date` and percentage_laid_off into non-text types)
UPDATE layoffs_staging2
SET company = TRIM(company),
    location = TRIM(location),
    industry = TRIM(industry),
    percentage_laid_off = TRIM(percentage_laid_off),
    `date` = TRIM(`date`),
    stage = TRIM(stage),
    country = TRIM(country);

-- 4b. The same industry spelled different ways
-- Scroll the list and look for near-duplicates: here 'Crypto', 'Crypto Currency' and 'CryptoCurrency'.
SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY 1;

-- Merge every crypto spelling into one value (changes 3 rows)
UPDATE layoffs_staging2
SET industry = 'Crypto'
WHERE industry LIKE '%Crypto%';

-- 4c. The same company in different upper/lower case: 'ByteDance' and 'Bytedance'
-- MySQL's default collation ignores case, so 'ByteDance' = 'Bytedance' is TRUE and GROUP BY puts them together.
-- To SEE the different spellings, compare with a case-sensitive (binary) collation: utf8mb4_bin
SELECT LOWER(company) AS name,
    GROUP_CONCAT(DISTINCT company COLLATE utf8mb4_bin) AS spellings
FROM layoffs_staging2
GROUP BY LOWER(company)
HAVING COUNT(DISTINCT company COLLATE utf8mb4_bin) > 1;

-- Pick one spelling per company. CASE turns each lower-case name into the spelling we want.
UPDATE layoffs_staging2
SET company = CASE LOWER(company)
        WHEN 'appgate'   THEN 'Appgate'
        WHEN 'bytedance' THEN 'ByteDance'
        WHEN 'clearco'   THEN 'Clearco'
        WHEN 'curefit'   THEN 'CureFit'
        WHEN 'salesloft' THEN 'Salesloft'
    END
WHERE LOWER(company) IN ('appgate', 'bytedance', 'clearco', 'curefit', 'salesloft');

-- 4d. 'United States.' with a trailing dot next to 'United States'
SELECT DISTINCT country, TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2
WHERE country LIKE 'United States%';

UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM country)
WHERE country LIKE 'United States%';

-- 4e. Typos and placeholders in location
-- Scan the list: 'Shenzen' (7 rows) should be 'Shenzhen', 'Ferdericton' should be 'Fredericton',
-- and 'Non-U.S.' isn't a city at all, just a placeholder for "somewhere outside the US".
SELECT DISTINCT location
FROM layoffs_staging2
ORDER BY 1;

UPDATE layoffs_staging2
SET location = 'Shenzhen'
WHERE location = 'Shenzen';

UPDATE layoffs_staging2
SET location = 'Fredericton'
WHERE location = 'Ferdericton';

-- A placeholder pretends to be data: make it a real NULL so COUNT(location) and GROUP BY treat it as missing
UPDATE layoffs_staging2
SET location = NULL
WHERE location = 'Non-U.S.';

-- 4f. Turn the `date` text ('3/6/2023') into a real DATE so you can sort and filter by it
-- STR_TO_DATE needs the format of the text: %m = month, %d = day, %Y = 4-digit year
SELECT `date`, STR_TO_DATE(`date`, '%m/%d/%Y')
FROM layoffs_staging2
LIMIT 10;

-- Step 1: rewrite the text as 'YYYY-MM-DD', inside a TRANSACTION so a mistake can be undone.
-- Run these lines together, in the same session: START TRANSACTION -> UPDATE -> check -> COMMIT (or ROLLBACK).
-- WHERE `date` LIKE '%/%' only touches dates still in the old format, so running this twice can't wipe them.
START TRANSACTION;

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y')
WHERE `date` LIKE '%/%';

-- Do the dates look right? Then COMMIT to keep the change. If not, run ROLLBACK; instead to undo it.
SELECT `date` FROM layoffs_staging2 LIMIT 10;

COMMIT;

-- Step 2: change the column type from TEXT to DATE.
-- ALTER TABLE can't be rolled back: MySQL commits it immediately. That's why we checked the data first.
ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE;

-- 4g. percentage_laid_off is stored as TEXT too; make it a number (values go from 0 to 1, e.g. 0.15 = 15%)
ALTER TABLE layoffs_staging2
MODIFY COLUMN percentage_laid_off DECIMAL(5, 4);


-- 5. NULL AND BLANK VALUES

-- Some industries are '' (empty text) and one is NULL. Look at them:
SELECT *
FROM layoffs_staging2
WHERE industry IS NULL OR industry = '';

-- Turn '' into NULL first, so we only have to deal with one kind of "missing"
UPDATE layoffs_staging2
SET industry = NULL
WHERE industry = '';

-- The same company often has another row where the industry IS filled in (e.g. Airbnb -> Travel).
-- Self join: t1 = row with missing industry, t2 = row of the same company that has one
SELECT t1.company, t1.industry, t2.industry
FROM layoffs_staging2 t1
JOIN layoffs_staging2 t2
    ON t1.company = t2.company
WHERE t1.industry IS NULL
  AND t2.industry IS NOT NULL;

UPDATE layoffs_staging2 t1
JOIN layoffs_staging2 t2
    ON t1.company = t2.company
SET t1.industry = t2.industry
WHERE t1.industry IS NULL
  AND t2.industry IS NOT NULL;

-- Only Bally's Interactive is left: it has just one row, so there's nothing to copy from. That's fine, leave it NULL.
SELECT *
FROM layoffs_staging2
WHERE industry IS NULL;

-- We can't fill in total_laid_off, percentage_laid_off or funds_raised_millions:
-- there's no other column to calculate them from (we don't know each company's total staff), so they stay NULL.


-- 6. SANITY CHECKS
-- Look for values that are impossible or contradict each other.
-- Rule: investigate first. Only change a value when you're sure it's wrong.

-- Impossible values: a percentage outside 0-1, a layoff of 0 or less, negative funding. Should return no rows.
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off < 0
   OR percentage_laid_off > 1
   OR total_laid_off <= 0
   OR funds_raised_millions < 0;

-- Values that contradict each other: people were laid off, but 0%?
-- Finds TaskUs: 52 people at 0%. TaskUs has tens of thousands of staff, so 52 is ~0.1%, which rounds to 0.
-- So it's rounding, not an error: leave it.
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off = 0
  AND total_laid_off > 0;

-- Cities that appear with more than one country (e.g. 'London' with United Kingdom and United States).
-- Most are real: the country here is often where the company is based, not the city.
-- Example: Oda (Oslo, Norway) also has a row with Sweden, which may well be about its Swedish business.
-- Without a source to check against, don't change it.
SELECT location,
    GROUP_CONCAT(DISTINCT country ORDER BY country SEPARATOR ', ') AS countries
FROM layoffs_staging2
WHERE location IS NOT NULL
GROUP BY location
HAVING COUNT(DISTINCT country) > 1;

-- Missing date: Blackbaud has no date. We can't guess it, so leave it NULL (it will drop out of any time analysis).
SELECT *
FROM layoffs_staging2
WHERE `date` IS NULL;


-- 7. REMOVE ROWS WE CAN'T USE
-- A row with no total AND no percentage says nothing about layoffs, so it's no use for analysis.
-- Deleting data is a judgement call: only do it when you're sure you won't need the rows.
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- Deleting is risky, so use a transaction again: 361 rows should be deleted.
START TRANSACTION;

DELETE FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

-- 2356 - 361 = 1995 rows should be left. If the number looks wrong: ROLLBACK;
SELECT COUNT(*) FROM layoffs_staging2;

COMMIT;


-- 8. REMOVE HELPER COLUMNS
-- row_num was only needed to find duplicates
ALTER TABLE layoffs_staging2
DROP COLUMN row_num;


-- 9. FINAL CHECK

-- Trimming and fixing spellings can make two rows identical that weren't before. Check for duplicates again:
-- should return no rows.
WITH duplicate_check AS (
SELECT *,
ROW_NUMBER() OVER (PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions) AS row_num
FROM layoffs_staging2
)
SELECT * FROM duplicate_check
WHERE row_num >= 2;

-- Profile again and compare with step 2
SELECT COUNT(*) AS total_rows,
    SUM(location IS NULL) AS location_missing,
    SUM(industry IS NULL) AS industry_missing,
    SUM(total_laid_off IS NULL) AS total_missing,
    SUM(percentage_laid_off IS NULL) AS percentage_missing,
    SUM(`date` IS NULL) AS date_missing,
    SUM(stage IS NULL) AS stage_missing,
    SUM(funds_raised_millions IS NULL) AS funds_missing
FROM layoffs_staging2;

-- The column types should now be DATE and DECIMAL, not TEXT
DESCRIBE layoffs_staging2;

SELECT * FROM layoffs_staging2 LIMIT 10;
