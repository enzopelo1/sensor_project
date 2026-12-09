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
