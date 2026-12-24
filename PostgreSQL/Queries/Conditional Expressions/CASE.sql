/* 
CASE in PostgreSQL is extremely powerful. 
Think of it as the IF/ELSE of SQL: it lets you write conditional logic directly in queries.

CASE always returns the first matching WHEN.
If no condition matches and no ELSE is given, it returns NULL.
You can use it in SELECT, WHERE, ORDER BY, GROUP BY, HAVING, UPDATE, INSERT — basically anywhere an expression is allowed.
Return types inside CASE should be compatible (e.g., don’t mix numbers with strings).
 */
/* Syntax */
-- Searched CASE
-- Checks conditions (WHEN salary > 50000).
CASE
    WHEN condition1 THEN result1
    WHEN condition2 THEN result2
    ELSE default_result
END
-- Simple CASE
-- Compares one expression to multiple values (CASE department WHEN 'HR' ...).
CASE expression
    WHEN value1 THEN result1
    WHEN value2 THEN result2
    ELSE default_result
END
----------------------------------------------------------------------------------------------------
-- Drop employees Table
DROP TABLE IF EXISTS employees;

-- Create Teable
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE,
        salary INTEGER,
        department VARCHAR(30),
        is_full_time BOOLEAN
    );

-- Add employee Records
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
        '2022-01-15',
        800000,
        'IT',
        TRUE
    ),
    (
        'Bob',
        25,
        'bob@example.com',
        '2023-03-10',
        500000,
        'HR',
        TRUE
    ),
    (
        'Charlie',
        35,
        'charlie@example.com',
        '2021-07-20',
        950000,
        'IT',
        FALSE
    ),
    (
        'Diana',
        29,
        'diana@example.com',
        '2022-05-05',
        600000,
        'Finance',
        TRUE
    ),
    (
        'Eve',
        40,
        'eve@example.com',
        '2020-11-30',
        1200000,
        'Finance',
        TRUE
    ),
    (
        'Frank',
        28,
        'frank@example.com',
        '2023-01-12',
        550000,
        'HR',
        FALSE
    ),
    (
        'Grace',
        31,
        'grace@example.com',
        '2021-09-25',
        780000,
        'IT',
        TRUE
    );

----------------------------------------------------------------------------------------------------
-- Categorize salaries (Searched CASE)
SELECT 
	name,
	salary,
	CASE
		WHEN salary > 800000 THEN 'High'
		WHEN salary BETWEEN 500000 AND 799999 THEN 'Medium'
		ELSE 'Low'
	END AS salary_category
FROM
	employees;

-- Label Departments
SELECT
    name,
    department,
    CASE department
        WHEN 'HR' THEN 'Human Resources'
        WHEN 'IT' THEN 'Tech Department'
        WHEN 'Finance' THEN 'Money Matters'
        ELSE 'Other'
    END AS department_label
FROM 
    employees;

-- CASE inside aggregate functions **DOUBT**
-- Counts employees by full-time/part-time within the same query.
SELECT
    department,
    COUNT(CASE WHEN is_full_time THEN 1 END) AS full_time_count,
    COUNT(CASE WHEN NOT is_full_time THEN 1 END) AS part_time_count
FROM 
    employees
GROUP BY 
    department;

-- CASE in ORDER BY (custom sorting)
SELECT
    name,
    department,
    salary
FROM employees
ORDER BY
    CASE department
        WHEN 'HR' THEN 1
        WHEN 'Finance' THEN 2
        WHEN 'IT' THEN 3
        ELSE 4
    END;

-- CASE in UPDATE
-- Adding New Column
ALTER TABLE employees ADD COLUMN bonus INTEGER;
-- Update it based on salary:
UPDATE employees
SET bonus = (CASE
    WHEN salary >= 80000 THEN 20000
    WHEN salary >= 50000 THEN 10000
    ELSE 5000
END);

