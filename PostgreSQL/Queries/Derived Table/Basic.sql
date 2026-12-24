-- 👉 Derived Table = Subquery inside FROM clause.
-- It acts like a temporary table created on-the-fly.
-- The result of the subquery can then be treated as a table to perform joins, filtering or aggregations.
-- It exists only for the duration of the query.
-- The subquery must have an alias (AS alias_name) since PostgreSQL requires every derived table to be named.
/* 
SELECT columns
FROM (
SELECT ...
FROM ...
WHERE ...
) AS alias_name
 */
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

-- Employees Table
CREATE TABLE
    employees (
        emp_id SERIAL PRIMARY KEY,
        name VARCHAR(50),
        dept_id INT,
        salary INT
    );

-- Departments Table
CREATE TABLE
    departments (dept_id SERIAL PRIMARY KEY, dept_name VARCHAR(50));

-- Adding Records
INSERT INTO
    departments (dept_name)
VALUES
    ('HR'),
    ('IT'),
    ('Finance');

INSERT INTO
    employees (name, dept_id, salary)
VALUES
    ('Alice', 1, 50000),
    ('Bob', 2, 70000),
    ('Charlie', 2, 80000),
    ('David', 3, 60000),
    ('Eva', 3, 90000);

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------
/* Example 1: Find employees whose salary is above the department average salary. */
SELECT
    *
FROM
    (
        SELECT
            emp_id,
            name,
            salary,
            AVG(salary) OVER (
                PARTITION BY
                    dept_id
            ) AS average_salary
        FROM
            employees
    ) AS e
WHERE
    e.salary > e.average_salary;

/* Example 2: Get only employees with salary > 60,000 but still join with departments. */
SELECT
    e.name,
    e.salary,
    d.dept_name
FROM
    (
        SELECT
            *
        FROM
            employees
        WHERE
            salary > 60000
    ) AS e
    INNER JOIN departments d ON e.dept_id = d.dept_id;