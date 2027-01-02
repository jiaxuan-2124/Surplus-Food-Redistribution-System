-- SecondPlate: Admin Sustainability Report
-- Module: Reporting and Analytics
--
-- Allows administrators to read system-wide records
-- required for Sustainability and SDG reporting.
--
-- Depends on the existing public.is_admin() function.

BEGIN;

-- 1. Administrator access to all reservations.
DROP POLICY IF EXISTS "Admins can view all reservations"
ON public.reservations;

CREATE POLICY "Admins can view all reservations"
ON public.reservations
FOR SELECT
TO authenticated
USING (public.is_admin());


-- 2. Administrator access to all payments.
DROP POLICY IF EXISTS "Admins can view all payments"
ON public.payment;

CREATE POLICY "Admins can view all payments"
ON public.payment
FOR SELECT
TO authenticated
USING (public.is_admin());


-- 3. Administrator access to all pickup verifications.
DROP POLICY IF EXISTS "Admins can view all pickup verifications"
ON public.pick_up_verification;

CREATE POLICY "Admins can view all pickup verifications"
ON public.pick_up_verification
FOR SELECT
TO authenticated
USING (public.is_admin());

COMMIT;