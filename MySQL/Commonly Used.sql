/* Create a new Database */
CREATE DATABASE database_name;
CREATE DATABASE IF NOT EXISTS database_name;
/* Delete/Remove Database */
DROP DATABASE database_name;
/* This displays information of all the existing databases in the server */
SHOW DATABASES;
/* This sets the database as the current database in the MySQL server */
USE leaning_one;
/* To display the current database name which is set */
SELECT DATABASE();
/* This describes the columns of the table_name with respect to Field, Type, Null, Key, Default, Extra */
DESCRIBE table_name;
/* Shows all the tables in the selected database as a information */
SHOW TABLES;
/* This shows the complete CREATE TABLE statement used by MySQL for creating the table */
SHOW CREATE TABLE table_name;
/* Shows Current data and time */
SELECT NOW();
/* Show Current Date */
SELECT CURDATE();
/* Creates a new table with the given columns */
CREATE TABLE table_name(column1, column2, column3);
/* Eg */
CREATE TABLE games (
    'id' INTEGER NOT NULL AUTO_INCREMENT,
    'name' VARCHAR(100) NOT NULL,
    'price' INTEGER NOT NULL,
    PRIMARY KEY('id')
) ENGINE = InnoDB;
/* Delete Table */
DROP TABLE table_name;
DROP TABLE IF EXISTS table1_name,
table2_name;
/* Renames the table to a new name */
RENAME TABLE old_table_name TO new_table_name;
ALTER TABLE old_table_name
    RENAME TO new_table_name;
RENAME TABLE old_table1 TO new_table1,
old_table2 TO new_table2;
/* Adds Columns to existing table */
ALTER TABLE table_name
ADD(column1, column2, column3);
/* Delete specified column from the table */
ALTER TABLE table_name DROP (column1);
/* Insert a new record into a table with specified values */
INSERT INTO table_name (column1, column2, column3)
VALUES (value1, value2, value3);
/* update records in the table with the new given values for the columns */
UPDATE table_name
SET column1 = value1,
    column2 = value2,
    column3 = value3
WHERE condition;
/* Eg: */
UPDATE games
SET price = 0,
    WHERE name = `Delta Force`;
/* Deletes records from the table */
DELETE FROM table_name
WHERE condition;
/* Eg */
DELETE FROM games
WHERE name = `Delta Force`;
/* Returns columns from the given table */
SELECT column1,
    column2
FROM table_name;
SELECT column1 AS col1,
    column2 AS col2
FROM table_name;
SELECT *
FROM table_name;
/* The COUNT function is used to return total number of records matching a condition from any table */
SELECT COUNT(*)
FROM table_name;
/* It is used to get the maximum numeric value of a particular column of table */
SELECT MAX(column)
FROM table_name;
/* It is used to get the minimum numeric value of a particular column of table */
SELECT MIN(column)
FROM table_name;
/* Eg */
SELECT MIN(price)
FROM games
WHERE price > (
        SELECT MIN(price)
        FROM games
    )
LIMIT 1;
/*  Return the nth Lowest Price
 SELECT price
 FROM your_table
 WHERE price IS NOT NULL
 ORDER BY price ASC
 LIMIT 1 OFFSET 4;
 */
/* Set the limit of number of records in result set */
/* Returns first 10 records */
SELECT *
FROM table_name
LIMIT 10;
/* Custom Limit */
SELECT *
FROM table_name
LIMIT 4, 10;
/* Gives 10 records starting from the 5th record */
/* To get records from the specified lower limit to upper limit - INCLUSIVE */
SELECT *
FROM table_name
WHERE column BETWEEN value1 AND value2;
/* Eg */
SELECT *
FROM games
WHERE price BETWEEN 100 AND 200;
/* To fetch all distinct records avoiding all duplicate ones */
SELECT DISTINCT price
FROM table_name;
/* Eg */
SELECT DISTINCT price
FROM games;
/* Verifies if a row is contained in a set of given values */
SELECT *
FROM table_name
WHERE column IN(value1, value2, value3);
/* To filter the result data based on AND conditions */
SELECT *
FROM table_name
WHERE column1 > value1
    AND column2 = value2;
/* To filter the result data based on OR conditions */
SELECT *
FROM table_name
WHERE column1 > value1
    OR column2 = value2;
/* This keyword is used for boolean comparison or to check if the data value of a column is null */
SELECT *
FROM table_name
WHERE column IS NULL;
/* Foreign Key - It is used for pointing a PRIMARY KEY of another table 
 Only InnoDB storage engines supports foreign key constraints
 */
CREATE TABLE Customers (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(30) NOT NULL,
);
CREATE TABLE Orders (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    FOREIGN KEY (id) REFERENCES Customers(id)
);
/* LIKE Operator - To fetch records matching for specified string pattern 
 Percentage signs (%) in the query represent zero or more
 */
SELECT *
FROM table_name
WHERE column LIKE '%apex%';
/* Eg: */
SELECT *
FROM table_name
WHERE name LIKE 'Delta%';
/* JOINS:
 Joins are the joining of two or more database tables to fetch data based on a common field.
 There are various types of joins with different names in different databases.
 Commonly known joins are self join, outer join, inner join and many more.
 */
/* Regular JOIN:
 It is the join which gets all the records from both the tables which exactly match the given condition
 */
SELECT student.name,
    department.name
FROM student
    JOIN department ON student.department = department.name;
/* Left JOIN: 
 It is the join which gets all the records that match the given condition, and also fetch all the records from the left table
 */
SELECT student.name,
    department.name
FROM student
    LEFT JOIN department ON student.deptartment = department.name;
/* Right JOIN: 
 It is the join which gets all the records that match the given condition, and also fetch all the records from the right table
 */
SELECT student.name,
    department.name
FROM student
    RIGHT JOIN department on student.department = department.name;
/* Nested SELECT */
SELECT column1,
    column2
FROM table_name
WHERE column_name OPERATOR (
        SELECT column_name
        FROM another_table
        WHERE condition
    );
/* Insert Function */
INSERT(str, pos, len, newstr);
/*
str – Original string in which we want to
insert another string.pos – The position
where we want to
insert another string.len – The number of characters to replace.newstr – The string to be inserted.
*/
/* Eg */
SELECT INSERT("Shankara ", 10, 5, "Sree") AS NewString;