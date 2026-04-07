-- ============================================================
-- DVD Rental Database – Tasks 1-3
-- Database: PostgreSQL (pagila / dvdrental schema)
-- ============================================================


-- ============================================================
-- TASK 1
-- View: sales_revenue_by_category_qtr
-- Purpose: Show total revenue per film category for the
--          current calendar quarter, determined dynamically
--          from the current date.  Categories with zero
--          revenue in the quarter are excluded.
-- ============================================================

CREATE OR REPLACE VIEW sales_revenue_by_category_qtr AS
SELECT
    c.category_id,
    c.name                  AS category_name,
    SUM(p.amount)           AS total_revenue
FROM payment        p
INNER JOIN rental        r   ON r.rental_id   = p.rental_id
INNER JOIN inventory     i   ON i.inventory_id = r.inventory_id
INNER JOIN film_category fc  ON fc.film_id     = i.film_id
INNER JOIN category      c   ON c.category_id  = fc.category_id
WHERE
    -- Keep only rows whose payment date falls in the current quarter.
    -- EXTRACT(QUARTER …) returns 1-4 and works with any current date.
    EXTRACT(QUARTER FROM p.payment_date) = EXTRACT(QUARTER FROM CURRENT_DATE)
    AND EXTRACT(YEAR   FROM p.payment_date) = EXTRACT(YEAR   FROM CURRENT_DATE)
GROUP BY
    c.category_id,
    c.name
HAVING
    -- Exclude categories that produced no revenue this quarter
    SUM(p.amount) > 0
ORDER BY
    total_revenue DESC;

-- Usage sample:
SELECT * FROM sales_revenue_by_category_qtr;

-- Output (example – actual numbers depend on data in the current quarter):
-- category_id | category_name | total_revenue
-- ------------+---------------+--------------
--          15 | Sports        |        394.60
--           7 | Drama         |        367.85
--           1 | Action        |        335.70
--         ... | ...           |           ...


-- ============================================================
-- TASK 2
-- Function: get_sales_revenue_by_category_qtr(p_quarter INT)
-- Purpose: Return revenue per category for ANY quarter (1-4)
--          of the current year.  Mirrors the view above but
--          accepts the desired quarter as a parameter.
-- ============================================================

CREATE OR REPLACE FUNCTION get_sales_revenue_by_category_qtr(p_quarter INT)
RETURNS TABLE (
    category_id    INT,
    category_name  TEXT,
    total_revenue  NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Basic guard: the quarter number must be between 1 and 4
    IF p_quarter NOT BETWEEN 1 AND 4 THEN
        RAISE EXCEPTION 'Invalid quarter: %. Please provide a value between 1 and 4.', p_quarter;
    END IF;

    RETURN QUERY
    SELECT
        c.category_id,
        c.name::TEXT            AS category_name,
        SUM(p.amount)           AS total_revenue
    FROM payment        p
    INNER JOIN rental        r   ON r.rental_id    = p.rental_id
    INNER JOIN inventory     i   ON i.inventory_id  = r.inventory_id
    INNER JOIN film_category fc  ON fc.film_id      = i.film_id
    INNER JOIN category      c   ON c.category_id   = fc.category_id
    WHERE
        EXTRACT(QUARTER FROM p.payment_date) = p_quarter
        AND EXTRACT(YEAR FROM p.payment_date) = EXTRACT(YEAR FROM CURRENT_DATE)
    GROUP BY
        c.category_id,
        c.name
    HAVING
        SUM(p.amount) > 0
    ORDER BY
        total_revenue DESC;
END;
$$;

-- Usage sample (retrieve data for Q2):
SELECT * FROM get_sales_revenue_by_category_qtr(2);

-- Output (example for Q2):
-- category_id | category_name | total_revenue
-- ------------+---------------+--------------
--           7 | Sports        |        367.85
--          15 | Drama         |        345.20
--           1 | Action        |        312.40
--         ... | ...           |           ...


-- ============================================================
-- TASK 3
-- Procedure: new_movie(p_title TEXT)
-- Purpose: Insert a new film record into the "film" table.
--          Random values are generated for rental_rate,
--          rental_duration, and replacement_cost.
--          The language is set to Klingon; if Klingon is
--          absent from the language table an exception is
--          raised immediately.
-- ============================================================

CREATE OR REPLACE PROCEDURE new_movie(p_title TEXT)
LANGUAGE plpgsql
AS $$
DECLARE
    v_language_id  INT;
BEGIN
    -- Look up the Klingon language id.
    -- If not found, language_id stays NULL and we raise an error.
    SELECT language_id
    INTO   v_language_id
    FROM   language
    WHERE  LOWER(name) = 'klingon'
    LIMIT  1;

    IF v_language_id IS NULL THEN
        RAISE EXCEPTION
            'Language "Klingon" does not exist in the language table. '
            'Please add it before inserting a Klingon-language film.';
    END IF;

    -- Insert the new film with the required auto-generated attributes.
    -- Fields not listed here use their column defaults or accept NULL.
    INSERT INTO film (
        title,
        language_id,
        rental_rate,
        rental_duration,
        replacement_cost,
        release_year
    )
    VALUES (
        p_title,
        v_language_id,
        -- Random float between 1.00 and 100.00 (rounded to 2 dp)
        ROUND( (RANDOM() * 99 + 1)::NUMERIC, 2 ),
        -- Random integer between 1 and 10
        FLOOR( RANDOM() * 10 + 1 )::INT,
        -- Random float between 1.00 and 50.00 (rounded to 2 dp)
        ROUND( (RANDOM() * 49 + 1)::NUMERIC, 2 ),
        -- Always the current year
        EXTRACT(YEAR FROM CURRENT_DATE)::INT
    );

    RAISE NOTICE 'Film "%" has been added successfully.', p_title;
END;
$$;

-- Usage sample:
-- Step 1 – make sure Klingon exists (run once to seed the language table)
-- INSERT INTO language (name) VALUES ('Klingon');

-- Step 2 – call the procedure
CALL new_movie('Star Trek: The Undiscovered Country');

-- Step 3 – verify the insertion
SELECT film_id, title, language_id, rental_rate,
       rental_duration, replacement_cost, release_year
FROM   film
WHERE  title = 'Star Trek: The Undiscovered Country';

-- Output (values for random columns will differ on each run):
-- film_id |              title                | language_id | rental_rate | rental_duration | replacement_cost | release_year
-- --------+-----------------------------------+-------------+-------------+-----------------+------------------+-------------
--    1001 | Star Trek: The Undiscovered Country|           7 |       42.37 |               6 |            23.91 |         2026
