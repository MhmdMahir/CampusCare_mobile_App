# Campus Care: learning guide

A structured way to learn the languages and frameworks this app is built with, using this app's own code as the examples.

| | |
|---|---|
| **Pinned to commit** | `91c25bc` (2026-11-27). Working tree also had one uncommitted line in `../../lib/admin/widgets` (import renamed to `chatbot_service.dart`); snippets were read from the working tree. |
| **Dart** | 3.13.7 (pubspec `sdk: ^3.12.0`) |
| **Flutter** | 3.47.9 stable |
| **supabase_flutter** | 2.18.3 (supabase 2.16.5, postgrest 2.9.1, gotrue 2.27.3, functions_client 2.7.1) |
| **sqflite** | 2.4.6 · path 1.9.1 |
| **flutter_map** | 8.3.2 · latlong2 0.10.1 · file_picker 13.4.1 |
| **PostgreSQL docs** | "current" (v19 at time of writing) |
| **Edge function runtime** | Deno, `jsr:@supabase/supabase-js@2` |

## How to use it

1. Read [00-big-picture.md](00-big-picture.md) first. Every later page hangs off it.
2. Follow [01-learning-path.md](01-learning-path.md) in order. Tick concepts off as you go.
3. On each concept page, answer **Check yourself** before opening the answers.
4. When you can explain a page back in your own words, move on.
5. Finish with [90-spot-check.md](90-spot-check.md): potential problems to check in this codebase.

## Contents

- [00 Big picture](00-big-picture.md): architecture, folder map, one feature traced end to end
- [01 Learning path](01-learning-path.md): prerequisite graph and reading order
- [10 Dart](10-dart/index.md) · [how Dart thinks](10-dart/00-how-it-thinks.md)
- [11 Flutter](11-flutter/index.md) · [how Flutter thinks](11-flutter/00-how-it-thinks.md)
- [12 Supabase](12-supabase/index.md) · [how Supabase thinks](12-supabase/00-how-it-thinks.md)
- [13 PostgreSQL](13-postgres/index.md) · [how Postgres thinks](13-postgres/00-how-it-thinks.md)
- [14 SQLite / sqflite](14-sqlite/index.md) · [how SQLite thinks](14-sqlite/00-how-it-thinks.md)
- [15 TypeScript / Deno](15-typescript-deno/index.md) · [how TS/Deno thinks](15-typescript-deno/00-how-it-thinks.md)
- [90 Spot-check](90-spot-check.md): potential issues, ranked
- [99 Glossary](99-glossary.md)

## Updating

When the code changes, diff against the pinned commit (`git diff 91c25bc`), re-pull changed snippets, update line numbers, and add a changelog line below.

## Changelog

- 2026-11-27: first version (full depth).
