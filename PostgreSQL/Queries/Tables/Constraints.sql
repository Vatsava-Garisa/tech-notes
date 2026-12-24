DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

-- Create Tables
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY, -- Unique & Not Null
        name VARCHAR(50) NOT NULL, -- Cannot be empty
        age SMALLINT CHECK (age >= 18), -- Must be at least 18
        email VARCHAR(100) UNIQUE, -- No duplicate emails
        joined_on DATE DEFAULT CURRENT_DATE, -- Defaults to today
        department_id INT REFERENCES departments (department_id) ON DELETE SET NULL ON UPDATE CASCADE
    );

CREATE TABLE
    departments (
        department_id SERIAL PRIMARY KEY, -- Unique & Not Null
        name VARCHAR(50) NOT NULL -- Cannot be empty
    );

-- Add Departments
INSERT INTO
    departments (name)
VALUES
    ('HR'),
    ('Engineering');

-- Add Employees
INSERT INTO
    employees (name, age, email, department_id)
VALUES
    ('Alice', 25, 'alice@example.com', 1),
    ('Bob', 30, 'bob@example.com', 2);

-- NOT NULL violation
-- ERROR:  null value in column "name" violates not-null constraint
INSERT INTO
    employees (age, email, department_id)
VALUES
    (28, 'no_name@example.com', 1);

-- CHECK violation
-- ERROR:  new row for relation "employees" violates check constraint "employees_age_check"
INSERT INTO
    employees (name, age, email, department_id)
VALUES
    ('Charlie', 17, 'charlie@example.com', 1);

-- UNIQUE violation
-- ERROR:  duplicate key value violates unique constraint "employees_email_key"
INSERT INTO
    employees (name, age, email, department_id)
VALUES
    ('David', 29, 'alice@example.com', 2);

-- FOREIGN KEY violation
-- ERROR:  insert or update on table "employees" violates foreign key constraint
INSERT INTO
    employees (name, age, email, department_id)
VALUES
    ('Eve', 26, 'eve@example.com', 99);

-------------------------------------------------------------------------------------------------------------------
/* 
1. ON DELETE RESTRICT
Meaning: If the parent row has children, you cannot delete it.
The delete is blocked to prevent “orphan” child rows.
 */
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

CREATE TABLE
    departments (
        department_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL
    );

CREATE TABLE
    employees (
        employee_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL,
        department_id INT REFERENCES departments (department_id) ON DELETE RESTRICT
    );

INSERT INTO
    departments (name)
VALUES
    ('HR');

INSERT INTO
    employees (name, department_id)
VALUES
    ('Alice', 1);

-- ERROR: update or delete on table "departments" violates foreign key constraint
DELETE FROM departments
WHERE
    department_id = 1;

-------------------------------------------------------------------------------------------------------------------
/* 
2. ON DELETE SET NULL
Meaning: If the parent row is deleted, the child’s foreign key becomes NULL instead of blocking or deleting the child.
 */
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

CREATE TABLE
    departments (
        department_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL
    );

CREATE TABLE
    employees (
        employee_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL,
        department_id INT REFERENCES departments (department_id) ON DELETE RESTRICT
    );

INSERT INTO
    departments (name)
VALUES
    ('Engineering');

INSERT INTO
    employees (name, department_id)
VALUES
    ('Bob', 1);

-- Bob still exists, but his department_id is now NULL
DELETE FROM departments
WHERE
    department_id = 1;

-------------------------------------------------------------------------------------------------------------------
/* 
3. ON UPDATE CASCADE
Meaning: If the parent key changes, the child’s foreign key is automatically updated.
 */
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

CREATE TABLE
    departments (
        department_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL
    );

CREATE TABLE
    employees (
        employee_id SERIAL PRIMARY KEY,
        name VARCHAR(50) NOT NULL,
        department_id INT REFERENCES departments (department_id) ON DELETE RESTRICT
    );

INSERT INTO
    departments (name)
VALUES
    ('Finance');

-- id = 1
INSERT INTO
    employees (name, department_id)
VALUES
    ('Carol', 1);

-- Carol’s department_id is now also 5
UPDATE departments
SET
    department_id = 5
WHERE
    department_id = 1;

-------------------------------------------------------------------------------------------------------------------
-- Constraints Introduces in the middle
DROP TABLE IF EXISTS employees;

DROP TABLE IF EXISTS departments;

-- Create Tables
CREATE TABLE
    departments (
        department_id SERIAL PRIMARY KEY,
        name VARCHAR(50)
    );

CREATE TABLE
    employees (
        employee_id BIGINT,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE,
        department_id INT
    );

INSERT INTO
    departments (name)
VALUES
    ('HR'),
    ('Engineering');

-- Insert Some Data
INSERT INTO
    employees
VALUES
    (
        1,
        'Alice',
        25,
        'alice@example.com',
        '2025-01-01',
        1
    ),
    (1, 'Bob', 17, 'bob@example.com', NULL, 1), -- duplicate id & age < 18
    (2, NULL, 30, 'bob@example.com', NULL, 1), -- name is NULL & duplicate email
    (3, 'Charlie', 20, 'charlie@example.com', NULL, 99);

-- invalid department_id
/* Adding PRIMARY KEY */
ALTER TABLE employees ADD CONSTRAINT employees_pk PRIMARY KEY (employee_id);

-- This will fail immediately because employee_id = 1 appears twice.
-- FIX:
DELETE FROM employees
WHERE
    name = 'Bob';

/* Adding MOT NULL */
ALTER TABLE employees
ALTER COLUMN name
SET
    NOT NULL;

-- Will fail if NULL exists in name column (e.g., Charlie).
-- FIX:
UPDATE employees
SET
    name = 'Unknown'
WHERE
    name IS NULL;

/* Adding CHECK */
ALTER TABLE employees ADD CONSTRAINT employees_age_check CHECK (age >= 18);

-- Will fail if any employee is under 18.
-- FIX:
UPDATE employees
SET
    age = 18
WHERE
    age < 18;

/* Adding UNIQUE */
ALTER TABLE employees ADD CONSTRAINT employees_email_unique UNIQUE (email);

-- Will fail if there are duplicate emails.
-- FIX:
UPDATE employees
SET
    email = CONCAT ('user', employee_id, '@example.com')
WHERE
    email IN (
        SELECT
            email
        FROM
            employees
        GROUP BY
            email
        HAVING
            COUNT(*) > 1
    );

/* Adding DEFAULT */
ALTER TABLE employees
ALTER COLUMN joined_on
SET DEFAULT CURRENT_DATE;

/* Adding FOREIGN KEY */
ALTER TABLE employees ADD CONSTRAINT employees_department_fk FOREIGN KEY (department_id) REFERENCES departments (department_id) ON DELETE SET NULL ON UPDATE CASCADE;

-- Will fail if any department_id in employees doesn’t exist in departments (e.g., Charlie’s 99).
-- FIX:
UPDATE employees
SET
    department_id = NULL
WHERE
    department_id NOT IN (
        SELECT
            department_id
        FROM
            departments
    );