# Library API

## Development with Docker

Install Docker with Docker Compose, then run:

```bash
docker compose up
```

The first start builds the Ruby development image, starts PostgreSQL, installs
gems, prepares the development and test databases, starts Rails at
http://localhost:3000, and starts the Solid Queue worker automatically. The worker
waits until Rails is healthy so database preparation finishes first.
Rails loads the demo seed data when creating the development
database. The first run can take a few minutes.

Demo data includes ten books and a reader (`reader@example.com`) in Demo Library.
For an existing database, run `docker compose exec web bin/rails db:seed` to add
missing demo records. To find the reader ID and library ID for checkout:

```bash
docker compose exec web bin/rails runner 'reader = Reader.find_by!(email: "reader@example.com"); puts({ reader_id: reader.id, library_id: reader.library_id }.to_json)'
```

Send `POST /api/v1/libraries/:library_id/books/:book_id/borrow` with
`Content-Type: application/json` and `{"reader_id": 1}`, replacing `1` with the
reader ID above. The reader must belong to the library in the URL.

Source files are mounted into the container, so Rails reloads code changes.
Gems and PostgreSQL data are stored in named volumes and survive container
restarts. On each Rails start, missing gems are installed and pending migrations
are applied. No local Ruby, Bundler, or PostgreSQL installation is needed.

Common commands (with the app running):

```bash
# Run the test suite
docker compose exec web bundle exec rspec

# Open the Rails console
docker compose exec web bin/rails console

# Apply migrations or reload seed data
docker compose exec web bin/rails db:migrate
docker compose exec web bin/rails db:seed

# Install gems after editing Gemfile
docker compose exec web bundle install

# Stop containers, keeping database and gem volumes
docker compose down
```

To run a command without starting Rails, use `docker compose run --rm web`, for
example `docker compose run --rm web bin/rails db:prepare`. This starts PostgreSQL
as needed and installs missing gems before running the command.

Use `PORT=3001 docker compose up` if port 3000 is occupied. After changing
`Dockerfile.dev`, rebuild with `docker compose up --build`.

`docker compose down --volumes` deletes the database and gem volumes, providing a
fresh start on the next `docker compose up`.

The Compose setup is for local development. The existing `Dockerfile` remains
the production image used by Kamal.

## Book return reminders

Borrowings are due 30 days after checkout. Solid Queue runs
`BookReturnRemindersJob` daily at 09:00 UTC in development and production. It
logs a JSON email payload (recipient, subject, and body) three days before the
due date and on the due date. No SMTP setup or actual email delivery is needed.
Returned books are skipped, and persisted timestamps prevent duplicate reminders
on reruns. Existing borrowings are included. The worker must be running on the
reminder date; reminders missed for an entire day are not sent retroactively.

The Docker setup prepares the databases and starts the worker automatically:

```bash
docker compose up
```

No separate worker terminal is needed. Stop any manually started `bin/jobs`
process with Ctrl+C before switching to the Compose worker. To check its status,
run `docker compose ps worker`.

For a local installation without Docker, use `bin/rails db:prepare` and run
`bin/jobs` in a separate terminal.
Development payloads appear in `log/development.log`; production logs to stdout.
To run the check immediately:

```bash
docker compose exec web bin/rails runner 'BookReturnRemindersJob.perform_later'
```
