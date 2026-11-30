# Opt-in browser CI draft

The workflow at `.github/workflows/e2e-tests.yml` is a local Phase 5 draft. Hosted execution, GitHub-runner resource capacity and the runner-to-cloud tunnel are unverified. The five clean Phase 4 runs cover the recorded local Docker build, not this workflow. No remote configuration or automation has been enabled.

## Repository decisions

| Decision | Draft and rationale |
| --- | --- |
| Trigger | Manual dispatch on the repository's reviewed default branch only. Joplin's existing UI checks run on upstream pushes/PRs; this additional cloud dependency has no maintainer agreement yet. No schedule, push or PR trigger is added. |
| Missing configuration | A separate gate skips the browser job successfully when either configuration value is absent, the ref is not the default branch, or suite reservation is not confirmed. The gate does not check out application code. |
| Application | Build the checked-out commit through the existing source-archive Docker installer. Use Ubuntu 22.04, matching the existing Linux UI workflow. The Dockerfile pins its Node base by digest; apt packages, package download services and the hosted runner image still vary. |
| Cloud reachability | Run CLI 3.0.0 with `--localhost --url http://localhost:18088` and fixed tunnel port 44989. This worked on the Phase 4 workstation. GitHub-runner outbound access, tunnel startup, secure browser storage and rendered interaction require hosted verification. No public deployment is created. |
| Result | Advisory for contribution review: do not add it as a required branch-protection check. Test, validation and build failures remain visible job failures; the CLI exit status is preserved. |
| Budget | Gate: 5 minutes. Browser job: 120 minutes, including a 75-minute source build and a 35-minute cloud step. These are initial caps, not measured hosted timings; the local full suite generally took about 15 minutes. No automatic run retries. |
| Serialization | One stable suite-specific concurrency group across branches/workflow dispatches, with `cancel-in-progress: false`. All workflows using the same suite must use the same group. GitHub's default queue can replace an older pending dispatch; it does not cancel the active job. |
| Suite | Use a dedicated CI suite, separate from the development suite before upstream adoption. Do not share it across forks: GitHub concurrency is scoped to one repository. A manual dispatcher must reserve the suite against local/API/UI runs and confirm it is idle. This confirmation is an operational lock, not an atomic server lock. |
| Suite settings | An owner must verify Chrome, fresh English browser profiles, sequential execution and zero retries before dispatch. The local `settings.yaml` is documentation of the sequential setting; the workflow does not apply it. |
| Remote content | Supply the ten local cases and five rules without `--explicit-mutations` on the run command and without `--settings-path`. Syntax validation uses `--explicit-mutations` only to parse against local rules; it does not replace suite contents. Keep the designated suite free of unrelated saved cases. |
| Evidence | Upload JUnit when produced, source/harness commits, file hashes, tool versions, runtime image/source identity and failure container logs. Artifact names include run ID and attempt; retention is seven days, matching the existing UI report policy. Build failures before container creation may have no container logs or JUnit. |
| Cleanup | Always invoke the installer's owned-container reset. It preserves images/build contexts; the disposable GitHub runner removes those at job teardown. Browser-local generated data is covered by case cleanup and disposable profiles, not container reset. |

## Setup before an approved hosted trial

1. Select the repository and dedicated CI suite with its owner. Verify settings and reserve the suite for the full job. Maintainer ownership, costs/service terms and token rotation responsibility remain open until agreed.
2. After approval, set repository variable `TESTRIGOR_SUITE_ID` and secret `TESTRIGOR_CI_TOKEN`. Use a credential issued for this suite with verified syntax-validation and execution permissions; never upload the workstation PAT by assumption. The workflow maps the secret to `TESTRIGOR_API_KEY` only in the gate, validation and run steps. Checkout does not persist GitHub credentials.
3. Review the exact default-branch source, harness and workflow. Publish only within the approved scope, then dispatch from the default branch with `suite_idle` checked. Fork PRs have no trigger; do not add privileged `pull_request_target` execution to gain access to secrets. A fork can opt in to manual runs using its own separately approved suite/configuration.
4. Inspect the first hosted build's memory/disk consumption, readiness probes, tunnel origin, rendered startup, saved-content assertions, all ten case results, JUnit and failure reporting. A gate skip is not an E2E pass. Record run URLs and source/harness/image identities; require a new five-run streak before claiming hosted reliability.
5. If a job times out or is manually canceled, verify the remote suite is idle before dispatching again. Runner shutdown may interrupt the tunnel while remote execution is still finishing. Do not start a replacement run merely because GitHub finished the prior job.

## Ownership, triage and removal

For the private trial, the contributor operates dispatch and triage. Upstream adoption needs named maintainers for the suite, credential storage/rotation, service/account continuity and failure response; these are proposed responsibilities, not accepted commitments. Use a suite-scoped CI token where supported and verify its permissions before use. Rotate by issuing a replacement, updating the repository secret after approval, verifying it and revoking the old credential. Keep token values out of command arguments and artifacts.

On failure, the operator checks the GitHub build log and uploaded runtime/JUnit evidence, then the authenticated testRigor run link printed by the CLI. Classify source build, runner/tunnel, test assumption and application behavior separately. Preserve the original failed run before making changes; do not launch concurrent local debugging against the reserved CI suite. Review any exported logs or screenshots before sharing outside their intended audience.

To disable dispatch, remove the repository secret or suite variable; the gate then skips cleanly. To remove the integration, remove the workflow and its configuration, revoke its CI credential and arrange suite retention/deletion with the owner. Do not delete existing run evidence or unrelated suite data as part of removal.

GitHub behavior references: [concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency) and [secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets). Action pins were resolved from the official `actions/checkout` v6, `actions/setup-node` v6 and `actions/upload-artifact` v7 refs on 2026-11-30. Recheck their resolved commits before publication.
