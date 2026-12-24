
-- ROLLUP() is used inside a GROUP BY clause to generate multiple levels of subtotals and a grand total in a single query.
-- "Please group my data step by step, and give me subtotals at every level — plus the final grand total."
/* Syntax */
SELECT column1, column2, aggregate_function(column3)
FROM table_name
GROUP BY ROLLUP (column1, column2);

-- The columns listed in ROLLUP() are considered hierarchical.
-- It will create:
    -- Normal grouping by (column1, column2)
    -- Subtotal grouping by just (column1)
    -- Grand total (no grouping column at all)
------------------------------------Data Set Preparation--------------------------------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS employees;

-- Create Table
CREATE TABLE 
	sales (
		region VARCHAR(20),
		product VARCHAR(50),
		sales_amount INTEGER
	);
	
-- Adding Records
INSERT INTO 
    sales (region, product, sales_amount)
VALUES 
	('East', 'Laptop', 1000),
	('East', 'Laptop', 1200),
	('East', 'Phone', 500),
	('West', 'Laptop', 1500),
	('West', 'Phone', 700),
	('West', 'Phone', 800);

------------------------------------Queries--------------------------------------------------------------------------------------------------------------------------

SELECT 
    region,
    product,
    SUM(sales_amount) AS total_sales
FROM sales
GROUP BY ROLLUP (region, product)
ORDER BY region NULLS LAST, product NULLS LAST;

-- 1️⃣ Normal Grouping (region + product)
-- 2️⃣ Subtotals per Region. ROLLUP() gives a subtotal row per region (where product = NULL):
-- 3️⃣ Grand Total. ROLLUP() gives one more row with region = NULL and product = NULL:
ROLLUP(region, product)
|
|-- East
|   |-- Laptop   → 2200
|   |-- Phone    →  500
|   |-- Total(East) → 2700
|
|-- West
|   |-- Laptop   → 1500
|   |-- Phone    → 1500
|   |-- Total(West) → 3000
|
|-- Grand Total (All Regions) → 5700


SELECT 
    CASE 
        WHEN GROUPING(region) = 1 THEN 'ALL REGIONS'
        ELSE region
    END AS region,
    CASE 
        WHEN GROUPING(product) = 1 AND GROUPING(region) = 0 THEN 'TOTAL (Region)'
        WHEN GROUPING(product) = 1 AND GROUPING(region) = 1 THEN 'GRAND TOTAL'
        ELSE product
    END AS product,
    SUM(sales_amount) AS total_sales
FROM sales
GROUP BY ROLLUP (region, product)
ORDER BY region NULLS LAST, product NULLS LAST;

-- GROUPING(region) → returns 1 if the row is a subtotal/grand total (no region value)
-- GROUPING(product) → returns 1 if the row is a subtotal/grand total (no product value)

