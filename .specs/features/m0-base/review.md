verified_sha: 2123cc3e9dc0eeef73681787c06c93fa90d48d1a
fix_pass_sha: b0ae405781b5774e4ba584034810b5eb7080dbce

# Review: M0. Base no ar

**Verdict:** the build does what the request, the plan and the quoted answers ask, with one low-severity defect confirmed (F1). No `## Must never` row was broken on any path tried. Not verified: criteria 19 and 21, because the repository is not on GitHub yet; only the workflow was read.

How it was checked: a clone of the commit in a scratch directory, run in development (port 3201) and production (port 3200) mode on throwaway databases, driven with headless Chromium at 375px and 1280px. Servers stopped and databases dropped afterwards. The app on port 3000 only received `GET /entrar`.

## Findings

### F1 (low): a long address with many `&` answers 500 instead of going to `/entrar`

- **Breaks:** criteria 6 and 10, for a visitor without a session.
- **Where:** `packs/identity/app/models/identity/return_path.rb`, `MAX_LENGTH = 2_000`, stored by `require_authentication` in `packs/identity/app/public/identity/authentication.rb`.
- **Cause, inferred:** the limit counts characters of the path, but the 4 KB limit applies to the encrypted cookie. The JSON serializer most likely writes each `&` as `\u0026` (6 characters), so a path under 2,000 characters can still overflow.
- **Probe:** `GET /?` followed by `a=1&` 300 times (1,202 characters), no cookies.
  - Development: 500, `ActionDispatch::Cookies::CookieOverflow in WeeksController#show`.
  - Production: 500, `_community_poc_session cookie overflowed with size 5082 bytes`.
- **Reach:** small. These returned 302 as expected: 1,998 characters with no `&`, 1,992 with 10, 1,887 with 40, 907 with 150.

### Captures

None: the feature has no captures, so there are no `differs` rows. The screens were compared with DESIGN.md:

| Item | Expected | Result |
| --- | --- | --- |
| Page background and text | `ink`, `paper` | same |
| Page title | 32 to 40px, weight 600, 1.05, -0.03em | same (32px at 375, 40px at 1280) |
| Main button | `gold` on `ink` text, 48px, 14px/600, at most one per screen | same (one on login and signup, none on `/`) |
| "Sair" button | 40px, 18px side padding, 1px line | same |
| Corners | radius 0 | same |
| Form card | 28px 24px padding, 1px `line-dark` | same |
| Error text, field border and notice | `error` | same |
| Keyboard focus | 2px `gold` outline | same on every link, field and button of `/cadastro` |
| Fonts | Geist and Geist Mono served by the app | same; no request left the app's origin |
| Horizontal scroll at 375 and 1280 | none | none, including a 200-character name with no spaces and the 404 and 500 pages |

## What was confirmed

| Criteria | Result |
| --- | --- |
| 1, 2, 4 | signup opens the session and shows the name; invalid fields return 422 with the messages, name and e-mail kept, password empty; 72 bytes accepted, 73 refused |
| 3 | `ANA@x.com` refused with `ana@x.com` existing; two simultaneous signups gave one 303 and one 422 with the error on the field |
| 5 | parameters logged as `[FILTERED]`; the test passwords do not appear in the logs |
| 6, 10, 12 | redirects as specified; `/?de=teste` recovered through signup; external paths covered by reading the code and the passing unit test |
| 8, 9 | same 422 text for unknown e-mail and wrong password; ` ANA@x.com ` logs in; cookie signed, `HttpOnly`, `Lax` |
| 11 | old cookie goes to `/entrar`; the other browser stays logged in; the back button does not show the page again |
| 13 | session survives with only the persistent cookie; last use 6 days ago stays and renews, 8 days ago goes to `/entrar` (date changed in the throwaway database) |
| 14 | attempts 1 to 10 returned 422 and the 11th 429, mixing upper and lower case; another e-mail on the same IP logged in; the signup limit also returned 429 |
| 15 | the task swaps the password, ends the sessions and leaves other accounts alone; unknown or missing e-mail exits 1 |
| 16, 17, 18 | `bin/ci` exits 0 on the clean clone; `platform` using `Identity::Profile` and a declared cycle each exit 1 in the Packwerk step; a failing test, no test files and zero tests run each exit 1 in `bin/test-packs` |
| 20 | `bin/setup --skip-server` created new databases from a clone; `mise install` and an empty Docker volume were not tried |
| 22 | no key, `.env` or credentials file in the Git history |
| 23 | `/nao-existe` in production returns 404 with the page in Portuguese; the 500 page was opened directly |

## Notes

- `POST /entrar` with a null byte in the e-mail returns 500; only a hand-made request sends that.
- Criteria 17 and 18 were run step by step, not through the whole `bin/ci`; it runs the same commands.
- In development, the SQL log shows the e-mail and the bcrypt hash on signup; the password itself never appears.
- Rows of expired sessions are never deleted from `identity_sessions`; they stop being valid, but the table only grows.
- Login does not call `reset_session`, so the Rails session and its CSRF token continue from before the login; the login session itself is a new row.
- Logging in again in the same browser ends the previous session, and a return address over 2,000 characters goes to `/`; both are reasonable, but neither is in the plan.
- The layout calls `authenticated?`, so a future controller that uses it without including `Identity::Authentication` will fail to render.
- `bin/ci` runs `bin/setup`, which clears the developer's local logs on every run.
- Criteria 19 and 21 stay open until the repository exists: the disposable red branch and the protection of `main`, which must require the job named `ci`.
