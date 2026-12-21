-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation

DROP PROCEDURE IF EXISTS large_salaries;
CREATE PROCEDURE large_salaries()
SELECT * FROM employee_salary
WHERE salary> 50000
ORDER BY salary DESC;

CALL large_salaries();

-- A procedure is saved in the database, so creating it a second time fails with "already exists"
-- That is why every example starts with DROP PROCEDURE IF EXISTS

-- Several statements: they go between BEGIN and END
-- DELIMITER changes the end marker to $$, so the ";" inside the body does not end the CREATE too early
DROP PROCEDURE IF EXISTS salary_overview;
DELIMITER $$
CREATE PROCEDURE salary_overview()
BEGIN
    SELECT COUNT(*) AS total_employees, AVG(salary) AS average_salary
    FROM employee_salary;

    SELECT first_name, last_name, salary
    FROM employee_salary
    ORDER BY salary DESC
    LIMIT 3;
END $$
DELIMITER ;
CALL salary_overview();

-- IN parameter: pass a value into the procedure
-- The p_ prefix matters: with a parameter called employee_id, "WHERE employee_id = employee_id"
-- would compare the parameter with itself and return every row
DROP PROCEDURE IF EXISTS get_employee;
DELIMITER $$
CREATE PROCEDURE get_employee(IN p_employee_id INT)
BEGIN
    SELECT employee_id, first_name, last_name, occupation, salary
    FROM employee_salary
    WHERE employee_id = p_employee_id;
END $$
DELIMITER ;
CALL get_employee(1);

-- Optional filters: MySQL has no default parameter values, so pass NULL for "no filter"
DROP PROCEDURE IF EXISTS search_employees;
DELIMITER $$
CREATE PROCEDURE search_employees(IN p_dept_id INT, IN p_min_salary INT)
BEGIN
    SELECT first_name, last_name, dept_id, salary
    FROM employee_salary
    WHERE (p_dept_id IS NULL OR dept_id = p_dept_id)
    AND (p_min_salary IS NULL OR salary >= p_min_salary)
    ORDER BY salary DESC;
END $$
DELIMITER ;
CALL search_employees(1, 60000);
CALL search_employees(NULL, 70000);

-- OUT parameters: hand values back to the caller in @variables
DROP PROCEDURE IF EXISTS get_dept_stats;
DELIMITER $$
CREATE PROCEDURE get_dept_stats(
    IN p_dept_id INT,
    OUT p_total_employees INT,
    OUT p_average_salary DECIMAL(10, 2)
)
BEGIN
    SELECT COUNT(*), AVG(salary)
    INTO p_total_employees, p_average_salary
    FROM employee_salary
    WHERE dept_id = p_dept_id;
END $$
DELIMITER ;
CALL get_dept_stats(1, @total, @average);
SELECT @total AS total_employees, @average AS average_salary;

-- INOUT parameter: the procedure reads the variable and changes it
DROP PROCEDURE IF EXISTS add_percent;
DELIMITER $$
CREATE PROCEDURE add_percent(INOUT p_amount DECIMAL(10, 2), IN p_percent DECIMAL(5, 2))
BEGIN
    SET p_amount = p_amount * (1 + p_percent / 100);
END $$
DELIMITER ;
SET @amount = 50000;
CALL add_percent(@amount, 10);
CALL add_percent(@amount, 10);
SELECT @amount AS after_two_raises;

-- Local variables and IF: DECLARE must come first, directly after BEGIN
DROP PROCEDURE IF EXISTS compare_to_average;
DELIMITER $$
CREATE PROCEDURE compare_to_average(IN p_employee_id INT)
BEGIN
    DECLARE v_salary INT;
    DECLARE v_average DECIMAL(10, 2);
    DECLARE v_result VARCHAR(50);

    SELECT salary INTO v_salary FROM employee_salary WHERE employee_id = p_employee_id;
    SELECT AVG(salary) INTO v_average FROM employee_salary;

    IF v_salary IS NULL THEN
        SET v_result = 'Employee not found';
    ELSEIF v_salary > v_average THEN
        SET v_result = 'Above average';
    ELSE
        SET v_result = 'Average or below';
    END IF;

    SELECT p_employee_id AS employee_id, v_salary AS salary, v_average AS average_salary, v_result AS result;
END $$
DELIMITER ;
CALL compare_to_average(1);
CALL compare_to_average(4);
CALL compare_to_average(99);

-- WHILE loop: how a salary grows with a yearly raise
DROP PROCEDURE IF EXISTS project_salary;
DELIMITER $$
CREATE PROCEDURE project_salary(IN p_salary DECIMAL(10, 2), IN p_percent DECIMAL(5, 2), IN p_years INT)
BEGIN
    DECLARE v_year INT DEFAULT 1;

    DROP TEMPORARY TABLE IF EXISTS salary_projection;
    CREATE TEMPORARY TABLE salary_projection (year_number INT, salary DECIMAL(10, 2));

    WHILE v_year <= p_years DO
        SET p_salary = p_salary * (1 + p_percent / 100);
        INSERT INTO salary_projection VALUES (v_year, p_salary);
        SET v_year = v_year + 1;
    END WHILE;

    SELECT * FROM salary_projection;
    DROP TEMPORARY TABLE salary_projection;
END $$
DELIMITER ;
CALL project_salary(50000, 5, 5);

-- The next examples change data, so they work on a temporary copy called salary_sandbox
-- The real employee_salary table is not touched. Call this again whenever you want a fresh copy
DROP PROCEDURE IF EXISTS reset_sandbox;
DELIMITER $$
CREATE PROCEDURE reset_sandbox()
BEGIN
    DROP TEMPORARY TABLE IF EXISTS salary_sandbox;
    CREATE TEMPORARY TABLE salary_sandbox AS
    SELECT * FROM employee_salary;
END $$
DELIMITER ;

-- Validate the input: SIGNAL stops the procedure with your own error message
-- ROW_COUNT() tells how many rows the last statement changed
DROP PROCEDURE IF EXISTS give_raise;
DELIMITER $$
CREATE PROCEDURE give_raise(IN p_dept_id INT, IN p_percent DECIMAL(5, 2))
BEGIN
    IF p_percent IS NULL OR p_percent <= 0 OR p_percent > 50 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Raise must be above 0 and at most 50 percent';
    END IF;

    UPDATE salary_sandbox
    SET salary = salary * (1 + p_percent / 100)
    WHERE dept_id = p_dept_id;

    SELECT ROW_COUNT() AS employees_updated;
END $$
DELIMITER ;
CALL reset_sandbox();
CALL give_raise(3, 10);
SELECT first_name, dept_id, salary FROM salary_sandbox WHERE dept_id = 3;
-- This one fails on purpose, remove the dashes to see the error:
-- CALL give_raise(3, 80);

-- Transaction with an error handler: both updates happen, or neither does
-- On any error the handler undoes the changes, and RESIGNAL passes the error on to the caller
DROP PROCEDURE IF EXISTS move_salary;
DELIMITER $$
CREATE PROCEDURE move_salary(IN p_from_id INT, IN p_to_id INT, IN p_amount INT)
BEGIN
    DECLARE v_new_salary INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    UPDATE salary_sandbox SET salary = salary + p_amount WHERE employee_id = p_to_id;
    UPDATE salary_sandbox SET salary = salary - p_amount WHERE employee_id = p_from_id;

    SELECT salary INTO v_new_salary FROM salary_sandbox WHERE employee_id = p_from_id;
    IF v_new_salary < 20000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Salary can not go below 20000';
    END IF;

    COMMIT;
END $$
DELIMITER ;
CALL reset_sandbox();
CALL move_salary(8, 10, 5000);
SELECT employee_id, first_name, salary FROM salary_sandbox WHERE employee_id IN (8, 10);
-- This one fails on purpose. Run the SELECT above again afterwards: nothing has changed
-- CALL move_salary(8, 10, 80000);

-- Cursor: go through a result row by row
-- Only for learning here: GROUP_CONCAT does the same in one query, and is faster
DROP PROCEDURE IF EXISTS list_names;
DELIMITER $$
CREATE PROCEDURE list_names(IN p_dept_id INT)
BEGIN
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_name VARCHAR(50);
    DECLARE v_names VARCHAR(1000) DEFAULT '';
    DECLARE name_cursor CURSOR FOR
        SELECT first_name FROM employee_salary WHERE dept_id = p_dept_id ORDER BY first_name;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    OPEN name_cursor;
    read_loop: LOOP
        FETCH name_cursor INTO v_name;
        IF v_done THEN
            LEAVE read_loop;
        END IF;
        SET v_names = CONCAT(v_names, v_name, ' ');
    END LOOP;
    CLOSE name_cursor;

    SELECT TRIM(v_names) AS employees;
END $$
DELIMITER ;
CALL list_names(1);

-- See which procedures exist, and the code of one of them
SHOW PROCEDURE STATUS WHERE Db = DATABASE();
SHOW CREATE PROCEDURE get_employee;

-- Clean up: remove the dashes to delete a procedure
-- DROP PROCEDURE IF EXISTS list_names;
