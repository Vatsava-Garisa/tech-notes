/* ABS(x) */
-- Absolute Value
-- 5
SELECT
    ABS(-5);

/* CEILING(x) or CEIL(x) */
-- Smallest Integer >= x
-- 5
SELECT
    CEIL(4.2);

/* FLOOR(x) */
-- Largest Integer <= x
-- 4
SELECT
    FLOOR(4.9);

/* ROUND(x, n) */
-- Round to n Decimal Places
-- 4.57
SELECT
    ROUND(4.567, 2);

/* TRUNC(x, n) */
-- Truncate to n Decimal Places (No Rounding)
-- 4.56
SELECT
    TRUNC (4.567, 2);

/* SIGN(x) */
-- -1 if Negative, 0 if Zero, 1 if Positive
-- -1
SELECT
    SIGN (-42);