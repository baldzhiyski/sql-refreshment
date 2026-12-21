-- SQLBook: Code
-- 1. SETUP
-- Create salary_practice as a real copy of employee_salary (triggers do not work on temporary tables)
CREATE TABLE salary_practice LIKE employee_salary;
INSERT INTO salary_practice SELECT * FROM employee_salary;

-- Create salary_log: this is where the triggers write what happened
CREATE TABLE salary_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    employee_id INT,
    action VARCHAR(10),
    old_salary INT,
    new_salary INT,
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. AFTER UPDATE: log salary changes
-- Runs once for every updated row, after the change is saved
-- Writes the old and new salary to salary_log, but only if the salary really changed
DELIMITER $$
CREATE TRIGGER trg_salary_after_update
AFTER UPDATE ON salary_practice
FOR EACH ROW
BEGIN
    IF NOT (OLD.salary <=> NEW.salary) THEN
        INSERT INTO salary_log (employee_id, action, old_salary, new_salary)
        VALUES (OLD.employee_id, 'UPDATE', OLD.salary, NEW.salary);
    END IF;
END$$
DELIMITER ;

-- Test: raise the salaries in department 3, the log should get 2 rows (Chris and Mark)
UPDATE salary_practice SET salary = salary + 5000 WHERE dept_id = 3;
SELECT * FROM salary_log;

-- 3. BEFORE INSERT: clean up data and fill in defaults
-- Runs before the row is saved, so the NEW values can still be changed
-- Trims spaces from the first name and uses 30000 when no salary is given
DELIMITER $$
CREATE TRIGGER trg_salary_before_insert
BEFORE INSERT ON salary_practice
FOR EACH ROW
BEGIN
    SET NEW.first_name = TRIM(NEW.first_name);
    IF NEW.salary IS NULL THEN
        SET NEW.salary = 30000;
    END IF;
END$$
DELIMITER ;

-- Test: insert employee 13 with spaces around the name and a NULL salary
INSERT INTO salary_practice (employee_id, first_name, last_name, dept_id, salary)
VALUES (13, '  Alice  ', 'Smith', 2, NULL);
SELECT * FROM salary_practice WHERE employee_id = 13;

-- 4. BEFORE UPDATE: block a change
-- Compares the NEW salary with the OLD one and stops the update with an error if it is lower
DELIMITER $$
CREATE TRIGGER trg_salary_before_update
BEFORE UPDATE ON salary_practice
FOR EACH ROW
BEGIN
    IF NEW.salary< OLD.salary THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary cannot be lowered';
    END IF;
END$$
DELIMITER ;

-- Test: try to lower the salary of employee 1, this should fail on purpose
UPDATE salary_practice SET salary = 19 WHERE employee_id = 1;   -- fails on purpose

-- 5. AFTER DELETE: remember what was deleted
-- Only OLD exists here, because there is no new row
-- Writes the deleted employee's id and salary to salary_log
DELIMITER $$
CREATE TRIGGER trg_salary_after_delete
AFTER DELETE ON salary_practice
FOR EACH ROW
BEGIN 
    INSERT INTO salary_log(employee_id,action,old_salary)
    VALUES (OLD.employee_id,'DELETE',OLD.salary);
END $$
DELIMITER ;

-- Test: delete employee 13, then look at the log
DELETE FROM salary_practice WHERE employee_id = 13;
SELECT * FROM salary_log;

-- 6. MANAGE TRIGGERS
SHOW TRIGGERS;
SHOW CREATE TRIGGER trg_salary_after_update;
DROP TRIGGER IF EXISTS trg_salary_after_update;
DROP TABLE IF EXISTS salary_practice, salary_log;

