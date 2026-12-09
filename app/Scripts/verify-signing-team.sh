#!/bin/sh
# Fails the build when the app would be signed by a team other than SPOKES_TEAM_ID
# (from app/Config/Local.xcconfig). Guards against Xcode picking another team on this Mac.
set -eu

expected="${SPOKES_TEAM_ID:-}"
actual="${DEVELOPMENT_TEAM:-}"

if [ "$actual" != "$expected" ]; then
    echo "error: Signing team is '${actual}', but Spokes may only be signed by SPOKES_TEAM_ID='${expected}'." \
        "Set the team in app/Config/Local.xcconfig, never in Xcode's Signing & Capabilities."
    exit 1
fi

# Without a team only ad hoc or our self-signed local identity (make dev-cert) are allowed.
if [ "${CODE_SIGNING_ALLOWED:-YES}" = "YES" ] && [ -z "$expected" ]; then
    for identity in "${CODE_SIGN_IDENTITY:-}" "${EXPANDED_CODE_SIGN_IDENTITY_NAME:-}"; do
        case "$identity" in
            ""|"-"|"Sign to Run Locally"|"Spokes Local Development") ;;
            *)
                echo "error: No SPOKES_TEAM_ID set, but the build would sign with '${identity}'." \
                    "Spokes must not be signed by another team."
                exit 1
                ;;
        esac
    done
fi
