# EventHive Event Booking System

## Project Overview
EventHive is a PostgreSQL database design for an event booking platform.
Organizers publish events, users book tickets, and the database answers questions such as which events have never been booked and how much each popular event has earned.

The project contains an ERD with three related tables and four SQL reports.

| File | Purpose |
|---|---|
| `queries.sql` | The four required queries, in order |
| `schema.sql` | Creates the three tables, so the queries can be run and tested |

---

## Design Considerations
- There are three tables: `users`, `events` and `bookings`. Attendees and organizers share the `users` table, because both can book tickets.
- `bookings` stores its own `total_price`, calculated when the booking is made. A later change to the event price does not change old bookings.
- A cancelled booking is never deleted. Only its `status` changes, so the booking history stays complete.
- Roles and statuses use `CHECK` constraints, so only the listed values are accepted.
- Money is stored as `NUMERIC(10,2)`, which is exact. Event times are stored as `TIMESTAMPTZ`, so the time zone is never ambiguous.
- Foreign keys use `ON DELETE RESTRICT`, so a user or event that still has related rows cannot be removed.
- `created_at` and `updated_at` are filled in automatically, and a trigger refreshes `updated_at` on every update.

Some rules depend on more than one table, so a simple `CHECK` constraint cannot enforce them. The application must handle these inside a transaction:
- `organizer_id` must point to a user whose role is `organizer`.
- An organizer cannot book their own event.
- A new event starts with `available_seats` equal to `total_seats`.
- A confirmed booking lowers `available_seats`, and is rejected if too few seats are left. Cancelling it gives the seats back.
- `total_price` equals `tickets_booked` × the event's `price` at the time of booking.

---

## Database Tables

All fields are required (`NOT NULL`).

### Users Table
Stores every account.

| Field | Type | Rules |
|---|---|---|
| id | BIGINT | Primary Key, auto-generated |
| name | VARCHAR(100) | |
| email | VARCHAR(255) | Unique |
| password | VARCHAR(255) | Stored as a hash |
| role | VARCHAR(20) | `attendee` or `organizer`, default `attendee` |
| created_at, updated_at | TIMESTAMPTZ | Default current time |

### Events Table
Stores the events that organizers publish.

| Field | Type | Rules |
|---|---|---|
| id | BIGINT | Primary Key, auto-generated |
| title | VARCHAR(200) | Not unique, two events can share a title |
| description | TEXT | |
| category | VARCHAR(50) | |
| date | TIMESTAMPTZ | Date and time of the event |
| location | VARCHAR(200) | |
| total_seats | INTEGER | Greater than 0 |
| available_seats | INTEGER | Between 0 and `total_seats` |
| price | NUMERIC(10,2) | 0 or more |
| organizer_id | BIGINT | Foreign Key → `users.id` |
| created_at, updated_at | TIMESTAMPTZ | Default current time |

### Bookings Table
Stores every booking. It links users with events.

| Field | Type | Rules |
|---|---|---|
| id | BIGINT | Primary Key, auto-generated |
| event_id | BIGINT | Foreign Key → `events.id` |
| attendee_id | BIGINT | Foreign Key → `users.id` |
| tickets_booked | INTEGER | At least 1 |
| total_price | NUMERIC(10,2) | 0 or more, fixed at booking time |
| status | VARCHAR(20) | `confirmed` or `cancelled`, default `confirmed` |
| created_at, updated_at | TIMESTAMPTZ | Default current time |

---

## Table Relationships

| Relationship | Forward | Reverse | Meaning |
|---|:---:|:---:|---|
| User organizes Events | 1:N | N:1 | An organizer can run zero or more events. Each event has one organizer. |
| User makes Bookings | 1:N | N:1 | A user can make zero or more bookings. Each booking belongs to one user. |
| Event receives Bookings | 1:N | N:1 | An event can have zero or more bookings. Each booking is for one event. |

Attendance is many-to-many (M:N): a user can attend many events and an event can have many attendees. The `bookings` table resolves this into the last two relationships above. The same user can book the same event more than once, so the pair (`event_id`, `attendee_id`) is not unique.

---

## ERD
**drawSQL link:** [EventHive ERD](https://drawsql.app/teams/sinaibnamin/diagrams/eventhive)

```mermaid
erDiagram
    users ||--o{ events : "organizes (1:N / N:1)"
    users ||--o{ bookings : "makes (1:N / N:1)"
    events ||--o{ bookings : "receives (1:N / N:1)"

    users {
        bigint id PK "auto-generated"
        varchar name "required"
        varchar email UK "required, unique"
        varchar password "required, hashed"
        varchar role "attendee or organizer, default attendee"
        timestamptz created_at "default now"
        timestamptz updated_at "default now"
    }

    events {
        bigint id PK "auto-generated"
        varchar title "required"
        text description "required"
        varchar category "required"
        timestamptz date "required"
        varchar location "required"
        integer total_seats "required, above 0"
        integer available_seats "required, 0 to total_seats"
        numeric price "(10,2), required, 0 or more"
        bigint organizer_id FK "required, users.id"
        timestamptz created_at "default now"
        timestamptz updated_at "default now"
    }

    bookings {
        bigint id PK "auto-generated"
        bigint event_id FK "required, events.id"
        bigint attendee_id FK "required, users.id"
        integer tickets_booked "required, at least 1"
        numeric total_price "(10,2), required, 0 or more"
        varchar status "confirmed or cancelled, default confirmed"
        timestamptz created_at "default now"
        timestamptz updated_at "default now"
    }
```

---

## queries.sql Explanation

### Query 1: Booking history (INNER JOIN)
**Requirement:** Show every booking with the attendee's name and the event's title, ordered by booking ID.

**Explanation:** `bookings` is joined to `users` through `attendee_id` and to `events` through `event_id`. The foreign keys are required, so every booking has a match and `INNER JOIN` loses no rows. There is no filter on `status`, so cancelled bookings are included. The price comes from the booking, not from the event, so the original total is shown.

### Query 2: Events with no booking history (NOT EXISTS)
**Requirement:** Find events that have never received a booking.

**Explanation:** For each event, the subquery looks for any booking that points to it. `NOT EXISTS` keeps the event only when nothing is found. The subquery does not check `status`, so an event with only cancelled bookings (event 106 in the sample data) is not listed.

### Query 3: Available tech events (WHERE, AND, ORDER BY)
**Requirement:** List `tech` events with at least one free seat that start on or after 1 February 2027 at 09:00 in Dhaka.

**Explanation:** All three conditions must be true, so they are combined with `AND`. The `>=` operator includes an event that starts exactly at the cutoff. The cutoff has a `+06` offset, so the result is the same whatever time zone the database session uses. Rows are sorted by start time, then by event ID.

### Query 4: Ticket sales and revenue (GROUP BY, HAVING)
**Requirement:** For events with more than two confirmed bookings, show the number of confirmed bookings, the tickets sold and the revenue.

**Explanation:** `WHERE` removes cancelled bookings before grouping. `GROUP BY` uses the event ID, so two events with the same title stay separate. `COUNT` counts bookings, while `SUM` adds up tickets and money. `HAVING` then keeps only the groups with more than two bookings. The highest revenue comes first, and ties are ordered by the smaller event ID.

---

## How to Test
1. Create an empty PostgreSQL database.
2. Run `schema.sql`.
3. Load the sample rows from the assignment's [QUERY.md](https://github.com/Apollo-Level2-Web-Dev/B8A3/blob/main/QUERY.md).
4. Run `queries.sql` and compare the output with the expected results.

---

## Viva Video
[Viva video folder (Google Drive, four answers)](https://drive.google.com/drive/folders/1t8BC1NbShV2aS4gtdK7HEIdyhcm9jYAI?usp=sharing)

---

## Conclusion
EventHive models event booking with three related tables. Keys and constraints protect the data, and the stored booking total and status keep the sales reports correct after price changes and cancellations.
