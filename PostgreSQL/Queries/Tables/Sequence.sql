-- Create Table orders
CREATE TABLE
    orders (id SERIAL PRIMARY KEY, info text);

-- Insert Records
INSERT INTO
    orders (info)
VALUES
    ('One'),
    ('Two'),
    ('Three');

-- Show Sequence Table Name If Exists
SELECT
    PG_GET_SERIAL_SEQUENCE ('public.orders', 'id');

-- Show Sequence Table
SELECT
    *
FROM
    public.orders_id_seq;

-- Restart Sequence
-- SETVAL('seq', v, false) sets the sequence so the next nextval() returns v. 
-- If you pass true instead, the next nextval() will return v + increment.
SELECT
    SETVAL ('public.orders_id_seq', 1, false);

-- Safely sync the sequence to the current max(id) (useful after bulk import):
-- Option A: set last_value = max(id) and mark is_called = true so next = max+1
SELECT
    SETVAL (
        PG_GET_SERIAL_SEQUENCE ('public.orders', 'id'),
        COALESCE(MAX(id), 0),
        true
    )
FROM
    public.orders;

-- Option B: set last_value = max(id)+1 and mark is_called = false so next = max+1
SELECT
    SETVAL (
        PG_GET_SERIAL_SEQUENCE ('public.orders', 'id'),
        COALESCE(MAX(id), 0) + 1,
        false
    )
FROM
    public.orders;

-- 💡 Tip: Don't include SERIAL or BIGSERIAL columns in the insert or update queries.