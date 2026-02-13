# Hotwire Comments (Rails 8)

Test task: Comments CRUD with Turbo Frames/Streams + Stimulus (no external JS libs).

## Tech
- Rails 8
- SQLite3
- Hotwire (Turbo Frames/Streams)
- Stimulus:
  - `comment-form`: character counter + submit enable/disable
  - `search`: 300ms debounce + loading + empty state

## Features
- `/comments` page
- Comment validation:
  - `author`: required, min 15 chars (trim-aware)
  - `content`: required, max 250 chars
- Create via Turbo Stream:
  - append into list (only when matching active search)
  - inline validation errors (422) in form frame
  - form reset on success
- Update/Delete via Turbo Stream:
  - inline edit in comment frame
  - replace/remove without full page reload
  - Cancel returns card in-place
- Live search:
  - Case-insensitive search by author/content
  - updates results inside Turbo Frame
  - "Searching…" indicator + "No results" state

## Behavior Notes
- Search handles special characters (`%`, `_`, `\%`, `-`) using escaped SQL `LIKE` (`ESCAPE '\'`).
- Search is race-safe: stale slower responses are corrected to the latest query.
- Added index on `comments.created_at` to keep chronological ordering efficient.
- For larger production datasets, move search to DB-specific full-text strategy (e.g. Postgres FTS + trigram) instead of `%...%` `LIKE` scans.
- Filter consistency:
  - create appends only matching records for active `q`
  - update removes record if it no longer matches active `q`
- Missing-record fallback:
  - stale Turbo actions (history/back/second tab) are handled gracefully without 500.

## Setup
```bash
bundle install
bin/rails db:migrate
bin/rails s
```

Open: `http://localhost:3000/comments`

## Tests
```bash
bundle exec rspec
```

Stimulus behavior is covered by system specs (debounce, loading/empty state, create/edit validation) without external JS test libraries.
