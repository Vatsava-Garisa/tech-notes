DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE,
        salary INTEGER, -- annual salary in full rupees / integer for simplicity
        department VARCHAR(30),
        is_full_time BOOLEAN
    );

-- Add Records
INSERT INTO
    employees (
        name,
        age,
        email,
        joined_on,
        salary,
        department,
        is_full_time
    )
VALUES
    (
        'Alice',
        30,
        'alice@example.com',
        '2020-05-10',
        50000,
        'HR',
        true
    ),
    (
        'Bob',
        45,
        'bob@example.com',
        '2018-03-01',
        80000,
        'Engineering',
        true
    ),
    (
        'Carol',
        29,
        'carol@example.com',
        '2021-07-15',
        70000,
        'Engineering',
        true
    ),
    (
        'Dan',
        50,
        'dan@example.com',
        '2010-01-20',
        90000,
        'Management',
        true
    ),
    (
        'Eve',
        35,
        'eve@example.com',
        '2019-11-11',
        45000,
        'HR',
        false
    ),
    (
        'Frank',
        28,
        'frank@example.com',
        '2022-02-01',
        60000,
        'Sales',
        true
    ),
    (
        'Grace',
        40,
        'grace@example.com',
        '2015-09-23',
        60000,
        'Engineering',
        true
    ),
    (
        'Heidi',
        32,
        'heidi@example.com',
        '2023-04-12',
        NULL,
        'Sales',
        false
    );

/* COUNT() */
-- Total Rows
SELECT
    COUNT(*)
FROM
    employees;

-- NOT NULL Salary Values
SELECT
    COUNT(salary)
FROM
    employees;

-- DISTINCT Departments
SELECT
    COUNT(DISTINCT (department))
FROM
    employees;

/* SUM() 
Description: Sum of expr over rows (ignores NULLs).
 */
SELECT
    SUM(salary) AS total_salary
FROM
    employees;

/* AVG(expr) 
Description: Arithmetic mean of expr (ignores NULLs).
AVG uses the number of non-NULL rows for denominator.
 */
SELECT
    AVG(salary) AS average_salary
FROM
    employees;

SELECT
    AVG(age) AS average_age
FROM
    employees;

/* MIN(expr) and MAX(expr) 
Description: Minimum / maximum value over rows (ignore NULLs).
 */
SELECT
    MIN(salary) AS minimum_salary
FROM
    employees;

SELECT
    MAX(salary) AS maximum_salary
FROM
    employees;

/* STRING_AGG(expr, sep) and ARRAY_AGG(expr)
Description: Concatenate strings (with separator) or create an array of values.
Ordering inside STRING_AGG or ARRAY_AGG requires ORDER BY inside the aggregate: STRING_AGG(name, ', ' ORDER BY joined_on).
 */
-- Names per Department as comma-separated list **DOUBT**
-- SELECT * FROM employees GROUP BY salary;
SELECT
    department,
    STRING_AGG (
        name,
        ', '
        ORDER BY
            name
    ) AS employee_names
FROM
    employees
GROUP BY
    department;

-- Departments Array (All Departments)
SELECT
    ARRAY_AGG (DISTINCT department) AS departments_array
FROM
    employees;

/* BOOL_AND(expr) and BOOL_OR(expr)
Description: BOOL_AND returns true if all input booleans are true; BOOL_OR returns true if any input is true.
Useful to test uniformity.
 */
SELECT
    department,
    BOOL_AND (is_full_time) AS all_full_time,
    BOOL_OR (is_full_time) AS any_full_time
FROM
    employees
GROUP BY
    department;

/* JSON_AGG, JSONB_AGG and JSON_OBJECT_AGG
Description: Aggregate rows into JSON arrays or key/value JSON objects.
 */
-- All employees as JSON array
SELECT
    JSON_AGG (t)
FROM
    (
        SELECT
            name,
            age,
            department,
            salary
        FROM
            employees
    ) t;

-- Build a JSON Object keyed by name -> salary
SELECT
    JSON_OBJECT_AGG (name, salary)
FROM
    employees;

---------------------------------------------------------------------------------------------------
-- Top-paid employees
SELECT
    name,
    salary
FROM
    employees
WHERE
    salary = (
        SELECT
            MAX(salary) AS maximum_salary
        FROM
            employees
    );

-- Departments with average salary > 60000
SELECT
    department,
    AVG(salary) AS average_salary
FROM
    employees
GROUP BY
    department
HAVING
    AVG(salary) > 60000;

-- Add a column showing department average salary next to each employee
SELECT
    name,
    department,
    salary,
    AVG(salary) OVER (
        PARTITION BY
            department
    ) AS department_average_salery
FROM
    employees;