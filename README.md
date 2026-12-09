# SensorHub MQTT

Séance 07 : organiser et fiabiliser les messages MQTT.

## Étape 1 : les topics

1. **Pourquoi mettre le lieu dans le payload et pas dans le topic ?**
   Le topic, c'est l'adresse de l'objet, il doit rester le même. Le lieu peut changer si on déplace l'objet, donc je le mets dans le payload.

2. **Que reçoit le terminal 1 ? Pourquoi pas le message `status` ?**
   Il reçoit les deux mesures de device-01 et device-02. Le message `status` n'arrive pas parce que je me suis abonné seulement à `serre/+/telemetry`.

   ![Terminal 1 : abonnement à serre/+/telemetry](docs/captures/etape1-abonnement-telemetry.png)

3. **Pourquoi un objet ne doit jamais publier sur `cmd` ?**
   `cmd` sert à envoyer des ordres à l'objet. Si l'objet écrit aussi dessus, on ne sait plus qui a envoyé quoi.

4. **Différence entre `+` et `#` ?**
   `+` remplace un seul niveau, par exemple `sensorhub/+/status`. `#` remplace tout ce qui suit et doit être à la fin, par exemple `sensorhub/thermo-01/#`.

## Étape 2 : le contrat de messages

5. **`{"t": "21,5"}` est du JSON valide. En quoi ce message ne respecte pas le contrat, et qui doit le détecter ?**
   Le champ `t` n'est pas prévu dans le contrat, et `"21,5"` est un texte avec une virgule, pas un nombre. Le broker ne regarde pas le contenu, c'est donc l'application qui reçoit le message qui doit voir le problème.

   ![Terminal 1 : le broker accepte le message invalide](docs/captures/etape2-message-invalide.png)

6. **Pourquoi `ts` est écrit par l'objet ?**
   Parce que l'objet sait à quelle heure il a fait la mesure. Si le réseau coupe 20 secondes puis revient, l'application mettrait la même heure sur toutes les mesures envoyées d'un coup, et ce serait faux.

7. **À quoi sert `v` ?**
   C'est la version du format du message. Ça permet de changer le format plus tard sans casser les anciens objets.

8. **LoRaWAN, une mesure par heure, facturé à l'octet : JSON ou binaire ?**
   Je choisirais le binaire. Le message est bien plus court qu'en JSON, donc ça coûte moins cher.

## Étape 3 : fiabiliser la livraison

9. **Pourquoi QoS 1 impose de tolérer les doublons ? Quelle commande est tolérante ?**
   Si l'accusé de réception se perd, l'expéditeur renvoie le message et il arrive deux fois. « Régler à 20 °C » est tolérante, car la refaire ne change rien. « Monter de 1 °C » ne l'est pas, parce que deux fois le message donnerait 2 °C.

10. **Pourquoi `online` est retenu, mais pas un flux de mesures ?**
    Un nouvel abonné veut savoir tout de suite si l'objet est en ligne, et le message retenu lui répond. Une mesure est remplacée très vite par la suivante, et une vieille valeur retenue pourrait tromper.

11. **Est ce que le testament se déclenche à une déconnexion propre ? Que doit publier l'objet ?**
    Non, il se déclenche seulement quand l'objet est coupé sans prévenir. Si l'objet se déconnecte proprement, il doit publier `offline` avant de partir.

12. **Quand une mesure peut rester en QoS 0 ?**
    Quand les mesures arrivent régulièrement. Si on en perd une, ce n'est pas grave puisque la suivante arrive peu après.

### Preuve 1 : un abonné tardif reçoit le statut retenu

![Preuve 1](docs/captures/preuve1-retenu.png)

J'ai publié le statut avant de m'abonner. Il arrive quand même dès que je m'abonne.

Sans `-r`, le message n'est pas retenu. J'ai publié `online`, puis je me suis abonné après : je ne reçois rien.

![Sans retenu : l'abonné tardif ne reçoit rien](docs/captures/etape3-sans-retenu.png)

### Preuve 2 : `online` puis `offline` (testament)

![Preuve 2](docs/captures/preuve2-testament.png)

`online` s'affiche quand le capteur se connecte, et `offline` juste après que je l'ai coupé brutalement.

### Test du Ctrl+D

Je lance le capteur avec son testament, je tape une ligne puis je fais Ctrl+D. Le terminal 1 affiche `online` mais pas `offline` : Ctrl+D ferme la connexion proprement, donc le testament ne se déclenche pas.

![Terminal 1 : online, pas de offline](docs/captures/etape3-ctrld-terminal1.png)

![Terminal 2 : le capteur s'arrête après Ctrl+D](docs/captures/etape3-ctrld-terminal2.png)

## Étape 4 : le contrat de SensorHub

Le contrat complet est dans [docs/mqtt-contract.md](docs/mqtt-contract.md). Il décrit les topics `sensorhub/<id>/telemetry`, `status`, `cmd` et `ack`, avec la QoS, le retenu et un exemple de message pour chacun.

Mes essais sur ces topics :

Le dernier statut est retenu : je m'abonne après la publication et `online` arrive tout de suite.

![Étape 4 : statut retenu](docs/captures/etape4-statut-retenu.png)

Le testament : je lance le capteur puis je le coupe sans prévenir, et `offline` apparaît.

![Étape 4 : testament](docs/captures/etape4-testament.png)

## Étape 5 : la flotte simulée

### Palier A : trois capteurs qui publient

Le script est dans [simulateur/capteur.sh](simulateur/capteur.sh). Il publie `online` (retenu, QoS 1), puis envoie une mesure toutes les 5 secondes avec un testament `offline`.

Pour lancer les 3 capteurs en arrière-plan :

```bash
./simulateur/capteur.sh thermo-01 &
./simulateur/capteur.sh thermo-02 &
./simulateur/capteur.sh thermo-03 &
```

Ma structure garde la connexion ouverte parce que la boucle `while` envoie toutes les mesures dans un seul `mosquitto_pub -l`, donc il y a une seule connexion pour tout, et le testament reste actif.

**Preuve 3 : les mesures des 3 capteurs**

![Preuve 3](docs/captures/preuve3-telemetry.png)

Un abonné à `sensorhub/+/telemetry` reçoit les mesures de thermo-01, thermo-02 et thermo-03.

### Palier B : détecter une panne

Pour surveiller les capteurs, je m'abonne aux statuts de tous les capteurs :

```bash
mq mosquitto_sub -t 'sensorhub/+/status' -v
```

Les 3 statuts `online` s'affichent dès le démarrage, parce qu'ils sont retenus. Ensuite je coupe thermo-02 sans prévenir :

```bash
docker exec mosquitto pkill -9 -f thermo-02
```

`offline` apparaît pour thermo-02. Quand je relance le capteur, `online` réapparaît.

**Preuve 4 : la séquence du superviseur**

![Preuve 4](docs/captures/preuve4-superviseur.png)

Quand j'arrête le capteur avec Ctrl+C, `offline` n'apparaît pas : c'est un arrêt propre, le capteur se déconnecte normalement et le broker n'envoie le testament que lors d'une coupure brutale.

### Palier C : une alerte et un message invalide

Le script [simulateur/superviseur.sh](simulateur/superviseur.sh) s'abonne à toutes les mesures et lit le JSON avec `jq`. Le seuil se donne en paramètre :

```bash
./simulateur/superviseur.sh 22
```

Quand la température dépasse le seuil, il affiche une ligne `ALERTE`. Pour comparer des nombres décimaux, j'utilise `awk`, car bash ne sait pas le faire.

Pour tester le message invalide, je publie à la main :

```bash
mq mosquitto_pub -t sensorhub/thermo-01/telemetry -m '{"t":"21,5"}'
```

Le superviseur affiche `message invalide ignoré` et continue de tourner, grâce à `|| continue` qui passe au message suivant.

![Palier C : alertes et message invalide ignoré](docs/captures/palier-c-superviseur.png)

**Pourquoi le réseau est une entrée non fiable.** N'importe quel appareil ou programme peut publier un message mal formé, abîmé ou même malveillant sur un topic, et le broker le transmet sans le vérifier. Le récepteur doit donc tout contrôler lui même et ne jamais s'arrêter à cause d'un message inattendu.

### Palier D : commande et accusé (bonus)

Le capteur écoute le topic `cmd` en QoS 1. Une commande `{"v":1,"periode":2}` règle la période de mesure à 2 secondes. À chaque commande reçue, il publie un message sur `ack`.

L'écoute de `cmd` utilise un autre identifiant client (`thermo-01-cmd`) que celui qui publie les mesures, parce que deux connexions avec le même identifiant s'éjectent l'une l'autre.

Pour tester, j'envoie deux fois la même commande :

```bash
mq mosquitto_pub -t sensorhub/thermo-01/cmd -q 1 -m '{"v":1,"periode":2}'
mq mosquitto_pub -t sensorhub/thermo-01/cmd -q 1 -m '{"v":1,"periode":2}'
```

![Palier D : deux commandes, deux ack](docs/captures/palier-d-commande.png)

Je reçois deux `ack`, un par commande, et les mesures arrivent ensuite toutes les 2 secondes au lieu de 5. Le capteur reste cohérent, car « régler à 2 secondes » est idempotente : la refaire ne change rien.
