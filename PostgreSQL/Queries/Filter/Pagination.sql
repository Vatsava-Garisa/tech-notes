DROP TABLE IF EXISTS employees;

-- Create Tables
CREATE TABLE
    employees (
        employee_id BIGSERIAL,
        name VARCHAR(50),
        age SMALLINT,
        email VARCHAR(100),
        joined_on DATE DEFAULT CURRENT_DATE -- Defaults to today
    );

-- Adding Records
INSERT INTO
    employees (name, age, email)
VALUES
    ('Alexa', 12, 'alexa@gmail.com'),
    ('Brian', 22, 'brian@gmail.com'),
    ('Cherry', 32, 'cherry@gmail.com'),
    ('Dan', 42, 'dan@gmail.com'),
    ('Emily', 52, 'emily@gmail.com'),
    ('Frieren', 42, 'frieren@gmail.com'),
    ('Giesha', 11, 'giesha@gmail.com'),
    ('Hodor', 42, 'hodor@gmail.com'),
    ('Ivar', 15, 'ivar@gmail.com'),
    ('Jenny', 15, 'jenny@gmail.com'),
    ('Kamala', 15, 'kamala@gmail.com'),
    ('Leon', 15, 'leon@gmail.com'),
    ('Marie', 20, 'marie@gmail.com'),
    ('Nick', 20, 'nick@gmail.com'),
    ('Orlando', 20, 'orlando@gmail.com'),
    ('Pearson', 42, 'pearson@gmail.com'),
    ('Quentin', 28, 'quentin@gmail.com'),
    ('Radisson', 28, 'radisson@gmail.com'),
    ('Stanlee', 28, 'stanlee@gmail.com'),
    ('Tim', 42, 'tim@gmail.com'),
    ('Ureka', 42, 'ureka@gmail.com'),
    ('Vatsava', 30, 'vatsava@gmail.com'),
    ('Wanda', 30, 'wanda@gmail.com'),
    ('Xenomorph', 30, 'xenomorph@gmail.com'),
    ('Zelda', 30, 'zelda@gmail.com');

/*  
PAGE_SIZE: 5
PAGE_INDEX: 2
Syntax:
SELECT * FROM
employees
ORDER BY employee_id
OFFSET (PAGE_INDEX - 1) * PAGE_SIZE
LIMIT PAGE_SIZE;
 */
SELECT
    *
FROM
    employees
ORDER BY
    employee_id
OFFSET
    (2 - 1) * 5
LIMIT
    5;