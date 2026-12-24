-- In PostgreSQL, UPDATE can use a FROM clause to join with other tables.
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS departments;

DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS projects;

-- Departments table
CREATE TABLE
    departments (dept_id SERIAL PRIMARY KEY, dept_name VARCHAR(50));

-- Employees table
CREATE TABLE
    employees (
        emp_id SERIAL PRIMARY KEY,
        emp_name VARCHAR(50),
        salary NUMERIC(10, 2),
        dept_id INT REFERENCES departments (dept_id)
    );

-- Projects table
CREATE TABLE
    projects (
        proj_id SERIAL PRIMARY KEY,
        proj_name VARCHAR(50),
        emp_id INT REFERENCES employees (emp_id)
    );

-- Adding Records
INSERT INTO
    departments (dept_name)
VALUES
    ('HR'),
    ('IT'),
    ('Finance');

INSERT INTO
    employees (emp_name, salary, dept_id)
VALUES
    ('Alice', 50000, 1), -- HR
    ('Bob', 60000, 2), -- IT
    ('Charlie', 55000, 2), -- IT
    ('David', 70000, 3), -- Finance
    ('Eva', 45000, 1);

-- HR
INSERT INTO
    projects (proj_name, emp_id)
VALUES
    ('Recruitment', 1),
    ('Payroll System', 2),
    ('Website Upgrade', 3),
    ('Audit', 4),
    ('Training', 5);

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------
/* Example 1: Increase salary of employees in the IT department by 10% */
UPDATE employees e
SET
    salary = salary * 1.10
FROM
    departments d
WHERE
    e.dept_id = d.dept_id
    AND d.dept_name = 'IT';

/* Example 2: Change all HR employees’ projects to “HR Training” */
UPDATE projects p
SET
    proj_name = 'HR Training'
FROM
    employees e
    JOIN departments d ON e.dept_id = d.dept_id
WHERE
    p.emp_id = e.emp_id
    AND d.dept_name = 'HR';