-- Create Table
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY,
        first_name VARCHAR(50) NOT NULL,
        middle_name VARCHAR(50),
        last_name VARCHAR(50) NOT NULL,
        experience NUMERIC(3, 1) NOT NULL,
        dob DATE,
        contact_number VARCHAR(15) UNIQUE NOT NULL
    );

-- Show Table Definition
SELECT
    column_name,
    data_type,
    character_maximum_length,
    is_nullable
FROM
    information_schema.columns
WHERE
    table_name = 'employees';

-- Return Records from Table
SELECT
    *
FROM
    employees;

SELECT
    first_name
FROM
    employees;

SELECT
    first_name AS 'Employee First Name'
FROM
    employees;

-- Alter Column Data-Type
ALTER TABLE IF EXISTS employees
ALTER COLUMN employee_id TYPE SERIAL;

-- Add New Column
ALTER TABLE IF EXISTS employees
ADD COLUMN salary BIGINT NOT NULL DEFAULT 0;

-- Rename Existing Column
ALTER TABLE IF EXISTS employees RENAME department TO department_id;

-- Removing Exisiting Column
ALTER TABLE IF EXISTS employees
DROP COLUMN IF EXISTS middle_name;

-- Rename Table
ALTER TABLE IF EXISTS employees
RENAME TO employee;

-- Truncate Table
TRUNCATE TABLE employees;

-- Drop Table
DROP TABLE IF EXISTS employees;

-- Insert Rows into Table
INSERT INTO
    employees (
        first_name,
        middle_name,
        last_name,
        experience,
        dob,
        contact_number
    )
VALUES
    (
        'Shankara Sree Vatsava',
        NULL,
        'Garisa',
        1.5,
        '21-04-2001',
        '9000000001'
    ),
    (
        'Katrina',
        NULL,
        'Kaif',
        2,
        '21-04-1999',
        '9000000002'
    ),
    (
        'Denzel',
        NULL,
        'Washington',
        3.5,
        '2000-04-21',
        '9000000003'
    ),
    (
        'Rosie',
        NULL,
        'Huntington',
        4.5,
        '21-12-1999',
        '9000000004'
    ) RETURNING *;

---------------------------------------------------------------------------------------------------------------------------------------
-- Copy exact duplicate of a table;
/*
-> INCLUDING ALL includes:
DEFAULTS (default values)
CONSTRAINTS (primary key, unique, check constraints)
INDEXES
STORAGE parameters
COMMENTS
IDENTITY (for serial/identity columns)
 */
CREATE TABLE
    dup_employees (LIKE employees INCLUDING ALL);

CREATE TABLE
    dup_employees (
        LIKE employees INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES INCLUDING STORAGE INCLUDING COMMENTS INCLUDING IDENTITY
    );

-- Create table structure and Data.
CREATE TABLE
    dup_employees (LIKE employees INCLUDING ALL);

INSERT INTO
    dup_employees
SELECT
    *
FROM
    employees;

/*
⚠️ Important Notes
Foreign keys: PostgreSQL will copy the column definition, but not the actual FK references when using LIKE ... INCLUDING CONSTRAINTS.
If emp had a foreign key, you’ll need to manually recreate it for emp_history if you want the same relationships.
Triggers, rules, grants: These are not copied even with INCLUDING ALL. You must recreate them manually.
 */