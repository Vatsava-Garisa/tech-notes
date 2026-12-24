/* 
The GROUP BY clause groups rows that have the same values in specified columns into summary rows.
It is usually used with aggregate functions like:
COUNT() – counts rows
SUM() – adds numbers
AVG() – calculates averages
MIN() / MAX() – finds smallest / largest values
Think of it like: "Put all employees with the same department in one box, then calculate some summary stats for each box."
 */
-- Clear Table
DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE
    employees (
        employee_id BIGSERIAL PRIMARY KEY,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE,
        salary INTEGER, -- annual salary in rupees
        department VARCHAR(30),
        is_full_time BOOLEAN
    );

-- Insert Records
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
-- GROUP BY with Multiple Columns
-- Count employees by department and whether they are full-time.
SELECT
    department,
    is_full_time,
    COUNT(*) AS employee_count
FROM
    employees
GROUP BY
    department,
    is_full_time;

-- Using Aggregate Functions
-- Average salary per department.
SELECT
    department,
    AVG(salary) AS average_salary
FROM
    employees
GROUP BY
    department;

-- Filtering Groups with HAVING
-- HAVING filters groups after aggregation (unlike WHERE which filters rows before grouping).
-- Departments with more than 2 employees.
SELECT
    department,
    COUNT(*) AS employees_count
FROM
    employees
GROUP BY
    department
HAVING
    COUNT(*) > 2;

-- Grouping by Expressions
-- You can group by computed values.
-- Group by whether salary is above or below 700000. **DOUBT**
SELECT
    CASE
        WHEN salary >= 700000 THEN 'High'
        ELSE 'Low'
    END AS salary_range,
    COUNT(*) AS emp_count
FROM
    employees
GROUP BY
    salary_range;

-- GROUP BY with ORDER BY
-- Order the grouped results by aggregate values.
-- Departments sorted by total salary.
SELECT
    department,
    SUM(salary) AS total_salary
FROM
    employees
GROUP BY
    department
ORDER BY
    total_salary;

-- GROUP BY ROLLUP (Hierarchical Grouping)
-- PostgreSQL supports ROLLUP for subtotals.
-- Department totals + grand total.
SELECT
    department,
    SUM(salary) AS total_salary
FROM
    employees
GROUP BY
    ROLLUP (department);

----------------------------------------------------------------------------------------------------
/* NOTE 
-- Every non-aggregated column must be in GROUP BY.
-- WHERE vs HAVING:
-- WHERE filters rows before grouping.
-- HAVING filters after grouping.
 */
/* Order of Execution
1️⃣ FROM         → Get the raw data (joins, tables)
2️⃣ WHERE        → Filter rows before grouping
3️⃣ GROUP BY     → Group remaining rows into sets
4️⃣ AGGREGATES   → Apply COUNT(), SUM(), AVG(), etc.
5️⃣ HAVING       → Filter groups (based on aggregates)
6️⃣ SELECT       → Choose what to display
7️⃣ ORDER BY     → Sort the final results
8️⃣ LIMIT/OFFSET → Pick a subset of results

┌─────────────┐
│   FROM      │  ← Get table data
└──────┬──────┘
┌──────▼──────┐
│   WHERE     │  ← Filter rows
└──────┬──────┘
┌──────▼──────┐
│  GROUP BY   │  ← Make groups
└──────┬──────┘
┌──────▼──────┐
│ Aggregates  │  ← COUNT(), SUM(), AVG()...
└──────┬──────┘
┌──────▼──────┐
│   HAVING    │  ← Filter groups
└──────┬──────┘
┌──────▼──────┐
│   SELECT    │  ← Pick columns/expressions
└──────┬──────┘
┌──────▼──────┐
│  ORDER BY   │  ← Sort results
└──────┬──────┘
┌──────▼──────┐
│ LIMIT/OFFSET│  ← Final output slice
└─────────────┘

 */
SELECT
    department,
    COUNT(*) AS emp_count
FROM
    employees
WHERE
    salary > 600000
GROUP BY
    department
HAVING
    COUNT(*) >= 2
ORDER BY
    emp_count DESC
LIMIT
    1;