
-- A table that exists only within a database session or transaction.
/* Syntax */
CREATE TEMPORARY TABLE temp_table_name (
    column1 datatype,
    column1 datatype,
    ...
);
/* Properties */
-- Each session has its own version of temp table.
-- Two users can create a temp_table with the same name without conflict.
-- Auto Deletion: PostgreSQL automatically deletes it at the end of session/transaction.
-- Same Commands: INSERT, UPDATE, DELETE, JOIN, INDEXES etc.
-- Data is Private: Other sessions can't see your temp table.
-- Faster: PostgreSQL often keeps temp table in memory (May spill to disk for large data).
-- Drop explicitly if not needed until session end -- DROP TABLE temp_table;

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------
-- Creating a TEMPORARY TABLE
CREATE TEMPORARY TABLE temp_employees (
    emp_id SERIAL,
    emp_name TEXT,
    dept_id INTEGER
);

-- Inserting Values
INSERT INTO 
    temp_employees (emp_name, dept_id)
    VALUES
    ('Alice', 101),
    ('Bob', 102);

-- Query
SELECT * FROM temp_employees;

------------------------------------Different Lifetimes--------------------------------------------------------------------------------------------------------------------------
-- When creating, we can control their lifetime using ON COMMIT

/* ON COMMIT PRESERVE ROWS */
-- Keeps data until session ends.
-- Default
CREATE TEMP TABLE temp_sales (
    id SERIAL,
    amount NUMERIC
) ON COMMIT PRESERVE ROWS;

/* ON COMMIT DELETE ROWS */
-- Keeps the table structure but deletes rows after each transaction
CREATE TEMP TABLE temp_sales (
    id SERIAL,
    amount NUMERIC
) ON COMMIT DELETE ROWS;

/* ON COMMIT DROP */
-- Drops the table entirely after each transaction commit
CREATE TEMP TABLE temp_sales (
    id SERIAL,
    amount NUMERIC
) ON COMMIT DROP;

------------------------------------Advanced--------------------------------------------------------------------------------------------------------------------------
/* INDEXES on Temp Tables */
CREATE INDEX idx_temp_emp_dept
ON temp_employees (dept_id);

/* CONSTRAINTS */
CREATE TEMP TABLE temp_orders (
    order_id SERIAL PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    amount NUMERIC CHECK (amount > 0)
);

/* Inhereting Structure */
CREATE TEMP TABLE temp_employees (LIKE employees INCLUDING ALL);

/* Copying Data */
CREATE TEMP TABLE temp_employees AS
SELECT * FROM employees WHERE dept_id = 101;

------------------------------------Limitations--------------------------------------------------------------------------------------------------------------------------
-- No FOREIGN KEY constraints referencing permanent tables.
-- Not replicated in streaming application (used only locally).
-- Can bloat if not managed (since they may spill to disk for large data).
