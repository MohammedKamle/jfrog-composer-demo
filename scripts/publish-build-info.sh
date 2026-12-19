#!/usr/bin/env bash
# Publish this PHP service to JFrog as a build with build info, then ask Xray to scan it.
#
# Required environment variables (same names the JFrog CLI uses):
#   JF_URL            e.g. https://yourcompany.jfrog.io
#   JF_ACCESS_TOKEN   access token with deploy + Xray rights
#
# Optional:
#   BUILD_NUMBER      defaults to 1 (GitHub Actions passes the run number)
#   SCAN_FAIL         "true" to fail the run when Xray finds violations (default: false)
#   VIRTUAL_REPO      Composer virtual repo used to resolve dependencies (default: demo-php)
#   LOCAL_REPO        Composer local repo the package is published to (default: demo-php-local)

set -euo pipefail

BUILD_NAME="payments-service"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
VERSION="1.0.${BUILD_NUMBER}"
VIRTUAL_REPO="${VIRTUAL_REPO:-demo-php}"
LOCAL_REPO="${LOCAL_REPO:-demo-php-local}"
SCAN_FAIL="${SCAN_FAIL:-false}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

# --- 0. Check inputs without printing the token -------------------------------
: "${JF_URL:?JF_URL is not set. Add it as a repository variable or export it locally.}"
: "${JF_ACCESS_TOKEN:?JF_ACCESS_TOKEN is not set. Add it as a repository secret or export it locally.}"
JF_URL="${JF_URL%/}"
HOST="$(echo "$JF_URL" | sed -E 's#^https?://##; s#/.*##')"

# Register the server with the JFrog CLI as "jfdemo" and make it the one this run uses.
# On a laptop this saves a "jfdemo" entry in the CLI config; it can be removed with: jf config rm jfdemo
jf config add jfdemo --url "$JF_URL" --access-token "$JF_ACCESS_TOKEN" --interactive=false --overwrite=true >/dev/null
jf config use jfdemo >/dev/null
jf rt ping >/dev/null && echo "JFrog connection OK ($HOST)"

echo "==> Step 1/6: Resolve Composer dependencies through JFrog ($VIRTUAL_REPO)"
export COMPOSER_AUTH="{\"bearer\":{\"$HOST\":\"$JF_ACCESS_TOKEN\"}}"
cd "$ROOT"
composer install --no-interaction --prefer-dist --no-progress

echo "==> Step 2/6: Package the service as a Composer zip (version $VERSION)"
cp -r composer.lock index.php src vendor README.md "$STAGE/"
python3 - "$ROOT/composer.json" "$STAGE/composer.json" "$VERSION" <<'PY'
import json, sys
src, dst, version = sys.argv[1:4]
data = json.load(open(src))
data["version"] = version
json.dump(data, open(dst, "w"), indent=4)
PY
ZIP="$STAGE/payments-service-$VERSION.zip"
(cd "$STAGE" && zip -qr "$ZIP" . -x "payments-service-*.zip")

echo "==> Step 3/6: Upload to $LOCAL_REPO with build tags"
jf rt upload "$ZIP" "$LOCAL_REPO/acme/payments-service/$VERSION/payments-service-$VERSION.zip" \
  --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER" --flat=true

echo "==> Step 4/6: Collect environment details and publish build info"
jf rt build-collect-env "$BUILD_NAME" "$BUILD_NUMBER"
jf rt build-publish "$BUILD_NAME" "$BUILD_NUMBER"

echo "==> Step 5/6: Add the build to Xray indexing (safe to repeat)"
RESP="$STAGE/xray-index.json"
HTTP_CODE=$(curl -s -o "$RESP" -w '%{http_code}' \
  -H "Authorization: Bearer $JF_ACCESS_TOKEN" -H "Content-Type: application/json" \
  -X POST "$JF_URL/xray/api/v1/binMgr/builds" \
  -d "{\"names\":[\"$BUILD_NAME\"]}")
if [ "$HTTP_CODE" != "200" ]; then
  echo "Xray indexing call returned HTTP $HTTP_CODE:"; cat "$RESP"; exit 1
fi

echo "==> Step 6/6: Scan the build with Xray (SBOM + vulnerabilities + licenses)"
FAIL_FLAG="--fail=false"
[ "$SCAN_FAIL" = "true" ] && FAIL_FLAG="--fail=true"
jf build-scan "$BUILD_NAME" "$BUILD_NUMBER" $FAIL_FLAG

echo ""
echo "Done. Open the build in JFrog:"
echo "  $JF_URL/ui/builds/$BUILD_NAME/$BUILD_NUMBER"
