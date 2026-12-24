/* PI() */
-- 3.14159265359
SELECT
    PI ();

/* RANDOM() */
-- Random number between 0 and 1
SELECT
    RANDOM ();

/* SETSEED(x) 
RANDOM() produces different numbers each time you call it.
If you call setseed() first with the same seed value, you will get the same sequence of numbers from RANDOM() — this is useful for reproducible results.
Different seeds produce different sequences.
 */
-- Set random seed (-1 to 1)
-- Set the seed
SELECT
    setseed (0.5);

-- Generate 5 random numbers
SELECT
    RANDOM (),
    RANDOM (),
    RANDOM (),
    RANDOM (),
    RANDOM ();