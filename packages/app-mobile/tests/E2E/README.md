# Web browser E2E tests

These testRigor tests exercise the browser build of the mobile app in Chrome. They cover real browser storage, reload persistence, downloads and clipboard navigation alongside the existing Electron and native iOS tests.

| Case | Journey |
| --- | --- |
| TC-01 | Save, edit and reload a note's title and body |
| TC-02 | Render the bundled welcome note after first launch |
| TC-03 | Trash and restore a note without losing its body |
| TC-04 | Search by saved title and body, with a no-match control |
| TC-05 | Persist the automatic title of a body-only note |
| TC-06 | Complete a to-do and convert it back to a note |
| TC-07 | Persist Markdown checklist changes |
| TC-08 | Assign, filter by and remove a unique tag |
| TC-09 | Download Markdown and HTML exports with saved content |
| TC-10 | Follow an internal Markdown link to the correct note |

Use a dedicated suite with fresh English Chrome profiles, sequential execution and zero retries. Write cases create unique notes in the seeded Welcome notebook and permanently delete only their own notes; TC-08 also removes its own tag. Failed cases may leave data in their disposable browser profile. Use test profiles without personal data or synchronization credentials.

Shared rules use `noteTitle` to identify the note and `noteBody` to identify its expected rendered content. Update `noteBody` after editing content. The reload rule reopens the note because reloading returns to All notes.

## Local application

From the repository root, run:

```bash
bash packages/app-mobile/tests/E2E/scripts/install-joplin.sh install
```

The installer requires Docker, Bash, Git, Python 3, tar and sha256sum. It builds committed source using the repository's Yarn installation and mobile web build commands, then serves it at `http://127.0.0.1:18088`. It exports `HEAD` by default; set `JOPLIN_SOURCE_REVISION` to build another commit. Uncommitted application changes are excluded. The Dockerfile pins the Node base image by digest.

The static server supplies the isolation headers needed by SQLite WASM and compresses assets for tunnel transfer. The production build disables `window.__DEV__` through the web environment configuration to prevent localhost from enabling React Refresh.

The installer also accepts `status`, `logs`, `restart` and `reset`. Repeated installation reuses the matching image/container. Run `reset` before installing a different source or runtime revision. Reset removes only the owned container; it preserves images, build contexts and browser data.

Optional environment variables are `JOPLIN_E2E_PORT` (host port), `JOPLIN_E2E_STATE_DIR` (build context outside the checkout) and `JOPLIN_E2E_PYTHON` (Python executable). On Windows, use WSL with Docker integration or Git Bash with Docker Desktop; set `JOPLIN_E2E_PYTHON=python` when needed.

## Run the tests

Install `@testrigor/testrigor-cli@3.0.0`. Set `TESTRIGOR_SUITE_ID` to the dedicated suite and supply its credential through `TESTRIGOR_API_KEY`. Keep credentials out of source and command arguments.

Reserve the suite before running: a new execution cancels an active one. With the application running, validate and execute from the repository root:

```bash
: "${TESTRIGOR_SUITE_ID:?}" "${TESTRIGOR_API_KEY:?}"
e2e_dir=packages/app-mobile/tests/E2E
results_dir="$(mktemp -d)"
testrigor test-suite validate-syntax "$TESTRIGOR_SUITE_ID" \
  --test-cases-path "$e2e_dir/test-cases/*.yaml" \
  --rules-path "$e2e_dir/rules/*.yaml" --explicit-mutations

testrigor test-suite run "$TESTRIGOR_SUITE_ID" \
  --localhost --url http://localhost:18088 \
  --min-port 44989 --max-port 44989 \
  --test-cases-path "$e2e_dir/test-cases/*.yaml" \
  --rules-path "$e2e_dir/rules/*.yaml" \
  --branch "$(git branch --show-current)" --commit "$(git rev-parse HEAD)" \
  --junit-report-save-path "$results_dir/junit.xml"
```

Validation uses `--explicit-mutations` to parse against the supplied rules only. The run omits that flag and leaves saved suite definitions unchanged. Suite settings are configured by the owner; these commands do not supply a settings file. The fixed tunnel port must be available. A successful readiness probe verifies HTTP/assets; browser assertions verify rendered behavior and persistence.

## Opt-in CI

The workflow at `.github/workflows/e2e-tests.yml` runs only by manual dispatch on the repository's default branch. Configure these repository values:

| Type | Name | Purpose |
| --- | --- | --- |
| Variable | `TESTRIGOR_SUITE_ID` | Dedicated CI suite |
| Secret | `TESTRIGOR_CI_TOKEN` | Suite credential with validation and execution access |

Reserve the suite against local, UI and API runs, then dispatch with `suite_idle` checked. Missing configuration or reservation skips the browser job cleanly. Concurrency serializes this suite within one repository without cancelling its active job; use separate suites across repositories.

CI builds the checked-out source, validates local cases/rules and runs through the localhost tunnel. Failures remain visible; the check is not intended as a required PR gate. The browser job has a 120-minute limit and uploads JUnit, source/image identity, input hashes and failure container logs with seven-day retention. The owned container is removed after execution.

The suite owner manages credentials, rotation and failure triage. Inspect the GitHub log, uploaded artifacts and the testRigor run link on failure. After a cancellation or timeout, verify the suite is idle before restarting. Removing either configuration value disables execution; remove the workflow and revoke its credential to retire the integration.
