# Migration Notes - Private Gems to Public Gems

This file is a historical note for the repository migration from private-gem assumptions to the current public-gem setup.

## Status

The migration described here has already been completed in this repository. The old checklist is intentionally not treated as current setup guidance.

## 0.46.0 attachment slots

Hosts on 0.46.0 run the attachable migrations generator and migrate. That adds a nullable `slot` string and an index on `recording_studio_attachable_attachments`. Existing rows stay `slot: nil`.

A recordable that does not pass `slots:` to `Attachable.to` behaves as before. A recordable that declares slots requires a declared `slot` on upload, import, attach, and list. Each slot inherits the parent limits and can override them. `cardinality: :one` replaces the active file in that slot. `cardinality: :many` is the default and adds another file. `max_file_count` remains the cap for one batch.

API and MCP callers send `slot` on `create_upload`, `attach`, `import_attachment`, and `list_attachments` when the record declares slots. `rights_confirmed: true` is still required on upload and import. Add `list_attachments` to `capability_actions` to expose the list action.

## 0.39.0 schema and MCP/API contract

Hosts on 0.39.0 must run the attachable migrations generator and migrate. That adds nullable `rights_confirmed_at` (datetime) and `rights_confirmed_by` (string actor reference) on `recording_studio_attachable_attachments`. Browser uploads leave both null.

MCP and API upload callers must send `rights_confirmed: true` on `create_upload` and `import_attachment`, and on `fetch_upload` / `inline_upload` / `PreparedUpload`. A value other than JSON/Ruby `true` is refused before any download. The field description tells the client to ask: `Do you confirm you have the right to upload this image or file?`

## What changed

1. Removed repository access entries from `.devcontainer/devcontainer.json`.
2. Updated template-reference docs such as `CODESPACES.md` and `PRIVATE_GEMS.md`.
3. Updated Copilot instructions to point at local documentation.
4. Replaced the old `makeup_artist` dependency with `flat_pack` in the dummy app.

## Current source of truth

Use these files for current behavior instead of the old migration checklist:

1. `README.md` for gem installation, configuration, provider integration, picker usage, and validation.
2. `lib/generators/recording_studio_attachable/install/templates/INSTALL.md` for the generated host-app install checklist.
3. `test/dummy/README.md` for what the dummy app is intended to validate.

## FlatPack note

FlatPack is now the default UI system for both the engine and the dummy app. If you are reviewing older commits or template-history docs, treat any `makeup_artist` references as superseded historical context.

## Layout

`config.layout` follows Recording Studio 6.3. Leave it unset to use `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. `:blank` is not a layout name. Upgrade steps are in the 0.22.0 notes in `CHANGELOG.md`. The current host contract is in the Layouts section of `README.md`.
