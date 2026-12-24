/* 
Description: Allows you to add decision-making logic inside SQL queries.
They’re similar to if/else statements in programming.
 */
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
-- Drop Table
DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE,
        salary INTEGER,
        department VARCHAR(30),
        is_full_time BOOLEAN,
        projects_completed INT,
        performance_score INT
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
        is_full_time,
        projects_completed,
        performance_score
    )
VALUES
    (
        'Alice Johnson',
        28,
        'alice@company.com',
        '2020-05-15',
        750000,
        'HR',
        TRUE,
        5,
        80
    ),
    (
        'Bob Smith',
        35,
        'bob@company.com',
        '2018-03-20',
        1200000,
        'IT',
        TRUE,
        12,
        90
    ),
    (
        'Charlie Brown',
        22,
        NULL,
        '2022-09-01',
        400000,
        'Sales',
        FALSE,
        0,
        70
    ),
    (
        'Diana Prince',
        30,
        'diana@company.com',
        '2019-11-11',
        600000,
        'Sales',
        TRUE,
        8,
        85
    ),
    (
        'Ethan Hunt',
        45,
        'ethan@company.com',
        '2010-01-05',
        2000000,
        'Management',
        TRUE,
        20,
        95
    ),
    (
        'Fiona Davis',
        29,
        NULL,
        '2021-07-19',
        500000,
        'IT',
        FALSE,
        3,
        78
    ),
    (
        'George Miller',
        40,
        'george@company.com',
        '2015-08-24',
        850000,
        'HR',
        TRUE,
        10,
        88
    ),
    (
        'Hannah Lee',
        26,
        'hannah@company.com',
        '2023-02-10',
        300000,
        'Sales',
        FALSE,
        2,
        65
    ),
    (
        'Ian Clark',
        38,
        'ian@company.com',
        '2016-06-14',
        950000,
        'IT',
        TRUE,
        15,
        92
    ),
    (
        'Jane Foster',
        50,
        'jane@company.com',
        '2008-12-01',
        2200000,
        'Management',
        TRUE,
        25,
        97
    );

----------------------------------------------CASE Expression----------------------------------------------
/* 
CASE
Most powerful conditional expression
Similar to if/else inside SQL
 */
-- Salary Grade
SELECT
    name,
    salary,
    CASE
        WHEN salary >= 1000000 THEN 'High'
        WHEN salary BETWEEN 500000 AND 999999 THEN 'Mid'
        ELSE 'Low'
    END AS salary_category
FROM
    employees;

-- Full-time vs Contract
SELECT
    name,
    department,
    CASE is_full_time
        WHEN TRUE THEN 'Full-Time'
        WHEN FALSE THEN 'Contract'
        ELSE 'Unknown'
    END AS job_type
FROM
    employees;

-- Inline Computation
-- If an employee works in Sales, give them 10% bonus; otherwise 5%
SELECT
    name,
    department,
    salary,
    (
        salary + CASE department
            WHEN 'Sales' THEN salary * 0.10
            ELSE salary * 0.05
        END
    ) AS salary_with_bonus
FROM
    employees;

-- Conditional Aggregates
-- Separates counts of full-time vs contract employees.
SELECT
    department,
    COUNT(*) AS total_employees,
    COUNT(
        CASE
            WHEN is_full_time THEN 1
        END
    ) AS full_time_count,
    COUNT(
        CASE
            WHEN NOT is_full_time THEN 1
        END
    ) AS contract_count
FROM
    employees
GROUP BY
    department;

-- Filtering with CASE
-- Show only employees who meet conditions
SELECT
    *
FROM
    employees
WHERE
    CASE
        WHEN department = 'HR' THEN age < 40
        ELSE age > 25
    END;

----------------------------------------------COALESCE Expression----------------------------------------------
/*
COALESCE(a, b, ...)
Returns the first non-NULL value from a list.
Useful for handling NULL values.
 */
SELECT
    name,
    COALESCE(email, 'No EMail') AS contact_email
FROM
    employees;

----------------------------------------------NULLIF Expression----------------------------------------------
/* 
NULLIF(x, y)
Compares two values; returns NULL if they are equal, otherwise returns the first value.
 */
-- Avoid Division by Zero
-- Suppose we add a colum projects_completed
ALTER TABLE employees
ADD COLUMN projects_completed INT DEFAULT 0;

-- Compute average salary per project safely
-- If projects_completed = 0, NULLIF turns it into NULL (instead of error).
SELECT
    name,
    salary / NULLIF(projects_completed, 0) AS salary_per_project
FROM
    employees;

----------------------------------------------GREATEST/LEAST Expression----------------------------------------------
/* 
GREATEST(a, b, c, ...) → returns the largest value
LEAST(a, b, c, ...) → returns the smallest value
 */
-- Find Best and Worst of Employee Metrics
-- Suppose we add a colum performance_score
ALTER TABLE employees
ADD COLUMN performance_score INT;

SELECT
    name,
    salary,
    performance_score,
    GREATEST (salary, performance_score) AS best_metric,
    LEAST (salary, performance_score) AS worst_metric
FROM
    employees;