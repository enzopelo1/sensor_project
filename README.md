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
