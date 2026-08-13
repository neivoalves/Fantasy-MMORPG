#!/usr/bin/env bash
set -euo pipefail

stack_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${stack_directory}"

nakama_url="${NAKAMA_URL:-http://127.0.0.1:7350}"
http_key="${NAKAMA_RUNTIME_HTTP_KEY:-fantasy-mmorpg-local-http-key}"
run_id="$(date +%s)"

rpc() {
  curl --fail --silent --show-error \
    --user "${http_key}:" \
    --header 'Content-Type: application/json' \
    --data "$1" \
    "${nakama_url}/v2/rpc/onboarding?unwrap"
}

assert_accepted() {
  jq --exit-status '.accepted == true' >/dev/null
}

assert_rejected() {
  local expected_reason="$1"
  jq --exit-status --arg reason "${expected_reason}" '.accepted == false and .reason == $reason' >/dev/null
}

eligible=$(rpc '{"action":"evaluate_eligibility","birth_date":"1990-04-10","declared_territory":"DE"}')
printf '%s' "${eligible}" | assert_accepted
printf '%s' "${eligible}" | jq --exit-status '.age_eligibility_evidence.eligible == true and (.age_eligibility_evidence | has("birth_date") | not)' >/dev/null

rpc '{"action":"evaluate_eligibility","birth_date":"2010-08-13","declared_territory":"DE"}' | assert_rejected age_ineligible
rpc '{"action":"evaluate_eligibility","birth_date":"1990-04-10","declared_territory":"FR"}' | assert_rejected territory_unavailable

registration=$(rpc "{\"action\":\"begin_registration\",\"age_eligibility_evidence\":$(printf '%s' "${eligible}" | jq -c '.age_eligibility_evidence'),\"account_territory_evidence\":$(printf '%s' "${eligible}" | jq -c '.account_territory_evidence'),\"email\":\"mage-${run_id}@example.de\",\"password\":\"not-a-real-password\"}")
printf '%s' "${registration}" | assert_accepted
registration_id=$(printf '%s' "${registration}" | jq -r '.registration_id')

rpc '{"action":"create_character","character_name":"Unverified","character_class":"Warrior"}' | assert_rejected email_unverified

verification_token=$(docker compose --env-file .env logs nakama | rg "registration_id=${registration_id}" | rg -o 'token=[0-9a-f-]+' | sed 's/token=//' | tail -1)
test -n "${verification_token}"

verified=$(rpc "{\"action\":\"verify_email\",\"registration_id\":\"${registration_id}\",\"verification_token\":\"${verification_token}\"}")
printf '%s' "${verified}" | assert_accepted
session_token=$(printf '%s' "${verified}" | jq -r '.session_token')

character=$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${session_token}" \
  --header 'Content-Type: application/json' \
  --data "{\"action\":\"create_character\",\"character_name\":\"Aurelia-${run_id}\",\"character_class\":\"Mage\"}" \
  "${nakama_url}/v2/rpc/onboarding?unwrap")
printf '%s' "${character}" | assert_accepted

selection=$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${session_token}" \
  --header 'Content-Type: application/json' \
  --data "{\"action\":\"select_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\"}" \
  "${nakama_url}/v2/rpc/onboarding?unwrap")
printf '%s' "${selection}" | jq --exit-status '.accepted == true and .character.character_class == "Mage"' >/dev/null

duplicate=$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${session_token}" \
  --header 'Content-Type: application/json' \
  --data "{\"action\":\"create_character\",\"character_name\":\"  AURELIA-${run_id}  \",\"character_class\":\"Cleric\"}" \
  "${nakama_url}/v2/rpc/onboarding?unwrap")
printf '%s' "${duplicate}" | assert_rejected character_name_unavailable

bypass_status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
  --user 'nakama-local-socket-server-key:' \
  --header 'Content-Type: application/json' \
  --data "{\"account\":{\"email\":\"bypass-${run_id}@example.de\",\"password\":\"not-a-real-password\"},\"create\":true}" \
  "${nakama_url}/v2/account/authenticate/email?create=true")
test "${bypass_status}" = 500

printf '%s\n' 'Nakama onboarding RPC contract passed.'
