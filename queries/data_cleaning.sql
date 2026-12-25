-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@world_layoffs
CREATE DATABASE world_layoffs;

USE world_layoffs;


-- 1. IMPORT THE CSV
-- docker cp init/layoffs.csv local-mysql:/var/lib/mysql-files/layoffs.csv
-- Create the layoffs table: date and percentage stay TEXT for now, converting them is part of the cleaning
CREATE TABLE layoffs (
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

CREATE TABLE layoffs_staging 
LIKE layoffs;

INSERT layoffs_staging 
SELECT * FROM layoffs;

-- Remove duplicates from the staging table
WITH duplicate_cte AS (
SELECT company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions,
ROW_NUMBER() OVER (PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`, stage, country, funds_raised_millions ORDER BY `date` DESC) AS row_num
FROM layoffs_staging
)
SELECT * FROM duplicate_cte
WHERE row_num >= 2  ;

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

-- Check the duplicates before deleting
SELECT * FROM layoffs_staging2
WHERE row_num >= 2;

DELETE FROM layoffs_staging2
WHERE row_num >= 2;

-- Should return no rows now
SELECT * FROM layoffs_staging2
WHERE row_num >= 2;


-- 2. STANDARDIZE THE DATA
-- Pattern for every step: SELECT first to see what would change, then UPDATE.

-- 2a. Extra spaces at the start or end of the text
-- TRIM removes them. This file has none, but it's a standard first check.
SELECT company, TRIM(company)
FROM layoffs_staging2
WHERE company <> TRIM(company);

-- Trim every text column in one go (before 2d/2e turn `date` and percentage_laid_off into non-text types)
UPDATE layoffs_staging2
SET company = TRIM(company),
    location = TRIM(location),
    industry = TRIM(industry),
    percentage_laid_off = TRIM(percentage_laid_off),
    `date` = TRIM(`date`),
    stage = TRIM(stage),
    country = TRIM(country);

-- 2b. The same industry spelled different ways
-- Scroll the list and look for near-duplicates (e.g. 'Crypto', 'Crypto Currency', 'CryptoCurrency').
SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY 1;

-- Merge every 'Crypto...' spelling into one value. In this file it changes 0 rows, but this is how you'd do it.
UPDATE layoffs_staging2
SET industry = 'Crypto'
WHERE industry LIKE '%Crypto%';

-- 2c. 'United States.' with a trailing dot next to 'United States'
SELECT DISTINCT country, TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2
WHERE country LIKE 'United States%';

UPDATE layoffs_staging2
SET country = TRIM(TRAILING '.' FROM country)
WHERE country LIKE 'United States%';

-- 2d. Turn the `date` text ('3/6/2023') into a real DATE so you can sort and filter by it
-- STR_TO_DATE needs the format of the text: %m = month, %d = day, %Y = 4-digit year
SELECT `date`, STR_TO_DATE(`date`, '%m/%d/%Y')
FROM layoffs_staging2
LIMIT 10;

-- Step 1: rewrite the text as 'YYYY-MM-DD', which MySQL can convert
UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');

-- Step 2: change the column type from TEXT to DATE
-- Never run Step 1 again after this: STR_TO_DATE on '2023-03-06' with '%m/%d/%Y' returns NULL and wipes the date
ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE;

-- 2e. percentage_laid_off is stored as TEXT too; make it a number (values go from 0 to 1, e.g. 0.15 = 15%)
ALTER TABLE layoffs_staging2
MODIFY COLUMN percentage_laid_off DECIMAL(5, 4);


-- 3. NULL AND BLANK VALUES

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


-- 4. REMOVE ROWS WE CAN'T USE
-- A row with no total AND no percentage says nothing about layoffs, so it's no use for analysis.
-- Deleting data is a judgement call: only do it when you're sure you won't need the rows.
SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;

DELETE FROM layoffs_staging2
WHERE total_laid_off IS NULL
  AND percentage_laid_off IS NULL;


-- 5. REMOVE HELPER COLUMNS
-- row_num was only needed to find duplicates
ALTER TABLE layoffs_staging2
DROP COLUMN row_num;


-- FINAL CHECK
SELECT * FROM layoffs_staging2 LIMIT 10;

SELECT COUNT(*) FROM layoffs_staging2;
