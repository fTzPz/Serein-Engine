# Contributing

## Priority

Restore and verify the original v2.0.1 Windows x64 build first. Large gameplay, modding, editor, architecture, and UI changes must wait for a stable baseline.

## Branches and commits

- Keep `main` as the reviewed baseline.
- Use `develop` for current work and focused branches for individual changes.
- Preserve the original imported tree and its provenance separately from later patches.
- Review each diff and run checks appropriate to the change before every commit.
- Use descriptive messages such as `fix: preserve settings after restart`, only when that change actually exists.
- Do not merge experimental changes into `main` without review and verification.
- Do not force-push without the owner's explicit permission.

## Source preservation

Do not delete original source files, rewrite the engine from scratch, or replace implemented behavior with stubs. Preserve original resources, credits, and license notices.

If imported documentation conflicts with the preparatory documents, retain the original document unchanged in the preserved import and record how the maintained documentation was derived. Do not silently overwrite it.

Maintain existing chart, save, mod, scripting, and editor compatibility where technically possible. Determine those formats from the source before changing them. Agree on serious architecture changes with the owner.

## Validation

Report the exact build and test commands, source revision, environment, outcomes, and relevant logs. Do not hide compiler errors or mark untested functionality as passed.

Use the statuses in [TESTING.md](docs/TESTING.md). Manual tests are required when automation cannot verify behavior. A checklist is a procedure, not evidence that a test passed.

Update [CHANGELOG.md](CHANGELOG.md), [ROADMAP.md](ROADMAP.md), and the affected technical documentation when behavior or project status changes.

## Access and external services

Keep the repository private. Do not commit credentials, private signing keys, tokens, local authentication files, or secret values in logs. Review imported files before publishing them.

Preserve third-party licenses and attribution. Do not select replacement terms for upstream code or assets. Do not use paid services or publish a release without the required owner agreement. The owner chooses the next release version.

## Phase reporting

After each phase, report completed work, changed files, discovered and resolved problems, actual validation results, branch and commit links, compilation status, remaining work, and the next phase. If a phase is blocked, report partial progress and the blocker without declaring it complete.
