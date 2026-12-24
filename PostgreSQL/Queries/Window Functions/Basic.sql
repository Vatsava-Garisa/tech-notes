/* 
Description: Allows you to perform calculations across a set of rows that are related to the current row, without collapsing rows like GROUP BY does.
 */
/* Syntax */
-- function_name([expression])
-- OVER (
--     [PARTITION BY partition_expression]
--     [ORDER BY order_expression]
--     [frame_clause]
-- )
-- function_name: Aggregate (like SUM, AVG) or ranking (ROW_NUMBER, RANK, etc)
-- PARTITION BY: Divides rows into groups (like GROUP BY, but without collapsing)
-- ORDER BY: Orders rows with each partition
-- frame_clause: Defines subset of rows relative to current row (RANGE, ROWS)
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
-- Drop Table
DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE
    employees (
        employee_id SERIAL PRIMARY KEY,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE,
        salary INTEGER,
        department VARCHAR(50),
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
        28,
        'alice@example.com',
        '2021-01-15',
        500000,
        'HR',
        true
    ),
    (
        'Bob',
        32,
        'bob@example.com',
        '2020-07-20',
        700000,
        'HR',
        true
    ),
    (
        'Charlie',
        29,
        'charlie@example.com',
        '2021-06-10',
        900000,
        'Engineering',
        true
    ),
    (
        'David',
        35,
        'david@example.com',
        '2019-03-12',
        900000,
        'Engineering',
        false
    ),
    (
        'Eve',
        26,
        'eve@example.com',
        '2022-02-05',
        600000,
        'Engineering',
        true
    ),
    (
        'Frank',
        40,
        'frank@example.com',
        '2018-11-23',
        1200000,
        'Sales',
        true
    ),
    (
        'Grace',
        30,
        'grace@example.com',
        '2020-01-30',
        800000,
        'Sales',
        false
    );

------------------------------------RANKING Functions--------------------------------------------------------------------------------------------------------------------------
/* 
ROW_NUMBER
Description: Assigns unique row numbers **DOUBT**
 */
-- Gives each employee a unique number within their department based on salary.
SELECT
    name,
    department,
    salary,
    ROW_NUMBER() OVER (
        PARTITION BY
            department
        ORDER BY
            salary DESC
    ) AS row_number
FROM
    employees;

/* 
RANK()
Description: Same salary gets the same rank. gaps appear. (1,1,3)
 */
SELECT
    name,
    departmet,
    salary,
    RANK() OVER (
        PARTITION BY
            department
        ORDER BY
            salary
    ) AS rank
FROM
    employees;

/* 
DENSE_RANK()
Description: Same as RANK() but without gaps. (1,1,2)
 */
SELECT
    name,
    departmet,
    salary,
    DENSE_RANK() OVER (
        PARTITION BY
            department
        ORDER BY
            salary
    ) AS rank
FROM
    employees;

/* 
NTILE(n)
Description: Divides rows into n buckets.
 */
-- Splits employees into 4 quartiles by salary.
SELECT
    name,
    salary,
    NTILE (4) OVER (
        ORDER BY
            salary DESC
    ) AS quartile
FROM
    employees;

------------------------------------Aggregate Functions as Windows--------------------------------------------------------------------------------------------------------------------------
/* 
SUM()
Unlike GROUP BY, these don’t collapse rows.
 */
-- Each row shows department’s total salary.
SELECT
    name,
    department,
    salary,
    SUM(salary) OVER (
        PARTITION BY
            department
    ) AS dept_total_salary
FROM
    employees;

-- Show cumulative salaries in order of joining date.
SELECT
    name,
    salary,
    SUM(salary) OVER (
        ORDER BY
            joined_on
    ) AS running_total
FROM
    employees;

/* 
AVG()
Unlike GROUP BY, these don’t collapse rows.
 */
-- Each row shows department’s average salary.
SELECT
    name,
    department,
    salary,
    AVG(salary) OVER (
        PARTITION BY
            department
    ) AS dept_avg_salary
FROM
    employees;

/* 
MIN(), MAX()
Unlike GROUP BY, these don’t collapse rows.
 */
SELECT
    name,
    department,
    salary,
    MIN(salary) OVER (
        PARTITION BY
            department
    ) AS dept_min_salary,
    MAX(salary) OVER (
        PARTITION BY
            department
    ) AS dept_max_salary
FROM
    employees;

------------------------------------Value Functions--------------------------------------------------------------------------------------------------------------------------
/* 
LAG()
Description: Access previous row.
 */
SELECT
    name,
    salary,
    LAG (salary, 1) OVER (
        ORDER BY
            joined_on
    ) AS prev_salary
FROM
    employees;

/* 
LEAD()
Description: Access next row.
 */
SELECT
    name,
    salary,
    LEAD (salary, 1) OVER (
        ORDER BY
            joined_on
    ) AS next_salary
FROM
    employees;

/* 
FIRST_VALUE() & LAST_VALUE()
Description: Access first row and last row. 
 */
-- Must use a frame clause for LAST_VALUE(). **DOUBT**
SELECT
    name,
    salary,
    FIRST_VALUE (salary) OVER (
        PARTITION BY
            department
        ORDER BY
            salary DESC
    ) AS highest_salary,
    LAST_VALUE (salary) OVER (
        PARTITION BY
            department
        ORDER BY
            salary DESC ROWS BETWEEN UNBOUNDED PRECEDING
            AND UNBOUNDED FOLLOWING
    ) AS lowest_salary
FROM
    employees;

------------------------------------Statistical/Distribution Functions--------------------------------------------------------------------------------------------------------------------------
/* 
CUME_DIST()
Description: Cumulative distribution (0-1).
 */
SELECT
    name,
    salary,
    CUME_DIST() OVER (
        ORDER BY
            salary
    ) AS cume_dist
FROM
    employees;

/* 
PERCENT_RANK()
Description: 
 */
SELECT
    name,
    salary,
    PERCENT_RANK() OVER (
        ORDER BY
            salary
    ) AS percent_rank
FROM
    employees;

/* 
PERCENTILE_CONT / PERCENTILE_DISC
Description: Ordered-set aggregate but often used with windows.
 */
-- Median salary per department.
SELECT DISTINCT
    department,
    PERCENTILE_CONT(0.5) WITHIN GROUP (
        ORDER BY
            salary
    ) OVER (
        PARTITION BY
            department
    ) AS median_salary
FROM
    employees;

------------------------------------Frame Clauses--------------------------------------------------------------------------------------------------------------------------
-- Default: RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW **DOUBT**
-- Moving SUm (last 2 rows + current row)
SELECT
    name,
    salary,
    SUM(salary) OVER (
        ORDER BY
            joined_on ROWS BETWEEN 2 PRECEDING
            AND CURRENT ROW
    ) AS moving_sum
FROM
    employees;

-- Compare Current Salary with Previous
SELECT
    name,
    salary,
    salary - LAG (salary) OVER (
        ORDER BY
            joined_on
    ) AS salary_diff
FROM
    employees;