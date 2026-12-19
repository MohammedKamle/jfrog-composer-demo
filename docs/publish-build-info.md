# Publish build info for this PHP service

This guide shows how to publish the `payments-service` PHP app to JFrog as a build, so Xray can list its components (the SBOM) and check them for vulnerabilities and license issues.

You can do this two ways:

- **Option A: GitHub Actions** (easiest for a live demo). Click one button.
- **Option B: From your laptop.** Same steps, run by hand.

Both options run the same script: [`scripts/publish-build-info.sh`](../scripts/publish-build-info.sh).

---

## What the script does

| Step | What happens | Why it matters |
|---|---|---|
| 1 | `composer install` pulls all 46 packages through the JFrog `demo-php` virtual repo | Every dependency goes through Artifactory, so you control what gets in |
| 2 | Packages the app as a Composer zip, with `composer.lock` inside | The lock file is the exact list of versions used |
| 3 | Uploads the zip to the `demo-php-local` repo and tags it with the build name and number | The package is stored and traceable to this build |
| 4 | Publishes build info (`build-collect-env` + `build-publish`) | The build record links the package to its dependencies and environment |
| 5 | Adds the build to Xray indexing | Xray only scans builds on its indexed list |
| 6 | Runs `jf build-scan` | Xray checks the components for vulnerabilities, licenses, and policy violations |

**Analogy:** Think of a packaged food product. The package is the product, the build info is the ingredients label with the batch number, and Xray is the lab that checks the label and the ingredients for recalls.

---

## Before you start

You need these values. Ask your JFrog admin if you don't have them.

| Name | Example | Where it goes |
|---|---|---|
| `JF_URL` | `https://yourcompany.jfrog.io` | GitHub repo **variable** or your shell |
| `JF_ACCESS_TOKEN` | a token with deploy and Xray rights | GitHub repo **secret** or your shell |

Never paste the token into chat, a commit, or a file in the repo.

---

## Option A: Run it from GitHub Actions

### One-time setup

1. Open the repo on GitHub, then go to **Settings > Secrets and variables > Actions**.
2. On the **Variables** tab, click **New repository variable**.
   - Name: `JF_URL`
   - Value: your JFrog URL, for example `https://yourcompany.jfrog.io`
3. On the **Secrets** tab, click **New repository secret**.
   - Name: `JF_ACCESS_TOKEN`
   - Value: your access token
4. Make sure the workflow file `.github/workflows/publish-build-info.yml` is on the branch you're using.

### Run it

1. Open the **Actions** tab.
2. Click **Publish PHP build info to JFrog** in the left panel.
3. Click **Run workflow**, choose a branch, and click the green **Run workflow** button.
   - Leave **Fail the run if Xray finds violations** unticked for a demo. The run then succeeds even if Xray finds issues, so the audience sees the results.
4. Click the run, then the **Build, publish and scan** job.
5. The last step prints a link to the build in JFrog.

A successful run takes a few minutes, mostly for the Composer install and the Xray scan.

**Note:** The workflow also runs automatically when you push changes to a `claude/**` branch that touches the app or its dependencies. Until the secrets exist, those automatic runs will fail at the first step with a clear message. That's expected.

---

## Option B: Run it from your laptop

### Prerequisites

- PHP 8.1 or newer, and Composer 2
- JFrog CLI (`jf`). Install it with:
  ```bash
  curl -fL https://install-cli.jfrog.io | sh
  ```

### Steps

1. Export your values (don't commit these):
   ```bash
   export JF_URL="https://yourcompany.jfrog.io"
   export JF_ACCESS_TOKEN="<your-token>"
   ```
2. From the repo root, run:
   ```bash
   ./scripts/publish-build-info.sh
   ```
3. Watch the six steps print. The last line shows the build link.

To run it again as a new build, set a new number:
```bash
BUILD_NUMBER=2 ./scripts/publish-build-info.sh
```

To fail the run when Xray finds violations, set `SCAN_FAIL=true`.

The script registers the server in your JFrog CLI config as `jfdemo`. To remove it later:
```bash
jf config rm jfdemo
```

---

## View the result in JFrog

1. Open the build link printed at the end of the run. It looks like:
   `https://yourcompany.jfrog.io/ui/builds/payments-service/<number>`
2. **Build info:** the published modules, the environment, and the build's details.
3. **Xray Data:** the scan results for the build.
   - **SBOM / components:** the 46 Composer packages and their versions and licenses.
   - **Vulnerabilities and violations:** anything Xray flagged, with severity and fix versions.
4. To export the results, use the actions menu on the scan. Options include CSV, PDF, JSON, and SBOM formats such as SPDX and CycloneDX.

---

## Troubleshooting

| What you see | Likely cause | Fix |
|---|---|---|
| `JF_URL is not set` or `JF_ACCESS_TOKEN is not set` | The variable or secret is missing | Add it in GitHub settings, or export it in your shell |
| `Unauthorized` or HTTP 401 | Token is wrong or expired | Create a new token and update the secret |
| HTTP 403 on upload | Token lacks deploy rights to `demo-php-local` | Ask the admin to grant deploy rights |
| `Build ... is not selected for indexing` | Indexing call didn't run | Re-run the script; step 5 adds the build to indexing |
| Scan shows "Not Scanned" | Build was indexed after publishing | Re-run the script with a new `BUILD_NUMBER` |

For more detail on the commands, see the JFrog docs:
- [Composer local repositories](https://jfrog.com/help/r/artifactory-resolve-from-composer-local-repository)
- [Add builds to indexing (Xray REST API)](https://jfrog.com/help/r/xray-rest-apis/add-builds-to-indexing-configuration)
- [Inspect builds](https://docs.jfrog.com/integrations/docs/inspect-builds)
- [About build info](https://docs.jfrog.com/integrations/docs/about-build-info)
