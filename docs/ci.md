# Build, test and release pipeline

Everything here runs on **Godot 4.8-stable**, pinned by exact version in
every workflow. The engine binary and the export templates are downloaded from
the official GitHub release and verified against that release's own
`SHA512-SUMS.txt` before use.

- [Run every check locally](#run-every-check-locally)
- [Writing tests](#writing-tests)
- [The workflows](#the-workflows)
- [The dev channel: one-tap updates on the phone](#the-dev-channel-one-tap-updates-on-the-phone)
- [What the repository owner must enable](#what-the-repository-owner-must-enable)
- [Secrets](#secrets)
- [The debug key](#the-debug-key)
- [The COOP/COEP decision](#the-coopcoep-decision)
- [Decisions worth knowing about](#decisions-worth-knowing-about)
- [Bumping the pinned versions](#bumping-the-pinned-versions)

---

## Run every check locally

One command runs exactly what CI runs, in CI's order:

```bash
.github/scripts/check_all.sh
```

It needs `godot` on `PATH` (or `GODOT_BIN` pointing at it) and the Python
tooling:

```bash
pip install -r .github/requirements-ci.txt
```

It does not stop at the first failure — one run tells you everything that is
broken.

### The individual stages

Each stage is also a command of its own, and they are the same commands CI
invokes. Run them from the repository root.

| What | Command |
| ---- | ------- |
| Import (builds `.godot/`, registers global classes) | `godot --headless --path . --import` |
| Lint | `gdlint .` |
| Format check (advisory; see [below](#gdformat-is-advisory-everywhere)) | `gdformat --check scripts tools tests` |
| Format our code, in place | `gdformat scripts tools tests` |
| GDScript parse check | `.github/scripts/check_scripts.sh` |
| Boot smoke test | `.github/scripts/smoke_boot.sh` |
| Test suite | `.github/scripts/run_tests.sh` |
| Test suite, raw runner | `godot --headless --path . -s addons/gut/gut_cmdln.gd` |
| Web export | `godot --headless --path . --export-release "Web" build/web/index.html` |

> `gdlint` resolves `.gdlintrc` from the **current working directory**
> upwards, so it only picks up this project's configuration when run from the
> repository root.
>
> `gdformat` takes explicit paths because, unlike `gdlint`, it has no
> `excluded_directories` setting — a bare `gdformat .` would also rewrite
> vendored GUT under `addons/` and the prototypes under `legacy/`.

Run the import at least once before the test suite: GUT's test scripts
`extends GutTest`, and that class name only resolves once the global class
registry in `.godot/` exists.

---

## Writing tests

The harness is **GUT (Godot Unit Test) 9.6.1**, vendored at
`addons/gut/`.

### Conventions — write new tests this way

| | |
| --- | --- |
| Where tests live | `tests/`, in subdirectories by kind — `tests/unit/` today |
| File name | **`test_*.gd`** — the `test_` prefix is how GUT finds them |
| Base class | `extends GutTest` |
| Test function name | `func test_*() -> void:` |
| Run them | `.github/scripts/run_tests.sh` |

Subdirectories of `tests/` are searched recursively, so you can add
`tests/gameplay/`, `tests/levels/` and so on without touching any
configuration.

### The other kind: standalone `*_test.gd` scripts

`tests/` also holds a test written before this harness existed —
`tests/tuning_grammar_test.gd`. It `extends SceneTree`, asserts for itself and
`quit()`s with a status, and is run directly:

```bash
godot --headless --path . --script res://tests/tuning_grammar_test.gd
```

GUT cannot collect those: they do not extend `GutTest` and they do not match
its `test_*` prefix. So `run_tests.sh` runs them as an explicit **second
phase** after the GUT suite, discovering them by the mirrored naming
convention:

| Suffix `*_test.gd` | standalone `SceneTree` script, run directly |
| ------------------ | ------------------------------------------- |
| **Prefix `test_*.gd`** | **GUT test, collected into the suite** |

This is a bridge, not a second supported harness. Without it a standalone test
would be silently skipped, which is the worst outcome available: the coverage
is gone *and* the build is green. Both phases fail the build, so nothing is
silent either way.

**New tests should be GUT.** Porting `tuning_grammar_test.gd` is a small job —
`extends GutTest`, rename to `tests/unit/test_tuning_grammar.gd`, and swap its
`_equal`/`_true` helpers for `assert_eq`/`assert_true`, which already report
far better failure messages. Once `tests/` holds no `*_test.gd` files, phase
two becomes a no-op and the block in `run_tests.sh` can go.

Selection is configured once, in `.gutconfig.json` at the repository root, so
the script and the raw runner agree on what the suite is. The editor's GUT
panel keeps its own settings and does not read that file: set its pre-run hook
to `res://tests/death_watch.gd` there, or the tests that announce a death fail
in the panel. Prefer adding a file over editing that config.

### A worked example

```gdscript
extends GutTest
## One sentence on what this file is responsible for.


func test_the_thing_does_what_it_says() -> void:
	assert_eq(2 + 2, 4, "a message that explains the intent, not the maths")
```

Useful GUT facilities: `add_child_autofree()` to put a node in the live tree and
have it freed at the end of the test, `await wait_physics_frames(n)` to let
`_physics_process` run (note: **not** `wait_frames`, which is deprecated), and
`assert_is`, `assert_has`, `assert_gt` and friends. Full reference:
<https://gut.readthedocs.io>.

### Three things that will fail your test for you

- **Engine errors and `push_error` fail the test.** `.gutconfig.json` sets
  `failure_error_types` to `["engine", "gut", "push_error"]`, which is GUT's
  default. A test that triggers an engine error fails even if every assert
  passes. `push_warning` is allowed through.
- **Zero tests is a failure.** `run_tests.sh` reads GUT's JUnit report and
  fails if it reports no tests. This is deliberate: GUT's CLI entry point
  `quit(0)`s if the project's class cache has not been built, so a job checking
  only the exit code would go green having run nothing.
- **A death you did not announce fails the test.** `.gutconfig.json` installs
  `tests/death_watch.gd` as GUT's pre-run hook. It counts every death of a
  prince inside a `Game`, however the test built the scene, and fails the test
  on the first one it was not told about: the checkpoint respawn brings him
  back whole, on the floor, so "alive and unhurt" after a few seconds of play
  proves nothing on its own. A test that kills him on purpose says so first,
  with the exact count:
  `const DeathWatch := preload("res://tests/death_watch.gd")` and
  `DeathWatch.expect_deaths(1)`. Fewer deaths than announced fails too. The
  editor's GUT panel keeps its own settings; set its pre-run hook to the same
  file, or `tests/unit/test_death_watch.gd` fails there to say it is missing.

### Keep a test file under twenty tests

`.gdlintrc` sets `max-public-methods: 20`, and every `test_*` function counts
as public. Twenty tests in one file is the point at which it is covering more
than one thing — split it rather than raising the limit.

### The existing smoke tests

Two files, twelve tests, which exist to prove the harness works end to end:

- `tests/unit/test_project_settings.gd` — asserts that the settings
  `tools/configure_project.gd` claims to write are actually in effect
  (viewport, stretch mode, physics tick, renderer, texture filter, and that
  every input action is mapped and has events bound). These guard the project's
  rule that configuration lives in code and not in editor state: change a
  setting through the editor UI without updating the script and these fail.
- `tests/unit/test_boot_scene.gd` — loads `scenes/boot.tscn`, instantiates it
  into the live tree, runs `_ready()`, and checks the constant naming the scene
  it hands off to.

---

## The workflows

### `android.yml` — the development build, on every push to `main`

For trying the game on a phone. On every push to `main` (documentation-only
pushes aside), and on demand from the Actions tab, two jobs:

| Job | Permissions | Does |
| --- | --- | --- |
| `apk` | `contents: read` | stamps the build (below), exports the Android preset as a **debug** build, signs it with [the debug key](#the-debug-key), checks the signature with `apksigner` and that every level is in the APK, and uploads the run's artifact `swordknights-debug-apk`, kept fourteen days |
| `publish` | `contents: write` | `main` only: replaces the APK and `version.json` on the rolling **`dev` pre-release**, moves the `dev` tag to the commit, writes the release notes from the commit. See [the dev channel](#the-dev-channel-one-tap-updates-on-the-phone) |

**The build is stamped before it is exported.** `stamp_version.sh --dev`
writes `version/code` = the workflow's **run number** and
`version/name` = `0.1.0-dev+<short sha>` into `export_presets.cfg`, and the
same values, the channel `dev` and the feed URL into
`scripts/core/build_stamp.gd`. Android only installs an APK over the copy on
the phone when its version code is higher; the run number rises by one on
every run of this workflow and is never reused. It is per workflow, so if the
dev build ever moves to another workflow its numbering restarts at 1; add the
old workflow's last run number to `GITHUB_RUN_NUMBER` in the stamp step then,
or phones will not take the new builds. The stamp is never committed.

**`publish` refuses to go backwards.** It reads the `code` in the published
`version.json` first, and a run whose build number is lower — a re-run of an
old run — leaves the release alone and says so.

**Concurrency.** On `main` a run is never cancelled by the next push, because a
cancel halfway through `publish` would leave the release without its APK.
GitHub keeps at most one run waiting per group and drops older waiting ones, so
a burst of pushes builds the first and the last. Runs on other branches still
cancel each other. `publish` also has its own group, `dev-release`.

**Why this workflow owns the APK, and `pages.yml` no longer builds one.**
Before, the same debug APK was exported twice per push — once here as an
artifact, once in `pages.yml` to copy onto the site. A release asset downloads
without a login and has a URL that never changes, so the site now links to the
`dev` asset and the second export is gone. It also means an APK fetched from
the site is the stamped build that will later offer the next one; a copy built
by `pages.yml` would not have been stamped. The artifact is still uploaded,
for anyone who wants the APK of one particular run.

Three things every export job needed, found when this one was first run — the
web deploy had been failing on every push since the pipeline was written:

- **Template directory name.** Godot looks for its export templates under
  `export_templates/4.5.1.stable` — a dot before the suffix — and writes the
  same into `version.txt`. `setup-godot` installed them under the dashed
  release name, `4.5.1-stable`, and compared the two spellings.
- **ETC2/ASTC.** Godot's Android exporter refuses to export unless
  `rendering/textures/vram_compression/import_etc2_astc` is on, and headless
  it says so with an empty list of reasons. It is set in
  `tools/configure_project.gd`; the pixel art is imported lossless, so it
  changes nothing on screen.
- **SDK and JDK paths.** These live in Godot's editor settings, not the
  project, and on a fresh runner Godot guesses `~/Android/Sdk`. Both Android
  workflows (`android.yml`, `release.yml`) write `ANDROID_HOME` and
  `JAVA_HOME` into the editor settings after the import step.

And a fourth, found when the web build was first played rather than only
exported:

- **The level files.** `levels/*.txt` are plain text read with `FileAccess`,
  not imported resources, and `export_filter="all_resources"` packs only
  resources. Every export so far — web, Android, release — booted to the menu
  and then opened an empty world in Adventure, Feel Lab and both duels; only
  Endless, which generates its levels, worked. Every preset now carries
  `include_filter="levels/*.txt"`; `pages.yml` fails if any level is missing
  from the web pack, and `android.yml` if any is missing from the APK.

### `ci.yml` — on push to `main` and on every pull request

Two jobs, run in parallel.

**`lint`** — Python 3.12, `gdtoolkit` pinned in
`.github/requirements-ci.txt`.

1. `gdlint .` — blocking.
2. `gdformat --check scripts tools tests` — advisory, see
   [below](#gdformat-is-advisory-everywhere).

**`check`** — Godot 4.8, no export templates (they are a 1.3 GB download and
nothing in this job exports).

1. `godot --headless --path . --import` — builds the import cache, the UID cache
   and the global class registry.
2. `.github/scripts/check_scripts.sh` — parse-checks every `.gd` file we own.
3. `.github/scripts/smoke_boot.sh 60` — boots the project headlessly and fails
   on any engine or script error.
4. `.github/scripts/run_tests.sh` — the GUT suite, with the JUnit report
   uploaded as an artifact (`gut-test-results`) whether it passes or fails.

Why three separate validation steps rather than one:

> **`--import` does not fail on a GDScript parse error.** Verified on 4.5.1: a
> file containing deliberate garbage imported "successfully" with exit code 0.
> The only parse check the engine offers is `--check-only`, whose help text is
> explicit that it is "use with `--script`" — one file per invocation — so
> `check_scripts.sh` drives it in a loop and aggregates the failures.
>
> And a file can parse perfectly and still fail the moment the scene tree
> touches it. `smoke_boot.sh` catches that class of problem, and because Godot
> prints runtime errors but still exits 0, it reads the output rather than
> trusting the exit code.

### `pages.yml` — the public site, on push to `main` and on demand

Builds and publishes the project's public page: what the game is, screenshots,
and the web build to play under `play/`. Its **Download the APK** button links
to the `dev` pre-release's asset
(`https://github.com/<owner>/<repo>/releases/download/dev/swordknights-dev.apk`),
which [`android.yml`](#androidyml--the-development-build-on-every-push-to-main)
publishes; this workflow builds no APK of its own. Three jobs:

| Job | Needs Pages? | Does |
| --- | --- | --- |
| `web` | no | exports the Web preset; checks the four files exist, that no `*.worker.js` was emitted, and that every `levels/*.txt` is in `index.pck` |
| `site` | no | `site/assemble.sh`: copies `site/public/`, puts the export under `play/`, writes the engine's size, the commit and the `dev` APK's URL into the page, and uploads the result with `actions/upload-pages-artifact` |
| `deploy` | **yes** | `main` only: checks that Pages is enabled with Source "GitHub Actions" and says so plainly if not, then `actions/deploy-pages` |

The split is deliberate. Until the repository owner enables Pages (see
[below](#what-the-repository-owner-must-enable)), only `deploy` fails, with an
error naming the setting; the two build jobs still run and stay green, so a
broken export is never hidden behind a missing setting, and the finished site
is downloadable from the run as the `github-pages` artifact. Before this, every
run died at `actions/configure-pages` with "Get Pages site failed ... Not
Found" before the web export was ever attempted. `configure-pages` is gone: it
only reads settings this static site does not use, and its failure explained
nothing.

**Run it on a branch** from the Actions tab (*Run workflow* → pick the branch)
to build the whole site without publishing it: `deploy` is skipped for
anything but `main`.

**The page's sources** are in `site/`, which carries a `.gdignore` so the
engine never imports them and they stay out of the game's pack:

| | |
| --- | --- |
| `site/public/` | the page — `index.html`, `style.css`, `site.js`, `font/`, `img/` — copied as is, apart from the `{{PLACEHOLDERS}}` |
| `site/assemble.sh` | the one place the page and the export meet, and where the APK link is written; runs locally too |
| `site/render_images.sh` | re-renders every image on the page from the game, in both themes, with `tools/screenshot.gd` and `tools/duel_stills.gd` |
| `site/webfont.py` | traces the game's own bitmap typeface into the two web fonts the page is set in |

The screenshots are committed, not rendered in CI: each one should be looked at
before it goes on the page. Re-run `site/render_images.sh` after a visual
change and review the images in the diff. The exports and the APK are never
committed; they exist only in the workflows' artifacts, on the site and on the
`dev` release.

To preview the site locally:

```bash
godot --headless --path . --export-release "Web" build/web/index.html
site/assemble.sh --web build/web --out build/site
python3 -m http.server -d build/site 8000
```

`REPOSITORY=owner/repo` points the APK button at a fork's `dev` release;
`pages.yml` sets it from `github.repository`.

**How the game is embedded.** The site does not mount the engine into its own
page. `play/` is the export exactly as Godot writes it, and the landing page
links to it. On a wide screen with a mouse, `site.js` swaps the poster for an
`<iframe src="play/">` on click; on a phone the link is left alone and the game
opens full-window, which is how a landscape game with touch controls wants to
be played. That only works because of the
[COOP/COEP decision](#the-coopcoep-decision): the single-threaded build needs
no cross-origin isolation, so a same-origin iframe on GitHub Pages runs it with
no headers at all. A threaded build would need the isolation headers on the
landing page as well as on `play/`, which Pages cannot send, and the `web`
job's worker-file check stops that before it ships. Nothing loads the engine
until the visitor asks: the page itself is about 100 KB, the engine about
39 MB.

**The APK** the site links to is the `dev` pre-release's, signed with
[the debug key](#the-debug-key), which stays the same from build to build, so
each new build installs over the last. The page tells people what to do when
Android refuses an install as signed differently: uninstall once.

`concurrency` is set to one run per branch and deliberately **not**
`cancel-in-progress`: cancelling a Pages deployment midway can leave the site
half-published.

### `release.yml` — on tag `v*`

Four jobs. `.github/scripts/stamp_version.sh` writes the tag into
`export_presets.cfg` and `scripts/core/build_stamp.gd` inside the runner
first, so the committed files need no commit per release. They hold the last released
version, which dev builds and the title screen show: raise both after a release. `v1.2.3` becomes
`version/name "1.2.3"` and `version/code 10203`, which keeps the Android
version code rising with the tag, and the stamp's channel becomes `release`,
which never checks for updates. A tag that is not `vMAJOR.MINOR.PATCH` fails
the job rather than being stamped as nonsense.

Release codes (10203) and dev codes (run numbers) are separate ranges and do
not need to interleave: a release and a dev build are signed with different
keys, so Android never installs one over the other whatever their codes say.

| Job | Runner | Produces |
| --- | ------ | -------- |
| `web` | `ubuntu-latest` | `swordknights-<tag>-web.zip` |
| `android` | `ubuntu-latest` | `swordknights-<tag>.apk`, signed, and verified with `apksigner verify` |
| `ios` | `macos-latest` | `.ipa` if signing secrets are set, otherwise a zipped Xcode project |
| `publish` | `ubuntu-latest` | the GitHub Release, with everything above attached |

None of these goes to Google Play, which takes an app bundle under the id
`at.movingbytes.swordknight`: that is the **Google Play** preset, built by hand
with `.github/scripts/build_play.sh v1.2.3` (its header lists what it needs).
The preset is the Android one but for the id and the wrapper, which
`tests/unit/test_play_preset.gd` holds. The store's text, pictures and the
answers to its questionnaires are in `store/google-play/`.

`.github/scripts/upload_play.py BUNDLE.aab` puts the bundle on the internal
track as a draft, with a service account's key named by `PLAY_SERVICE_ACCOUNT`;
`--check` only asks whether that key may edit the app. The app itself has to be
created in the Console first.

The `ios` job is `continue-on-error: true` — best effort by design. Without an
Apple Developer team id, a signing identity and a provisioning profile there is
no signed `.ipa` to be had, and the release should still go out with Web and
Android.

`publish` uses the preinstalled `gh` CLI rather than a third-party release
action, and uploads with `--clobber`, so re-running the workflow on the same tag
is idempotent. It never touches the `dev` tag or release, and `android.yml`
never touches anything else.

The Android job uses the Android SDK that is **already on the GitHub-hosted
ubuntu image** and fails with a clear message if it is absent, so there is no
third-party setup action in this pipeline. Every action used is first-party
`actions/*` or the local composite action, each pinned to a major version tag.

### `.github/actions/setup-godot` — the shared installer

A local composite action used by all three workflows. It caches the editor
(`godot-editor-<os>-<version>`) and, when asked, the export templates
(`godot-templates-<version>`), verifies both against the release's
`SHA512-SUMS.txt`, puts `godot` on `PATH`, exports `GODOT_BIN`, and then
**asserts that the version it installed is the version that was requested** —
so a stale cache entry restored under the right key cannot silently build the
wrong engine. With `templates: 'true'` it additionally checks the templates'
`version.txt` against the editor version.

### `.github/dependabot.yml`

Watches `github-actions` only, weekly, with routine `actions/*` minor and patch
bumps grouped into a single PR. Nothing else in the repository has a manifest
Dependabot understands — Godot is pinned by version string in the workflows,
GUT is vendored, and `gdtoolkit` is pinned in `.github/requirements-ci.txt`.
Those three move by hand; see
[Bumping the pinned versions](#bumping-the-pinned-versions).

---

## The dev channel: one-tap updates on the phone

The owner tests debug APKs on a phone. Without this, every update meant opening
the Actions run in a browser, downloading the artifact zip, unzipping it and
installing. Now the game tells you a newer build exists, and one tap starts the
install.

**Why not straight from the Actions artifact.** Artifacts cannot be downloaded
without an authenticated token, even on a public repository; they arrive as a
zip and they expire. The app would have to carry a token, which is out of the
question. Release assets on a public repository download without one, so the
channel is a release.

**The pieces:**

| | |
| --- | --- |
| Release | <https://github.com/andreas83/swordknights/releases/tag/dev> — a pre-release on tag `dev`, title `Development build <n>`, notes from the commit(s) that were built |
| APK | <https://github.com/andreas83/swordknights/releases/download/dev/swordknights-dev.apk> — same URL for every build |
| Manifest | <https://github.com/andreas83/swordknights/releases/download/dev/version.json> |
| Written by | `android.yml`, job `publish`, via `.github/scripts/dev_manifest.sh` |
| Read by | `UpdateCheck` (`scripts/core/update_check.gd`) at the title screen; decisions in `DevUpdate` (`scripts/core/dev_update.gd`) |

`version.json`:

```json
{
  "code": 57,
  "name": "0.1.0-dev+4f2c9e1",
  "sha": "4f2c9e1…(40 hex)",
  "date": "2026-11-03T10:42:32Z",
  "apk_url": "https://github.com/andreas83/swordknights/releases/download/dev/swordknights-dev.apk",
  "apk_sha256": "…",
  "signer_sha256": "…"
}
```

The app needs only `code` and `apk_url`; the last two are for a person working
out why an install failed.

**In the app.** A build checks only if it is a debug build *and* stamped with
channel `dev` *and* has a feed URL — which only `android.yml` produces. A run
from the editor carries no channel; a release build is not a debug build and is
stamped `release` with no feed. Two independent locks, so neither a stamping
mistake nor a debug export of a tag is enough to make a build call home.
`tests/unit/test_update_check.gd` and `tests/unit/test_dev_update.gd` hold
both, and also that the committed stamp is unstamped.

At the title screen it fetches the manifest with `HTTPRequest`, in the
background, with an eight-second timeout. If `code` is higher than its own, a
plaque hangs from the lintel: **UPDATE AVAILABLE · BUILD n** (see
[`docs/ui.md`](ui.md#title-screen)). Tapping it hands `apk_url` to
`OS.shell_open`: the browser downloads the APK and Android offers to install
it over the running copy. Godot cannot install a package itself without an
Android plugin (`REQUEST_INSTALL_PACKAGES` plus a `FileProvider` intent); the
browser route needs neither and is the one Android already trusts. Offline, a
404 before the first publish, a rate limit, a timeout or a malformed manifest
all show nothing and log nothing. The settings page shows the running build:
name, number and commit.

**What can still stop an update:** a changed signing key. If the key changes,
Android refuses the new build as "conflicts with an existing package", and the
game has to be uninstalled once. That is what [the debug key](#the-debug-key)
is about.

---

## What the repository owner must enable

Three things, all in the repository's own settings. Until the first two are
done, `pages.yml`'s `deploy` job will fail and the site will not be online.

1. **Pages source must be GitHub Actions. This is not done yet.**
   *Settings → Pages → Build and deployment → Source: **GitHub Actions***.
   Not "Deploy from a branch" — this pipeline publishes an artifact, there is
   no `gh-pages` branch. Only someone with admin rights on the repository can
   do this; no workflow can, because `GITHUB_TOKEN` is not allowed to create a
   Pages site. Until it is done, every `pages.yml` run ends with `deploy`
   failing on *"GitHub Pages is not enabled for this repository"*, while
   `web`, `apk` and `site` pass. After switching it on, re-run the failed
   `deploy` job (or the whole workflow) and the site appears at
   `https://<owner>.github.io/swordknights/`.

2. **Workflow permissions.**
   *Settings → Actions → General → Workflow permissions*. The workflows each
   request what they need in their own `permissions:` block, so the repository
   default can and should stay at **Read repository contents and packages
   permissions**. What must be allowed is that workflows *can* request more:
   if your organisation restricts `GITHUB_TOKEN` permissions, `pages.yml` needs
   `pages: write` and `id-token: write`, and `release.yml` and the `publish`
   job of `android.yml` need `contents: write`. On a personal repository
   nothing restricts this, and nothing needs changing.

3. **A `github-pages` environment** is created automatically on the first Pages
   deployment. If your organisation requires environment approvals, that
   environment will need a reviewer or the deployment will sit pending.

4. **Recommended: the debug keystore secret.** Not required — `android.yml`
   falls back to the Actions cache — but the cache can be evicted, and then the
   phone needs an uninstall. Ten minutes, once; see
   [the debug key](#the-debug-key).

Nothing else. No self-hosted runners, no org-level secrets, and no third-party
app installations.

---

## Secrets

Set under *Settings → Secrets and variables → Actions → Repository secrets*.
None of these are needed for `ci.yml` or `pages.yml`. `release.yml` reads the
release ones; `android.yml` reads the optional debug ones.

### Android — optional, for development builds

| Secret | What it is |
| ------ | ---------- |
| `DEBUG_KEYSTORE_B64` | The debug keystore, base64 on one line. When set, it signs every dev build and the cache is not used |
| `DEBUG_KEYSTORE_ALIAS` | Only if your keystore's alias is not `androiddebugkey` |
| `DEBUG_KEYSTORE_PASSWORD` | Only if its store/key password is not `android` |
| `KEYSTORE_EXPORT_PASSPHRASE` | Temporary: only while [exporting the cached key](#keep-the-key-you-have-no-uninstall); delete it afterwards |

### Android — required for a release

| Secret | What it is |
| ------ | ---------- |
| `ANDROID_KEYSTORE_BASE64` | The release keystore, base64-encoded |
| `ANDROID_KEYSTORE_ALIAS` | The key alias inside that keystore |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore/key password |

Generate a keystore once and keep it somewhere safe — if you lose it you cannot
ship an update to an existing Play Store listing.

```bash
keytool -genkeypair -v \
  -keystore swordknights-release.keystore \
  -alias swordknights \
  -keyalg RSA -keysize 4096 -validity 10000

# What goes into ANDROID_KEYSTORE_BASE64:
base64 -w0 swordknights-release.keystore
```

The workflow decodes it into `$RUNNER_TEMP/signing/` — outside the workspace,
so it cannot be swept into an export or an artifact — `chmod 600`s it, and
deletes it in an `if: always()` step.

**No Android credential is ever written into `export_presets.cfg`.** Godot 4.5
reads the keystore straight out of the environment, which the workflow sets from
these secrets:

```
GODOT_ANDROID_KEYSTORE_RELEASE_PATH
GODOT_ANDROID_KEYSTORE_RELEASE_USER
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
```

### iOS — optional; without them the job still produces an Xcode project

| Secret | What it is |
| ------ | ---------- |
| `IOS_TEAM_ID` | Apple Developer team id, 10 characters |
| `IOS_CODE_SIGN_IDENTITY` | e.g. `Apple Distribution: Your Name (TEAMID)` |
| `IOS_PROVISIONING_PROFILE_UUID` | UUID of the provisioning profile |

Unlike Android, Godot has **no environment-variable path** for these — they
have to be in the preset. So the committed preset keeps them empty and
`.github/scripts/ios_signing_overlay.sh` writes them in the runner at build
time, never echoing the values back into the log. All three must be set; with
any of them missing the script leaves `application/export_project_only=true`
and the export emits an Xcode project instead of a signed `.ipa`.

A genuinely store-ready `.ipa` also needs the provisioning profile and the
signing certificate installed into a keychain on the macOS runner. That is not
wired up here — it is the remaining work on the iOS path.

---

## The debug key

Android installs an APK over the copy on the phone only if both are signed
with the same key. So every development build has to be signed with the same
debug key, or each update fails with "App not installed" / "conflicts with an
existing package" until the game is uninstalled.

`android.yml` takes the key from, in order:

1. **The `DEBUG_KEYSTORE_B64` secret**, when it is set. It does not expire, and
   pull requests from forks cannot read it.
2. **The Actions cache**, key `android-debug-keystore-v1`, when it is not. The
   first run that found neither generated a key there, and every run since has
   restored it. The weakness: GitHub evicts a cache entry nobody has read for
   **seven days**, so a week with no push to `main` that touches the game means
   a new key and an uninstall. Every workflow run in the repository can read
   the cache, including one from a pull request.
3. **A new key**, generated when both are missing. The run says so with a
   warning.

Each build's release notes carry its signing-certificate SHA-256, so when an
install is refused you can see whether the key changed.

Moving the key into the secret is a one-time job for the owner — a workflow
cannot set a secret. There are two ways.

### Keep the key you have (no uninstall)

The cached key cannot be downloaded from the cache directly, so `android.yml`
has a manual switch that exports it, **encrypted**: on a public repository
every signed-in GitHub user can download a run's artifacts. You need the
GitHub CLI (`gh`), `openssl` and `keytool` (any JDK), and must have run
`gh auth login`.

```bash
# 1. A throwaway passphrase, only for the transfer.
openssl rand -base64 32 > passphrase.txt
gh secret set KEYSTORE_EXPORT_PASSPHRASE -R andreas83/swordknights < passphrase.txt

# 2. Run the workflow on main with the export switch on, and wait for it.
gh workflow run android.yml -R andreas83/swordknights --ref main -f export_keystore=true
sleep 10
run=$(gh run list -R andreas83/swordknights --workflow android.yml -L 1 \
  --json databaseId --jq '.[0].databaseId')
gh run watch "$run" -R andreas83/swordknights

# 3. Download and decrypt it.
gh run download "$run" -R andreas83/swordknights -n debug-keystore-encrypted -D export
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in export/swordknights-debug.keystore.enc -out swordknights-debug.keystore \
  -pass file:passphrase.txt

# 4. Check it: alias androiddebugkey, and the SHA256 line should match
#    "Signing certificate SHA-256" in the notes of the current dev release.
keytool -list -v -keystore swordknights-debug.keystore -storepass android \
  | grep -E 'Alias name|SHA256:'

# 5. Store it as the secret. (macOS: `base64 -i swordknights-debug.keystore`.)
base64 -w0 swordknights-debug.keystore \
  | gh secret set DEBUG_KEYSTORE_B64 -R andreas83/swordknights

# 6. Clean up. Keep swordknights-debug.keystore somewhere safe as a backup.
gh secret delete KEYSTORE_EXPORT_PASSPHRASE -R andreas83/swordknights
rm -rf passphrase.txt export
```

The run in step 2 also publishes a normal dev build. If its log says it
*generated a new* key, the cache had already been evicted and there was nothing
to keep: use the second way instead, or keep this new key, which the phone
will need one uninstall for either way. If the export step fails asking for
`KEYSTORE_EXPORT_PASSPHRASE`, step 1 did not take. The next push after step 5
logs "Signing with the keystore from DEBUG_KEYSTORE_B64".

Optionally, once the secret is in use, delete the cached copy so the key no
longer sits where every workflow can read it:
`gh cache delete android-debug-keystore-v1 -R andreas83/swordknights`.

### Make a new key (one uninstall)

```bash
keytool -genkeypair -noprompt -keystore swordknights-debug.keystore \
  -alias androiddebugkey -storepass android -keypass android \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
base64 -w0 swordknights-debug.keystore \
  | gh secret set DEBUG_KEYSTORE_B64 -R andreas83/swordknights
```

With a different alias or password, also set `DEBUG_KEYSTORE_ALIAS` and
`DEBUG_KEYSTORE_PASSWORD`. The first build signed with it will not install over
the build on the phone: uninstall the game once, install the new build, and
updates install in place from then on.

---

## The COOP/COEP decision

**The Web preset is built single-threaded, and that is why it works on GitHub
Pages.**

Godot's threaded web export uses `SharedArrayBuffer`, and browsers only hand
that out to a cross-origin-isolated document — one served with:

```
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

GitHub Pages serves static files and cannot set response headers. There are
only two ways out, and this project takes the first:

1. **Don't use threads.** `variant/thread_support=false` in
   `export_presets.cfg` makes Godot link its `web_nothreads_release` template,
   which never touches `SharedArrayBuffer` and needs no headers at all.
2. Ship the service-worker COEP shim (Godot's
   `progressive_web_app/ensure_cross_origin_isolation_headers`), which
   synthesises the headers from a service worker.

Option 1 was chosen. Verified locally: the exported `index.wasm` is
byte-identical to `web_nothreads_release.zip`'s `godot.wasm`, and no
`*.worker.js` is emitted. `pages.yml` re-checks the absence of that worker file
on every deploy.

It is also what lets the public site embed the game with a plain same-origin
`<iframe src="play/">`: a document that needs no isolation can be framed by one
that has none. See
[how the game is embedded](#pagesyml--the-public-site-on-push-to-main-and-on-demand).

### What it costs

- **No threaded WebAssembly.** Resource loading, asset decompression and audio
  mixing all run on the main thread. For a 320×180 pixel-art 2D platformer on
  the `gl_compatibility` backend this is not a meaningful loss; for a 3D game
  with heavy streaming it would be.
- **`WorkerThreadPool` is a no-op.** Any gameplay code that offloads work to a
  thread will silently run synchronously on web. Worth knowing before writing
  threaded code.
- Slightly larger `.wasm` (~38 MB uncompressed, ~9 MB over the wire gzipped)
  than the threaded build.

### Why not the service-worker shim

It would have let threads work on Pages, but it costs more than it gives here:
it requires `progressive_web_app/enabled=true`, which installs a service
worker that aggressively caches the build — exactly the wrong behaviour for a
playtest link, where every push should be the build you get. It also only
takes effect from the *second* page load, and it fails on any browser where the
service worker does not register.

### If you ever do need threads

Set `variant/thread_support=true`, set
`progressive_web_app/enabled=true` and
`progressive_web_app/ensure_cross_origin_isolation_headers=true`, and expect
the stale-cache behaviour — or host the build somewhere you control headers
(Cloudflare Pages, Netlify, S3 + CloudFront) and drop the shim. The guard in
`pages.yml` will fail the deploy until you do one of the two, which is the
point of it.

---

## Decisions worth knowing about

### Two gdlint rules are disabled, and why

`gdlint` is a hard gate everywhere. `.gdlintrc` is gdlint's own default rule
set with the directories that are not ours excluded (`legacy/`, `addons/`,
`.godot/`, `build/`) and exactly two rules turned off, both because they
misfire on idiomatic GDScript rather than because they found something
inconvenient:

- **`class-definitions-order`** — gdlint wants plain `var` before
  `@onready var`, and `const` before both. This codebase consistently does the
  opposite and puts the node references at the top of the class
  (`scripts/core/game.gd`, `scripts/player/player_input.gd`,
  `scripts/render/parallax_sky.gd`). That is the common Godot idiom and it puts
  the scene wiring where you look for it. The rule encodes one ordering
  opinion; the codebase has a different, consistent one.
- **`max-returns`** — counts every returning arm of a `match` as a separate
  return. `AsciiLevel.atlas_for()` (8 arms, tile kind → atlas coordinates) and
  `PlayerArt._posture()` (14 arms, state → pose) are dispatch tables, which is
  the clearest form GDScript offers. On this codebase the rule is almost
  entirely false positives.

Nothing else is switched off. In particular `unused-argument` stays on — see
[the open finding](#one-open-lint-finding) below.

### `gdformat` is advisory everywhere

It is run on every CI run and reported, but it fails nothing. The repository
has never been through it: `gdformat --check scripts tools tests` currently
wants to rewrite 19 of 28 files. Some of that is harmless line-joining, but
some loses information — in `tools/configure_project.gd` it strips the blank
lines that group the settings dictionary into four commented sections and
double-parenthesises a `print()`.

Making it a gate would mean reformatting most of the gameplay code, which is
under active development by two other workstreams. Adopting a formatter is a
project decision that wants its own commit, not something a build-pipeline
change should force through.

**To adopt it properly**, once the gameplay work has settled:

1. `gdformat scripts tools tests`, review the diff, commit it on its own.
2. In `ci.yml`, drop `continue-on-error: true` from the `gdformat` step.

### `.import` and `.uid` files **are** committed

This is the convention `main` settled on — every `scripts/**/*.gd.uid`,
`icon.svg.import` and `assets/tiles.png.import` is tracked — and it matches
Godot's own recommendation: committing them makes a fresh clone's first import
deterministic and keeps resource UIDs stable across machines.

This pipeline adds no such files of its own beyond those shipped inside
`addons/gut/`. The `.uid` files for anything added under `tests/` are
generated on the next import; commit them along with the test.

### One open lint finding

`gdlint` reports exactly one real problem against `main` as merged:

```
scripts/player/player.gd:355: Error: unused function argument 'delta' (unused-argument)
```

`_update_ladder(delta: float)` does not use `delta`. It is one of a family of
`_update_*(delta)` state handlers dispatched uniformly, so the signature is
right to keep — the fix is to mark the argument intentionally unused, which is
a one-character change gdlint's `function-argument-name` rule already allows:

```gdscript
func _update_ladder(_delta: float) -> void:
```

This was deliberately **not** fixed here: `scripts/` belongs to the gameplay
workstreams and a build-pipeline change has no business editing a 448-line file
someone else has open. The rule was left enabled rather than silenced, so CI
will stay red on this one line until it is fixed — which is the pipeline doing
its job, not a defect in it.

### The GUT editor panel is not enabled

The command-line runner does not need the editor plugin, so nothing enables it
and `project.godot` is untouched. If you want the GUT panel inside the editor,
add this one setting to `tools/configure_project.gd`'s `_apply_settings()` and
re-run it:

```gdscript
"editor_plugins/enabled": PackedStringArray(["res://addons/gut/plugin.cfg"]),
```

### Everything excluded from shipped builds

All four presets exclude `tests/*`, `docs/*`, `addons/gut/*` and
`.gutconfig.json` (`exclude_filter`), so neither the test suite nor its framework
is packed into the game, nor the pictures of this documentation, which were more
than half of what it weighed (`tests/unit/test_export_leaves_out.gd`). `legacy/` needs no exclusion —
it carries a `.gdignore`, so the engine never sees it at all.

---

## Bumping the pinned versions

| Thing | Pinned in | How |
| ----- | --------- | --- |
| Godot | `GODOT_VERSION` in each of the three workflows | Change all three. The composite action verifies the binary reports the version asked for, so a mismatch fails loudly rather than silently. Also update `config/features` in `project.godot` on a minor bump. |
| Export templates | — | Follows `GODOT_VERSION` automatically; the action checks `version.txt` matches the editor. |
| `gdtoolkit` | `.github/requirements-ci.txt` | Bump, run `gdlint .`, fix what the new rules find in the same PR. |
| GUT | vendored at `addons/gut/` | Replace the directory from the upstream release. Currently **9.6.1**, from tag `v9.6.1` (commit `c80954f47bed74a0a2c471d472c0389f98e0a8f6`) of <https://github.com/bitwes/gut>. Copy its `addons/gut/` over ours, keep `LICENSE.md` (MIT), **re-apply the local patch below**, re-import and run the suite. |
| GitHub Actions | `uses:` lines | Dependabot opens the PRs. |

### The one local patch to GUT

`addons/gut/godot_singletons.gd` lists Godot's singleton classes, and its own
header says it is generated and not to be edited by hand. Two entries have been
deleted from ours anyway: `NavigationServer2DManager` and
`NavigationServer3DManager`. Neither class exists in Godot 4.5.1 —
`ClassDB.class_exists()` says `false` for both — so loading the file as shipped
raises two script errors on every run, and `run_tests.sh` fails the suite on a
`SCRIPT ERROR` line (deliberately: that is the guard against a scene running
without its script). The names are the whole patch; nothing else in `addons/`
is ours.

Copying a new release over the directory restores them and the suite goes red
with two errors that have nothing to do with the change being made. Delete the
two lines again, or check upstream has dropped them. If a later Godot adds the
classes back, the patch can go. Godot 4.8 has: `class_exists()` says `true` for
both, so the next GUT release can be copied over ours unpatched.
