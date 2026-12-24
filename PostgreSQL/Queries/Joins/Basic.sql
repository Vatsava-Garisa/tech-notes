------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS departments;

DROP TABLE IF EXISTS employees;

-- Creating Tables
CREATE TABLE
    departments (dept_id SERIAL PRIMARY KEY, dept_name VARCHAR(50));

CREATE TABLE
    employees (
        emp_id SERIAL PRIMARY KEY,
        emp_name VARCHAR(50),
        dept_id INTEGER,
        salary INTEGER,
        FOREIGN KEY (dept_id) REFERENCES departments (dept_id)
    );

-- Adding Records
INSERT INTO
    departments (dept_name)
VALUES
    ('HR'),
    ('IT'),
    ('Finance'),
    ('Marketing');

INSERT INTO
    employees (emp_name, dept_id, salary)
VALUES
    ('Alice', 1, 50000),
    ('Bob', 2, 60000),
    ('Charlie', 3, 55000),
    ('David', 4, 70000),
    ('Eva', NULL, 45000);

------------------------------------INNER JOIN--------------------------------------------------------------------------------------------------------------------------
/* Returns rows that have matching values in both tables */
SELECT
    *
FROM
    employees e
    INNER JOIN departments d ON e.dept_id = d.dept_id;

-- With USING
SELECT
    *
FROM
    employees e
    LEFT JOIN departments d USING (dept_id);

------------------------------------LEFT JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
Returns all rows from the left table (employees), and matching rows from the right table
If no match → NULL
 */
SELECT
    *
FROM
    employees e
    LEFT JOIN departments d ON e.dept_id = d.dept_id;

------------------------------------RIGHT JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
Returns all rows from the right table (departments), and matching rows from the left table 
If no match → NULL
 */
SELECT
    *
FROM
    employees e
    RIGHT JOIN departments d ON e.dept_id = d.dept_id;

------------------------------------FULL JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
Returns all rows when there is a match in either left or right 
If no match → NULL
 */
SELECT
    *
FROM
    employees e
    FULL JOIN departments d ON e.dept_id = d.dept_id;

------------------------------------CROSS JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
Produces a Cartesian product (every row from employees × every row from departments)
⚠️ Be careful, this grows quickly.
 */
-- Result (5 employees × 4 departments = 20 rows)
SELECT
    *
FROM
    employees e
    CROSS JOIN departments d;

------------------------------------SELF JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
A table joins with itself (useful for hierarchical data like manager–employee)
 */
-- Adding manager_id column in employees
ALTER TABLE employees
ADD COLUMN manager_id INTEGER;

UPDATE employees
SET
    manager_id = CASE
        WHEN emp_name = 'Alice' THEN NULL
        WHEN emp_name = 'Bob' THEN 1
        WHEN emp_name = 'Charlie' THEN 2
        WHEN emp_name = 'David' THEN 1
        WHEN emp_name = 'Eva' THEN 3
    END;

-- Query
SELECT
    e.emp_name AS employee,
    m.emp_name AS manager
FROM
    employees e
    LEFT JOIN employees m ON e.emp_id = m.manager_id;

------------------------------------NATURAL JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
Joins automatically based on columns with the same name in both tables.
⚠️ Be careful: can cause unexpected joins
 */
SELECT
    emp_name,
    dept_name
FROM
    employees
    NATURAL JOIN departments;

-- This works because both have dept_id. Equivalent to:
SELECT
    emp_name,
    dept_name
FROM
    employees e
    INNER JOIN departments d ON e.dept_id = d.dept_id;

------------------------------------FULL OUTER JOIN--------------------------------------------------------------------------------------------------------------------------
/* 
All rows from the left table
All rows from the right table
Matches between them (if available)
If there’s no match, NULL is returned for the missing side

Think of it as combining LEFT JOIN and RIGHT JOIN results.
 */