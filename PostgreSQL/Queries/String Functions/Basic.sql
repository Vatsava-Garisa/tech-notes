/* || (Concatenation Operator) 
Description: Concatenates two or more strings.
Syntax: string1 || string2 [ || string_n ]
 */
-- Hello World
SELECT
    'Hello' || ' ' || 'World' AS result;

/* CONCAT(str1, str2, ...)
Description: Concatenates multiple strings, ignoring NULL values.
Syntax: CONCAT(str1, str2, ...)
 */
-- DataBase
SELECT
    CONCAT ('Data', NULL, 'Base') AS result;

/* LENGTH(string)
Description: Returns the number of characters in a string.
Syntax: LENGTH(string)
 */
-- 10
SELECT
    LENGTH ('PostgreSQL') AS result;

/* CHAR_LENGTH(string) or CHARACTER_LENGTH(string)
Description: Same as LENGTH, returns the number of characters in a string.
Syntax: CHAR_LENGTH(string)
 */
-- 10
SELECT
    CHAR_LENGTH('PostgreSQL') AS result;

/* LOWER(string)
Description: Converts a string to lowercase.
Syntax: LOWER(string)
 */
-- postgresql
SELECT
    LOWER('PostgreSQL') AS result;

/* UPPER(string)
Description: Converts a string to Uppercase.
Syntax: UPPER(string)
 */
-- POSTGRESQL
SELECT
    UPPER('PostgreSQL') AS result;

/* INITCAP(string)
Description: Capitalizes the first letter of each word in a string.
Syntax: INITCAP(string)
 */
-- Hello World
SELECT
    INITCAP ('hello world') AS result;

/* LEFT(string, n)
Description: Returns the first n characters from the left of a string.
Syntax: LEFT(string, n)
 */
-- Post
SELECT
    LEFT ('PostgreSQL', 4) AS result;

/* RIGHT(string, n)
Description: Returns the last n characters from the right of a string.
Syntax: RIGHT(string, n)
 */
-- SQL
SELECT
    RIGHT ('PostgreSQL', 3) AS result;

/* SUBSTRING(string FROM start FOR length)
Description: Extracts a substring from a string starting at the specified position for a given length.
Syntax: SUBSTRING(string FROM start FOR length)
 */
-- SQL
SELECT
    SUBSTRING(
        'PostgreSQL'
        FROM
            8 FOR 3
    ) AS result;

/* SUBSTRING(string FROM pattern)
Description: Extracts a substring matching a POSIX regular expression pattern.
Syntax: SUBSTRING(string FROM pattern)
 */
-- st
SELECT
    SUBSTRING(
        'PostgreSQL',
        FROM
            'st+'
    ) AS result;

/* TRIM([LEADING | TRAILING | BOTH] [characters] FROM string)
Description: Removes specified characters (default is whitespace) from the start, end, or both ends of a string.
Syntax: TRIM([LEADING | TRAILING | BOTH] [characters] FROM string)
 */
-- PostgreSQL
SELECT
    TRIM(
        BOTH 'x'
        FROM
            'xxPostgreSQLxx'
    ) AS result;

/* LTRIM(string, [characters])
Description: Removes specified characters from the start (left) of a string.
Syntax: LTRIM(string, [characters])
 */
-- PostgreSQL
SELECT
    LTRIM ('xxPostgreSQL', 'x') AS result;

/* RTRIM(string, [characters])
Description: Removes specified characters from the end (right) of a string.
Syntax: RTRIM(string, [characters])
 */
-- PostgreSQL
SELECT
    RTRIM ('PostgreSQLxx', 'x') AS result;

/* BTRIM(string, [characters])
Description: Removes specified characters from both the start and end of a string (same as TRIM(BOTH ...)).
Syntax: BTRIM(string, [characters])
 */
-- PostgreSQL
SELECT
    BTRIM ('xxPostgreSQLxx', 'x') AS result;

/* POSITION(substring IN string)
Description: Returns the starting position of a substring in a string (1-based index, or 0 if not found).
Syntax: POSITION(substring IN string)
 */
-- 8
SELECT
    POSITION('SQL' IN 'PostgreSQL') AS result;

/* STRPOS(string, substring)
Description: Similar to POSITION, returns the starting position of a substring (1-based index, or 0 if not found).
Syntax: STRPOS(string, substring)
 */
-- 8
SELECT
    STRPOS ('PostgreSQL', 'SQL') AS result;

/* REPLACE(string, from, to)
Description: Replaces all occurrences of a substring with another substring.
Syntax: REPLACE(string, from, to)
 */
-- PostgreDB
SELECT
    REPLACE ('PotgreSQL' 'SQL', 'DB') AS result;

/* REGEXP_REPLACE(string, pattern, replacement [, flags])
Description: Replaces substrings matching a POSIX regular expression with a new string.
Syntax: REGEXP_REPLACE(string, pattern, replacement [, flags])
 */
-- P*stgr*SQL
SELECT
    REGEXP_REPLACE ('PostgreSQL', '[aeiou]', '*') AS result;

/* REGEXP_MATCHES(string, pattern [, flags])
Description: Returns an array of all matches of a regular expression in a string.
Syntax: REGEXP_MATCHES(string, pattern [, flags])
 */
-- {o}
SELECT
    REGEXP_MATCHES ('PostgreSQL', '[aeiou]+') AS result;

/* SPLIT_PART(string, delimiter, position)
Description: Splits a string on a delimiter and returns the specified part (1-based index).
Syntax: SPLIT_PART(string, delimiter, position)
 */
-- two
SELECT
    SPLIT_PART ('one,two,three', ',', 2) AS result;

/* REPEAT(string, n)
Description: Repeats a string n times.
Syntax: REPEAT(string, n)
 */
-- HiHiHi
SELECT
    REPEAT ('Hi', 3) AS result;

/* REVERSE(string)
Description: Reverses the characters in a string.
Syntax: REVERSE(string)
 */
-- LQSergtsoP
SELECT
    REVERSE ('PostgreSQL') AS result;

/* TO_ASCII(string [, encoding])
Description: Converts a string to ASCII by replacing non-ASCII characters with their closest ASCII equivalents.
Syntax: TO_ASCII(string [, encoding])
 */
-- cafe
SELECT
    TO_ASCII ('café') AS result;

/* OVERLAY(string PLACING newstring FROM start [FOR length])
Description: Replaces a substring in a string with a new string starting at a specified position for a given length.
Syntax: OVERLAY(string PLACING newstring FROM start [FOR length])
 */
-- PostgreXYZ
SELECT
    OVERLAY(
        'PostgreSQL' PLACING 'XYZ'
        FROM
            8 FOR 3
    ) AS result;

/* QUOTE_LITERAL(string)
Description: Escapes a string to make it a valid SQL string literal.
Syntax: QUOTE_LITERAL(string)
 */
-- 'It''s a test'
SELECT
    QUOTE_LITERAL ('It''s a test') AS result;

/* QUOTE_NULLABLE(string)
Description: Escapes a string as a literal, returning NULL if the input is NULL.
Syntax: QUOTE_NULLABLE(string)
 */
-- NULL
SELECT
    QUOTE_NULLABLE (NULL) AS result;

------------------------------------------------------------------------------------------------
/* NOTES */
-- Case Sensitivity: Most string functions in PostgreSQL are case-sensitive (e.g., POSITION, REPLACE).
-- NULL Handling: Functions like CONCAT and CONCAT_WS ignore NULL values, while the || operator returns NULL if any operand is NULL.
-- Regular Expressions: Functions like REGEXP_REPLACE and REGEXP_MATCHES support POSIX regular expressions, which are powerful for pattern matching.
-- Encoding: Some functions (e.g., TO_ASCII) depend on the database’s encoding settings.