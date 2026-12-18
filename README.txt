7.3 Magyarázat

Mi a Deployment szerepe?
Definiálja, hogy mit akarok: mi kell nekem és hány példányban. A frissítést is ez intézi.

Mi a ReplicaSet szerepe?
Figyeli, hogy a definiált mennyiségű pod fusson.

Mi a Service szerepe?
Egy terheléselosztó címe. Állandó, a podokkal ellentétben.

Miért nem teszi tönkre véglegesen az alkalmazást egy pod törlése?
Mert a ReplicaSet indít helyette másikat.

Mi történik a HPA replikaszámával, ha törlünk egy Python podot?
Semmi, nem változik.
