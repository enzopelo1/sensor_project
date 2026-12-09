#!/usr/bin/env bash
# Usage : ./capteur.sh thermo-01

mq_pub() { docker exec -i mosquitto mosquitto_pub "$@"; }   # sans -t : pas de terminal dans un script

id=$1
mq_pub -t "sensorhub/$id/status" -m online -q 1 -r < /dev/null   # ne lit pas le clavier

while true; do
  ts=$(date -u +%FT%TZ)
  temp=$((18 + RANDOM % 8))
  hum=$((40 + RANDOM % 20))
  echo "{\"v\":1,\"ts\":\"$ts\",\"temperature\":$temp,\"humidity\":$hum}"
  sleep 5
done | mq_pub -i "$id" -t "sensorhub/$id/telemetry" -l \
  --will-topic "sensorhub/$id/status" --will-payload offline --will-qos 1 --will-retain
