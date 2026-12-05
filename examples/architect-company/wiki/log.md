# Wiki Log

Layer 4b. Every ingest, query and lint against `wiki/`, in the order it happened.

## Format

One entry per event, opening with a heading of the shape `[YYYY-MM-DD] action | subject`. The actions are ingest, query and lint. An ingest entry records Disposition and Raw. A cascade update is an `- Updated:` sub-item under the entry that caused it.

## Entries

Append only. Never rewrite an entry. A correction is a new entry.

## [2026-08-20] ingest | Tool service intervals
- Disposition: New
- Raw: raw/incoming/2026-08-20-maker-service-notice.md
- Updated: Tool service intervals
