# composer-sbom-demo (JFrog Composer demo)

A sample PHP service (`acme/payments-service`) with 46 locked Composer packages.
Used to show how Composer components appear in a JFrog SBOM after the package is
published to Artifactory and indexed by Xray.

## Layout
- `composer.json` / `composer.lock`: declared and locked dependencies (the lock file drives the SBOM)
- `src/PaymentService.php`: sample code that uses Monolog and ramsey/uuid
- `index.php`: entry point

## Run locally
```bash
composer install
php index.php
```

## Publish to JFrog (next steps)
1. Create a local Composer repository in Artifactory with Xray indexing enabled.
2. Package the project as a zip with a version and deploy it to that repository.
3. Confirm Xray indexed the repository and review the SBOM for the composer components.
