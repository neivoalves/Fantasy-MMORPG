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

compatibility="{\"protocol\":\"gameplay.protocol.v1\",\"interface\":\"combat.interface.v1\",\"schema\":\"content.schema.v2\",\"simulation\":\"phase_0.combat.v1\",\"server_content\":\"server_content.v1\",\"display\":\"phase_0.display.${run_id}\"}"
content_package_id="package.phase_0.combat.v8"
content_package_digest="274b0d8fa50786a2dff7e920e78a0f1bee8442bd7fe61107cbb924f0942352e1"
equipment_catalog='[{"id":"item.warrior.iron_blade","class_id":"class.warrior","slot":"weapon","damage_bonus":0.12},{"id":"item.mage.ember_wand","class_id":"class.mage","slot":"weapon","damage_bonus":0.12},{"id":"item.cleric.sun_mace","class_id":"class.cleric","slot":"weapon","damage_bonus":0.12}]'
equipment_catalog=$(printf '%s' "${equipment_catalog}" | jq -c '. + [{id:"item.legendary.hearthward.warrior",class_id:"class.warrior",slot:"armor",damage_bonus:0.34,rarity:"Legendary",source_kind:"Elite",world_band_id:"band.hearthward_fields",affixes:["Bulwark Heart","Ironbark","Mending Pulse","Hearthbound"],visual_id:"visual.legendary.hearthward"}]')
class_catalog='[{"class_id":"class.warrior","display_name":"Warrior","base_energy":30,"build_path_ids":["build.warrior.greatsword","build.warrior.sword_shield"],"build_paths":[{"id":"build.warrior.greatsword","allocated_energy":0},{"id":"build.warrior.sword_shield","allocated_energy":5}],"active_skill_ids":["skill.iron_rush","skill.cleaving_arc","skill.groundbreaker","skill.defiant_roar","skill.iron_tempest"],"shop_active_skill_id":"skill.iron_rush","dropped_active_skill_ids":["skill.cleaving_arc","skill.groundbreaker","skill.defiant_roar","skill.iron_tempest"],"skill_energy_requirements":{"skill.iron_rush":20,"skill.cleaving_arc":20,"skill.groundbreaker":20,"skill.defiant_roar":20,"skill.iron_tempest":20}},{"class_id":"class.mage","display_name":"Mage","base_energy":45,"build_path_ids":["build.mage.destruction","build.mage.warding"],"build_paths":[{"id":"build.mage.destruction","allocated_energy":10},{"id":"build.mage.warding","allocated_energy":0}],"active_skill_ids":["skill.arcane_lance","skill.chain_lightning","skill.ring_of_flame","skill.arcane_barrier","skill.falling_star"],"shop_active_skill_id":"skill.arcane_lance","dropped_active_skill_ids":["skill.chain_lightning","skill.ring_of_flame","skill.arcane_barrier","skill.falling_star"],"skill_energy_requirements":{"skill.arcane_lance":20,"skill.chain_lightning":28,"skill.ring_of_flame":35,"skill.arcane_barrier":20,"skill.falling_star":35}},{"class_id":"class.cleric","display_name":"Cleric","base_energy":35,"build_path_ids":["build.cleric.battle","build.cleric.support"],"build_paths":[{"id":"build.cleric.battle","allocated_energy":0},{"id":"build.cleric.support","allocated_energy":20}],"active_skill_ids":["skill.consecrated_sweep","skill.mend","skill.sacred_aegis","skill.benediction","skill.radiant_sanctuary"],"shop_active_skill_id":"skill.consecrated_sweep","dropped_active_skill_ids":["skill.mend","skill.sacred_aegis","skill.benediction","skill.radiant_sanctuary"],"skill_energy_requirements":{"skill.consecrated_sweep":20,"skill.mend":20,"skill.sacred_aegis":20,"skill.benediction":20,"skill.radiant_sanctuary":35}}]'
class_catalog=$(printf '%s' "${class_catalog}" | jq -c 'map(.skill_book_sources = [.dropped_active_skill_ids[] | {skill_id: ., normal_drop_hotspot_ids: ["hotspot.windgrass_meadow"], boss_guarantee_hotspot_ids: ["hotspot.ember_crown"], normal_drop_every_attempts: 3, mentor_offer_after_normal_attempts: 2}])')
reset_config='{"required_level":400,"interaction_map_id":"map.tenebris","interaction_hub":"tenebris.primary_hub","restart_map_id":"map.aurevia","first_reset_unlock_map_id":"map.cinerath","permanent_starting_attribute_points":5}'
economy_config='{"services":[{"id":"service.starter_fallback","display_name":"Starter Fallback","kind":"starter_fallback","npc_id":"npc.aurevia.armorer","gold_cost":25},{"id":"service.potion.small","display_name":"Small Potion","kind":"potion","potion_id":"potion.small","npc_id":"npc.aurevia.apothecary","gold_cost":10},{"id":"service.potion.medium","display_name":"Medium Potion","kind":"potion","potion_id":"potion.medium","npc_id":"npc.aurevia.apothecary","gold_cost":24},{"id":"service.potion.large","display_name":"Large Potion","kind":"potion","potion_id":"potion.large","npc_id":"npc.aurevia.apothecary","gold_cost":52}],"refinement":{"npc_id":"npc.tenebris.refiner","map_id":"map.tenebris","hub_id":"tenebris.primary_hub","max_level":15,"destruction_from_level":10,"protection_consumable_available":false,"attempts":[{"from_level":10,"to_level":11,"gold_cost":100,"success_chance":0.5,"destroys_on_failure":true},{"from_level":11,"to_level":12,"gold_cost":150,"success_chance":0.4,"destroys_on_failure":false},{"from_level":12,"to_level":13,"gold_cost":225,"success_chance":0.3,"destroys_on_failure":false},{"from_level":13,"to_level":14,"gold_cost":325,"success_chance":0.2,"destroys_on_failure":false},{"from_level":14,"to_level":15,"gold_cost":450,"success_chance":0.1,"destroys_on_failure":false}]}}'
bootstrap_instance="catalog-${run_id}"
bootstrap_registration=$(map_authority_rpc "{\"action\":\"register_instance\",\"instance_id\":\"${bootstrap_instance}\",\"map_id\":\"aurevia\",\"primary_hub\":\"aurevia.primary_hub\",\"gameplay_endpoint\":\"127.0.0.1:7459\",\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\",\"class_catalog\":${class_catalog},\"equipment_catalog\":${equipment_catalog},\"reset_config\":${reset_config},\"economy_config\":${economy_config},\"authority_generation\":1,\"compatibility\":${compatibility}}")
printf '%s' "${bootstrap_registration}" | assert_accepted
map_authority_lease=$(printf '%s' "${bootstrap_registration}" | jq -r '.authority_lease')

character=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"Aurelia-${run_id}\",\"character_class\":\"Mage\",\"build_path\":\"build.mage.destruction\"}")
printf '%s' "${character}" | assert_accepted
printf '%s' "${character}" | jq --exit-status '.learned_skill_ids == ["skill.arcane_lance"] and (.skill_access_progress | has("skill.falling_star")) and (.skill_book_ids | length) == 0' >/dev/null
map_authority_rpc "{\"action\":\"report_authority_state\",\"instance_id\":\"${bootstrap_instance}\",\"authority_generation\":1,\"lifecycle\":\"Draining\"}" | assert_accepted

character_rpc "${session_token}" '{"action":"create_character","character_name":"Admin","character_class":"Mage","build_path":"build.mage.destruction"}' | assert_rejected character_name_reserved
character_rpc "${session_token}" '{"action":"create_character","character_name":"Hateword Hunter","character_class":"Mage","build_path":"build.mage.destruction"}' | assert_rejected character_name_prohibited

duplicate=$(character_rpc "${session_token}" "{\"action\":\"create_character\",\"character_name\":\"  AURELIA-${run_id}  \",\"character_class\":\"Cleric\",\"build_path\":\"build.cleric.support\"}")
printf '%s' "${duplicate}" | assert_rejected character_name_unavailable

selection=$(character_rpc "${session_token}" "{\"action\":\"select_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\"}")
printf '%s' "${selection}" | jq --exit-status '.accepted == true and .character.character_class == "Mage"' >/dev/null

characters=$(character_rpc "${session_token}" '{"action":"list_characters"}')
printf '%s' "${characters}" | jq --exit-status '.accepted == true and (.characters | length) == 1' >/dev/null

compatibility="{\"protocol\":\"gameplay.protocol.v1\",\"interface\":\"combat.interface.v1\",\"schema\":\"content.schema.v2\",\"simulation\":\"phase_0.combat.v1\",\"server_content\":\"server_content.v1\",\"display\":\"phase_0.display.${run_id}\"}"
content_package_id="package.phase_0.combat.v8"
content_package_digest="274b0d8fa50786a2dff7e920e78a0f1bee8442bd7fe61107cbb924f0942352e1"
class_catalog='[{"class_id":"class.warrior","display_name":"Warrior","base_energy":30,"build_path_ids":["build.warrior.greatsword","build.warrior.sword_shield"],"build_paths":[{"id":"build.warrior.greatsword","allocated_energy":0},{"id":"build.warrior.sword_shield","allocated_energy":5}],"active_skill_ids":["skill.iron_rush","skill.cleaving_arc","skill.groundbreaker","skill.defiant_roar","skill.iron_tempest"],"shop_active_skill_id":"skill.iron_rush","dropped_active_skill_ids":["skill.cleaving_arc","skill.groundbreaker","skill.defiant_roar","skill.iron_tempest"],"skill_energy_requirements":{"skill.iron_rush":20,"skill.cleaving_arc":20,"skill.groundbreaker":20,"skill.defiant_roar":20,"skill.iron_tempest":20}},{"class_id":"class.mage","display_name":"Mage","base_energy":45,"build_path_ids":["build.mage.destruction","build.mage.warding"],"build_paths":[{"id":"build.mage.destruction","allocated_energy":10},{"id":"build.mage.warding","allocated_energy":0}],"active_skill_ids":["skill.arcane_lance","skill.chain_lightning","skill.ring_of_flame","skill.arcane_barrier","skill.falling_star"],"shop_active_skill_id":"skill.arcane_lance","dropped_active_skill_ids":["skill.chain_lightning","skill.ring_of_flame","skill.arcane_barrier","skill.falling_star"],"skill_energy_requirements":{"skill.arcane_lance":20,"skill.chain_lightning":28,"skill.ring_of_flame":35,"skill.arcane_barrier":20,"skill.falling_star":35}},{"class_id":"class.cleric","display_name":"Cleric","base_energy":35,"build_path_ids":["build.cleric.battle","build.cleric.support"],"build_paths":[{"id":"build.cleric.battle","allocated_energy":0},{"id":"build.cleric.support","allocated_energy":20}],"active_skill_ids":["skill.consecrated_sweep","skill.mend","skill.sacred_aegis","skill.benediction","skill.radiant_sanctuary"],"shop_active_skill_id":"skill.consecrated_sweep","dropped_active_skill_ids":["skill.mend","skill.sacred_aegis","skill.benediction","skill.radiant_sanctuary"],"skill_energy_requirements":{"skill.consecrated_sweep":20,"skill.mend":20,"skill.sacred_aegis":20,"skill.benediction":20,"skill.radiant_sanctuary":35}}]'
class_catalog=$(printf '%s' "${class_catalog}" | jq -c 'map(.skill_book_sources = [.dropped_active_skill_ids[] | {skill_id: ., normal_drop_hotspot_ids: ["hotspot.windgrass_meadow"], boss_guarantee_hotspot_ids: ["hotspot.ember_crown"], normal_drop_every_attempts: 3, mentor_offer_after_normal_attempts: 2}])')
reset_config='{"required_level":400,"interaction_map_id":"map.tenebris","interaction_hub":"tenebris.primary_hub","restart_map_id":"map.aurevia","first_reset_unlock_map_id":"map.cinerath","permanent_starting_attribute_points":5}'
instance_one="aurevia-${run_id}-one"
instance_two="aurevia-${run_id}-two"
curl --fail --silent --show-error \
  --user "${runtime_http_key}:" \
  --header 'Content-Type: application/json' \
  --data '{"action":"register_instance"}' \
  "${nakama_url}/v2/rpc/map_authority?unwrap" | assert_rejected map_authority_unauthorized
instance_registration=$(map_authority_rpc "{\"action\":\"register_instance\",\"instance_id\":\"${instance_one}\",\"map_id\":\"aurevia\",\"primary_hub\":\"aurevia.primary_hub\",\"gameplay_endpoint\":\"127.0.0.1:7460\",\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\",\"class_catalog\":${class_catalog},\"equipment_catalog\":${equipment_catalog},\"reset_config\":${reset_config},\"economy_config\":${economy_config},\"authority_generation\":7,\"compatibility\":${compatibility}}")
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
character_state_version=$(printf '%s' "${redeemed}" | jq -r '.character_state_version')
journey_state=$(jq --compact-output --arg character_id "$(printf '%s' "${character}" | jq -r '.character_id')" '{character_id:$character_id,level:1,experience:0,gold:120,current_map_id:"map.aurevia",unlocked_map_ids:["map.aurevia"],unlocked_route_ids:[],potion_inventory:{"potion.small":3,"potion.medium":1,"potion.large":0},progression_sequence:0}')
gold_pickup=$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.gold.${run_id}\",\"kind\":\"gold\",\"gold\":8},\"journey_state\":${journey_state},\"operation_id\":\"pickup-gold-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${gold_pickup}" | jq --exit-status '.accepted == true and .journey_state.gold == 128' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.gold.${run_id}\",\"kind\":\"gold\",\"gold\":8},\"journey_state\":${journey_state},\"operation_id\":\"pickup-gold-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")" | jq --exit-status '.accepted == true and .journey_state.gold == 128' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
equipment_pickup=$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.wand.${run_id}\",\"kind\":\"equipment\",\"item_id\":\"item.mage.ember_wand\"},\"journey_state\":$(printf '%s' "${gold_pickup}" | jq -c '.journey_state'),\"operation_id\":\"pickup-wand-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${equipment_pickup}" | jq --exit-status '.accepted == true and (.equipment_inventory | index("item.mage.ember_wand")) != null' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
service_purchase=$(map_authority_rpc "{\"action\":\"purchase_service\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"service_id\":\"service.potion.small\",\"operation_id\":\"service-small-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${service_purchase}" | jq --exit-status '.accepted == true and .gold_spent == 10 and .journey_state.gold == 118 and .journey_state.potion_inventory["potion.small"] == 4' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"purchase_service\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"service_id\":\"service.potion.small\",\"operation_id\":\"service-small-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"stale-retry-version\"}")" | jq --exit-status '.accepted == true and .gold_spent == 10 and .journey_state.gold == 118' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
for refinement_level in $(seq 0 9); do
  refinement_step=$(map_authority_rpc "{\"action\":\"refine_equipment\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"item_id\":\"item.mage.ember_wand\",\"npc_id\":\"npc.tenebris.refiner\",\"consent\":true,\"operation_id\":\"refinement-${run_id}-${refinement_level}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
  printf '%s' "${refinement_step}" | jq --exit-status --argjson level "$((refinement_level + 1))" '.accepted == true and .succeeded == true and .to_level == $level and .gold_spent == 0' >/dev/null
  character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
done
refinement_operation_id="refinement-${run_id}-high-risk"
refinement_failure=$(map_authority_rpc "{\"action\":\"refine_equipment\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"item_id\":\"item.mage.ember_wand\",\"npc_id\":\"npc.tenebris.refiner\",\"consent\":true,\"operation_id\":\"${refinement_operation_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${refinement_failure}" | jq --exit-status '.accepted == true and .from_level == 10 and .gold_spent == 100 and (.succeeded == true or .destroyed == true)' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"refine_equipment\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"item_id\":\"item.mage.ember_wand\",\"npc_id\":\"npc.tenebris.refiner\",\"consent\":true,\"operation_id\":\"${refinement_operation_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"stale-retry-version\"}")" | jq --exit-status --argjson outcome "$(printf '%s' "${refinement_failure}" | jq -c '{succeeded,destroyed,gold_spent,to_level}')" '.accepted == true and .succeeded == $outcome.succeeded and .destroyed == $outcome.destroyed and .gold_spent == $outcome.gold_spent and .to_level == $outcome.to_level' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
if printf '%s' "${refinement_failure}" | jq --exit-status '.destroyed == true' >/dev/null; then
  replacement_pickup=$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.wand.replacement.${run_id}\",\"kind\":\"equipment\",\"item_id\":\"item.mage.ember_wand\"},\"journey_state\":$(printf '%s' "${gold_pickup}" | jq -c '.journey_state'),\"operation_id\":\"pickup-wand-replacement-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
  printf '%s' "${replacement_pickup}" | jq --exit-status '.accepted == true' >/dev/null
  character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
fi
legendary_pickup=$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.legendary.${run_id}\",\"kind\":\"equipment\",\"item_id\":\"item.legendary.hearthward.warrior\"},\"journey_state\":$(printf '%s' "${equipment_pickup}" | jq -c '.journey_state'),\"operation_id\":\"pickup-legendary-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${legendary_pickup}" | jq --exit-status '.accepted == true and (.equipment_inventory | index("item.legendary.hearthward.warrior")) != null' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.legendary.${run_id}\",\"kind\":\"equipment\",\"item_id\":\"item.legendary.hearthward.warrior\"},\"journey_state\":$(printf '%s' "${equipment_pickup}" | jq -c '.journey_state'),\"operation_id\":\"pickup-legendary-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")" | jq --exit-status '.accepted == true and (.equipment_inventory | index("item.legendary.hearthward.warrior")) != null' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
equipped=$(map_authority_rpc "{\"action\":\"equip_equipment\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"item_id\":\"item.mage.ember_wand\",\"operation_id\":\"equip-wand-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${equipped}" | jq --exit-status '.accepted == true and .equipped_item_ids.weapon == "item.mage.ember_wand"' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
map_authority_rpc "{\"action\":\"record_ground_drop_pickup\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"drop\":{\"drop_id\":\"drop.wand.replay.${run_id}\",\"kind\":\"equipment\",\"item_id\":\"item.mage.ember_wand\"},\"journey_state\":$(printf '%s' "${gold_pickup}" | jq -c '.journey_state'),\"operation_id\":\"pickup-wand-replay-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | assert_rejected equipment_already_collected
normal_attempt_one=$(map_authority_rpc "{\"action\":\"record_skill_access_attempt\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.chain_lightning\",\"source_hotspot_id\":\"hotspot.windgrass_meadow\",\"operation_id\":\"normal-attempt-one-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${normal_attempt_one}" | jq --exit-status '.accepted == true and .normal_drop_due == false and (.mentor_offers | length) == 0' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
normal_attempt_two=$(map_authority_rpc "{\"action\":\"record_skill_access_attempt\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.chain_lightning\",\"source_hotspot_id\":\"hotspot.windgrass_meadow\",\"operation_id\":\"normal-attempt-two-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${normal_attempt_two}" | jq --exit-status '.accepted == true and .normal_drop_due == false and (.mentor_offers | length) == 1 and .mentor_offers[0].skill_id == "skill.chain_lightning"' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"record_skill_access_attempt\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.chain_lightning\",\"source_hotspot_id\":\"hotspot.windgrass_meadow\",\"operation_id\":\"normal-attempt-two-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")" | jq --exit-status '.accepted == true and (.mentor_offers | length) == 1' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
mentor_offer_id=$(printf '%s' "${normal_attempt_two}" | jq -r '.mentor_offers[0].offer_id')
normal_attempt_three=$(map_authority_rpc "{\"action\":\"record_skill_access_attempt\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.chain_lightning\",\"source_hotspot_id\":\"hotspot.windgrass_meadow\",\"operation_id\":\"normal-attempt-three-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${normal_attempt_three}" | jq --exit-status '.accepted == true and .normal_drop_due == true and (.mentor_offers | length) == 1' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
mentor_claim=$(map_authority_rpc "{\"action\":\"claim_mentor_offer\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"offer_id\":\"${mentor_offer_id}\",\"operation_id\":\"mentor-claim-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${mentor_claim}" | jq --exit-status '.accepted == true and .skill_id == "skill.chain_lightning" and (.mentor_offers | length) == 0' >/dev/null
printf '%s' "$(map_authority_rpc "{\"action\":\"claim_mentor_offer\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"offer_id\":\"${mentor_offer_id}\",\"operation_id\":\"mentor-claim-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")" | jq --exit-status '.accepted == true and .skill_book_id == "mentor-book:" + .character_id + ":skill.chain_lightning"' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
mentor_learned=$(character_rpc "${session_token}" "{\"action\":\"learn_skill\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.chain_lightning\",\"skill_book_id\":\"mentor-book:$(printf '%s' "${character}" | jq -r '.character_id'):skill.chain_lightning\",\"operation_id\":\"mentor-learn-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${mentor_learned}" | jq --exit-status '.accepted == true and (.learned_skill_ids | index("skill.chain_lightning")) != null' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
map_authority_rpc "{\"action\":\"record_skill_book\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.ring_of_flame\",\"skill_book_id\":\"book-${run_id}\",\"operation_id\":\"drop-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | jq --exit-status '.accepted == true and .skill_id == "skill.ring_of_flame"' >/dev/null
map_authority_rpc "{\"action\":\"record_skill_book\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.arcane_barrier\",\"skill_book_id\":\"book-${run_id}\",\"operation_id\":\"drop-mismatch-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | assert_rejected skill_book_conflict
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_skill_access\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
learned=$(character_rpc "${session_token}" "{\"action\":\"learn_skill\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.ring_of_flame\",\"skill_book_id\":\"book-${run_id}\",\"operation_id\":\"learn-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${learned}" | jq --exit-status '.accepted == true and (.learned_skill_ids | index("skill.ring_of_flame")) != null' >/dev/null
character_rpc "${session_token}" "{\"action\":\"learn_skill\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"skill_id\":\"skill.ring_of_flame\",\"skill_book_id\":\"book-${run_id}\",\"operation_id\":\"learn-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | jq --exit-status '.accepted == true and (.learned_skill_ids | index("skill.ring_of_flame")) != null' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
reset_ready_state=$(jq --compact-output --arg character_id "$(printf '%s' "${character}" | jq -r '.character_id')" '{character_id:$character_id,level:400,experience:0,gold:128,current_map_id:"map.tenebris",unlocked_map_ids:["map.aurevia","map.tenebris"],unlocked_route_ids:["route.tenebris_breach"],potion_inventory:{"potion.small":3,"potion.medium":1,"potion.large":0},progression_sequence:400}')
map_authority_rpc "{\"action\":\"record_journey_checkpoint\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"journey_state\":${reset_ready_state},\"operation_id\":\"reset-ready-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | jq --exit-status '.accepted == true and .applied == true' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
reset_result=$(map_authority_rpc "{\"action\":\"reset_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"confirmed\":true,\"operation_id\":\"reset-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}")
printf '%s' "${reset_result}" | jq --exit-status '.accepted == true and .reset_count == 1 and .permanent_starting_attribute_points == 5 and .journey_state.level == 1 and .journey_state.current_map_id == "map.aurevia" and (.journey_state.unlocked_map_ids | index("map.cinerath")) != null and (.learned_skill_ids | index("skill.chain_lightning")) != null and (.equipment_inventory | index("item.mage.ember_wand")) != null' >/dev/null
map_authority_rpc "{\"action\":\"reset_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"confirmed\":true,\"operation_id\":\"reset-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | jq --exit-status '.accepted == true and .reset_count == 1 and .permanent_starting_attribute_points == 5' >/dev/null
character_state_version=$(map_authority_rpc "{\"action\":\"refresh_character_state\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq -r '.character_state_version')
map_authority_rpc "{\"action\":\"record_journey_checkpoint\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"journey_state\":${reset_ready_state},\"operation_id\":\"stale-pre-reset-checkpoint-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | jq --exit-status '.accepted == true and .applied == false' >/dev/null
map_authority_rpc "{\"action\":\"reset_character\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"confirmed\":true,\"operation_id\":\"duplicate-reset-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"expected_character_version\":\"${character_state_version}\"}" | assert_rejected reset_ineligible
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"${admission_ticket}\",\"redemption_operation_id\":\"redeem-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq --exit-status '.accepted == true and .admission_kind == "ordinary"' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"${admission_ticket}\",\"redemption_operation_id\":\"replay-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | assert_rejected ticket_replayed
reattachment=$(map_admission_rpc "${session_token}" "{\"action\":\"request_reattachment_or_recovery\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}")
printf '%s' "${reattachment}" | jq --exit-status '.accepted == true and .state == "Reattaching" and .admission_kind == "reattachment"' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"$(printf '%s' "${reattachment}" | jq -r '.ticket')\",\"redemption_operation_id\":\"reattach-${run_id}\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7}" | jq --exit-status '.accepted == true and .admission_kind == "reattachment" and .reset_count == 1 and .permanent_starting_attribute_points == 5 and .journey_state.level == 1 and (.journey_state.unlocked_map_ids | index("map.cinerath")) != null and (.learned_skill_ids | index("skill.chain_lightning")) != null' >/dev/null
map_authority_rpc "{\"action\":\"report_authority_state\",\"instance_id\":\"${instance_one}\",\"authority_generation\":7,\"lifecycle\":\"Unavailable\"}" | assert_accepted
instance_registration=$(map_authority_rpc "{\"action\":\"register_instance\",\"instance_id\":\"${instance_two}\",\"map_id\":\"aurevia\",\"primary_hub\":\"aurevia.primary_hub\",\"gameplay_endpoint\":\"127.0.0.1:7461\",\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\",\"class_catalog\":${class_catalog},\"equipment_catalog\":${equipment_catalog},\"reset_config\":${reset_config},\"economy_config\":${economy_config},\"authority_generation\":3,\"compatibility\":${compatibility}}")
printf '%s' "${instance_registration}" | assert_accepted
map_authority_lease=$(printf '%s' "${instance_registration}" | jq -r '.authority_lease')
recovery=$(map_admission_rpc "${session_token}" "{\"action\":\"request_reattachment_or_recovery\",\"character_id\":\"$(printf '%s' "${character}" | jq -r '.character_id')\",\"compatibility\":${compatibility},\"content_package_id\":\"${content_package_id}\",\"content_package_digest\":\"${content_package_digest}\"}")
printf '%s' "${recovery}" | jq --exit-status --arg instance "${instance_two}" '.accepted == true and .state == "Recovering" and .admission_kind == "recovery" and .instance_id == $instance and .primary_hub == "aurevia.primary_hub" and .death_loss == false and .transfer_fee == false and .voluntary_instance_change_cooldown == false' >/dev/null
map_authority_rpc "{\"action\":\"redeem_admission\",\"ticket\":\"$(printf '%s' "${recovery}" | jq -r '.ticket')\",\"redemption_operation_id\":\"recover-${run_id}\",\"instance_id\":\"${instance_two}\",\"authority_generation\":3}" | jq --exit-status '.accepted == true and .state == "Admitted" and .admission_kind == "recovery" and .death_loss == false' >/dev/null

target_compatibility="{\"protocol\":\"gameplay.protocol.v1\",\"interface\":\"combat.interface.v1\",\"schema\":\"content.schema.v2\",\"simulation\":\"phase_0.combat.v1\",\"server_content\":\"server_content.v1\",\"display\":\"phase_0.display.cutover\"}"
cutover=$(map_authority_rpc "{\"action\":\"begin_content_cutover\",\"expected_package_id\":\"${content_package_id}\",\"expected_digest\":\"${content_package_digest}\",\"target_package_id\":\"package.phase_0.combat.v9\",\"target_digest\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"target_compatibility\":${target_compatibility},\"target_class_catalog\":${class_catalog}}")
printf '%s' "${cutover}" | jq --exit-status '.accepted == true and .lifecycle == "Maintenance" and (.ended_session_ids | length) >= 1' >/dev/null
cutover_id=$(printf '%s' "${cutover}" | jq -r '.maintenance_id')
completed_cutover=$(map_authority_rpc "{\"action\":\"complete_content_cutover\",\"maintenance_id\":\"${cutover_id}\",\"target_package_id\":\"package.phase_0.combat.v9\",\"target_digest\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"}")
printf '%s' "${completed_cutover}" | jq --exit-status '.accepted == true and .lifecycle == "Active" and .migration.status == "Complete"' >/dev/null

bypass_status=$(curl --silent --output /dev/null --write-out '%{http_code}' \
  --user "${client_server_key}:" \
  --header 'Content-Type: application/json' \
  --data "{\"email\":\"bypass-${run_id}@example.de\",\"password\":\"not-a-real-password\",\"create\":true}" \
  "${nakama_url}/v2/account/authenticate/email?create=true")
test "${bypass_status}" = 500

printf '%s\n' 'Nakama onboarding and Map Admission RPC contract passed.'
