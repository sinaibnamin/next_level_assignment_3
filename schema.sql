-- EventHive · schema.sql
-- Database: PostgreSQL
-- Creates the three tables that queries.sql reads from.

-- ---------------------------------------------------------------
-- Part A: tables (this part can be imported into drawSQL)
-- ---------------------------------------------------------------

CREATE TABLE users (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       VARCHAR(100) NOT NULL,
    email      VARCHAR(255) NOT NULL UNIQUE,
    password   VARCHAR(255) NOT NULL,
    role       VARCHAR(20)  NOT NULL DEFAULT 'attendee'
               CHECK (role IN ('attendee', 'organizer')),
    created_at TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE events (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title           VARCHAR(200)   NOT NULL,
    description     TEXT           NOT NULL,
    category        VARCHAR(50)    NOT NULL,
    date            TIMESTAMPTZ    NOT NULL,
    location        VARCHAR(200)   NOT NULL,
    total_seats     INTEGER        NOT NULL CHECK (total_seats > 0),
    available_seats INTEGER        NOT NULL,
    price           NUMERIC(10, 2) NOT NULL CHECK (price >= 0),
    organizer_id    BIGINT         NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    created_at      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (available_seats >= 0 AND available_seats <= total_seats)
);

CREATE TABLE bookings (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id       BIGINT         NOT NULL REFERENCES events (id) ON DELETE RESTRICT,
    attendee_id    BIGINT         NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    tickets_booked INTEGER        NOT NULL CHECK (tickets_booked >= 1),
    total_price    NUMERIC(10, 2) NOT NULL CHECK (total_price >= 0),
    status         VARCHAR(20)    NOT NULL DEFAULT 'confirmed'
                   CHECK (status IN ('confirmed', 'cancelled')),
    created_at     TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------
-- Part B: refresh updated_at on every change (skip this in drawSQL)
-- ---------------------------------------------------------------

CREATE FUNCTION set_updated_at() RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER users_set_updated_at
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER events_set_updated_at
BEFORE UPDATE ON events
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER bookings_set_updated_at
BEFORE UPDATE ON bookings
FOR EACH ROW EXECUTE FUNCTION set_updated_at();
