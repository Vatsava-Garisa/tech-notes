
/* Create Table */
CREATE TABLE cats (
    'name' VARCHAR(50) NOT NULL,
    'breed' VARCHAR(100) DEFAULT 'NOT SPECIFIED',
    'age' INT
);
/* Show Tables in Current DB */
SHOW TABLES;
/* Show Columns in a Table */
SHOW COLUMNS FROM cats;
DESCRIBE cats;
DESC cats;
/* Insert Values into a Table */
-- Columns Order Matters
INSERT INTO cats (name, breed, age)
VALUES
('Candy', 'Maincoon', 2),
('Potato',   'Stag''s',  2),
('Millie', 'Sphinx', 5);
-- ('Candy', 'Maincoon\'s', 2)
-- ('Potato',   'Stag''s',  2)
/* Drop Table */
DROP cats;
/* DELETE Table */
DELETE cats;
/* Show Data from a Table */
-- All Columns
SELECT * FROM cats;
-- name and age Columns Only
SELECT name, age FROM cats;
-- Column Aliases
SELECT name AS "Cat's Name", age AS "Cat's Age" FROM cats;
/* Update Data in a Table */
SET SQL_SAFE_UPDATEs = 0;
UPDATE cats
SET
	name = 'Jack',
    age = '10'
WHERE name = 'Jackson';
/* Delete Data from a Table */
DELETE FROM cats WHERE age = cat_id;


CREATE TABLE singer (
	id INT AUTO_INCREMENT,
    last_name VARCHAR(50) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    middle_name VARCHAR(50),
    age INT NOT NULL,
    current_status VARCHAR(30) DEFAULT "ACTIVE",
    PRIMARY KEY(id)
 );
ALTER TABLE singer
MODIFY current_status VARCHAR(30) NOT NULL DEFAULT 'EMPLOYED';



