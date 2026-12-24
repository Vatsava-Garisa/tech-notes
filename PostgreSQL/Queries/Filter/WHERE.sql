/* 
The WHERE clause is used to filter rows returned by a query so that only those matching a specific condition are included in the result set.
Syntax: 
    SELECT column1, column2
    FROM table_name
    WHERE condition;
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

-- Example-1
SELECT
    *
FROM
    employees
WHERE
    age > 20;

-- Example-2
SELECT
    *
FROM
    employees
WHERE
    age > 20
    AND name ILIKE '%a%';

-- Example-3
SELECT
    *
FROM
    employees
WHERE
    age IN (12, 22, 32);

-- Example-4
SELECT
    *
FROM
    employees
WHERE
    email IS NULL;

-- Example-5
SELECT 
    *
FROM 
    employees
WHERE 
    email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$';
