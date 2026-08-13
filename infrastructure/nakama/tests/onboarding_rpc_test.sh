#!/usr/bin/env bash
set -euo pipefail

stack_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${stack_directory}"

nakama_url="${NAKAMA_URL:-http://127.0.0.1:7350}"
runtime_http_key="${NAKAMA_RUNTIME_HTTP_KEY:-fantasy-mmorpg-local-http-key}"
client_server_key="${NAKAMA_CLIENT_SERVER_KEY:-nakama-local-socket-server-key}"
map_authority_key="${FANTASY_MAP_AUTHORITY_KEY:-fantasy-mmorpg-local-map-authority-key}"
map_authority_lease=""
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

map_admission_rpc() {
  curl --fail --silent --show-error \
    --header "Authorization: Bearer $1" \
    --header 'Content-Type: application/json' \
    --data "$2" \
    "${nakama_url}/v2/rpc/map_admissions?unwrap"
}

map_authority_rpc() {
  local request_with_authority
  request_with_authority=$(printf '%s' "$1" | jq --compact-output --arg authority_key "${map_authority_key}" --arg authority_lease "${map_authority_lease}" '. + {map_authority_key: $authority_key} + (if $authority_lease == "" then {} else {authority_lease: $authority_lease} end)')
  curl --fail --silent --show-error \
    --user "${runtime_http_key}:" \
    --header 'Content-Type: application/json' \
    --data "${request_with_authority}" \
    "${nakama_url}/v2/rpc/map_authority?unwrap"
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

character=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"Aurelia-${run_id}\",\"character_class\":\"Mage\",\"build_path\":\"build.mage.destruction\"}")
printf '%s' "${character}" | assert_accepted

character_rpc "${session_token}" '{"action":"create_character","character_name":"Admin","character_class":"Mage","build_path":"build.mage.destruction"}' | assert_rejected character_name_reserved
character_rpc "${session_token}" '{"action":"create_character","character_name":"Hateword Hunter","character_class":"Mage","build_path":"build.mage.destruction"}' | assert_rejected character_name_prohibited

duplicate=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"  AURELIA-${run_id}  \",\"character_class\":\"Cleric\",\"build_path\":\"build.cleric.support\"}")
printf '%s' "${duplicate}" | assert_rejected character_name_unavailable

selection=$(character_rpc "${session_token}" "{\"action\":\"select_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\"}")
printf '%s' "${selection}" | jq --exit-status '.accepted == true and .character.character_class == "Mage"' >/dev/null

characters=$(character_rpc "${session_token}" '{"action":"list_characters"}')
printf '%s' "${characters}" | jq --exit-status '.accepted == true and (.characters | length) == 1' >/dev/null

compatibility="{\"protocol\":\"gameplay.protocol.v1\",\"interface\":\"combat.interface.v1\",\"schema\":\"content.schema.v2\",\"simulation\":\"phase_0.combat.v1\",\"server_content\":\"server_content.v1\",\"display\":\"phase_0.display.${run_id}\"}"
content_package_id="package.phase_0.combat.v2"
content_package_digest="9120f59a194954f1511c120b7d9d3f04f86fa138d4f3a5f41b8e827503627ddf"
class_catalog='[{"class_id":"class.warrior","display_name":"Warrior","build_path_ids":["build.warrior.greatsword","build.warrior.sword_shield"]},{"class_id":"class.mage","display_name":"Mage","build_path_ids":["build.mage.destruction","build.mage.warding"]},{"class_id":"class.cleric","display_name":"Cleric","build_path_ids":["build.cleric.battle","build.cleric.support"]}]'
instance_one="aurevia-${run_id}-one"
instance_two="aurevia-${run_id}-two"
curl --fail --silent --show-error \
  --user "${runtime_http_key}:" \
  --header 'Content-Type: application/json' \
  --data '{"action":"register_instance"}' \
  "${nakama_url}/v2/rpc/map_authority?unwrap" | assert_rejected map_authority_unauthorized
instance_registration=$(map_authority_rpc "{\"action\":\"register_instance\",\"instance_id\":\"${instance_one}\",\"map_id\":\"aurevia\",\"primary_hub\":\"aurevia.primary_hub\",\"gameplay_endpoint\":\"127.0.0.1:7460\",\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\",\"class_catalog\":${class_catalog},\"authority_generation\":7,\"compatibility\":${compatibility}}")
printf '%s' "${instance_registration}" | assert_accepted
map_authority_lease=$(printf '%s' "${instance_registration}" | jq -r '.authority_lease')
test -n "${map_authority_lease}"
admission=$(map_admission_rpc "${session_token}" "{\"action\":\"request_admission\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}")
printf '%s' "${admission}" | jq --exit-status '.accepted == true and .state == "Connecting" and (.ticket | type == "string") and .authority_generation == 7' >/dev/null
map_admission_rpc "${session_token}" "{\"action\":\"request_admission\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}" | assert_rejected gameplay_session_active
character_rpc "${session_token}" "{\"action\":\"select_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\"}" | assert_rejected gameplay_session_active
admission_ticket=$(printf '%s' "${admission}" | jq -r '.ticket')
redeemed=$(map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"${admission_ticket}\",\"redemption_operation_id\":\"redeem-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}")
printf '%s' "${redeemed}" | jq --exit-status '.accepted == true and .state == "Admitted" and .admission_kind == "ordinary"' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"${admission_ticket}\",\"redemption_operation_id\":\"redeem-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq --exit-status '.accepted == true and .admission_kind == "ordinary"' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"${admission_ticket}\",\"redemption_operation_id\":\"replay-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | assert_rejected ticket_replayed
reattachment=$(map_admission_rpc "${session_token}" "{\"action\":\"request_reattachment_or_recovery\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}")
printf '%s' "${reattachment}" | jq --exit-status '.accepted == true and .state == "Reattaching" and .admission_kind == "reattachment"' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"$(printf '%s' "${reattachment}" | jq -r '.ticket')\",\"redemption_operation_id\":\"reattach-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq --exit-status '.accepted == true and .admission_kind == "reattachment"' >/dev/null
map_authority_rpc "{\"action\":\"report_authority_state\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"lifecycle\":\"Unavailable\"}" | assert_accepted
instance_registration=$(map_authority_rpc "{\"action\":\"register_instance\",\"instance_id\":\"${instance_two}\",\"map_id\":\"aurevia\",\"primary_hub\":\"aurevia.primary_hub\",\"gameplay_endpoint\":\"127.0.0.1:7461\",\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\",\"class_catalog\":${class_catalog},\"authority_generation\":3,\"compatibility\":${compatibility}}")
printf '%s' "${instance_registration}" | assert_accepted
map_authority_lease=$(printf '%s' "${instance_registration}" | jq -r '.authority_lease')
recovery=$(map_admission_rpc "${session_token}" "{\"action\":\"request_reattachment_or_recovery\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}")
printf '%s' "${recovery}" | jq --exit-status --arg instance "${instance_two}" '.accepted == true and .state == "Recovering" and .admission_kind == "recovery" and .instance_id == $instance and .primary_hub == "aurevia.primary_hub" and .death_loss == false and .transfer_fee == false and .voluntary_instance_change_cooldown == false' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"$(printf '%s' "${recovery}" | jq -r '.ticket')\",\"redemption_operation_id\":\"recover-${run_id}\",\"instance_id\":\"${instance_two}\",\"authority_generation\":3}" | jq --exit-status '.accepted == true and .state == "Admitted" and .admission_kind == "recovery" and .death_loss == false' >/dev/null

bypass_status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
  --user "${client_server_key}:" \
  --header 'Content-Type: application/json' \
  --data "{\"email\":\"bypass-${run_id}@example.de\",\"password\":\"not-a-real-password\",\"create\":true}" \
  "${nakama_url}/v2/account/authenticate/email?create=true")
test "${bypass_status}" = 500

printf '%s\n' 'Nakama onboarding and Map Admission RPC contract passed.'
