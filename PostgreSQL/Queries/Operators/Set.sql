DROP TABLE IF EXISTS employees_one;

DROP TABLE IF EXISTS employees_two;

-- Create employees Table
CREATE TABLE
    employees_one (
        employee_id BIGSERIAL,
        name VARCHAR(50),
        salary NUMERIC(10, 2),
        department_id INTEGER
    );

-- Insert Employee Records
INSERT INTO
    employees_one (name, salary, department_id)
VALUES
    ('Sree', 100000, 1),
    ('Candy', 20000, 2),
    ('Mia', 500, 3),
    ('Raj', 5000, 4);

-- Create employees Table
CREATE TABLE
    employees_two (
        employee_id BIGSERIAL,
        name VARCHAR(50),
        salary NUMERIC(10, 2),
        department_id INTEGER
    );

-- Insert Employee Records
INSERT INTO
    employees_two (name, salary, department_id)
VALUES
    ('Mike', 0.0, 1),
    ('Brian', 1000, 2),
    ('Shawn', 5000, 3),
    ('Brie', 99999, 4);

-- *************************************************************************
-- UNION
-- Columns must Match
-- Results the unique data
SELECT
    salary
FROM
    employees_one
UNION
SELECT
    salary
FROM
    employees_two;

-- UNION ALL
-- Columns must Match
-- Results the entire data
SELECT
    salary
FROM
    employees_one
UNION ALL
SELECT
    salary
FROM
    employees_two;

-- INTERSECT
-- Common Records
SELECT
    salary
FROM
    employees_one
INTERSECT
SELECT
    salary
FROM
    employees_two;

-- EXCEPT
-- Exists in Left Table But Not Exist in Right Table
SELECT
    salary
FROM
    employees_one
EXCEPT
SELECT
    salary
FROM
    employees_two;