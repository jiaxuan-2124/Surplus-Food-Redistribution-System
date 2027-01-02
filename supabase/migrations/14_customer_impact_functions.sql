-- =====================================================
-- SecondPlate: Customer Impact Module
-- Purpose: Retrieve merchant business names for
-- the authenticated customer's own reservations.
-- =====================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.get_customer_merchant_names()
RETURNS TABLE (
    merchant_id uuid,
    business_name text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT DISTINCT
        m.user_id AS merchant_id,
        m.business_name::text
    FROM public.reservations r
    JOIN public.food_listings f
        ON r.listing_id = f.listing_id
    JOIN public.merchants m
        ON f.merchant_id = m.user_id
    WHERE r.customer_id = auth.uid();
$$;

REVOKE ALL ON FUNCTION
    public.get_customer_merchant_names()
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    public.get_customer_merchant_names()
TO authenticated;

COMMIT;