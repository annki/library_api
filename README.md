# Library API

Ruby 4.0.10, Rails 8.1.4.1, PostgreSQL, and Solid Queue

## Quick start

Install Docker with Docker Compose, then run:

```bash
docker compose up
```

Rails runs at [localhost:3000](http://localhost:3000). Compose installs gems,
prepares development/test databases, and starts the Solid Queue worker.
Development seeds include ten books and `reader@example.com` in Demo Library.
Source changes reload automatically; gems and database data persist in volumes.

Find the demo IDs for API requests:

```bash
docker compose exec web bin/rails runner 'reader = Reader.find_by!(email: "reader@example.com"); puts({ reader_id: reader.id, library_id: reader.library_id }.to_json)'
```

## Overview

- `app/controllers/api/v1/`: JSON request validation, library scoping, and responses.
- `app/services/`: book and borrowing operations, returning `Result` objects;
  checkout/return use row locks to serialize changes to a book.
- `app/models/`: libraries own books and readers; borrowings track checkout history.
  Books are soft-deleted to preserve that history.
- `app/jobs/`: Solid Queue runs daily return reminders; PostgreSQL stores app and queue data.
- `spec/`: RSpec request, service, model, job, and database integration coverage.

## Endpoints

All paths below start with `/api/v1/libraries/:library_id`. Send JSON bodies with
`Content-Type: application/json`. IDs in paths are database IDs, not book `bid` values.

| Method | Path | Purpose / JSON body |
| --- | --- | --- |
| GET | `/books` | List active books with availability |
| GET | `/books/:id` | Book details |
| POST | `/books` | Create: `{"book":{"bid":"123456","title":"Dune","author":"Frank Herbert"}}` |
| DELETE | `/books/:id` | Soft-delete; returns 204 |
| POST | `/books/:book_id/borrow` | Checkout: `{"reader_id":1}`; reader must belong to this library |
| PATCH | `/books/:book_id/return` | Return: `{}` or `{"returned_at":"2026-12-14T12:00:00Z"}` |

## Development commands

```bash
docker compose exec web bundle exec rspec
docker compose exec web bin/rails console
docker compose exec web bin/rails db:migrate
docker compose exec web bin/rails db:seed  
```

## Return reminders

`BookReturnRemindersJob` runs daily at 09:00 UTC

Compose starts the worker automatically; check it with `docker compose ps worker`.

```bash
docker compose exec web bin/rails runner 'BookReturnRemindersJob.perform_later'
```

## Current limitations

- Additional copies of the same book are not supported
- Lack of pagination
- No lost or damaged book workflows
- A delayed return retry can close the wrong loan
