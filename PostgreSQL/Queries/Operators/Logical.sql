DROP TABLE IF EXISTS departments;

DROP TABLE IF EXISTS employees;

-- Create departments Table
CREATE TABLE
    departments (
        department_id BIGSERIAL,
        name VARCHAR(50),
        location VARCHAR(100)
    );

-- Insert Department Records
INSERT INTO
    departments (name, location)
VALUES
    ('Development', 'Gachibowli'),
    ('Delivery', 'Hi-Tech City'),
    ('QA', 'Madhapur'),
    ('HR', 'KPHB');

-- Create employees Table
CREATE TABLE
    employees (
        employee_id BIGSERIAL,
        name VARCHAR(50),
        salary NUMERIC(10, 2),
        department_id INTEGER
    );

-- Insert Employee Records
INSERT INTO
    employees (name, salary, department_id)
VALUES
    ('Sree', 100000, 1),
    ('Candy', 20000, 2),
    ('Mia', 500, 3),
    ('Raj', 5000, 4),
    ('Mike', 0.0, 1),
    ('Brian', 1000, 2),
    ('Shawn', 5000, 3),
    ('Brie', 99999, 4);

-- *************************************************************************
-- AND
-- Must satisfy both Conditions
SELECT
    *
FROM
    employees
WHERE
    department_id = 1
    AND salary = 0;

-- OR
-- Must satisfy any of Conditions
SELECT
    *
FROM
    employees
WHERE
    department_id = 1
    OR salary = 0;

-- NOT
SELECT
    *
FROM
    employees
WHERE
    NOT salary = 0;

-- IS
SELECT
    *
FROM
    employees
WHERE
    salary IS NULL;

-- IS NOT
SELECT
    *
FROM
    employees
WHERE
    salary IS NOT NULL;

-- IN
-- SELECT * FROM employees WHERE salary = 1000 OR salary = 5000 OR salary = 500
SELECT
    *
FROM
    employees
WHERE
    salary IN (1000, 5000, 500);

-- BETWEEN
-- SELECT * FROM employees WHERE salary >= 1000 AND salary <= 5000
SELECT
    *
FROM
    employees
WHERE
    salary BETWEEN 1000 AND 5000;

-- LIKE
-- Case-Sensitive
SELECT
    *
FROM
    employees
WHERE
    name LIKE 'S%';

-- Length Must Match
SELECT
    *
FROM
    employees
WHERE
    name LIKE 'S___';

-- ILIKE
-- Not Case-Sensitive
SELECT
    *
FROM
    employees
WHERE
    name LIKE 'S%';

-- EXISTS
-- Mainly used in Sub-queries
SELECT
    *
FROM
    employees
WHERE
    EXISTS (
        SELECT
            *
        FROM
            departments
    );

-- NOT EXISTS
-- Mainly used in Sub-queries
SELECT
    *
FROM
    employees
WHERE
    NOT EXISTS (
        SELECT
            *
        FROM
            departments
    );