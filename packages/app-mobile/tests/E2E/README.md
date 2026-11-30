# Joplin web browser E2E development

This is a local contribution draft. All ten cases achieved five consecutive clean full-suite cloud browser runs against one pinned source build and harness: 50 successful case executions, CLI exit 0 and zero JUnit failures. The development loop used ten of its 25 approved runs, including earlier debugging attempts. Exact revisions, file hashes, all five run IDs and screenshots are kept in the private project artifacts. This evidence covers the recorded local environment; hosted CI remains unverified.

The target is the browser build of the mobile app, using a fresh English browser profile for each case. Browser storage, service-worker startup, file downloads and clipboard navigation add browser-specific coverage alongside the existing Electron and native iOS tests.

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
| TC-10 | Follow a copied internal Markdown link to the correct note |

Write cases generate unique notes in the seeded Welcome notebook, then permanently delete only their own notes through Trash. TC-08 also deletes its own unique tag and checks that the note remains. No case uses global Empty trash or configures synchronization. Notebook creation is deferred because the inspected browser UI does not offer individual permanent deletion of a trashed notebook. Failed cases may leave their own data in their disposable browser profile; teardown is not guaranteed after a failure.

The shared rules use `noteTitle` to identify the owned note and `noteBody` as its current unique rendered content marker. Update `noteBody` after replacing content; in the linking note it is the target note's caption. `web-reload-test-note` navigates back, reloads and reopens the owned note because reloading returns to All notes. The trash rule checks the content marker, since generic page-text lookup did not recognize the read-only title in the trash viewer. Permanent deletion additionally checks the unique title in the confirmation dialog and verifies the seeded welcome note remains afterward.

## Local source environment

Run `bash packages/app-mobile/tests/E2E/scripts/install-joplin.sh` from Linux, WSL with Docker integration, or Git Bash connected to Docker Desktop. Python 3, Git, tar, sha256sum and Docker are required. On Windows, set `JOPLIN_E2E_PYTHON=python` and invoke `/usr/bin/bash` explicitly inside Git Bash if `bash` resolves to WSL. The image uses the repository's supported `yarn install` and `yarn workspace @joplin/app-mobile web` commands. The OneNote converter is excluded using the existing CI build switch. The monorepo's CLI build also requires rsync, which is installed in the image.

The installer exports the specified committed source with `git archive`; uncommitted application changes are excluded. `JOPLIN_SOURCE_REVISION` defaults to HEAD. Harness files are copied separately and included in the image tag hash. The build context is outside the checkout, under `/tmp/joplin-web-e2e-<uid>` by default; override it with `JOPLIN_E2E_STATE_DIR`. Previous build contexts are preserved. Base image tags must be resolved and their digests recorded before any reliability claim.

The app binds only to `http://127.0.0.1:18088`. Override the host port with `JOPLIN_E2E_PORT`. This does not expose a shared VM or public deployment. The static server provides the isolation headers required by SQLite WASM. HTTP readiness checks verify the root document, isolation headers and both JavaScript bundles; rendered interaction, secure context, OPFS persistence and cloud tunnel compatibility require separate browser checks.

The production build explicitly disables `window.__DEV__` through the existing `web/public/environment.js` configuration interface. Its default enables development mode for localhost origins, which causes React Refresh to reject a production bundle. The server compresses JavaScript, CSS and WASM at startup to reduce tunnel transfer time. For cloud inspection, use the verified localhost hostname through the CLI's `--localhost` option; record the origin separately from the loopback listening address.

Use the same installer with `status`, `logs` or `restart`. Repeating `install` reuses the matching image and container. A different source or harness revision requires `reset` first. `reset` removes only this user's labelled static web container; images, build contexts, evidence and all browser data are preserved. Restart with `install` afterwards.

Joplin web stores notes in the browser. Each test browser must have isolated site data and use unique names; it must clean up its own generated records through the UI. Container reset does not clear browser storage. Never use a personal browser profile or configure real sync credentials for these tests.

## Cloud and contribution dependencies

The dedicated suite and token-file path are recorded in the private project index. Read credentials only at invocation time and supply them through `TESTRIGOR_API_KEY`; do not put credentials in this repository. Do not change global CLI authentication or defaults.

The verified CLI version is `@testrigor/testrigor-cli@3.0.0`. After obtaining an approved run scope, set `TESTRIGOR_SUITE_ID`, `JOPLIN_TOKEN_FILE`, a fixed available `JOPLIN_TUNNEL_PORT`, and a unique private `JOPLIN_JUNIT_PATH` in your shell, then run from the repository root:

```bash
case_file='packages/app-mobile/tests/E2E/test-cases/*.yaml'
rule_files='packages/app-mobile/tests/E2E/rules/*.yaml'
TESTRIGOR_API_KEY="$(cat "${JOPLIN_TOKEN_FILE:?}")" testrigor test-suite validate-syntax \
  "${TESTRIGOR_SUITE_ID:?}" --test-cases-path "$case_file" \
  --rules-path "$rule_files" --explicit-mutations

TESTRIGOR_API_KEY="$(cat "${JOPLIN_TOKEN_FILE:?}")" testrigor test-suite run \
  "${TESTRIGOR_SUITE_ID:?}" --localhost --url http://localhost:18088 \
  --min-port "${JOPLIN_TUNNEL_PORT:?}" --max-port "$JOPLIN_TUNNEL_PORT" \
  --test-cases-path "$case_file" --rules-path "$rule_files" \
  --branch "$(git branch --show-current)" --commit "$(git rev-parse HEAD)" \
  --junit-report-save-path "${JOPLIN_JUNIT_PATH:?}"
```

Use a new private `JOPLIN_JUNIT_PATH` for every run and record the application image plus harness/case/rule hashes separately from the source commit. The validation command's `--explicit-mutations` selects only supplied rules for parsing; the run command omits it. Check that the suite is idle before starting. Never overlap runs on a suite, because starting another cancels the active run.

`settings.yaml` records sequential execution (`useParallelCombinator: false`). The development suite's owner disabled parallel testing in its UI and reported zero retries. These settings were not independently exposed by the available API. The commands above deliberately omit `--settings-path`: applying settings requires its own approved scope and a before/after comparison. Configure sequential execution and zero retries in the designated suite before using this development procedure. Do not assume the local settings file is applied merely because it exists.

Cloud runs and remote changes require an approved scope under the project playbook. Validate syntax before spending a run. Reliability requires five consecutive clean full-suite runs at unchanged application, harness, cases, rules, settings and environment revisions, with all run IDs retained privately. Individual development passes do not establish full-suite reliability.

Joplin requires an agreed problem before a contribution and forum discussion for changes over 50 lines. A proposed discussion must disclose the contributor's testRigor employment. Route selection and publication remain pending. A manual opt-in workflow is drafted at `.github/workflows/e2e-tests.yml`; [CI decisions and setup](CI.md) describe its gate, suite reservation, ownership dependencies and removal. Hosted CI remains unverified.
