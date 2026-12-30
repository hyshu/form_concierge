# Form Concierge

Survey forms backed by Cloudflare Workers and D1. Respondents use generated anonymous accounts for reply access without email login. Submitted answers plus optional per-response device info and metadata stay server-side for admins; anonymous users can fetch admin replies, not answer history.

## Project Structure

| Directory          | Package / role                  | Description                                                      |
| ------------------ | ------------------------------- | ---------------------------------------------------------------- |
| `worker/`          | (deployed API)                  | Cloudflare Workers API and D1 migrations                         |
| `client/`          | `form_concierge_client` `0.4.1` | Published Dart REST client shared by Flutter apps and Jaspr      |
| `widget/`          | `form_concierge` `0.4.1`        | Published Flutter package for embedding surveys                  |
| `cli/`             | `form_concierge_cli` `0.4.1`    | Published setup / doctor CLI (`form_concierge setup cloudflare`) |
| `admin_dashboard/` | app `0.4.1`                     | Flutter admin dashboard                                          |
| `apple/`           | SPM                             | Swift Package for embedding surveys in SwiftUI and UIKit apps    |
| `android/`         | Gradle / Compose                | Android library for surveys, inquiry history, and admin replies  |
| `web/`             | app                             | Jaspr web survey form                                            |
| `widget/examples/` | apps                            | Full example apps demonstrating widget package usage             |

The Dart client, Flutter widget, and setup CLI are pub.dev packages. Apps and
deployment templates remain source distributions.

The Apple package can be added with Swift Package Manager from
`https://github.com/hyshu/form_concierge.git`. The root `Package.swift` exposes
the `FormConciergeSwiftUI` and `FormConciergeUIKit` library products.

The Jetpack Compose package lives in [`android/`](android/). It provides the
low-level REST client and survey UI plus a complete inquiry flow with encrypted
local history and admin replies. See [`android/README.md`](android/README.md)
for local composite-build installation and integration examples.

## Survey publication

The dashboard has two independent switches for each survey. The Worker only lists published surveys within their response window.

| Web public | List in app | Available through |
| ---------- | ----------- | ----------------- |
| On         | Off         | Web page and default API, suitable for contact forms |
| Off        | On          | App API only |
| On         | On          | Both |
| Off        | Off         | Neither |

For an existing installation, apply D1 migration `0006_app_listing.sql` before updating the Worker and admin dashboard. **List in app** defaults to off for existing and new forms. To change just this switch, send `{"appListed": true}` to `PUT /api/admin/surveys/:id/publication` with survey write access. The same endpoint accepts `webEnabled`. Omitted fields keep their current values.

The [Dart app client](client/README.md#app-surveys) uses the public `/api/app/` routes. Anyone with access to the API can read listed forms. Submissions still require the anonymous session and any configured CAPTCHA.

## Package Release

For releases that include both the client and widget, use
`tool/publish.sh client widget`. The script waits ten minutes between packages
so the hosted client dependency can resolve.

The Flutter widget `form_concierge` 0.4.1 was published separately. Its
`^0.4.0` client constraint accepts `form_concierge_client` 0.4.1. Apps with
an older client locked can run `flutter pub upgrade form_concierge_client`
to use `SurveyChannel.app`.

Use the following sequence to complete the 0.4.1 release.

```bash
tool/publish.sh --plan client
tool/publish.sh client

git tag v0.4.1
git push origin v0.4.1

# Wait for the release-template workflow and verify both release assets.
tool/publish.sh --plan cli
tool/publish.sh cli
```

Review each package's dry run and file list before publishing. Each publish
requires confirmation. Published versions cannot be deleted.

## Local Development

### Prerequisites

- Flutter 3.47.9 / Dart 3.13 (package minimum: Dart 3.12)
- Node.js 26.13.0 LTS (`.node-version`)
- Wrangler CLI via `npm install` in `worker/`
- Jaspr CLI: `dart pub global activate jaspr_cli 0.23.5`

Jaspr 0.23.5 requires the build 4.x / analyzer 12.x toolchain. Keep the
compatible versions resolved in `web/pubspec.lock` until Jaspr supports newer
build tools. `universal_web` also pins `web` to 1.1.1.

The E2E server uses a scoped `compression` override because `serve` 14.2.6
pins a vulnerable version. Remove the override when `serve` includes 1.8.2 or later.

Android examples use AGP 9.5, Kotlin 2.4.21, and compileSdk 37. The legacy
Kotlin/Android DSL flags remain for Flutter plugin compatibility. The full
example also allows the legacy ProGuard file requested by stable
`flutter_inappwebview_android` 1.1.3; remove that opt-out when its AGP 9 fix
reaches a stable release.

### Setup

1. Start the Workers API:

   ```bash
   cd worker
   npm install
   npm run d1:migrate:local
   npm run dev
   ```

2. Create the first admin at `POST http://localhost:8787/api/admin/bootstrap` or open the admin dashboard and use first-user registration.

3. Run the admin dashboard:

   ```bash
   cd admin_dashboard
   flutter run -d chrome
   ```

4. Run the Jaspr survey web app:

   ```bash
   cd web
   FORM_CONCIERGE_API_URL=http://localhost:8787 jaspr serve --port 8000
   ```

## Cloudflare Deployment

Use the Dart CLI to create or reuse Cloudflare D1, R2, Workers, and Pages resources:

```bash
cd cli && dart pub get
dart run form_concierge_cli setup cloudflare
```

The command checks required local tools and Wrangler authentication before creating resources. To run only those checks:

```bash
dart run form_concierge_cli setup cloudflare --preflight-only
```

After deployment, open the admin Pages URL, create the first admin, and create projects in the deployed dashboard.

### Public cost controls

Setup configures daily D1 quotas for responses (account/IP/survey), image upload and retained R2 bytes, AI follow-up generation (account/survey), and notification email (survey). AI generation uses an atomic lease so concurrent requests for one response cannot fan out into multiple provider calls. Unattached uploads expire after 24 hours; the Worker cron removes them every 15 minutes.

The defaults are written to `worker/wrangler.jsonc` as `QUOTA_*` variables and may be lowered before deployment. Quota changes take effect on the next Worker deployment.

Seeding an existing local project is optional:

```bash
dart run form_concierge_cli setup cloudflare --list-local-projects
dart run form_concierge_cli setup cloudflare --seed-project-id <project-id>
```

## Verification

Useful checks:

```bash
cd worker && npm run typecheck
cd worker && npm run d1:migrate:local
cd client && dart analyze
cd widget && flutter analyze
cd cli && dart analyze && dart test
cd web && dart analyze && jaspr build
cd admin_dashboard && flutter analyze && flutter test
cd apple && swift build
gradle -p android :form-concierge-compose:testDebugUnitTest \
  :form-concierge-compose:lintRelease \
  :form-concierge-compose:assembleRelease
xcodebuild -scheme FormConciergeUIKit \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

### CLI (monorepo)

```bash
cd cli && dart pub get
dart run form_concierge_cli doctor
dart run form_concierge_cli setup cloudflare --preflight-only
dart run form_concierge_cli setup cloudflare
```
