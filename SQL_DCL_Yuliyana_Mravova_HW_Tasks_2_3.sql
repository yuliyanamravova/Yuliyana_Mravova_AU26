--Task 2. Implement role-based authentication model for dvd_rental database
--Ensuring rerunnability with this block of code:
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_user WHERE usename = 'rentaluser') THEN
        REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM rentaluser;
        REVOKE ALL PRIVILEGES ON DATABASE dvdrental FROM rentaluser;
        DROP USER rentaluser;
    END IF;

    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'rental') THEN
        REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM rental;
        DROP GROUP rental;
    END IF;

    IF EXISTS (SELECT 1 FROM pg_catalog.pg_user WHERE usename = 'client_patricia_johnson') THEN
        REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM client_patricia_johnson;
        REVOKE ALL PRIVILEGES ON DATABASE dvdrental FROM client_patricia_johnson;
        DROP USER client_patricia_johnson;
    END IF;
END $$;


/*1.Create a new user with the username "rentaluser" 
and the password "rentalpassword". Give the user 
the ability to connect to the database but no other permissions.*/

CREATE USER rentaluser WITH PASSWORD 'rentalpassword';
GRANT CONNECT ON DATABASE dvdrental TO rentaluser;

--SET ROLE rentaluser;
--SELECT * FROM public."language" l;
--SQL Error [42501]: ERROR: permission denied for table language


/*2.Grant "rentaluser" permission allows reading data from the "customer" table. 
Сheck to make sure this permission works correctly: write a SQL query to select all customers.*/
RESET ROLE;
GRANT SELECT ON TABLE public.customer TO rentaluser;
SET ROLE rentaluser;
SELECT * FROM public.customer; --it works properly

--DELETE FROM public.customer WHERE customer_id = 1;
--SQL Error [42501]: ERROR: permission denied for table customer

/*3.Create a new user group called "rental" and add "rentaluser" to the group. */
RESET ROLE;
CREATE GROUP rental;
GRANT rental TO rentaluser;


/*4.Grant the "rental" group INSERT and UPDATE permissions for the "rental" table. 
Insert a new row and update one existing row in the "rental" table under that role. */
DELETE FROM public.rental WHERE rental_id = 99999;

GRANT INSERT, UPDATE ON TABLE public.rental TO rental;

SET ROLE rentaluser;

INSERT INTO public.rental (rental_id, rental_date, inventory_id, customer_id, return_date, staff_id)
VALUES (99999, CURRENT_TIMESTAMP, 1, 1, NULL, 1);

--we cannot update only one row if the role does not have a select permission for the rental_id
--UPDATE public.rental 
--SET return_date = now()
--WHERE rental_id = 99999;

RESET ROLE;

GRANT SELECT(rental_id) ON TABLE public.rental TO rental;

SET ROLE rentaluser;

UPDATE public.rental 
SET return_date = now()
WHERE rental_id = 99999;

--Denied check:
--DELETE FROM public.rental WHERE rental_id = 1;

/*5.Revoke the "rental" group's INSERT permission for the "rental" table. 
Try to insert new rows into the "rental" table make sure this action is denied.*/
RESET ROLE;

REVOKE INSERT ON TABLE public.rental FROM rental;

SET ROLE rental;

--Denied check:
--INSERT INTO public.rental (rental_id, rental_date, inventory_id, customer_id, return_date, staff_id)
--VALUES (10000000, CURRENT_TIMESTAMP, 1, 1, NULL, 1);
--SQL Error [42501]: ERROR: permission denied for table rental

/*6.Create a personalized role for any customer already existing in the dvd_rental database. 
The name of the role name must be client_{first_name}_{last_name} (omit curly brackets). 
The customer's payment and rental history must not be empty.*/ 

RESET ROLE;
SELECT 
	c.customer_id, 
	LOWER(c.first_name) AS first_name, 
	LOWER(c.last_name) AS last_name
FROM public.customer c 
WHERE 
	EXISTS( 
		SELECT 1 
		FROM public.payment p 
		WHERE p.customer_id = c.customer_id )
	AND EXISTS(
		SELECT 1
		FROM public.rental r 
		WHERE r.customer_id = c.customer_id )
LIMIT 1;

CREATE USER client_patricia_johnson;
SET ROLE client_patricia_johnson;

--Access denied:
--SELECT * FROM public.customer;
--SQL Error [42501]: ERROR: permission denied for table customer
	
/*For each permission change:
	Demonstrate both successful and denied access 
	Provide SQL query showing the error message when access is restricted*/



--Task 3. Implement row-level security
/*Read about row-level security (https://www.postgresql.org/docs/12/ddl-rowsecurity.html) 
Configure that role so that the customer can only access their own data in the "rental" and "payment" tables. 
Write a query to make sure this user sees only their own data and one to show zero rows or error
As a result you have to demonstrate:
access to allowed records 
denied access to other users’ records*/
RESET ROLE;
GRANT CONNECT ON DATABASE dvdrental TO client_patricia_johnson;
GRANT SELECT ON TABLE public.rental, public.payment, public.customer TO client_patricia_johnson;

ALTER TABLE public.rental ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS client_rental_policy ON public.rental;
CREATE POLICY client_rental_policy ON public.rental
    FOR SELECT
    TO client_patricia_johnson
    USING(
    	customer_id = (
    		SELECT c.customer_id
    		FROM public.customer c
    		WHERE 'client_' || LOWER(c.first_name) || '_' || LOWER(c.last_name) = current_user
    	)
    );

DROP POLICY IF EXISTS client_payment_policy ON public.payment;
CREATE POLICY client_payment_policy ON public.payment
    FOR SELECT
    TO client_patricia_johnson
    USING (
        customer_id = (
            SELECT c.customer_id
            FROM public.customer c
            WHERE 'client_' || LOWER(c.first_name) || '_' || LOWER(c.last_name) = current_user
        )
    );

SET ROLE client_patricia_johnson;
SELECT * FROM public.rental; 
SELECT * FROM public.payment;

--denied access

SELECT * FROM public.rental WHERE customer_id = 1;  -- Returns 0 rows (RLS silently filters out unauthorized rows)
SELECT * FROM public.payment WHERE customer_id = 1; -- Returns 0 rows

-- DELETE FROM public.payment WHERE customer_id = 2;
-- SQL Error [42501]: ERROR: permission denied for table payment






