# Contrat MQTT de SensorHub

## Les topics

Tous les topics ont la même forme : `sensorhub/<id>/<type>`

- `<id>` est le nom du capteur, par exemple `thermo-01`.
- `<type>` dit ce que contient le message : `telemetry`, `status`, `cmd` ou `ack`.

Pour recevoir les mesures de tous les capteurs, un seul abonnement suffit : `sensorhub/+/telemetry`.

## Le tableau

| Topic | Qui envoie | Qui reçoit | QoS | Retenu | Exemple de message |
|---|---|---|---|---|---|
| `sensorhub/<id>/telemetry` | capteur | application | 0 | non | `{"v":1,"ts":"2026-12-09T14:00:00Z","temperature":21.5,"humidity":48}` |
| `sensorhub/<id>/status` | capteur | application | 1 | oui | `online` ou `offline` |
| `sensorhub/<id>/cmd` | application | capteur | 1 | non | `{"v":1,"periode":10}` |
| `sensorhub/<id>/ack` | capteur | application | 1 | non | `{"v":1,"ts":"2026-12-09T14:00:05Z","periode":10}` |

Comment lire les colonnes :
- **QoS** : la garantie de livraison. 0 veut dire « envoyé sans garantie », 1 veut dire « livré au moins une fois ».
- **Retenu** : si c'est « oui », le broker garde le dernier message et le donne à tout nouvel abonné.

## Pourquoi ces choix

- **telemetry** : une mesure arrive toutes les 5 secondes, donc en perdre une n'est pas grave (QoS 0). Elle n'est pas retenue, car une vieille mesure serait trompeuse.
- **status** : on veut savoir tout de suite si un capteur est en ligne, donc le message est retenu et en QoS 1. `offline` est aussi le message du testament.
- **cmd** : un ordre ne doit pas se perdre (QoS 1). Seule l'application écrit ici, jamais un capteur. L'ordre est « régler la période à N secondes », donc le recevoir deux fois ne change rien.
- **ack** : le capteur confirme qu'il a reçu l'ordre (QoS 1). Il a son propre topic, pour ne pas mélanger avec `cmd`.

## Le contenu d'un message

- `v` : la version du format, ici 1.
- `ts` : la date de la mesure, écrite par le capteur, en heure UTC avec un `Z` à la fin.
- Le lieu n'est pas dans le topic. S'il en faut un, il ira dans le message.
- Le nom du capteur est dans le topic, donc on ne le répète pas dans le message.

## Comment l'application connaît la liste des capteurs

Elle s'abonne à `sensorhub/+/status`. Les statuts sont retenus, donc elle reçoit tout de suite le dernier statut de chaque capteur, sans attendre qu'ils envoient quelque chose.

## Mes essais dans le terminal

Dans chaque terminal, j'ai créé l'alias pour parler au broker :

```bash
alias mq='DOCKER_CLI_HINTS=false docker exec -it mosquitto'
```

### 1. Le dernier statut est bien retenu

1. Je publie le statut de thermo-01 en le marquant retenu :
   ```bash
   mq mosquitto_pub -t sensorhub/thermo-01/status -m online -q 1 -r
   ```
2. Ensuite je m'abonne aux statuts, donc après la publication :
   ```bash
   mq mosquitto_sub -t 'sensorhub/+/status' -v
   ```
3. Résultat : `online` s'affiche tout de suite, alors que j'étais absent au moment de l'envoi.

### 2. Le testament se déclenche quand le capteur est coupé

1. Terminal 1, je regarde les statuts :
   ```bash
   mq mosquitto_sub -t 'sensorhub/+/status' -v
   ```
2. Terminal 2, je lance le capteur :
   ```bash
   ./simulateur/capteur.sh thermo-01
   ```
3. Terminal 3, je le coupe sans prévenir :
   ```bash
   docker exec mosquitto pkill -9 -f thermo-01
   ```
4. Résultat dans le terminal 1 : `online` quand le capteur démarre, puis `offline` juste après la coupure.
