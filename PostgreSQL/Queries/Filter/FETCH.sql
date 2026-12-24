/*
The FETCH clause is basically an SQL-standard alternative to LIMIT (with slightly different wording)
Syntax: FETCH { FIRST | NEXT } [ count ] { ROW | ROWS } ONLY;
FIRST and NEXT mean the same in PostgreSQL.
count is how many rows to return (defaults to 1 if omitted).
ROW vs ROWS — both work, it’s just grammar.
 */
-- Create Tables
CREATE TABLE
    employees (
        employee_id BIGSERIAL,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE -- Defaults to today
    );

-- Adding Records
INSERT INTO
    employees (name, age, email)
VALUES
    ('Alexa', 12, 'alexa@gmail.com'),
    ('Brian', 22, 'brian@gmail.com'),
    ('Cherry', 32, 'cherry@gmail.com'),
    ('Dan', 42, 'dan@gmail.com');

-- Same as LIMIT 5
SELECT
    *
FROM
    employees
ORDER BY
    employee_id
FETCH FIRST
    5 ROWS ONLY;

-- Same as LIMIT 5 OFFSET 10
SELECT
    *
FROM
    employees
ORDER BY
    employee_id
OFFSET
    10
FETCH NEXT
    5 ROWS ONLY;