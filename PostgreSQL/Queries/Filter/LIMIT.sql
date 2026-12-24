/* 
The LIMIT clause is used to control how many rows are returned in the query result.
Syntax: 
SELECT column1, column2
FROM table_name
LIMIT number_of_rows;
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

-- First 5 Rows
SELECT
    *
FROM
    employees
LIMIT
    5;

-- Paginated results (LIMIT + OFFSET)
/*
PAGE_SIZE: 10
PAGE_INDEX: 1
NOTE: For large datasets with pagination, LIMIT/OFFSET can get slower with big offsets. 
In such cases, keyset pagination (using WHERE conditions instead of large offsets) is more efficient.
 */
SELECT
    *
FROM
    employees
ORDER BY
    employee_id
LIMIT
    PAGE_SIZE
OFFSET
    (PAGE_INDEX - 1) * PAGE_SIZE;

/*
Keyset Pagination
Instead of OFFSET, filter using the last seen value from the previous page:
 */
-- First page
SELECT
    *
FROM
    employees
ORDER BY
    employee_id
LIMIT
    10;

-- Next page (pass the last seen employee_id from previous page)
SELECT
    *
FROM
    employees
WHERE
    employee_id > 10
ORDER BY
    employee_id
LIMIT
    10;