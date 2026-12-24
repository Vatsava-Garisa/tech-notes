/* Description */
-- It is like a Virtual Table.
-- It does not the data itself byt stores a SQL query that runs whenever you access the view.
-- When you run a VIEW, PostgreSQL runs the underlying SQL query and returns the result as if it were a table.
/* Advantages */
-- Simplify complex queries (hide joins, filters, aggregations).
-- Improve security (expose only selected columns instead of the whole table).
-- Provide consistent data format for reporting.
-- Reduce query repetition (don’t rewrite long SQL every time).
/* Syntax */
CREATE VIEW view_name
SELECT ...
WHERE ...
...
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
CREATE VIEW employee_details AS
SELECT e.emp_id, e.name, d.dept_name, e.salary
FROM employees e
JOIN departments d ON e.dept_id = d.dept_id;

-- Querying the view
SELECT * FROM employee_details;

-- Using Filters on the view
SELECT name, salary
FROM employee_details
WHERE dept_name = 'HR';

/* Example 2: Aggregated VIEW */
CREATE VIEW avg_salary_by_department AS
SELECT d.dept_name, AVG(e.salary) AS avg_salary
FROM employees e
INNER JOIN departments d ON e.dept_id = d.dept_id
GROUP BY d.dept_name;

-- Querying the view
SELECT * FROM avg_salary_by_department;

