-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
-- KEYS AND CONSTRAINTS
-- Constraints are rules the DATABASE enforces, so bad data can't get in, whatever app writes to it.
--   PRIMARY KEY  - identifies each row: unique and never NULL. One per table.
--   FOREIGN KEY  - a value must exist in another table (an employee's department must be a real department)
--   UNIQUE       - no two rows may have the same value (NULL is allowed, even more than once)
--   NOT NULL     - the column must have a value
--   DEFAULT      - the value used when an INSERT doesn't give one
--   CHECK        - any condition that must be true (salary > 0)
-- Statements marked "FAILS" are meant to fail: read the error, that's the point.

USE Parks_and_Recreation;


-- 1. WHY: THE PARKS DATA HAS NO FOREIGN KEY, AND IT SHOWS
-- employee_salary has Ron Swanson (id 2), but employee_demographics doesn't. Nothing stopped that.
-- A LEFT JOIN finds these "orphan" rows: rows on the left with no match on the right.
SELECT sal.employee_id, sal.first_name, sal.last_name
FROM employee_salary AS sal
LEFT JOIN employee_demographics AS dem
    ON sal.employee_id = dem.employee_id
WHERE dem.employee_id IS NULL;

-- The salary table also repeats first_name and last_name from demographics.
-- If Leslie changes her name, you must remember to update BOTH tables, or they disagree.
-- Normalization = store each fact once, and point to it with a key. That's what we build below.


-- 2. A TABLE WITH EVERY KIND OF CONSTRAINT
-- Sandbox tables (dept_demo, employee_demo), so the original tables stay as they are.
-- Drop the child table first: employee_demo points to dept_demo, so dept_demo can't go while it does.
DROP TABLE IF EXISTS employee_demo;
DROP TABLE IF EXISTS dept_demo;

CREATE TABLE dept_demo (
    dept_id INT AUTO_INCREMENT PRIMARY KEY,   -- AUTO_INCREMENT: MySQL picks the next number for you
    dept_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE employee_demo (
    employee_id INT AUTO_INCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100),
    salary INT NOT NULL,
    dept_id INT,                                   -- may be NULL: Andy has no department
    hired_on DATE NOT NULL DEFAULT (CURRENT_DATE),
    -- Naming constraints (pk_, uq_, chk_, fk_) makes the error messages readable, and lets you drop them later
    CONSTRAINT pk_employee_demo PRIMARY KEY (employee_id),
    CONSTRAINT uq_employee_email UNIQUE (email),
    CONSTRAINT chk_salary_positive CHECK (salary > 0),
    CONSTRAINT fk_employee_dept FOREIGN KEY (dept_id)
        REFERENCES dept_demo (dept_id)
        ON DELETE SET NULL      -- department deleted -> its employees get dept_id NULL
        ON UPDATE CASCADE       -- department id changed -> employees follow the new id
);

-- Copy the real data in. No dept_id/employee_id given: AUTO_INCREMENT numbers them.
INSERT INTO dept_demo (dept_name)
SELECT department_name
FROM parks_departments
ORDER BY department_id;

INSERT INTO employee_demo (first_name, last_name, email, salary, dept_id)
SELECT first_name, last_name,
    LOWER(CONCAT(first_name, '.', last_name, '@pawnee.gov')),
    salary, dept_id
FROM employee_salary
ORDER BY employee_id;

-- hired_on was never given, so every row got the DEFAULT: today's date
SELECT * FROM employee_demo;

-- All the constraints on the table, from MySQL's own catalog
SELECT constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'Parks_and_Recreation'
  AND table_name = 'employee_demo';


-- 3. WATCH THEM REJECT BAD DATA (every INSERT below FAILS)

-- NOT NULL. Error 1048: Column 'first_name' cannot be null
INSERT INTO employee_demo (first_name, last_name, salary)
VALUES (NULL, 'Nobody', 30000);

-- UNIQUE. Error 1062: Duplicate entry 'leslie.knope@pawnee.gov' for key 'employee_demo.uq_employee_email'
INSERT INTO employee_demo (first_name, last_name, email, salary)
VALUES ('Leslie', 'Clone', 'leslie.knope@pawnee.gov', 30000);

-- CHECK. Error 3819: Check constraint 'chk_salary_positive' is violated
INSERT INTO employee_demo (first_name, last_name, salary)
VALUES ('Free', 'Intern', 0);

-- FOREIGN KEY. Error 1452: Cannot add or update a child row: a foreign key constraint fails
-- There's no department 99.
INSERT INTO employee_demo (first_name, last_name, salary, dept_id)
VALUES ('Lost', 'Employee', 30000, 99);

-- PRIMARY KEY. Error 1062: Duplicate entry '1' for key 'employee_demo.PRIMARY'
INSERT INTO employee_demo (employee_id, first_name, last_name, salary)
VALUES (1, 'Second', 'Leslie', 30000);

-- UNIQUE allows NULL, even several times: NULL means "unknown", and two unknowns aren't "equal". Works:
INSERT INTO employee_demo (first_name, last_name, email, salary)
VALUES ('Orin', 'Unknown', NULL, 25000),
       ('Jean-Ralphio', 'Saperstein', NULL, 25000);


-- 4. FOREIGN KEY ACTIONS: what happens to the children when the parent changes
-- ON DELETE / ON UPDATE options:
--   RESTRICT / NO ACTION (default) - refuse to delete a parent that still has children
--   CASCADE                        - delete/update the children too
--   SET NULL                       - set the children's foreign key to NULL

-- ON UPDATE CASCADE: give Finance (dept 6) a new id, and Ben follows automatically
UPDATE dept_demo SET dept_id = 60 WHERE dept_name = 'Finance';

SELECT first_name, last_name, dept_id
FROM employee_demo
WHERE first_name = 'Ben';

-- ON DELETE SET NULL: close Public Works (dept 3). Chris and Mark keep their job, but lose the department.
DELETE FROM dept_demo WHERE dept_name = 'Public Works';

SELECT first_name, last_name, dept_id
FROM employee_demo
WHERE first_name IN ('Chris', 'Mark');


-- 5. ADDING CONSTRAINTS TO A TABLE THAT ALREADY EXISTS
-- ALTER TABLE ... ADD CONSTRAINT. It FAILS if the data already breaks the rule, so clean the data first.
ALTER TABLE employee_demo
ADD CONSTRAINT chk_name_not_empty CHECK (first_name <> '');

-- And remove one again by its name
ALTER TABLE employee_demo
DROP CHECK chk_name_not_empty;

-- FAILS: the real employee_salary table has Ron (id 2), who isn't in employee_demographics (step 1).
-- Error 1452: Cannot add or update a child row: a foreign key constraint fails
-- You'd have to add Ron to employee_demographics (or delete him from employee_salary) first.
-- (If it ever succeeds, undo it with: ALTER TABLE employee_salary DROP FOREIGN KEY fk_salary_employee;)
ALTER TABLE employee_salary
ADD CONSTRAINT fk_salary_employee FOREIGN KEY (employee_id)
    REFERENCES employee_demographics (employee_id);


-- 6. NATURAL vs SURROGATE KEYS (interview question)
-- Natural key   - a real-world value that is unique anyway: an email, a passport number
-- Surrogate key - a made-up number with no meaning: employee_id INT AUTO_INCREMENT
-- Surrogate keys are the usual choice: real-world values change (people change email), and a primary key
-- shouldn't. Put a UNIQUE constraint on the natural key instead, like email above.
-- Composite key - a key made of several columns together, e.g. PRIMARY KEY (student_id, course_id)
-- in a table that links students to courses.


-- CLEAN UP (optional): child table first
-- DROP TABLE IF EXISTS employee_demo;
-- DROP TABLE IF EXISTS dept_demo;
