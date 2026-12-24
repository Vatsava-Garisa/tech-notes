/* Description */
-- A materialized view is like a snapshot of the query result, stored as a physical table.
-- Data is saved when you create it.
-- Much faster to query (data is precomputed).
-- But it can become stale when underlying tables change.

/* Syntax */
CREATE MATERIALIZED VIEW view_name
SELECT ...
WHERE ...
...

/* Refresh */ 
REFRESH MATERIALIZED VIEW my_mv;
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS departments;

DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE
    departments (
        dept_id INTEGER PRIMARY KEY,
        dept_name VARCHAR(50)
    );

CREATE TABLE
    employees (
        emp_id INTEGER PRIMARY KEY,
        name VARCHAR(50),
        dept_id INTEGER,
        salary INTEGER,
        FOREIGN KEY (dept_id) REFERENCES departments (dept_id)
    );

-- Add Records
INSERT INTO
    departments (dept_id, dept_name)
VALUES
    (101, 'HR'),
    (102, 'IT'),
    (103, 'Finance');

INSERT INTO
    employees (emp_id, name, dept_id, salary)
VALUES
    (1, 'Alice', 101, 50000),
    (2, 'Bob', 102, 60000),
    (3, 'Charlie', 101, 55000),
    (4, 'David', 103, 70000);

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------

/* Example 1: Create an employee details VIEW */
CREATE MATERIALIZED VIEW employee_details_mv AS
SELECT e.emp_id, e.name, d.dept_name, e.salary
FROM employees e
INNER JOIN departments d ON e.dept_id = d.dept_id;

-- Querying the view
SELECT * FROM employee_details_mv;

-- Adding New Records
INSERT INTO employees VALUES (5, 'Eve', 102, 65000);
-- employee_details (normal view) will show Eve.
-- Refresh
REFRESH MATERIALIZED VIEW employee_details_mv;
