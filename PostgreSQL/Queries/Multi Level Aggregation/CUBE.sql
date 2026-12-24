
-- CUBE() is used inside a GROUP BY clause, similar to ROLLUP(), but it generates all possible combinations of groupings — not just hierarchical subtotals.
-- "Give me totals for every combination of these columns — including per-column subtotals, cross-tab subtotals, and the grand total."
/* Syntax */
SELECT column1, column2, aggregate_function(column3)
FROM table_name
GROUP BY CUBE (column1, column2);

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
GROUP BY CUBE (region, product)
ORDER BY region NULLS LAST, product NULLS LAST;

-- 1️⃣ Normal Grouping (region + product)
-- 2️⃣ Subtotals by Region. (like ROLLUP)
-- 3️⃣ Subtotals by Product.
-- 🔑 This is where CUBE() goes beyond ROLLUP() — It also gives totals per product across all regions, not just per region.
-- 4️⃣ Grand Total

CUBE(region, product)
|
|-- (region + product)
|-- (region only)  → subtotals per region
|-- (product only) → subtotals per product
|-- (no grouping)  → grand total


SELECT 
    CASE 
        WHEN GROUPING(region) = 1 THEN 'ALL REGIONS'
        ELSE region
    END AS region,
    CASE 
        WHEN GROUPING(product) = 1 THEN 
            CASE 
                WHEN GROUPING(region) = 0 THEN 'TOTAL (Region)'
                ELSE 'TOTAL (All Regions)'
            END
        ELSE product
    END AS product,
    SUM(sales_amount) AS total_sales
FROM sales
GROUP BY CUBE (region, product)
ORDER BY region NULLS LAST, product NULLS LAST;

