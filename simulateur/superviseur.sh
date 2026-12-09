#!/usr/bin/env bash
# Usage : ./superviseur.sh 22   (alerte si la température dépasse 22)

seuil=$1

docker exec -i mosquitto mosquitto_sub -t 'sensorhub/+/telemetry' -F '%t %p' | while read -r topic payload; do
  temp=$(echo "$payload" | jq -e '.temperature | numbers' 2>/dev/null) || { echo "message invalide ignoré"; continue; }
  id=${topic#sensorhub/}; id=${id%/telemetry}
  awk -v t="$temp" -v s="$seuil" 'BEGIN{exit !(t>s)}' && echo "ALERTE $id : $temp °C"
done
