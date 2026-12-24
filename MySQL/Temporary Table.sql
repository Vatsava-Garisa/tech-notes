
/* Create Temporary Table */
CREATE TEMPORARY TABLE table_name (column1, column2);
/* Eg: */
CREATE TEMPORARY TABLE games (
    id INT,
    name VARCHAR(50),
    price DECIMAL(10, 2)
);
/* Based on existing table structure */
CREATE TEMPORARY TABLE table_name LIKE existing_table_name;
/* Dropping */
DROP TEMPORARY TABLE IF EXISTS table_name;

