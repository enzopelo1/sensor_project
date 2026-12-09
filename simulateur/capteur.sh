#!/usr/bin/env bash
# Usage : ./capteur.sh thermo-01

mq_pub() { docker exec -i mosquitto mosquitto_pub "$@"; }   # sans -t : pas de terminal dans un script
mq_sub() { docker exec -i mosquitto mosquitto_sub "$@"; }

id=$1
periode_file=$(mktemp)
echo 5 > "$periode_file"          # période de mesure en secondes
trap 'pkill -P $$; docker exec mosquitto pkill -f "$id-cmd"' EXIT   # arrête aussi l'écoute de cmd

# Palier D : écoute de cmd avec un autre identifiant client, et réponse sur ack
mq_sub -i "$id-cmd" -t "sensorhub/$id/cmd" -q 1 -F '%p' | while read -r msg; do
  p=$(echo "$msg" | jq -e '.periode | numbers' 2>/dev/null) || continue
  echo "$p" > "$periode_file"       # "régler à N" : refaire la commande ne change rien
  echo "{\"v\":1,\"ts\":\"$(date -u +%FT%TZ)\",\"periode\":$p}" | mq_pub -t "sensorhub/$id/ack" -q 1 -s
done &

mq_pub -t "sensorhub/$id/status" -m online -q 1 -r < /dev/null

while true; do
  ts=$(date -u +%FT%TZ)
  temp=$((18 + RANDOM % 8))
  hum=$((40 + RANDOM % 20))
  echo "{\"v\":1,\"ts\":\"$ts\",\"temperature\":$temp,\"humidity\":$hum}"
  sleep "$(cat "$periode_file")"
done | mq_pub -i "$id" -t "sensorhub/$id/telemetry" -l \
  --will-topic "sensorhub/$id/status" --will-payload offline --will-qos 1 --will-retain
