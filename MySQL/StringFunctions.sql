CREATE TABLE
    books (
        book_id INT NOT NULL AUTO_INCREMENT,
        title VARCHAR(100),
        author_fname VARCHAR(100),
        author_lname VARCHAR(100),
        released_year INT,
        stock_quantity INT,
        pages INT,
        PRIMARY KEY (book_id)
    );

INSERT INTO
    books (
        title,
        author_fname,
        author_lname,
        released_year,
        stock_quantity,
        pages
    )
VALUES
    ('The Namesake', 'Jhumpa', 'Lahiri', 2003, 32, 291),
    (
        'Norse Mythology',
        'Neil',
        'Gaiman',
        2016,
        43,
        304
    ),
    ('American Gods', 'Neil', 'Gaiman', 2001, 12, 465),
    (
        'Interpreter of Maladies',
        'Jhumpa',
        'Lahiri',
        1996,
        97,
        198
    ),
    (
        'A Hologram for the King: A Novel',
        'Dave',
        'Eggers',
        2012,
        154,
        352
    ),
    ('The Circle', 'Dave', 'Eggers', 2013, 26, 504),
    (
        'The Amazing Adventures of Kavalier & Clay',
        'Michael',
        'Chabon',
        2000,
        68,
        634
    ),
    ('Just Kids', 'Patti', 'Smith', 2010, 55, 304),
    (
        'A Heartbreaking Work of Staggering Genius',
        'Dave',
        'Eggers',
        2001,
        104,
        437
    ),
    ('Coraline', 'Neil', 'Gaiman', 2003, 100, 208),
    (
        'What We Talk About When We Talk About Love: Stories',
        'Raymond',
        'Carver',
        1981,
        23,
        176
    ),
    (
        "Where I'm Calling From: Selected Stories",
        'Raymond',
        'Carver',
        1989,
        12,
        526
    ),
    ('White Noise', 'Don', 'DeLillo', 1985, 49, 320),
    ('Cannery Row', 'John', 'Steinbeck', 1945, 95, 181),
    (
        'Oblivion: Stories',
        'David',
        'Foster Wallace',
        2004,
        172,
        329
    ),
    (
        'Consider the Lobster',
        'David',
        'Foster Wallace',
        2005,
        92,
        343
    ),
    ('10% Happier', 'Dan', 'Harris', 2014, 29, 256),
    ('fake_book', 'Freida', 'Harris', 2001, 287, 428),
    (
        'Lincoln In The Bardo',
        'George',
        'Saunders',
        2017,
        1000,
        367
    );

/* CONCAT - Connect different pieces of Text */
SELECT
    CONCAT (author_fname, ' ', author_lname) AS "author"
FROM
    books;

/* CONCAT_WS - Connect different pieces of Text - Adds first parameter between the provided parameters*/
SELECT
    CONCAT_WS (' ', author_fname, author_lname) AS "author"
FROM
    books;

/* SUBSTRING/SUBSTR */
-- SUBSTRING(*ANY_TEXT, *STARTING_CHARACTER, CHARACTERS_LENGTH);
SELECT
    SUBSTRING(author_fname, 1, 5)
FROM
    books;

-- Last 5 Characters
SELECT
    SUBSTR (author_fname, -5, 5)
FROM
    books;

/* REPLACE - Case Sensitive */
-- REPLACE(ANY_TEXT, find_string, replace_string)
SELECT
    REPLACE (title, ' ', '-') AS 'space is Replaced with -'
FROM
    books;

/* REVERSE */
SELECT
    REVERSE (title);

/* CHAR_LENGTH - Returns the length of the provided text */
-- CHAR_LENGTH() - Characters 
-- LENGTH() - Bytes
SELECT
    CHAR_LENGTH(title);

/* UPPER/UCASE & LOWER/LCASE */
SELECT
    UPPER(title)
FROM
    books;

SELECT
    LOWER(title)
FROM
    books;

/* TRIM - Remove Leading and Trailing White Spaces*/
SELECT
    TRIM(title)
FROM
    books;

-- Leading
SELECT
    TRIM(
        LEADING 'X'
        FROM
            title
    )
FROM
    books;

-- Trailing
SELECT
    TRIM(
        TRAILING 'X'
        FROM
            title
    )
FROM
    books;

-- Leading and Trailing
SELECT
    TRIM(
        BOTH 'X'
        FROM
            title
    )
FROM
    books;