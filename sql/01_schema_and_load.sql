-- ---------------------------------------------------------------
-- 1) CLEANUP & STRUCTURE
-- ---------------------------------------------------------------
DROP TABLE IF EXISTS driver_monthly_metrics, safety_incidents, delivery_events, 
    maintenance_records, fuel_purchases, trips, loads, routes, facilities, 
    customers, trailers, trucks, drivers CASCADE;

CREATE TABLE drivers (
    driver_id           TEXT PRIMARY KEY,
    first_name          TEXT,
    last_name           TEXT,
    hire_date           DATE,
    termination_date    DATE,
    license_number      TEXT,
    license_state       TEXT,
    date_of_birth       DATE,
    home_terminal       TEXT,
    employment_status   TEXT,
    cdl_class           TEXT,
    years_experience    INTEGER
);

CREATE TABLE trucks (
    truck_id                TEXT PRIMARY KEY,
    unit_number             INTEGER,
    make                    TEXT,
    model_year              INTEGER,
    vin                     TEXT,
    acquisition_date        DATE,
    acquisition_mileage     INTEGER,
    fuel_type               TEXT,
    tank_capacity_gallons   INTEGER,
    status                  TEXT,
    home_terminal           TEXT
);

CREATE TABLE trailers (
    trailer_id          TEXT PRIMARY KEY,
    trailer_number      INTEGER,
    trailer_type        TEXT,
    length_feet         INTEGER,
    model_year          INTEGER,
    vin                 TEXT,
    acquisition_date    DATE,
    status              TEXT,
    current_location    TEXT
);

CREATE TABLE customers (
    customer_id                TEXT PRIMARY KEY,
    customer_name               TEXT,
    customer_type                TEXT,
    credit_terms_days           INTEGER,
    primary_freight_type        TEXT,
    account_status               TEXT,
    contract_start_date         TEXT,  -- source is M/D/YYYY text, not ISO — see notes
    annual_revenue_potential     INTEGER
);

CREATE TABLE facilities (
    facility_id       TEXT PRIMARY KEY,
    facility_name     TEXT,
    facility_type     TEXT,
    city              TEXT,
    state             TEXT,
    latitude          NUMERIC,
    longitude         NUMERIC,
    dock_doors        INTEGER,
    operating_hours   TEXT
);

CREATE TABLE routes (
    route_id                TEXT PRIMARY KEY,
    origin_city             TEXT,
    origin_state            TEXT,
    destination_city        TEXT,
    destination_state       TEXT,
    typical_distance_miles  INTEGER,
    base_rate_per_mile      NUMERIC,
    fuel_surcharge_rate     NUMERIC,
    typical_transit_days    INTEGER
);

CREATE TABLE loads (
    load_id               TEXT PRIMARY KEY,
    customer_id           TEXT,
    route_id              TEXT,
    load_date             DATE,
    load_type             TEXT,
    weight_lbs            INTEGER,
    pieces                INTEGER,
    revenue               NUMERIC,
    fuel_surcharge        NUMERIC,
    accessorial_charges   INTEGER,
    load_status           TEXT,
    booking_type          TEXT
);

CREATE TABLE trips (
    trip_id                 TEXT PRIMARY KEY,
    load_id                 TEXT,
    driver_id               TEXT,
    truck_id                TEXT,
    trailer_id              TEXT,
    dispatch_date           DATE,
    actual_distance_miles   INTEGER,
    actual_duration_hours   NUMERIC,
    fuel_gallons_used       NUMERIC,
    average_mpg             NUMERIC,
    idle_time_hours         NUMERIC,
    trip_status             TEXT
);

CREATE TABLE fuel_purchases (
    fuel_purchase_id  TEXT PRIMARY KEY,
    trip_id           TEXT,
    truck_id          TEXT,
    driver_id         TEXT,   -- nullable; a few purchases have no driver recorded
    purchase_date     TIMESTAMP,
    location_city     TEXT,
    location_state    TEXT,
    gallons           NUMERIC,
    price_per_gallon  NUMERIC,
    total_cost        NUMERIC,
    fuel_card_number  TEXT
);

CREATE TABLE maintenance_records (
    maintenance_id        TEXT PRIMARY KEY,
    truck_id              TEXT,
    maintenance_date      DATE,
    maintenance_type      TEXT,
    odometer_reading      INTEGER,
    labor_hours           NUMERIC,
    labor_cost            NUMERIC,
    parts_cost            NUMERIC,
    total_cost            NUMERIC,
    facility_location     TEXT,
    downtime_hours        NUMERIC,
    service_description   TEXT
);

CREATE TABLE delivery_events (
    event_id             TEXT PRIMARY KEY,
    load_id              TEXT,
    trip_id              TEXT,
    event_type           TEXT,
    facility_id          TEXT,
    scheduled_datetime   TEXT,
    actual_datetime      text,
    detention_minutes    INTEGER,
    on_time_flag         BOOLEAN,
    location_city        TEXT,
    location_state       TEXT
);

CREATE TABLE safety_incidents (
    incident_id           TEXT PRIMARY KEY,
    trip_id               TEXT,
    truck_id              TEXT,
    driver_id             TEXT,
    incident_date         TIMESTAMP,
    incident_type         TEXT,
    location_city         TEXT,
    location_state        TEXT,
    at_fault_flag         BOOLEAN,
    injury_flag           BOOLEAN,
    vehicle_damage_cost   NUMERIC,
    cargo_damage_cost     NUMERIC,
    claim_amount          NUMERIC,
    preventable_flag      BOOLEAN,
    description           TEXT
);

CREATE TABLE driver_monthly_metrics (
    driver_id               TEXT,
    month                   DATE,
    trips_completed         INTEGER,
    total_miles             INTEGER,
    total_revenue           NUMERIC,
    average_mpg             NUMERIC,
    total_fuel_gallons      NUMERIC,
    on_time_delivery_rate   NUMERIC,
    average_idle_hours      NUMERIC,
    PRIMARY KEY (driver_id, month)
);

-- 2) LOAD DATA
-- ---------------------------------------------------------------
COPY drivers FROM 'D:/Project Trucking/drivers.csv' DELIMITER ',' CSV HEADER;
COPY trucks FROM 'D:/Project Trucking/trucks.csv' DELIMITER ',' CSV HEADER;
COPY trailers FROM 'D:/Project Trucking/trailers.csv' DELIMITER ',' CSV HEADER;
COPY customers FROM 'D:/Project Trucking/customers.csv' DELIMITER ',' CSV HEADER;
COPY facilities FROM 'D:/Project Trucking/facilities.csv' DELIMITER ',' CSV HEADER;
COPY routes FROM 'D:/Project Trucking/routes.csv' DELIMITER ',' CSV HEADER;
COPY loads FROM 'D:/Project Trucking/loads.csv' DELIMITER ',' CSV HEADER;
COPY trips FROM 'D:/Project Trucking/trips.csv' DELIMITER ',' CSV HEADER;
COPY fuel_purchases FROM 'D:/Project Trucking/fuel_purchases.csv' DELIMITER ',' CSV HEADER;
COPY maintenance_records FROM 'D:/Project Trucking/maintenance_records.csv' DELIMITER ',' CSV HEADER;
COPY delivery_events FROM 'D:/Project Trucking/delivery_events.csv' DELIMITER ',' CSV HEADER;
COPY safety_incidents FROM 'D:/Project Trucking/safety_incidents.csv' DELIMITER ',' CSV HEADER;
COPY driver_monthly_metrics FROM 'D:/Project Trucking/driver_monthly_metrics.csv' DELIMITER ',' CSV HEADER;
-- 2.1 Attempt recovery from fuel_purchases
UPDATE trips t
SET driver_id = COALESCE(t.driver_id, f.driver_id),
    truck_id = COALESCE(t.truck_id, f.truck_id)
FROM fuel_purchases f
WHERE t.trip_id = f.trip_id
  AND (t.driver_id IS NULL OR t.truck_id IS NULL);

-- 2.2 Attempt recovery from safety_incidents for anything still missing
UPDATE trips t
SET driver_id = COALESCE(t.driver_id, s.driver_id),
    truck_id = COALESCE(t.truck_id, s.truck_id)
FROM safety_incidents s
WHERE t.trip_id = s.trip_id
  AND (t.driver_id IS NULL OR t.truck_id IS NULL);

-- 3) Create Placeholder Records
INSERT INTO drivers (driver_id, first_name, last_name, employment_status) 
VALUES ('UNKNOWN_DRV', 'Unknown', 'Driver', 'Data Gap')
ON CONFLICT (driver_id) DO NOTHING;

INSERT INTO trucks (truck_id, make, status) 
VALUES ('UNKNOWN_TRK', 'Unknown', 'Data Gap')
ON CONFLICT (truck_id) DO NOTHING;

INSERT INTO trailers (trailer_id, trailer_type, status) 
VALUES ('UNKNOWN_TRL/BOBTAIL', 'Unknown', 'Data Gap')
ON CONFLICT (trailer_id) DO NOTHING;

-- 2. Map unresolvable or invalid records to the placeholders
UPDATE trips
SET driver_id = 'UNKNOWN_DRV'
WHERE driver_id IS NULL 
   OR driver_id NOT IN (SELECT driver_id FROM drivers);

UPDATE trips
SET truck_id = 'UNKNOWN_TRK'
WHERE truck_id IS NULL 
   OR truck_id NOT IN (SELECT truck_id FROM trucks);

UPDATE trips
SET trailer_id = 'UNKNOWN_TRL/BOBTAIL'
WHERE trailer_id IS NULL 
   OR trailer_id NOT IN (SELECT trailer_id FROM trailers);

UPDATE fuel_purchases
SET truck_id = 'UNKNOWN_TRK'
WHERE truck_id IS NULL 
   OR truck_id NOT IN (SELECT truck_id FROM trucks);
UPDATE fuel_purchases
SET driver_id = 'UNKNOWN_DRV'
WHERE driver_id IS NULL 
   OR driver_id NOT IN (SELECT driver_id FROM drivers);

UPDATE safety_incidents
SET truck_id = 'UNKNOWN_TRK'
WHERE truck_id IS NULL 
   OR truck_id NOT IN (SELECT truck_id FROM trucks);
UPDATE safety_incidents
SET driver_id = 'UNKNOWN_DRV'
WHERE driver_id IS NULL 
   OR driver_id NOT IN (SELECT driver_id FROM drivers);
-- 3) FOREIGN KEYS
--    Added after loading so a load never fails outright because of
--    a single referential mismatch. If any of these error out, that's
--    real information (an orphaned row) worth tracking down.
-- ---------------------------------------------------------------
ALTER TABLE loads
    ADD CONSTRAINT fk_loads_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id),
    ADD CONSTRAINT fk_loads_route    FOREIGN KEY (route_id)    REFERENCES routes (route_id);

ALTER TABLE trips
    ADD CONSTRAINT fk_trips_load    FOREIGN KEY (load_id)    REFERENCES loads (load_id),
    ADD CONSTRAINT fk_trips_driver  FOREIGN KEY (driver_id)  REFERENCES drivers (driver_id),
    ADD CONSTRAINT fk_trips_truck   FOREIGN KEY (truck_id)   REFERENCES trucks (truck_id),
    ADD CONSTRAINT fk_trips_trailer FOREIGN KEY (trailer_id) REFERENCES trailers (trailer_id);

ALTER TABLE fuel_purchases
    ADD CONSTRAINT fk_fuel_trip   FOREIGN KEY (trip_id)   REFERENCES trips (trip_id),
    ADD CONSTRAINT fk_fuel_truck  FOREIGN KEY (truck_id)  REFERENCES trucks (truck_id),
    ADD CONSTRAINT fk_fuel_driver FOREIGN KEY (driver_id) REFERENCES drivers (driver_id);

ALTER TABLE maintenance_records
    ADD CONSTRAINT fk_maint_truck FOREIGN KEY (truck_id) REFERENCES trucks (truck_id);

ALTER TABLE delivery_events
    ADD CONSTRAINT fk_delivery_load     FOREIGN KEY (load_id)     REFERENCES loads (load_id),
    ADD CONSTRAINT fk_delivery_trip     FOREIGN KEY (trip_id)     REFERENCES trips (trip_id),
    ADD CONSTRAINT fk_delivery_facility FOREIGN KEY (facility_id) REFERENCES facilities (facility_id);

ALTER TABLE safety_incidents
    ADD CONSTRAINT fk_safety_trip   FOREIGN KEY (trip_id)   REFERENCES trips (trip_id),
    ADD CONSTRAINT fk_safety_truck  FOREIGN KEY (truck_id)  REFERENCES trucks (truck_id),
    ADD CONSTRAINT fk_safety_driver FOREIGN KEY (driver_id) REFERENCES drivers (driver_id);

ALTER TABLE driver_monthly_metrics
    ADD CONSTRAINT fk_dmm_driver FOREIGN KEY (driver_id) REFERENCES drivers (driver_id);

-- ---------------------------------------------------------------
-- 4) INDEXES
--    trips, fuel_purchases, and delivery_events are the biggest
--    tables (85K / 196K / 170K rows) and get joined constantly —
--    index the join columns so Power BI queries stay fast.
-- ---------------------------------------------------------------

CREATE INDEX idx_trips_driver   ON trips (driver_id);
CREATE INDEX idx_trips_truck    ON trips (truck_id);
CREATE INDEX idx_trips_load     ON trips (load_id);
CREATE INDEX idx_loads_customer ON loads (customer_id);
CREATE INDEX idx_loads_route    ON loads (route_id);
CREATE INDEX idx_fuel_trip      ON fuel_purchases (trip_id);
CREATE INDEX idx_delivery_trip  ON delivery_events (trip_id);
CREATE INDEX idx_safety_trip    ON safety_incidents (trip_id);
CREATE INDEX idx_dmm_driver     ON driver_monthly_metrics (driver_id);


