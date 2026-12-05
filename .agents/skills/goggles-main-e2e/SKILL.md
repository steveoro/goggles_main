---
name: goggles-main-e2e
description: End-to-end testing guide for goggles_main, covering dev server setup, seeded user login, and the Goggles Cup base-year selector.
---

# End-to-end testing guide for `goggles_main`

## Dev environment basics

- Ruby is pinned by `.versions.conf` (currently `ruby-3.4.13`, gemset `goggles7-rails8.1`). In non-interactive shells select it explicitly: `source "$HOME/.rvm/scripts/rvm" && rvm use ruby-3.4.13@goggles7-rails8.1`. Do not rely on machine-specific `/home/ubuntu` paths.
- The app uses MariaDB on the local socket (`/var/run/mysqld/mysqld.sock`) and `root` with no password by default.
- `config/master.key` must contain the `GOGGLES_MAIN_MASTER_KEY` secret.
- `storage/` must be a real directory in local development/test because SQLite Solid databases can live there. Production Docker is different: queue/cable are MariaDB-backed (`goggles_queue`, `goggles_cable`) and a dedicated `jobs` container runs the Solid Queue supervisor.
- DB is seeded/restored from `db/dump/test.sql.bz2` using the custom `db:rebuild` task. The dump is not in this repo (`/db/dump/*` is gitignored): copy it from `goggles_db/spec/dummy/db/dump/test.sql.bz2` first.
  - `RAILS_ENV=development bin/rails db:rebuild from=test to=development`
  - `RAILS_ENV=development bin/rails db:migrate`
- Development and test have one SQLite support DB, `queue` (`storage/<env>_queue.sqlite3`). `config/initializers/scenic_sqlite_schema_dumper.rb` makes Scenic's MySQL view dumper skip SQLite connections, so `db:migrate` no longer fails at the schema-dump step with `SQLite3::SQLException: near "SHOW"`. If that error shows up, check that the initializer is loaded.
- `bin/dev` starts the web server on port 3000, the dartsass watcher and `bin/jobs` (`Procfile.dev`).
- `app/assets/builds/application.css` is pre-built by dartsass-rails: a plain `rails server` does NOT recompile sass. After any `.scss` change either run `bin/rails dartsass:build` + hard-reload, or start the app with `bin/dev` (Procfile.dev runs `dartsass:watch`). Otherwise computed styles silently use the stale CSS.

## Test user

- Seeded users are in the dump. To log in as one, reset its password in a runner:
  ```
  user = GogglesDb::User.order(:id).first
  user.password = 'Password123!'
  user.password_confirmation = 'Password123!'
  user.save!
  ```
- Then sign in at `/users/sign_in` using the email and `Password123!`.
- The sign-in form fields are `name="user[email]"` and `name="user[password]"`; the submit button text is `Accedi`.

## Goggles Cup base-year selector

- Radiography URL: `/swimmers/show/:id`
- Goggles Cup page URL: `/swimmers/goggles_cup_base_timings/:id`
- Link on the radiography page: anchor text `Tempi base Goggles Cup`
- Form fields on the Goggles Cup page:
  - `input[name="base_year"]` (number field)
  - submit button text `Seleziona anno base`
- Default locale is `:it`; the base-year label is `Anno base del campionato: %{base_year}`.

## Goggle Cup team-manager browse

- Sign in as a manager for the target team (e.g. `leegaweb@gmail.com` / `Password123!` for team `Lake Ramiro Swimming Club ASD`).
- The `Goggle Cup` command appears in the top `comandi` dropdown when `@current_user_is_manager` or `@current_user_is_admin` is true; link id is `#link-goggle-cups`.
- Browse page URL: `/goggle_cups`
- Selection form `#goggle-cups-selection-form`:
  - `select#season_year_select[name="season_year"]`, which submits the form on change
  - the team selector: an autocomplete for admins; for managers a `select[name="team_id"]`, or a hidden field when they manage one team
  - submit button text `Carica squadra`
- With a team loaded: `select#goggle_cup_select` lists its cups (first option: new cup) and `#btn-new-cup` starts a new one.
- With a cup selected, `#btn-show-precomputed` toggles the stored ranking in `#ranking-panel`, inside `section#goggle-cup-ranking`; a fresh computation replaces that section through `ranking.turbo_stream.erb`.
- Save, compute, publish and unpublish call the `goggles_api` `GoggleCupManageAPI` (resource `goggle_cup_manage`), so they need the local API running.
- The ranking shows swimmer name, total score, and a current-vs-old meeting table.
- A `Mostra tempi base` toggle expands a collapsible base timings section (Bootstrap `data-toggle="collapse"`) when base rows are present.

## Known gotcha: SQL `@base_year` session variable

- `GogglesDb::AbstractBestResult.with_base_year(year)` (inherited by `GogglesCup3yBaseTimings` and the other best-result models) executes `SET @base_year = <year>`, or `SET @base_year = NULL` with nil; the variable is connection-local.
- The helper function `goggles_db_base_year()` falls back to the computed championship year only when `@base_year` is NULL.
- Current `SwimmersController#default_base_year` explicitly executes `SET @base_year = NULL` before calling the function, and `GoggleCupsController#with_base_year` resets the variable in an ensure block. If fallback behavior looks stale, verify those resets rather than assuming an old unmerged branch is required.

## Production/local queue distinction

Local development/test examples in this file refer to SQLite files under `storage/`. Do not use them to reason about production queue locking: current production compose uses MariaDB queue/cable DBs plus the `jobs` service (container `goggles-jobs`).

## Devin Secrets Needed

- `GOGGLES_MAIN_MASTER_KEY` for `config/master.key`.
