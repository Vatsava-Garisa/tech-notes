
CREATE TABLE employees (
    employee_id SERIAL PRIMARY KEY,
    name        VARCHAR(50) NOT NULL,
    age         SMALLINT CHECK (age >= 18),
    email       VARCHAR(100) UNIQUE,
    joined_on   DATE DEFAULT CURRENT_DATE
);

-- 1) Age must be between 18 and 65
ALTER TABLE employees
    ADD CONSTRAINT ck_employees_age_range
    CHECK (age BETWEEN 18 AND 65);

-- 2) joined_on cannot be in the future
ALTER TABLE employees
    ADD CONSTRAINT ck_employees_joined_on_not_future
    CHECK (joined_on <= CURRENT_DATE);

-- 3) name must not be blank and only certain characters
--    (letters, space, dot, apostrophe, hyphen)
ALTER TABLE employees
    ADD CONSTRAINT ck_employees_name_chars
    CHECK (
        btrim(name) <> '' AND
        name ~ '^[[:alpha:] .''-]+$'
    );

-- 4) email is optional, but if present, it must look like an email.
--    Use case-insensitive regex (~*) and POSIX character classes.
ALTER TABLE employees
    ADD CONSTRAINT ck_employees_email_format
    CHECK (
        email IS NULL OR
        email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$'
    );

/*
Notes on the regexes:
PostgreSQL uses POSIX ERE. Prefer classes like [0-9] or [:alpha:]; \d is not special.
We doubled the backslash in \\. inside SQL string literals so the regex sees \..
For the name pattern, the apostrophe inside the single-quoted string is escaped by doubling it: ''
*/


-- OK
INSERT INTO employees (name, age, email, joined_on)
VALUES ('Asha Rao', 30, 'asha.rao@example.com', CURRENT_DATE);

-- FAIL: age too low
INSERT INTO employees (name, age, email, joined_on)
VALUES ('Vikram', 17, 'vikram@example.com', CURRENT_DATE);
-- ERROR:  new row for relation "employees" violates check constraint "ck_employees_age_range"

-- FAIL: future join date
INSERT INTO employees (name, age, email, joined_on)
VALUES ('Meera', 28, 'meera@example.com', CURRENT_DATE + 1);
-- ERROR:  violates check constraint "ck_employees_joined_on_not_future"

-- FAIL: blank name
INSERT INTO employees (name, age, email)
VALUES ('   ', 25, 'user@example.com');
-- ERROR:  violates check constraint "ck_employees_name_chars"

-- FAIL: bad email format
INSERT INTO employees (name, age, email)
VALUES ('Rohan', 25, 'rohan@@example');
-- ERROR:  violates check constraint "ck_employees_email_format"


/* 
Combine Constraints 
But separate, named constraints are nicer because the error will tell you which rule failed.
*/
ALTER TABLE employees
    ADD CONSTRAINT ck_employees_all
    CHECK (
        age BETWEEN 18 AND 65
        AND joined_on <= CURRENT_DATE
        AND btrim(name) <> ''
        AND name ~ '^[[:alpha:] .''-]+$'
        AND (email IS NULL OR email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$')
    );


/* 
When adding to a large or busy table 
NOT VALID avoids an immediate full-table scan and heavy locking; the constraint still protects new/updated rows. Later VALIDATE checks old rows without blocking writes.
*/
ALTER TABLE employees
  ADD CONSTRAINT ck_employees_email_format
  CHECK (email IS NULL OR email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}$')
  NOT VALID;

-- Later (fast concurrent reads/writes) validate existing rows:
ALTER TABLE employees VALIDATE CONSTRAINT ck_employees_email_format;

