-- A CTE (Common Table Expression) is a temporary result set that you define within the execution of a query.
-- It is similar to creating a derived table or a subquery, but with a cleaner syntax and better readability.
-- We can create a CTE using the WITH keyword.
-- It only exits during the exection of the query.
-- We can define multiple CTEs seperated by commas.
/* Syntax */
WITH cte_name AS (
    SELECT ...
)
SELECT * FROM cte_name;
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

-- Create Table
CREATE TABLE
    departments (
        dept_id SERIAL PRIMARY KEY,
        dept_name VARCHAR(50)
    );

CREATE TABLE 
    employees (
        emp_id SERIAL PRIMARY KEY,
        emp_name VARCHAR(50),
        dept_id INTEGER,
        salary INTEGER,
        FOREIGN KEY (dept_id) REFERENCES departments (dept_id)
    );

CREATE TABLE
    employees_hierarchy (
        emp_id INTEGER,
        emp_name VARCHAR(50),
        manager_id INTEGER
    );

-- Adding Records
INSERT INTO
    departments (dept_name)
VALUES
    ('HR'),
    ('IT'),
    ('Finance');

INSERT INTO 
    employees (emp_id, emp_name, )
    VALUES 
        ('Alice', 1, 60000),
        ('Bob', 1, 50000),
        ('Charlie', 2, 70000),
        ('David', 3, 45000),
        ('Eva', 2, 80000);

INSERT INTO
    employees_hierarchy (emp_id, emp_name, manager_id)
    VALUES 
        (1, 'Alice', NULL),
        (2, 'Bob', 1),
        (3, 'Charlie', 2),
        (4, 'David', 2),
        (5, 'Eva', 3);

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------
WITH
    dept_avg AS (
        SELECT dept_id, AVG(salary) AS avg_salary
        FROM employees
        GROUP BY dept_id
    )
SELECT e.name, e.salary, d.dept_name
FROM
    employees e
    JOIN dept_avg da ON e.dept_id = da.dept_id
    JOIN departments d ON e.dept_id = d.dept_id
WHERE
    e.salary > da.avg_salary;

/* Example 1: Find the employees earning more than 50000 and then list them with their department names. */
WITH high_salary_employees AS (
    SELECT *
    FROM employees
    WHERE salary > 50000
)
SELECT hse.emp_name, hse.salary, d.dept_name
FROM high_salary_employees hse
LEFT JOIN departments d ON hse.dept_id = d.dept_id;

/* Example 2: Find average salary per department and then employees above that average. */
-- Multiple CTEs
WITH dept_avg AS (
    SELECT dept_id, AVG(salary) AS avg_salary
    FROM employees
    GROUP BY dept_id
),
above_avg AS (
    SELECT e.emp_name, e.salary, e.dept_id
    FROM employees e
    JOIN dept_avg da ON e.dept_id = da.dept_id
    WHERE e.salary > da.avg_salary
)
SELECT a.emp_name, a.salary, d.dept_name
FROM above_avg a
JOIN departments d ON a.dept_id = d.dept_id;

/* Example 3: Find all subordinates under a manager (Alice). */
-- Recursive CTE
WITH RECURSIVE subordinates AS (
    -- Base case: Alice (emp_id = 1)
    SELECT emp_id, emp_name, manager_id
    FROM employees_hierarchy
    WHERE emp_id = 1

    UNION ALL

    -- Recursive step: find employees who report to current employees
    SELECT e.emp_id, e.emp_name, e.manager_id
    FROM employees_hierarchy e
    INNER JOIN subordinates s ON e.manager_id = s.emp_id
)
SELECT * FROM subordinates;

