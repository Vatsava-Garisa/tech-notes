
-- GROUPING SETS allows you to explicitly define multiple grouping combinations in a single GROUP BY clause — without calculating every possible combination like CUBE(), and without forcing hierarchy like ROLLUP().
-- "Let me hand-pick exactly which grouping levels I want totals for."
/* Syntax */
SELECT column1, column2, aggregate_function(column3)
FROM table_name
GROUP BY GROUPING SETS (
    (column1, column2), -- First Grouping
    (column1), -- First Grouping
    (column2), -- First Grouping
    () -- Empty Grouping = Grand Total
);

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
/*
Region + Product totals
Region totals
Grand Total
But we do not want product totals across all regions
*/
SELECT 
    region,
    product,
    SUM(sales_amount) AS total_sales
FROM sales
GROUP BY GROUPING SETS (
    (region, product), -- Normal Grouping
    (region),          -- Region Totals
    ()                 -- Grand Total
)
ORDER BY region NULLS LAST, product NULLS LAST;


GROUPING SETS ((region, product), (region), ())
-- region + product → detail rows
-- region           → subtotals per region
-- ()               → grand total


SELECT 
    CASE WHEN GROUPING(region)=1 THEN 'ALL REGIONS' ELSE region END AS region,
    CASE WHEN GROUPING(product)=1 THEN 
        CASE WHEN GROUPING(region)=0 THEN 'TOTAL (Region)'
            ELSE 'GRAND TOTAL'
        END
        ELSE product
    END AS product,
    SUM(sales_amount) AS total_sales
FROM sales
GROUP BY GROUPING SETS ((region, product), (region), ())
ORDER BY region NULLS LAST, product NULLS LAST;





| Approach        | What You Get                    | Use Case                  |
| --------------- | ------------------------------- | ------------------------- |
| `ROLLUP(a,b)`   | (a,b), (a), ()                  | Hierarchical totals       |
| `CUBE(a,b)`     | (a,b), (a), (b), ()             | All possible combinations |
| `GROUPING SETS` | Whatever sets you manually list | Full control over output  |

