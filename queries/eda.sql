-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@world_layoffs
-- EXPLORATORY DATA ANALYSIS (EDA): world layoffs (2020-2023)
-- Works on the cleaned table from data_cleaning.sql: run that file first.
-- EDA = asking questions of the data to find patterns, not changing it. Everything here is a SELECT.
-- Steps: 1 overview, 2 biggest layoffs, 3 totals by group, 4 over time, 5 rankings, 6 comparisons

USE world_layoffs;


-- 1. OVERVIEW: what are we working with?

-- Rows, companies and the time span the data covers
SELECT COUNT(*) AS layoff_events,
    COUNT(DISTINCT company) AS companies,
    MIN(`date`) AS first_date,
    MAX(`date`) AS last_date
FROM layoffs_staging2;

-- Keep in mind: SUM() and AVG() skip NULLs, and many rows have no total_laid_off.
-- So every total below is a minimum: the real number of people laid off is higher.
SELECT COUNT(*) AS all_rows,
    COUNT(total_laid_off) AS rows_with_total,
    COUNT(*) - COUNT(total_laid_off) AS rows_without_total
FROM layoffs_staging2;


-- 2. THE BIGGEST LAYOFFS

-- Largest single layoff, and the highest percentage (1 = 100% = the whole company)
SELECT MAX(total_laid_off) AS biggest_layoff,
    MAX(percentage_laid_off) AS highest_percentage
FROM layoffs_staging2;

-- The 10 biggest single layoff events
SELECT company, `date`, total_laid_off, percentage_laid_off, country
FROM layoffs_staging2
ORDER BY total_laid_off DESC
LIMIT 10;

-- Companies that laid off 100% of their staff, i.e. shut down.
-- Sorted by how much money they had raised: some lost hundreds of millions.
SELECT company, industry, stage, country, total_laid_off, funds_raised_millions
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY funds_raised_millions DESC
LIMIT 10;


-- 3. TOTALS BY GROUP
-- The same pattern every time: GROUP BY a column, SUM the layoffs, sort the biggest first.

-- By company (a company can have several layoff events)
SELECT company, SUM(total_laid_off) AS total_laid_off, COUNT(*) AS layoff_events
FROM layoffs_staging2
GROUP BY company
ORDER BY total_laid_off DESC
LIMIT 10;

-- By industry
SELECT industry, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY industry
ORDER BY total_laid_off DESC;

-- By country
SELECT country, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY country
ORDER BY total_laid_off DESC
LIMIT 10;

-- By company stage: are startups (Seed, Series A) or big companies (Post-IPO) laying off more?
SELECT stage, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
GROUP BY stage
ORDER BY total_laid_off DESC;

-- By year. YEAR() only works because `date` is now a real DATE (data cleaning step 4f).
-- Note: 2023 only goes up to March, so it isn't a full year.
SELECT YEAR(`date`) AS `year`, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
WHERE `date` IS NOT NULL
GROUP BY YEAR(`date`)
ORDER BY `year`;


-- 4. LAYOFFS OVER TIME

-- Total per month. DATE_FORMAT(`date`, '%Y-%m') turns 2022-11-17 into '2022-11'.
SELECT DATE_FORMAT(`date`, '%Y-%m') AS `month`, SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
WHERE `date` IS NOT NULL
GROUP BY `month`
ORDER BY `month`;

-- Rolling total: the running sum of all layoffs up to and including each month.
-- Step 1 (CTE): total per month. Step 2: SUM() OVER (ORDER BY month) adds up every month so far.
WITH monthly AS (
    SELECT DATE_FORMAT(`date`, '%Y-%m') AS `month`, SUM(total_laid_off) AS total_laid_off
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
    GROUP BY `month`
)
SELECT `month`,
    total_laid_off,
    SUM(total_laid_off) OVER (ORDER BY `month`) AS rolling_total
FROM monthly
ORDER BY `month`;


-- 5. RANKINGS

-- Top 5 companies per year.
-- Step 1 (CTE): total per company per year.
-- Step 2 (CTE): DENSE_RANK() restarts at 1 for each year (PARTITION BY year), highest total first.
-- Step 3: keep only ranks 1-5.
-- DENSE_RANK gives tied companies the same rank without skipping numbers (1, 2, 2, 3).
WITH company_year AS (
    SELECT company, YEAR(`date`) AS `year`, SUM(total_laid_off) AS total_laid_off
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
      AND total_laid_off IS NOT NULL
    GROUP BY company, YEAR(`date`)
),
company_year_rank AS (
    SELECT *,
        DENSE_RANK() OVER (PARTITION BY `year` ORDER BY total_laid_off DESC) AS ranking
    FROM company_year
)
SELECT *
FROM company_year_rank
WHERE ranking <= 5
ORDER BY `year`, ranking;

-- Top 3 industries per year: the same pattern, with industry instead of company
WITH industry_year AS (
    SELECT industry, YEAR(`date`) AS `year`, SUM(total_laid_off) AS total_laid_off
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
      AND total_laid_off IS NOT NULL
    GROUP BY industry, YEAR(`date`)
)
SELECT *
FROM (
    SELECT *,
        DENSE_RANK() OVER (PARTITION BY `year` ORDER BY total_laid_off DESC) AS ranking
    FROM industry_year
) AS ranked
WHERE ranking <= 3
ORDER BY `year`, ranking;


-- 6. COMPARISONS

-- Each country's share of all layoffs.
-- SUM() OVER () with empty brackets = the grand total over ALL rows, shown next to every row.
SELECT country,
    SUM(total_laid_off) AS total_laid_off,
    ROUND(100 * SUM(total_laid_off) / SUM(SUM(total_laid_off)) OVER (), 1) AS pct_of_all_layoffs
FROM layoffs_staging2
GROUP BY country
ORDER BY total_laid_off DESC
LIMIT 10;

-- Change from one year to the next. LAG() reads the value from the previous row (the year before).
WITH yearly AS (
    SELECT YEAR(`date`) AS `year`, SUM(total_laid_off) AS total_laid_off
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
    GROUP BY YEAR(`date`)
)
SELECT `year`,
    total_laid_off,
    LAG(total_laid_off) OVER (ORDER BY `year`) AS previous_year,
    total_laid_off - LAG(total_laid_off) OVER (ORDER BY `year`) AS change_from_previous_year
FROM yearly
ORDER BY `year`;

-- Group layoffs by size with CASE: are most of them small or large?
SELECT CASE
        WHEN total_laid_off < 100 THEN '1: under 100'
        WHEN total_laid_off < 1000 THEN '2: 100 - 999'
        ELSE '3: 1000 or more'
    END AS layoff_size,
    COUNT(*) AS layoff_events,
    SUM(total_laid_off) AS total_laid_off
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
GROUP BY layoff_size
ORDER BY layoff_size;

-- Companies with more than one layoff event: HAVING filters groups, WHERE filters rows
SELECT company,
    COUNT(*) AS layoff_events,
    SUM(total_laid_off) AS total_laid_off,
    MIN(`date`) AS first_layoff,
    MAX(`date`) AS last_layoff
FROM layoffs_staging2
GROUP BY company
HAVING COUNT(*) > 1
ORDER BY layoff_events DESC, total_laid_off DESC
LIMIT 10;
