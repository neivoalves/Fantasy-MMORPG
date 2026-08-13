#!/usr/bin/env bash
set -euo pipefail

stack_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${stack_directory}"

nakama_url="${NAKAMA_URL:-http://127.0.0.1:7350}"
runtime_http_key="${NAKAMA_RUNTIME_HTTP_KEY:-fantasy-mmorpg-local-http-key}"
client_server_key="${NAKAMA_CLIENT_SERVER_KEY:-nakama-local-socket-server-key}"
run_id="$(date +%s)"

portal_rpc() {
  curl --fail --silent --show-error \
    --user "${runtime_http_key}:" \
    --header 'Content-Type: application/json' \
    --data "$1" \
    "${nakama_url}/v2/rpc/portal_onboarding?unwrap"
}

character_rpc() {
  curl --fail --silent --show-error \
    --header "Authorization: Bearer $1" \
    --header 'Content-Type: application/json' \
    --data "$2" \
    "${nakama_url}/v2/rpc/characters?unwrap"
}

assert_accepted() {
  jq --exit-status '.accepted == true' >/dev/null
}

assert_rejected() {
  local expected_reason="$1"
  jq --exit-status --arg reason "${expected_reason}" '.accepted == false and .reason == $reason' >/dev/null
}

portal_rpc '{"action":"evaluate_age_eligibility","birth_date":"2010-08-13"}' | assert_rejected age_ineligible
age_evidence=$(portal_rpc '{"action":"evaluate_age_eligibility","birth_date":"1990-04-10"}')
printf '%s' "${age_evidence}" | assert_accepted
portal_rpc "{\"action\":\"begin_registration\",\"age_eligibility_evidence\":$(printf '%s' "${age_evidence}" | jq -c '.age_eligibility_evidence'),\"declared_territory\":\"FR\",\"trusted_coarse_territory\":\"FR\",\"email\":\"fr@example.de\",\"password\":\"not-a-real-password\"}" | assert_rejected territory_unavailable

registration=$(portal_rpc "{\"action\":\"begin_registration\",\"age_eligibility_evidence\":$(printf '%s' "${age_evidence}" | jq -c '.age_eligibility_evidence'),\"declared_territory\":\"DE\",\"trusted_coarse_territory\":\"DE\",\"email\":\"mage-${run_id}@example.de\",\"password\":\"not-a-real-password\"}")
printf '%s' "${registration}" | assert_accepted
registration_id=$(printf '%s' "${registration}" | jq -r '.registration_id')
verification_token=$(printf '%s' "${registration}" | jq -r '.verification_token')

portal_rpc "{\"action\":\"verify_email\",\"registration_id\":\"${registration_id}\",\"verification_token\":\"invalid\"}" | assert_rejected verification_invalid

unverified_status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
  --user "${client_server_key}:" \
  --header 'Content-Type: application/json' \
  --data "{\"email\":\"mage-${run_id}@example.de\",\"password\":\"not-a-real-password\",\"create\":false}" \
  "${nakama_url}/v2/account/authenticate/email?create=false")
test "${unverified_status}" != 200

verified=$(portal_rpc "{\"action\":\"verify_email\",\"registration_id\":\"${registration_id}\",\"verification_token\":\"${verification_token}\"}")
printf '%s' "${verified}" | assert_accepted
printf '%s' "${verified}" | jq --exit-status '.account_id != null and (has("session_token") | not)' >/dev/null
portal_rpc "{\"action\":\"verify_email\",\"registration_id\":\"${registration_id}\",\"verification_token\":\"${verification_token}\"}" | jq --exit-status --arg account_id "$(printf '%s' "${verified}" | jq -r '.account_id')" '.accepted == true and .account_id == $account_id' >/dev/null
portal_rpc "{\"action\":\"verify_email\",\"registration_id\":\"${registration_id}\",\"verification_token\":\"invalid\"}" | assert_rejected verification_invalid

session_token=$(curl --fail --silent --show-error \
  --user "${client_server_key}:" \
  --header 'Content-Type: application/json' \
  --data "{\"email\":\"mage-${run_id}@example.de\",\"password\":\"not-a-real-password\",\"create\":false}" \
  "${nakama_url}/v2/account/authenticate/email?create=false" | jq -r '.token')
test -n "${session_token}"

character=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"Aurelia-${run_id}\",\"character_class\":\"Mage\"}")
printf '%s' "${character}" | assert_accepted

character_rpc "${session_token}" '{"action":"create_character","character_name":"Admin","character_class":"Mage"}' | assert_rejected character_name_reserved
character_rpc "${session_token}" '{"action":"create_character","character_name":"Hateword Hunter","character_class":"Mage"}' | assert_rejected character_name_prohibited

duplicate=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"  AURELIA-${run_id}  \",\"character_class\":\"Cleric\"}")
printf '%s' "${duplicate}" | assert_rejected character_name_unavailable

selection=$(character_rpc "${session_token}" "{\"action\":\"select_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\"}")
printf '%s' "${selection}" | jq --exit-status '.accepted == true and .character.character_class == "Mage"' >/dev/null

characters=$(character_rpc "${session_token}" '{"action":"list_characters"}')
printf '%s' "${characters}" | jq --exit-status '.accepted == true and (.characters | length) == 1' >/dev/null

bypass_status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
  --user "${client_server_key}:" \
  --header 'Content-Type: application/json' \
  --data "{\"email\":\"bypass-${run_id}@example.de\",\"password\":\"not-a-real-password\",\"create\":true}" \
  "${nakama_url}/v2/account/authenticate/email?create=true")
test "${bypass_status}" = 500

printf '%s\n' 'Nakama portal and character RPC contract passed.'
