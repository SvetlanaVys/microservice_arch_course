
#!/bin/bash
set -euo pipefail

KC="/opt/keycloak/bin/kcadm.sh"
SERVER="${KEYCLOAK_SERVER_URL:-http://localhost:8080}"
REALM="microservices"

"$KC" config credentials \
  --server "$SERVER" \
  --realm master \
  --user "$KC_BOOTSTRAP_ADMIN_USERNAME" \
  --password "$KC_BOOTSTRAP_ADMIN_PASSWORD"

create_user_if_missing() {
  local username="$1"
  local password="$2"
  local first_name="$3"
  local last_name="$4"
  local email="$5"
  local role="$6"
  local users
  local user_id

  users=$("$KC" get users -r "$REALM" -q "username=$username")

  user_id=$(printf '%s' "$users" | grep -B 5 -A 5 "\"username\" : \"$username\"" \
    | grep '"id"' | head -n 1 | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)

  if [ -z "$user_id" ]; then
    echo "Creating user: $username"

    "$KC" create users -r "$REALM" \
      -s "username=$username" \
      -s "firstName=$first_name" \
      -s "lastName=$last_name" \
      -s "email=$email" \
      -s enabled=true \
      -s emailVerified=true

    users=$("$KC" get users -r "$REALM" -q "username=$username")

    user_id=$(printf '%s' "$users" | grep -B 5 -A 5 "\"username\" : \"$username\"" \
      | grep '"id"' | head -n 1 | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)

    if [ -z "$user_id" ]; then
      echo "ERROR: Could not retrieve ID for user $username"
      exit 1
    fi

    "$KC" set-password -r "$REALM" \
      --userid "$user_id" \
      --new-password "$password"
  else
    echo "User already exists: $username"

    "$KC" update "users/$user_id" -r "$REALM" \
      -s "firstName=$first_name" \
      -s "lastName=$last_name" \
      -s "email=$email" \
      -s enabled=true \
      -s emailVerified=true
  fi

  "$KC" add-roles -r "$REALM" \
    --uusername "$username" \
    --rolename "$role"
}

create_user_if_missing \
  "$KEYCLOAK_ADMIN_TEST_USERNAME" \
  "$KEYCLOAK_ADMIN_TEST_PASSWORD" \
  "$KEYCLOAK_ADMIN_TEST_FIRST_NAME" \
  "$KEYCLOAK_ADMIN_TEST_LAST_NAME" \
  "$KEYCLOAK_ADMIN_TEST_EMAIL" \
  "ADMIN"

create_user_if_missing \
  "$KEYCLOAK_USER_TEST_USERNAME" \
  "$KEYCLOAK_USER_TEST_PASSWORD" \
  "$KEYCLOAK_USER_TEST_FIRST_NAME" \
  "$KEYCLOAK_USER_TEST_LAST_NAME" \
  "$KEYCLOAK_USER_TEST_EMAIL" \
  "USER"

echo "Keycloak test users provisioning completed."
