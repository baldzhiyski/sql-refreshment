-- SQLBook: Code
-- Active: 1797605648711@@127.0.0.1@3306@Parks_and_Recreation
-- TRANSACTIONS
-- A transaction is a group of statements that succeed or fail TOGETHER.
-- Classic example: moving money. Taking 100 from Leslie and giving it to Ron must both happen, or neither.
--
-- ACID: what a transaction guarantees (a very common interview question)
--   Atomicity   - all or nothing: if one statement fails, you can undo the whole group
--   Consistency - the data goes from one valid state to another (constraints like CHECK always hold)
--   Isolation   - transactions running at the same time don't see each other's half-finished work
--   Durability  - once COMMIT returns, the change survives a crash or restart
--
-- Only InnoDB tables (MySQL's default engine) support transactions.
-- Run each START TRANSACTION ... COMMIT/ROLLBACK block together, in ONE session:
-- a transaction belongs to the connection that started it.

USE Parks_and_Recreation;

-- Sandbox table, so the real employee tables are never touched
DROP TABLE IF EXISTS accounts;

CREATE TABLE accounts (
    account_id INT PRIMARY KEY,
    owner VARCHAR(50) NOT NULL,
    balance DECIMAL(10, 2) NOT NULL,
    CONSTRAINT chk_balance_not_negative CHECK (balance >= 0)
);

INSERT INTO accounts (account_id, owner, balance)
VALUES (1, 'Leslie', 1000.00),
       (2, 'Ron', 500.00),
       (3, 'Tom', 50.00);

SELECT * FROM accounts;


-- 1. AUTOCOMMIT: what happens WITHOUT a transaction
-- By default autocommit = 1: every single statement is its own transaction and is saved immediately.
-- There's no undo for a normal UPDATE.
SELECT @@autocommit;


-- 2. COMMIT: keep the changes
-- START TRANSACTION switches autocommit off until the next COMMIT or ROLLBACK.
START TRANSACTION;

UPDATE accounts SET balance = balance - 100 WHERE owner = 'Leslie';
UPDATE accounts SET balance = balance + 100 WHERE owner = 'Ron';

-- Inside the transaction you already see your own changes (Leslie 900, Ron 600).
-- Other sessions still see the old values until you COMMIT.
SELECT * FROM accounts;

COMMIT;


-- 3. ROLLBACK: undo everything since START TRANSACTION
START TRANSACTION;

-- Oops: forgot the WHERE, everyone's balance is now 0
UPDATE accounts SET balance = 0;

SELECT * FROM accounts;

ROLLBACK;

-- Back to Leslie 900, Ron 600, Tom 50
SELECT * FROM accounts;


-- 4. SAVEPOINT: undo only PART of a transaction
START TRANSACTION;

UPDATE accounts SET balance = balance + 10 WHERE owner = 'Tom';      -- keep this

SAVEPOINT after_tom_bonus;

UPDATE accounts SET balance = balance + 1000 WHERE owner = 'Tom';    -- mistake

-- Go back to the savepoint: the +1000 is undone, the +10 stays (Tom 60)
ROLLBACK TO SAVEPOINT after_tom_bonus;

COMMIT;

SELECT * FROM accounts;


-- 5. AN ERROR DOES NOT ROLL BACK THE TRANSACTION BY ITSELF
-- Big gotcha: when a statement fails, MySQL undoes only THAT statement.
-- Everything before it is still pending, and the transaction stays open. You must ROLLBACK yourself.
START TRANSACTION;

UPDATE accounts SET balance = balance + 500 WHERE owner = 'Ron';     -- works

-- Fails: Tom only has 60, so the CHECK constraint (balance >= 0) stops it.
-- Error 3819: Check constraint 'chk_balance_not_negative' is violated.
UPDATE accounts SET balance = balance - 500 WHERE owner = 'Tom';

-- Ron's +500 is still waiting: COMMIT now would give Ron money that Tom never paid.
-- The transfer failed halfway, so undo all of it:
ROLLBACK;

SELECT * FROM accounts;

-- In a script or app you don't type ROLLBACK by hand: you catch the error and roll back.
-- In a stored procedure that's an error handler (see transfer_salary in stored_procedures.sql):
DROP PROCEDURE IF EXISTS transfer_money;

DELIMITER $$
CREATE PROCEDURE transfer_money(IN p_from INT, IN p_to INT, IN p_amount DECIMAL(10, 2))
BEGIN
    -- If ANY statement below fails: undo everything, then pass the error on to the caller
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    UPDATE accounts SET balance = balance + p_amount WHERE account_id = p_to;
    UPDATE accounts SET balance = balance - p_amount WHERE account_id = p_from;
    COMMIT;
END $$
DELIMITER ;

-- Works: Leslie 900 -> 800, Tom 60 -> 160
CALL transfer_money(1, 3, 100);

-- Fails with the CHECK error, and Leslie does NOT get the 5000: the handler rolled the whole thing back
CALL transfer_money(3, 1, 5000);

SELECT * FROM accounts;


-- 6. IMPLICIT COMMIT: some statements can't be rolled back
-- DDL statements (CREATE, ALTER, DROP, TRUNCATE, RENAME) COMMIT whatever is pending first.
START TRANSACTION;

UPDATE accounts SET balance = 0 WHERE owner = 'Ron';

-- This CREATE TABLE silently commits the UPDATE above
CREATE TABLE IF NOT EXISTS ddl_demo (id INT);

-- Too late: there's nothing left to roll back. Ron's balance stays 0.
ROLLBACK;

SELECT * FROM accounts;

DROP TABLE IF EXISTS ddl_demo;

-- Put Ron's money back
UPDATE accounts SET balance = 600 WHERE owner = 'Ron';


-- ===========================================================================
-- THE PARTS BELOW NEED TWO SESSIONS AT THE SAME TIME
-- Session A = this editor. Session B = a terminal:
--   docker exec -it local-mysql mysql -uroot -p Parks_and_Recreation
-- Run the steps in the numbered order, switching between the two.
-- ===========================================================================


-- 7. LOCKS: two people changing the same row
-- An UPDATE locks the rows it changes until COMMIT/ROLLBACK. Anyone else who wants to change them waits.
-- These demos find rows by account_id (the PRIMARY KEY), so only that one row is locked.
-- Watch out: with WHERE owner = 'Leslie' (no index on owner) InnoDB has to scan the whole table,
-- and it locks EVERY row it scans. Then B waits even when it updates a different person!
-- Indexes matter for locking, not only for speed (see indexes.sql).
--
-- A1: START TRANSACTION;
-- A2: UPDATE accounts SET balance = balance - 100 WHERE account_id = 1;
-- B3: UPDATE accounts SET balance = balance + 1 WHERE account_id = 1;
--     -> B hangs: it's waiting for A's lock (gives up after innodb_lock_wait_timeout = 50 seconds)
-- A4: COMMIT;
--     -> B continues immediately
--
-- SELECT ... FOR UPDATE: read a row AND lock it, so nobody changes it between your read and your write.
-- Use it for "check the balance, then subtract": without the lock, two sessions could both read 800
-- and both subtract, and the second would overwrite the first (a "lost update").
--
-- A1: START TRANSACTION;
-- A2: SELECT balance FROM accounts WHERE account_id = 1 FOR UPDATE;
-- B3: SELECT balance FROM accounts WHERE account_id = 1 FOR UPDATE;   -> B waits
-- A4: UPDATE accounts SET balance = balance - 100 WHERE account_id = 1;
-- A5: COMMIT;                                                            -> B now reads the NEW balance
-- B6: COMMIT;
--
-- A plain SELECT (without FOR UPDATE) never waits: it reads the last committed version instead
-- (except at the SERIALIZABLE isolation level, see below).


-- 8. ISOLATION LEVELS: how much one transaction sees of another's work
-- Check the current level (MySQL's default is REPEATABLE-READ):
SELECT @@transaction_isolation;

-- The problems isolation protects against:
--   Dirty read          - you see changes another transaction hasn't committed yet (and may roll back)
--   Non-repeatable read - you read the same row twice in one transaction and get different values
--   Phantom read        - you run the same query twice and get extra rows someone else inserted
--
--   Level              Dirty read   Non-repeatable read   Phantom read
--   READ UNCOMMITTED   possible     possible              possible
--   READ COMMITTED     no           possible              possible
--   REPEATABLE READ    no           no                    no in MySQL (InnoDB blocks it; the SQL standard allows it)
--   SERIALIZABLE       no           no                    no
--
-- Higher level = safer, but more waiting and locking. READ COMMITTED is the default in PostgreSQL,
-- SQL Server and Oracle; REPEATABLE READ is the default in MySQL.
--
-- Demo: dirty read
-- B1: SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
-- A2: START TRANSACTION;
-- A3: UPDATE accounts SET balance = 99999 WHERE account_id = 3;
-- B4: SELECT balance FROM accounts WHERE account_id = 3;   -> 99999, though A never committed!
-- A5: ROLLBACK;
-- B6: SELECT balance FROM accounts WHERE account_id = 3;   -> back to 160: B read data that never existed
--
-- Demo: non-repeatable read vs REPEATABLE READ
-- B1: SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- B2: START TRANSACTION;
-- B3: SELECT balance FROM accounts WHERE account_id = 3;   -> 160
-- A4: UPDATE accounts SET balance = 200 WHERE account_id = 3;   (autocommit: saved at once)
-- B5: SELECT balance FROM accounts WHERE account_id = 3;   -> 200: same query, different answer
-- B6: COMMIT;
-- Repeat with B1: SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
-- and B5 keeps showing the value from B3: B works on a snapshot taken at its first read.
--
-- Back to the default: SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;


-- 9. DEADLOCK: two transactions waiting for each other
-- A1: START TRANSACTION;
-- B2: START TRANSACTION;
-- A3: UPDATE accounts SET balance = balance - 1 WHERE account_id = 1;   (A locks Leslie's row)
-- B4: UPDATE accounts SET balance = balance - 1 WHERE account_id = 2;      (B locks Ron's row)
-- A5: UPDATE accounts SET balance = balance + 1 WHERE account_id = 2;      (A waits for B)
-- B6: UPDATE accounts SET balance = balance + 1 WHERE account_id = 1;   (B waits for A: deadlock!)
--     -> MySQL notices at once, cancels one transaction with
--        ERROR 1213: Deadlock found when trying to get lock; try restarting transaction
--        and lets the other one continue.
-- A7: COMMIT;   (or B7, whichever survived)
--
-- How to avoid deadlocks: keep transactions short, and always lock rows in the same order
-- (e.g. lowest account_id first). An app should catch error 1213 and simply retry the transaction.
-- See the last deadlock MySQL found: SHOW ENGINE INNODB STATUS;  (section LATEST DETECTED DEADLOCK)


-- CLEAN UP (optional): the sandbox table and procedure
-- DROP PROCEDURE IF EXISTS transfer_money;
-- DROP TABLE IF EXISTS accounts;
