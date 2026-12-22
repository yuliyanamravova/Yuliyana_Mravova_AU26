--3. Create a physical database with a separate database and schema and give it an appropriate domain-related name
/*Create relationships between tables using primary and foreign keys. 
Create tables in the correct DDL order: parent tables before child tables to avoid foreign key errors
Use appropriate data types for each column and apply DEFAULT, STORED AS and GENERATED ALWAYS AS columns as required.*/

--Run CREATE DATABASE statement separately 
--CREATE DATABASE real_estate_agency;

--WE SET THE real_estate_agency DATABASE

CREATE SCHEMA IF NOT EXISTS agency;
SET search_path TO agency;


CREATE TABLE IF NOT EXISTS agency.property_types(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	name VARCHAR(100) UNIQUE NOT NULL,
	description TEXT 
);
CREATE TABLE IF NOT EXISTS agency.neighborhoods(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	city VARCHAR(100) NOT NULL,
	name VARCHAR(100) NOT NULL,
	average_price_sqm NUMERIC(10, 2),
	demand_index DECIMAL(4, 2)
);

CREATE TABLE IF NOT EXISTS agency.clients(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	first_name VARCHAR(50) NOT NULL,
	last_name VARCHAR(50) NOT NULL,
	email VARCHAR(150) UNIQUE NOT NULL,
	phone_num VARCHAR(15) UNIQUE NOT NULL,
	national_id VARCHAR(20) UNIQUE,
	created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS agency.employees(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	manager_id INT REFERENCES agency.employees(id) ON DELETE SET NULL,
	first_name VARCHAR(50) NOT NULL,
	last_name VARCHAR(50) NOT NULL,
	email VARCHAR(100) UNIQUE NOT NULL,
	phone_num VARCHAR(15) UNIQUE NOT NULL,
	role VARCHAR(20) NOT NULL,
	commission_rate NUMERIC(5, 2) NOT NULL CHECK (commission_rate BETWEEN 0 AND 100),
	hire_date DATE NOT NULL DEFAULT CURRENT_DATE,
	is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS agency.properties(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	neighborhood_id INT NOT NULL REFERENCES agency.neighborhoods(id),
	type_id INT NOT NULL REFERENCES agency.property_types(id),
	agent_id INT NOT NULL REFERENCES agency.employees(id),
	street_address TEXT NOT NULL,
	area NUMERIC(8, 2) NOT NULL CHECK (area > 0),
	construction_year SMALLINT NOT NULL 
		CHECK (construction_year BETWEEN 1800 AND 2100),
	rooms_count SMALLINT CHECK (rooms_count >= 0),
	current_price NUMERIC(12, 2) NOT NULL CHECK (current_price > 0),
	price_per_sqm NUMERIC(10, 2) GENERATED ALWAYS AS (ROUND (current_price / area, 2)) STORED,
	floor_number SMALLINT,
	listed_date DATE NOT NULL DEFAULT CURRENT_DATE,
	status VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE'
        CHECK (status IN ('AVAILABLE', 'RESERVED', 'SOLD', 'RENTED', 'WITHDRAWN')),
	listing_type VARCHAR(10) NOT NULL CHECK (listing_type IN ('SALE', 'RENT')),
	CONSTRAINT uq_properties_neighborhood_address UNIQUE (neighborhood_id, street_address)
);

CREATE TABLE IF NOT EXISTS agency.property_price_history(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	property_id INT NOT NULL REFERENCES agency.properties(id),
	old_price NUMERIC(12, 2) CHECK (old_price > 0),
	new_price NUMERIC(12, 2) NOT NULL CHECK (new_price > 0),
	changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
	change_reason VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS agency.property_owners(
	property_id INT NOT NULL REFERENCES agency.properties(id),
	client_id INT NOT NULL REFERENCES agency.clients(id),
	start_date DATE NOT NULL DEFAULT CURRENT_DATE,
	ownership_percentage NUMERIC(5, 2) NOT NULL DEFAULT 100.00 
		CHECK (ownership_percentage > 0 AND ownership_percentage <= 100),
	CONSTRAINT pk_property_owners PRIMARY KEY (property_id, client_id)
);

CREATE TABLE IF NOT EXISTS agency.transactions(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	client_id INT NOT NULL REFERENCES agency.clients(id),
	employee_id INT NOT NULL REFERENCES agency.employees(id),
	property_id INT NOT NULL REFERENCES agency.properties(id),
	transaction_type VARCHAR(10) NOT NULL, --CHECK in the next step
	transaction_date DATE NOT NULL DEFAULT CURRENT_DATE, -- CHECK in the next step
	amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
	lease_end_date DATE,
	commission_amount NUMERIC(10, 2) NOT NULL CHECK (commission_amount >= 0),
	CONSTRAINT chk_transactions_lease_dates
        CHECK (lease_end_date IS NULL OR lease_end_date > transaction_date)
);

CREATE TABLE IF NOT EXISTS agency.financial_records(
	id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	employee_id INT REFERENCES agency.employees(id) ON DELETE SET NULL,
	transaction_id INT REFERENCES agency.transactions(id) ON DELETE SET NULL, 
	record_type VARCHAR(10) NOT NULL CHECK (record_type IN ('INCOME', 'EXPENSE')),
	category VARCHAR(50), -- NOT NULL in next step
	amount NUMERIC(12, 2) NOT NULL, -- CHECK in the next step
	record_date DATE NOT NULL DEFAULT CURRENT_DATE,
	description TEXT
);

/*Use ALTER TABLE to add at least 5 check constraints across the tables to restrict certain values.
Give meaningful names to your CHECK constraints. */

--For the following examples I added a DROP CONSTRAINT IF EXISTS so that the script can be re-executed safely

--date to be inserted, which must be greater than January 1, 2026
ALTER TABLE agency.transactions 
	DROP CONSTRAINT IF EXISTS chk_transaction_date_after_2026;

ALTER TABLE agency.transactions 
	ADD CONSTRAINT chk_transaction_date_after_2026
	CHECK (transaction_date > DATE '2026-01-01');

--inserted measured value that cannot be negative	
ALTER TABLE agency.financial_records 
	DROP CONSTRAINT IF EXISTS chk_financial_records_non_negative_amount;

ALTER TABLE agency.financial_records 
	ADD CONSTRAINT chk_financial_records_non_negative_amount
	CHECK (amount > 0);

--inserted value that can only be a specific value	
ALTER TABLE agency.transactions 
	DROP CONSTRAINT IF EXISTS chk_transactions_valid_type;

ALTER TABLE agency.transactions 
	ADD CONSTRAINT chk_transactions_valid_type
	CHECK (transaction_type IN ('SALE', 'RENT'));
	
--unique	
ALTER TABLE agency.neighborhoods 
	DROP CONSTRAINT IF EXISTS uniq_neighborhood_city_name;

ALTER TABLE agency.neighborhoods 
	ADD CONSTRAINT uniq_neighborhood_city_name 
	UNIQUE (city, name);
	
--not null
ALTER TABLE agency.financial_records 
	ALTER COLUMN category SET NOT NULL;


CREATE UNIQUE INDEX IF NOT EXISTS uq_property_types_name_ci
    ON agency.property_types (LOWER(name));

CREATE UNIQUE INDEX IF NOT EXISTS uq_neighborhoods_city_name_ci
    ON agency.neighborhoods (LOWER(city), LOWER(name));

CREATE UNIQUE INDEX IF NOT EXISTS uq_clients_email_ci
    ON agency.clients (LOWER(email));

CREATE UNIQUE INDEX IF NOT EXISTS uq_employees_email_ci
    ON agency.employees (LOWER(email));

CREATE UNIQUE INDEX IF NOT EXISTS uq_properties_neighborhood_street_ci
    ON agency.properties (neighborhood_id, LOWER(street_address));


--4. Populate the tables with the sample data generated, 
--ensuring each table has at least 6+ rows (for a total of 36+ rows in all the tables) 
--for the last 3 months.

/*Create DML scripts for insert your data. 
Ensure that the DML scripts do not include values for surrogate keys, 
as these keys should be generated by the database during runtime. 
Avoid hardcoding values where possible
Also, ensure that any DEFAULT values required are specified appropriately in the DML scripts
These DML scripts should be designed to successfully adhere to all previously defined constraints*/


INSERT INTO agency.property_types (name, description)
SELECT v.name, v.description
FROM (VALUES
    ('Apartment', 'Residential unit within a multi-family building'),
    ('House', 'Detached or semi-detached single-family residential building'),
    ('Penthouse', 'Top-floor luxury residential apartment with terrace'),
    ('Office', 'Workspace suited for corporate or agency purposes'),
    ('Retail Space', 'Ground-floor premises for shops/showrooms'),
    ('Land Plot', 'Regulated or agricultural land parcel for development')
) AS v(name, description)
WHERE NOT EXISTS (
    SELECT 1 FROM agency.property_types pt
    WHERE LOWER(pt.name) = LOWER(v.name)
);


INSERT INTO agency.neighborhoods (city, name, average_price_sqm, demand_index)
SELECT v.city, v.name, v.average_price_sqm, v.demand_index
FROM (VALUES
    ('Sofia', 'Lozenets', 2650.00, 9.20),
    ('Sofia', 'Iztok', 2500.00, 8.90),
    ('Sofia', 'Vitosha', 1950.00, 8.10),
    ('Sofia', 'Center', 2800.00, 9.50),
    ('Plovdiv', 'Kapana', 1850.00, 8.70),
    ('Varna', 'Sea Garden', 2300.00, 9.00)
) AS v(city, name, average_price_sqm, demand_index)
WHERE NOT EXISTS (
    SELECT 1 FROM agency.neighborhoods n
    WHERE LOWER(n.city) = LOWER(v.city)
      AND LOWER(n.name) = LOWER(v.name)
);


INSERT INTO agency.clients (first_name, last_name, email, phone_num, national_id, created_at)
VALUES 
	('Elena', 'Georgieva', 'elena.georgieva@mail.bg', '+359888111001', '8805124510', TIMESTAMP WITH TIME ZONE '2026-09-06 10:00:00+03'),
    ('Dimitar', 'Stoyanov', 'dimitar.stoyanov@mail.bg', '+359888111002', '8209236721', TIMESTAMP WITH TIME ZONE '2026-09-14 10:15:00+03'),
    ('Mariya', 'Nikolova', 'mariya.nikolova@mail.bg', '+359888111003', '9103141289', TIMESTAMP WITH TIME ZONE '2026-09-25 14:30:00+03'),
    ('Georgi', 'Kolev', 'georgi.kolev@mail.bg', '+359888111004', '7911053340', TIMESTAMP WITH TIME ZONE '2026-10-08 09:45:00+03'),
    ('Viktoriya', 'Petrova', 'viktoriya.petrova@mail.bg', '+359888111005', '9407198812', TIMESTAMP WITH TIME ZONE '2026-10-21 16:20:00+03'),
    ('Aleksandar', 'Marinov', 'aleksandar.marinov@mail.bg', '+359888111006', '8501305598', TIMESTAMP WITH TIME ZONE '2026-11-11 11:00:00+02'),
    ('Simona', 'Todorova', 'simona.todorova@mail.bg', '+359888111007', NULL, DEFAULT)
ON CONFLICT DO NOTHING;

INSERT INTO agency.employees (manager_id, first_name, last_name, email, phone_num, role, commission_rate, hire_date, is_active)
VALUES
    (NULL, 'Nikolay', 'Ivanov', 'n.ivanov@realestate.bg', '+359899200001', 'Managing Director', 15.00, DATE '2026-09-04', DEFAULT)
ON CONFLICT DO NOTHING;

INSERT INTO agency.employees (manager_id, first_name, last_name, email, phone_num, role, commission_rate, hire_date, is_active)
SELECT 
	empl.id,
	new_employees.first_name,
	new_employees.last_name,
	new_employees.email,
	new_employees.phone_num,
	new_employees."role",
	new_employees.commission_rate,
	new_employees.hire_date,
	new_employees.is_active 
FROM (
	VALUES 
		('Teodora', 'Hristova', 't.hristova@realestate.bg', '+359899200002', 'Senior Broker', 35.00, DATE '2026-09-07', TRUE),
        ('Stefan', 'Dimitrov', 's.dimitrov@realestate.bg', '+359899200003', 'Senior Broker', 35.00, DATE '2026-09-16', TRUE),
        ('Kalina', 'Vasileva', 'k.vasileva@realestate.bg', '+359899200004', 'Sales Agent', 25.00, DATE '2026-10-01', TRUE),
        ('Martin', 'Popov', 'm.popov@realestate.bg', '+359899200005', 'Rental Specialist', 25.00, DATE '2026-10-15', TRUE),
        ('Ralitsa', 'Angelova', 'r.angelova@realestate.bg', '+359899200006', 'Junior Agent', 20.00, DATE '2026-11-02', TRUE)
) AS new_employees(first_name, last_name, email, phone_num, role, commission_rate, hire_date, is_active)
CROSS JOIN agency.employees empl
WHERE empl.email = 'n.ivanov@realestate.bg'
ON CONFLICT DO NOTHING;

INSERT INTO agency.properties (neighborhood_id, type_id, agent_id, 
	street_address, area, construction_year, rooms_count, current_price, 
	floor_number, listed_date, status, listing_type
)
SELECT 
	n.id,
	pt.id,
	e.id,
	prop.street_address,
	prop.area,
	prop.construction_year,
	prop.rooms_count,
	prop.current_price,
	prop.floor_number,
	prop.listed_date,
	prop.status,
	prop.listing_type
FROM (
	VALUES
		('Sofia', 'Lozenets', 'Apartment', 't.hristova@realestate.bg', '14 Zlatovrah St, Apt 6', 92.50, 2021, 3, 245000.00, 3, DATE '2026-09-10', 'SOLD', 'SALE'),
        ('Sofia', 'Iztok', 'Apartment', 's.dimitrov@realestate.bg', '28 Frederic Joliot-Curie St, Apt 11', 110.00, 2019, 4, 275000.00, 5, DATE '2026-09-22', 'AVAILABLE', 'SALE'),
        ('Sofia', 'Center', 'Office', 's.dimitrov@realestate.bg', '45 Vitosha Blvd, Floor 2', 145.00, 2015, 5, 2200.00, 2, DATE '2026-10-05', 'RENTED', 'RENT'),
        ('Sofia', 'Vitosha', 'House', 'k.vasileva@realestate.bg', '9 Simeonovsko Shose Ln', 240.00, 2023, 6, 480000.00, NULL, DATE '2026-10-18', 'SOLD', 'SALE'),
        ('Plovdiv', 'Kapana', 'Retail Space', 'm.popov@realestate.bg', '12 Hristo Dyukmedzhiev St', 68.00, 1935, 2, 1350.00, 1, DATE '2026-11-03', 'RENTED', 'RENT'),
        ('Varna', 'Sea Garden', 'Penthouse', 't.hristova@realestate.bg', '3 Primorski Blvd, PH 1', 165.00, 2024, 4, 395000.00, 6, DATE '2026-11-16', 'SOLD', 'SALE'),
        ('Sofia', 'Lozenets', 'Apartment', 'r.angelova@realestate.bg', '7 Krum Popov St, Apt 2', 64.00, 2018, 2, 1100.00, 1, DATE '2026-11-28', 'RENTED', 'RENT')
) AS prop(city, neighborhood_name, type_name, agent_email, street_address, area, construction_year, rooms_count, current_price, 
	floor_number, listed_date, status, listing_type)
INNER JOIN agency.neighborhoods n ON n.city = prop.city AND n."name" = prop.neighborhood_name 
INNER JOIN agency.property_types pt ON pt."name" = prop.type_name 
INNER JOIN agency.employees e ON e.email = prop.agent_email 
ON CONFLICT DO NOTHING;


INSERT INTO agency.property_owners (property_id, client_id, start_date, ownership_percentage)
SELECT
	p.id,
	c.id,
	new_owners.start_date,
	new_owners.ownership_percentage 
FROM (
	VALUES
		('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 'elena.georgieva@mail.bg', DATE '2026-09-10', 50.00),
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 'dimitar.stoyanov@mail.bg', DATE '2026-09-10', 50.00),
        ('Sofia', 'Iztok', '28 Frederic Joliot-Curie St, Apt 11', 'mariya.nikolova@mail.bg', DATE '2026-09-22', 100.00),
        ('Sofia', 'Center', '45 Vitosha Blvd, Floor 2', 'georgi.kolev@mail.bg', DATE '2026-10-05', 100.00),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', 'viktoriya.petrova@mail.bg', DATE '2026-10-18', 60.00),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', 'aleksandar.marinov@mail.bg', DATE '2026-10-18', 40.00),
        ('Plovdiv', 'Kapana', '12 Hristo Dyukmedzhiev St', 'georgi.kolev@mail.bg', DATE '2026-11-03', 100.00),
        ('Varna', 'Sea Garden', '3 Primorski Blvd, PH 1', 'elena.georgieva@mail.bg', DATE '2026-11-16', 100.00)
) AS new_owners(city, neighborhood, street, client_email, start_date, ownership_percentage)
INNER JOIN agency.neighborhoods n ON n.city = new_owners.city AND n."name" = new_owners.neighborhood 
INNER JOIN agency.properties p ON n.id = p.neighborhood_id AND new_owners.street = p.street_address 
INNER JOIN agency.clients c ON c.email = new_owners.client_email  
ON CONFLICT (property_id, client_id) DO NOTHING;



INSERT INTO agency.property_price_history (property_id, old_price, new_price, changed_at, change_reason)
SELECT
    p.id,
    new_records.old_price,
    new_records.new_price,
    new_records.changed_at,
    new_records.change_reason
FROM (
    VALUES
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', NULL, 255000.00, TIMESTAMP WITH TIME ZONE '2026-09-10 10:00:00+03', 'Initial Listing'),
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 255000.00, 245000.00, TIMESTAMP WITH TIME ZONE '2026-09-20 15:30:00+03', 'Seller Price Adjustment'),
        ('Sofia', 'Iztok', '28 Frederic Joliot-Curie St, Apt 11', NULL, 275000.00, TIMESTAMP WITH TIME ZONE '2026-09-22 11:00:00+03', 'Initial Listing'),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', NULL, 495000.00, TIMESTAMP WITH TIME ZONE '2026-10-18 09:30:00+03', 'Initial Listing'),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', 495000.00, 480000.00, TIMESTAMP WITH TIME ZONE '2026-10-29 17:00:00+02', 'Autumn Market Correction'),
        ('Varna', 'Sea Garden', '3 Primorski Blvd, PH 1', NULL, 395000.00, TIMESTAMP WITH TIME ZONE '2026-11-16 12:15:00+02', 'Initial Listing')
) AS new_records(city, neighborhood, street, old_price, new_price, changed_at, change_reason)
INNER JOIN agency.neighborhoods n ON n.city = new_records.city AND n."name" = new_records.neighborhood 
INNER JOIN agency.properties p ON n.id = p.neighborhood_id AND new_records.street = p.street_address 
WHERE NOT EXISTS (
    SELECT 1
    FROM agency.property_price_history pph
    WHERE pph.property_id = p.id
      AND pph.new_price = new_records.new_price
      AND pph.changed_at = new_records.changed_at
);



INSERT INTO agency.transactions (
    client_id, employee_id, property_id, transaction_type,
    transaction_date, amount, lease_end_date, commission_amount
)
SELECT
    c.id,
    e.id,
    p.id,
    new_tx.transaction_type,
    new_tx.transaction_date,
    new_tx.amount,
    new_tx.lease_end_date,
    new_tx.commission_amount
FROM (
    VALUES
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 'aleksandar.marinov@mail.bg', 't.hristova@realestate.bg', 'SALE', DATE '2026-09-28', 242000.00, NULL, 7260.00),
        ('Sofia', 'Center', '45 Vitosha Blvd, Floor 2', 'simona.todorova@mail.bg', 's.dimitrov@realestate.bg', 'RENT', DATE '2026-10-14', 2100.00, DATE '2028-10-14', 1050.00),
        ('Plovdiv', 'Kapana', '12 Hristo Dyukmedzhiev St', 'dimitar.stoyanov@mail.bg', 'm.popov@realestate.bg', 'RENT', DATE '2026-11-09', 1300.00, DATE '2027-11-09', 650.00),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', 'mariya.nikolova@mail.bg', 'k.vasileva@realestate.bg', 'SALE', DATE '2026-11-15', 475000.00, NULL, 14250.00),
        ('Varna', 'Sea Garden', '3 Primorski Blvd, PH 1', 'viktoriya.petrova@mail.bg', 't.hristova@realestate.bg', 'SALE', DATE '2026-11-25', 390000.00, NULL, 11700.00),
        ('Sofia', 'Lozenets', '7 Krum Popov St, Apt 2', 'georgi.kolev@mail.bg', 'r.angelova@realestate.bg', 'RENT', DATE '2026-12-01', 1100.00, DATE '2027-12-01', 550.00)
) AS new_tx(city, neighborhood, street, client_email, agent_email, transaction_type, transaction_date, amount, lease_end_date, commission_amount)
INNER JOIN agency.neighborhoods n ON n.city = new_tx.city AND n."name" = new_tx.neighborhood
INNER JOIN agency.properties p ON n.id = p.neighborhood_id AND new_tx.street = p.street_address
INNER JOIN agency.clients c ON c.email = new_tx.client_email
INNER JOIN agency.employees e ON e.email = new_tx.agent_email
WHERE NOT EXISTS (
    SELECT 1
    FROM agency.transactions t
    WHERE t.property_id = p.id
      AND t.client_id = c.id
      AND t.transaction_date = new_tx.transaction_date
);


INSERT INTO agency.financial_records (
    employee_id, transaction_id, record_type, category, amount, record_date, description
)
SELECT
    e.id,
    t.id,
    new_fin.record_type,
    new_fin.category,
    new_fin.amount,
    new_fin.record_date,
    new_fin.description
FROM (
    VALUES
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 't.hristova@realestate.bg', DATE '2026-09-28', 'INCOME', 'Sales Commission', 7260.00, DATE '2026-09-29', 'Agency commission from Zlatovrah apartment sale'),
        ('Sofia', 'Center', '45 Vitosha Blvd, Floor 2', 's.dimitrov@realestate.bg', DATE '2026-10-14', 'INCOME', 'Rental Commission', 1050.00, DATE '2026-10-15', 'Agency commission from Vitosha Blvd office lease'),
        ('Plovdiv', 'Kapana', '12 Hristo Dyukmedzhiev St', 'm.popov@realestate.bg', DATE '2026-11-09', 'INCOME', 'Rental Commission', 650.00, DATE '2026-11-10', 'Agency commission from Kapana retail lease'),
        ('Sofia', 'Vitosha', '9 Simeonovsko Shose Ln', 'k.vasileva@realestate.bg', DATE '2026-11-15', 'INCOME', 'Sales Commission', 14250.00, DATE '2026-11-16', 'Agency commission from Vitosha house sale'),
        ('Sofia', 'Lozenets', '14 Zlatovrah St, Apt 6', 't.hristova@realestate.bg', DATE '2026-09-28', 'EXPENSE', 'Agent Payout', 2541.00, DATE '2026-10-02', '35% broker commission payout to Teodora Hristova'),
        (NULL, NULL, NULL, NULL, NULL, 'EXPENSE', 'Office Rent', 1800.00, DATE '2026-11-01', 'Monthly central office lease payment'),
        (NULL, NULL, NULL, NULL, NULL, 'EXPENSE', 'Marketing', 620.00, DATE '2026-12-01', 'Online real estate portal featured listings campaign')
) AS new_fin(city, neighborhood, street, agent_email, tx_date, record_type, category, amount, record_date, description)
LEFT JOIN agency.employees e ON e.email = new_fin.agent_email
LEFT JOIN agency.neighborhoods n ON n.city = new_fin.city AND n."name" = new_fin.neighborhood
LEFT JOIN agency.properties p ON n.id = p.neighborhood_id AND new_fin.street = p.street_address
LEFT JOIN agency.transactions t ON t.property_id = p.id AND t.transaction_date = new_fin.tx_date
WHERE NOT EXISTS (
    SELECT 1
    FROM agency.financial_records fr
    WHERE fr.category = new_fin.category
      AND fr.amount = new_fin.amount
      AND fr.record_date = new_fin.record_date
      AND fr.description = new_fin.description
);


--5. Create the following functions.
--5.1 Create a function that updates data in one of your tables. 
/*This function should take the following input arguments:
	-The primary key value of the row you want to update
	-The name of the column you want to update
	-The new value you want to set for the specified column

This function should be designed to modify the specified row in the table, 
updating the specified column with the new value.*/


CREATE OR REPLACE FUNCTION agency.update_property_field(
	property_id INT,
	column_name TEXT,
	new_value TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
	CASE LOWER(TRIM(column_name))
		WHEN 'street_address' 	THEN UPDATE agency.properties SET street_address = new_value 				WHERE id = property_id;
		WHEN 'area' 			THEN UPDATE agency.properties SET area = new_value::NUMERIC					WHERE id = property_id;
		WHEN 'construction_year'THEN UPDATE agency.properties SET construction_year = new_value::SMALLINT 	WHERE id = property_id;
		WHEN 'rooms_count'		THEN UPDATE agency.properties SET rooms_count = new_value::SMALLINT 		WHERE id = property_id;
		WHEN 'current_price'	THEN UPDATE agency.properties SET current_price = new_value::NUMERIC 		WHERE id = property_id;
		WHEN 'floor_number' 	THEN UPDATE agency.properties SET floor_number = new_value::SMALLINT		WHERE id = property_id;
		WHEN 'listed_date' 		THEN UPDATE agency.properties SET listed_date = new_value::DATE 			WHERE id = property_id;
		WHEN 'status'			THEN UPDATE agency.properties SET status = new_value 						WHERE id = property_id;
		WHEN 'listing_type'		THEN UPDATE agency.properties SET listing_type = new_value 					WHERE id = property_id;
		ELSE
			RAISE EXCEPTION 'Invalid or non-updatable column: %', column_name;
	END CASE;
	
	IF NOT FOUND THEN
		RAISE EXCEPTION 'Property with id % not found', property_id;
	END IF;
END;
$$;

-- POSITIVE: valid price update
SELECT agency.update_property_field(
    (SELECT p.id FROM agency.properties p
     JOIN agency.neighborhoods n ON p.neighborhood_id = n.id
     WHERE LOWER(n.city) = 'sofia' AND LOWER(n.name) = 'iztok'
       AND LOWER(p.street_address) = LOWER('28 Frederic Joliot-Curie St, Apt 11')),
    'current_price',
    '269000.00'
);

-- NEGATIVE: protected/generated column (Expected: Invalid or non-updatable column)
-- SELECT agency.update_property_field(1, 'price_per_sqm', '5000.00');


--5.2 Create a function that adds a new transaction to your transaction table. 
/*You can define the input arguments and output format. 
Make sure all transaction attributes can be set with the function (via their natural keys). 
The function does not need to return a value but should confirm the successful insertion of the new transaction.*/

CREATE OR REPLACE FUNCTION agency.new_transaction(
	client_email VARCHAR,
	employee_email VARCHAR,
	property_city VARCHAR,
	property_neighborhood VARCHAR,
	property_street TEXT,
	trans_type VARCHAR,
	trans_date DATE,
	trans_amount NUMERIC,
	trans_lease_end_date DATE,
	trans_commission NUMERIC
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
	n_client_id INT;
	n_employee_id INT;
	n_property_id INT;
	n_neighborhood_id INT;
	new_trans_id INT;
BEGIN
	SELECT id INTO n_client_id
	FROM agency.clients c
	WHERE LOWER(c.email) = LOWER(client_email);
	
	IF n_client_id IS NULL THEN
		RAISE EXCEPTION 'Client with email % not found', client_email;
	END IF;
	
	SELECT id INTO n_employee_id
	FROM agency.employees e
	WHERE LOWER(e.email) = LOWER(employee_email);
	
	IF n_employee_id IS NULL THEN
		RAISE EXCEPTION 'Employee with email % not found', employee_email;
	END IF;
	
	SELECT id INTO n_neighborhood_id
	FROM agency.neighborhoods n
	WHERE LOWER(n.city) = LOWER(property_city)
	  AND LOWER(n."name") = LOWER(property_neighborhood);
	
	IF n_neighborhood_id IS NULL THEN
		RAISE EXCEPTION 'Neighborhood % in city % not found', property_neighborhood, property_city;
	END IF;
	
	SELECT p.id INTO n_property_id
	FROM agency.properties p
	WHERE p.neighborhood_id = n_neighborhood_id
	  AND LOWER(p.street_address) = LOWER(property_street);
	
	IF n_property_id IS NULL THEN
		RAISE EXCEPTION 'Property with address % in city % not found', property_street, property_city;
	END IF;
	
	IF EXISTS (
		SELECT 1
		FROM agency.transactions t
		WHERE t.client_id = n_client_id
			AND t.employee_id = n_employee_id
			AND t.property_id = n_property_id
			AND t.transaction_date = trans_date
	) THEN
		RAISE NOTICE 'Transaction already exists for property %, client % and employee %', n_property_id, n_client_id, n_employee_id;
		RETURN;
	END IF;

	
	INSERT INTO agency.transactions (
	    client_id, employee_id, property_id, transaction_type,
	    transaction_date, amount, lease_end_date, commission_amount
	)
	VALUES (
		n_client_id, n_employee_id, n_property_id, trans_type,
	    trans_date, trans_amount, trans_lease_end_date, trans_commission
	)
	RETURNING id INTO new_trans_id;
	
	RAISE NOTICE 'Transaction with id: % is succesfully made.', new_trans_id;
	
END;
$$;

-- POSITIVE: valid SALE transaction
SELECT agency.new_transaction(
    'simona.todorova@mail.bg', 's.dimitrov@realestate.bg',
    'Sofia', 'Iztok', '28 Frederic Joliot-Curie St, Apt 11',
    'SALE', DATE '2026-12-04', 270000.00, NULL, 8100.00
);

-- NEGATIVE: non-existent client (Expected: Client with email ... not found)
-- SELECT agency.new_transaction('wrong@mail.bg', 's.dimitrov@realestate.bg', 'Sofia', 'Iztok', '28 Frederic Joliot-Curie St, Apt 11', 'SALE', DATE '2026-12-04', 270000.00, NULL, 8100.00);

-- NEGATIVE: lease_end_date before transaction_date (Expected: violates chk_transactions_lease_dates)
-- SELECT agency.new_transaction('simona.todorova@mail.bg', 's.dimitrov@realestate.bg', 'Sofia', 'Iztok', '28 Frederic Joliot-Curie St, Apt 11', 'RENT', DATE '2026-12-10', 1400.00, DATE '2026-12-01', 700.00);

-- 6. Create a view that presents analytics for the most recently added quarter in your database. 
--Ensure that the result excludes irrelevant fields such as surrogate keys and duplicate entries.
CREATE OR REPLACE VIEW agency.latest_quarter_analytics AS
WITH latest_period AS (
    SELECT
        EXTRACT(YEAR FROM MAX(transaction_date))::INT AS target_year,
        EXTRACT(QUARTER FROM MAX(transaction_date))::INT AS target_quarter
    FROM agency.transactions
)
SELECT
    lp.target_year AS report_year,
    'Q' || lp.target_quarter AS report_quarter,
    n.city,
    n."name" AS neighborhood,
    pt."name" AS property_type,
    t.transaction_type,
    COUNT(t.id) AS total_transactions,
    COUNT(DISTINCT p.id) AS unique_properties_transacted,
    SUM(t.amount) AS total_deal_volume,
    ROUND(AVG(t.amount), 2) AS avg_deal_amount,
    ROUND(AVG(p.price_per_sqm), 2) AS avg_listing_price_per_sqm,
    SUM(t.commission_amount) AS total_commission_earned
FROM agency.transactions t
CROSS JOIN latest_period lp
INNER JOIN agency.properties p ON t.property_id = p.id
INNER JOIN agency.neighborhoods n ON p.neighborhood_id = n.id
INNER JOIN agency.property_types pt ON p.type_id = pt.id
WHERE EXTRACT(YEAR FROM t.transaction_date)::INT = lp.target_year
  AND EXTRACT(QUARTER FROM t.transaction_date)::INT = lp.target_quarter
GROUP BY
    lp.target_year,
    lp.target_quarter,
    n.city,
    n."name",
    pt."name",
    t.transaction_type
ORDER BY
    total_commission_earned DESC,
    n.city,
    n."name";

--7. Create a read-only role for the manager. 
/*This role should have permission to perform SELECT queries on the database tables, 
and also be able to log in. 
Please ensure that you adhere to best practices for database security when defining this role*/


DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'manager_readonly') THEN
        CREATE ROLE manager_readonly
            NOLOGIN
            NOSUPERUSER
            NOCREATEDB
            NOCREATEROLE
            NOREPLICATION;
    END IF;
END
$$;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'n_ivanov') THEN
        CREATE ROLE n_ivanov
            LOGIN
            PASSWORD 'IvAnOv_nNn!'
            NOSUPERUSER
            NOCREATEDB
            NOCREATEROLE
            NOREPLICATION
            CONNECTION LIMIT 5;
    END IF;
END
$$;

GRANT manager_readonly TO n_ivanov;

REVOKE CREATE ON SCHEMA agency FROM PUBLIC;

GRANT CONNECT ON DATABASE real_estate_agency TO manager_readonly;
GRANT USAGE ON SCHEMA agency TO manager_readonly;

GRANT SELECT ON ALL TABLES IN SCHEMA agency TO manager_readonly;

ALTER DEFAULT PRIVILEGES IN SCHEMA agency
    GRANT SELECT ON TABLES TO manager_readonly;

ALTER ROLE n_ivanov SET search_path TO agency, public;





