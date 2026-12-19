# composer-sbom-demo (JFrog Composer demo)

A sample PHP service (`acme/payments-service`) with 46 locked Composer packages.
Used to show how Composer components appear in a JFrog SBOM after the package is
published to Artifactory and indexed by Xray.

## Layout
- `composer.json` / `composer.lock`: declared and locked dependencies (the lock file drives the SBOM)
- `src/PaymentService.php`: sample code that uses Monolog and ramsey/uuid
- `index.php`: entry point
- `scripts/publish-build-info.sh`: resolves dependencies through JFrog, publishes build info, and runs the Xray scan
- `.github/workflows/publish-build-info.yml`: runs that script in GitHub Actions
- `docs/publish-build-info.md`: step-by-step guide to publish the build (GitHub Actions or laptop)
- `docs/php-sbom-guide.md`: reference for teams using PHP and JFrog for SBOM and vulnerability scanning

## Run locally
```bash
composer install
php index.php
```

## Publish build info to JFrog
Follow [`docs/publish-build-info.md`](docs/publish-build-info.md). In short:

```bash
export JF_URL="https://yourcompany.jfrog.io"
export JF_ACCESS_TOKEN="<your-token>"
./scripts/publish-build-info.sh
```

Or run the **Publish PHP build info to JFrog** workflow from the Actions tab. It needs the `JF_URL` variable and `JF_ACCESS_TOKEN` secret set in the repo settings.

## Using this for your own PHP app
See [`docs/php-sbom-guide.md`](docs/php-sbom-guide.md).
