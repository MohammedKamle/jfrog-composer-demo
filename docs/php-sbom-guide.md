# PHP apps with JFrog: resolve dependencies, publish build info, get an SBOM and vulnerability report

This is a reference for teams that build PHP applications with Composer and want JFrog to:

1. **Resolve** dependencies through Artifactory, so every package comes from a controlled source.
2. **Publish** the app as a build with build info, so the build is traceable.
3. **Scan** the build with Xray, to get an SBOM (list of components) and a vulnerability and license report.

It uses this repo as a working example. Replace the placeholders (`<your-instance>`, `<token>`, repo names) with your own.

---

## Why it matters

| Question | Without JFrog | With JFrog |
|---|---|---|
| What's in this release? | Check `composer.lock` by hand | Xray lists every component and version for the build |
| Is any dependency vulnerable? | Wait for a scanner or a security email | Xray checks each build against known vulnerabilities |
| Where did a package come from? | Public Packagist or GitHub, unchecked | Only your Artifactory repos, which you control |
| Can we prove it later? | Hard to trace | Build info links the package, its dependencies, and its environment |

**Analogy:** A PHP app is like a restaurant dish. Composer packages are the ingredients. The SBOM is the ingredient label. Xray is the food inspector. Artifactory is the supplier warehouse that only lets approved ingredients in.

---

## What you need in JFrog

Your admin sets these up once. Names are examples.

| Repo type | Example name | Purpose |
|---|---|---|
| Composer **remote** | `composer-remote` | Proxies Packagist, caches packages |
| Composer **virtual** | `composer-virtual` | One URL that combines remote and local repos. Composer points here. |
| Composer **local** | `composer-local` | Stores your own packages and published builds |

Also needed:

- **Xray** enabled on your JFrog Platform.
- **Indexing** for the build. This is done by the publish script, or by hand (see step 4 below).
- An **access token** with rights to read the virtual repo, deploy to the local repo, and use Xray.

---

## Step 1: Point Composer at the virtual repo

Composer should only fetch from JFrog. Add this to your project's `composer.json`:

```json
{
    "repositories": {
        "packagist": false,
        "jfrog": {
            "type": "composer",
            "url": "https://<your-instance>.jfrog.io/artifactory/api/composer/<virtual-repo>"
        }
    }
}
```

`"packagist": false` turns off direct access to the public registry, so nothing bypasses JFrog.

Then give Composer the token through an environment variable. Don't put the token in `composer.json`:

```bash
export COMPOSER_AUTH='{"bearer":{"<your-instance>.jfrog.io":"<token>"}}'
composer install
```

In CI, store the token as a secret and set `COMPOSER_AUTH` from it.

**Tip:** Once a project has a `composer.lock`, `composer install` uses the download links stored in the lock. If the links still point to GitHub, refresh them so they go through JFrog:

```bash
composer update --minimal-changes --no-install
```

This keeps the locked versions and only updates where packages are downloaded from. Check the result with `git diff composer.lock`, then commit it.

**Note:** Use Composer 2. Artifactory's Composer endpoint warns that support for Composer 1 ended on September 1, 2025.

---

## Step 2: Package the app and publish build info

The Composer local repo expects a zip containing `composer.json`, `composer.lock`, and `vendor/`. The `composer.json` needs a `name` and a `version`.

The steps for this are in [`publish-build-info.md`](publish-build-info.md). The short version:

1. Stage the app: copy `composer.json`, `composer.lock`, `vendor/`, and your code. Add a `version` to the staged `composer.json`.
2. Zip it.
3. Upload it with build tags:
   ```bash
   jf rt upload app.zip "<local-repo>/<vendor>/<package>/<version>/app-<version>.zip" \
     --build-name=<build-name> --build-number=<build-number>
   ```
4. Publish the build info:
   ```bash
   jf rt build-collect-env <build-name> <build-number>
   jf rt build-publish <build-name> <build-number>
   ```

Build numbers must be unique per build name. In CI, use the run number.

---

## Step 3: Let Xray index the build

Xray only scans builds that are on its indexed list. Add the build by name:

```bash
curl -X POST "https://<your-instance>.jfrog.io/xray/api/v1/binMgr/builds" \
  -H "Authorization: Bearer <token>" \
  -H "Content-Type: application/json" \
  -d '{"names":["<build-name>"]}'
```

This call is safe to repeat. Once a build is on the list, later builds with the same name are indexed too.

Docs: [Add builds to indexing (Xray REST API)](https://jfrog.com/help/r/xray-rest-apis/add-builds-to-indexing-configuration)

---

## Step 4: Scan and read the results

Run the scan:

```bash
jf build-scan <build-name> <build-number> --fail=false
```

Use `--fail=true` in a release pipeline to block a release when Xray finds violations.

Then open the build in JFrog (**Artifactory > Builds**, then the build name and number) and check:

| Tab or section | What to look for |
|---|---|
| **Build info** | The published modules and the build's details |
| **Xray Data** | The scan result for the build |
| **SBOM / components** | Every package, its version, and its license |
| **Vulnerabilities** | Known issues, severity, and the version that fixes each one |
| **Violations** | Anything that breaks a policy you've set |

You can export the results as CSV, PDF, JSON, or SBOM (SPDX or CycloneDX). These formats are useful for customers' compliance teams.

---

## Step 5: Automate it in CI

The recommended setup for GitHub Actions:

- Store the JFrog URL as a repo **variable** (`JF_URL`).
- Store the token as a repo **secret** (`JF_ACCESS_TOKEN`).
- Use `jfrog/setup-jfrog-cli@v4` to install the CLI.
- Run the publish and scan on every build, or on a schedule.

This repo has a working example: [`.github/workflows/publish-build-info.yml`](../.github/workflows/publish-build-info.yml).

**Better still:** JFrog supports OIDC with GitHub Actions. The workflow then gets a short-lived token, and you don't store a long-lived one. See the [GitHub docs on OIDC with JFrog](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-jfrog).

---

## Checklist for a new PHP project

- [ ] Composer remote, virtual, and local repos exist in JFrog
- [ ] Xray is enabled, and the team has an access token
- [ ] `composer.json` points to the virtual repo, with `packagist` set to `false`
- [ ] `COMPOSER_AUTH` is set locally and in CI
- [ ] `composer.lock` download links point to JFrog
- [ ] The build is published with build info
- [ ] The build is on the Xray indexed list
- [ ] The scan has run and the SBOM is reviewed
- [ ] CI runs the publish and scan on each release

---

## Further reading

- [Composer local repositories](https://jfrog.com/help/r/artifactory-resolve-from-composer-local-repository)
- [About build info](https://docs.jfrog.com/integrations/docs/about-build-info)
- [Inspect builds](https://docs.jfrog.com/integrations/docs/inspect-builds)
- [Understanding and analyzing Xray scan results](https://docs.jfrog.com/security/docs/understanding-and-analyzing-xray-scan-results)
- [Setup JFrog CLI GitHub Action](https://github.com/jfrog/setup-jfrog-cli)
