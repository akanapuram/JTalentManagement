#!/usr/bin/env bash
# Multi-transaction Extended-without-permission UAT (CP is request-cached).
set -euo pipefail
ORG="${1:-public-sector}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "=== Strip TM_Offer_Approver ==="
sf apex run --file scripts/apex/security_uat_strip_approver.apex --target-org "$ORG"

echo "=== Extended negative (expect PASS blocked) ==="
sf apex run --file scripts/apex/security_uat_extended_negative.apex --target-org "$ORG"

echo "=== Restore TM_Offer_Approver ==="
sf apex run --file scripts/apex/security_uat_restore_approver.apex --target-org "$ORG"

echo "=== Done ==="
