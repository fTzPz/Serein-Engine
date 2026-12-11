# Known Issues

Updated: 2026-12-11.

## Confirmed project blockers

| ID | Finding | Evidence | Next action |
| --- | --- | --- | --- |
| SETUP-001 | Both archive locations are missing | No URLs or archive paths in the available request; workspace and attached repository inventory contained no archives | Owner supplies two archive URLs, local paths, or the original download page |
| SETUP-002 | Original source and assets are unavailable | No source import has been performed | Obtain and inspect the archives |
| SETUP-003 | Dependency and build requirements are unknown | No original manifest or build guide has been inspected | Complete source audit before choosing versions or installing tools |
| SETUP-004 | CLI access to private GitHub repositories is not authenticated | `gh auth status` reported no logged-in GitHub hosts | Use the connected GitHub tools for current documentation work; establish local Git authentication when needed for a full checkout |

## Resolved setup blockers

- The private repository was created after the owner signed in through the browser.
- Connected GitHub metadata confirms repository administration and push permissions.

## Engine defects

None have been established. This means the engine has not yet been inspected or tested; it does not mean that no defects exist.

No build has been attempted, so there is no compiler failure to classify or hide. No gameplay, modding, editor, save, shader, or performance result is available.

## Recording future issues

Record the source revision, environment, exact reproduction steps, expected and actual behavior, severity, relevant log or capture, and any affected fixtures. Link the fixing commit and a real regression result before marking an engine issue resolved. Do not put secret values in issue reports.
