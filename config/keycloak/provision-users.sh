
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

# --------------------------------------------------
# Create or update Resource Processor client
# --------------------------------------------------

create_resource_processor_client() {
  local client_id="${RESOURCE_PROCESSOR_CLIENT_ID:?Missing RESOURCE_PROCESSOR_CLIENT_ID}"
  local client_secret="${RESOURCE_PROCESSOR_CLIENT_SECRET:?Missing RESOURCE_PROCESSOR_CLIENT_SECRET}"
  local clients
  local internal_id

  clients=$("$KC" get clients -r "$REALM" -q "clientId=$client_id")

  internal_id=$(printf '%s' "$clients" \
    | grep -B 5 -A 5 "\"clientId\" : \"$client_id\"" \
    | grep '"id"' | head -n 1 \
    | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)

  if [ -z "$internal_id" ]; then
    echo "Creating client: $client_id"

    "$KC" create clients -r "$REALM" \
      -s "clientId=$client_id" \
      -s "name=Resource Processor" \
      -s enabled=true \
      -s protocol=openid-connect \
      -s publicClient=false \
      -s serviceAccountsEnabled=true \
      -s standardFlowEnabled=false \
      -s implicitFlowEnabled=false \
      -s directAccessGrantsEnabled=false \
      -s clientAuthenticatorType=client-secret \
      -s "secret=$client_secret"

    clients=$("$KC" get clients -r "$REALM" -q "clientId=$client_id")

    internal_id=$(printf '%s' "$clients" \
      | grep -B 5 -A 5 "\"clientId\" : \"$client_id\"" \
      | grep '"id"' | head -n 1 \
      | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)
  else
    echo "Updating client: $client_id"

    "$KC" update "clients/$internal_id" -r "$REALM" \
      -s enabled=true \
      -s publicClient=false \
      -s serviceAccountsEnabled=true \
      -s standardFlowEnabled=false \
      -s implicitFlowEnabled=false \
      -s directAccessGrantsEnabled=false \
      -s clientAuthenticatorType=client-secret \
      -s "secret=$client_secret"
  fi

  if [ -z "$internal_id" ]; then
    echo "ERROR: Could not retrieve client ID"
    exit 1
  fi

  echo "Assigning ADMIN role to service account..."

  "$KC" add-roles -r "$REALM" \
    --uusername "service-account-$client_id" \
    --rolename ADMIN

  echo "Resource Processor client configured."
}

# --------------------------------------------------
# Create or update test users
# --------------------------------------------------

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

  user_id=$(printf '%s' "$users" \
    | grep -B 5 -A 5 "\"username\" : \"$username\"" \
    | grep '"id"' | head -n 1 \
    | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)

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

    user_id=$(printf '%s' "$users" \
      | grep -B 5 -A 5 "\"username\" : \"$username\"" \
      | grep '"id"' | head -n 1 \
      | sed -E 's/.*"id" : "([^"]+)".*/\1/' || true)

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

# --------------------------------------------------
# Provision everything
# --------------------------------------------------

create_resource_processor_client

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

echo "Keycloak provisioning completed successfully."
