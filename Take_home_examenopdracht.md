# Take home examenopdracht

**Instructies**

De taak die je voorbereidt voor het examen verwacht dat je twee scripts uitwerkt: een "dbx.sh" automatiseringsscript en een "askdb.sh" script. Je vindt voor beide script een *draft* (genaamd `*skeleton.bash`) waarvan je start, hier op Orion.

Op het examen krijg je een quasi gelijkaardige opdracht. Je kan jouw voorbereide scripts gebruiken & aanpassen totdat het de taak op het examen volbrengt. Deze (examen)script-versies is hetgene waarop je beoordeeld zal worden. Bemerk: zonder de taak hierboven vooraf afgewerkt te hebben zal je hoogstwaarschijnlijk niet voldoende tijd hebben op het examen om de volledige examenscripts *from scratch* af te werken.

## Opgave

Maak een script "dbx.sh" dat met Vagrant een nieuwe database server "provisioned" enerzijds, en anderzijds een gebruikersscript "askdb.sh" dat deze nieuwe server ondervraagt en de ontvangen informatie weergeeft volgens de opgegeven voorwaarden hieronder. De server wordt geïnstalleerd op AlmaLinux; het gebruikersscript test je zowel op deze nieuwe server VM als op de Debian GUI VM.

### dbx.sh

Om de volgende (deel)taak uit te werken kan je starten vanaf het scriptbestand `db-skeleton.bash` Dit script wordt verondersteld te werken op een **AlmaLinux 10 VM** (zie theorielessen). Je kan in `vagrant-hosts.yml` de volgende lijnen toevoegen om de server met `vagrant` te beheren:

```
- name: dbx
  box: bento/almalinux-10
  memory: 1536
  ip: 192.168.76.33
  intnet: true
```

- Het script installeert automatisch de DB server `percona-server` (v8.4), voor het geval dit nog niet geïnstalleerd zou zijn. Zie <https://docs.percona.com/percona-server/8.4/yum-repo.html>
- na installatie verander je de default map voor data naar `/var/lib/percona/` (zie `/etc/my.cnf` -> `datadir`) Hint: gebruik `sed`.
- Je gaat na of deze map bestaat; indien niet maak je ze aan.
- Verander de eigenaar van deze map naar `mysql`.
- Herconfigureer de server zodat hij enkel op het IP-adres van de intnet interface actief is. Zie <https://dev.mysql.com/doc/refman/8.0/en/server-system-variables.html#sysvar_bind_address> Hint: gebruik opnieuw `sed`.
- de server wordt én enabled, én gestart met dit nieuwe configbestand.
- de firewall wordt aangepast zodat de SQL poort van de server toegankelijk is via elk IP-adres, dus ook voor externe toegang.
- bij installatie wordt het SQL-root wachtwoord niet ingesteld. Zie <https://docs.percona.com/percona-server/8.4/post-installation.html#update-the-root-password> Pas de functie `set_db_root_password()` aan, zodat het wachtwoord (eenmalig) wordt bijgewerkt (volgens bovenstaande handleiding). Gebruik de test die nagaat of er al een DB wachtwoord is ingesteld.
- De functie `init_DB_db` laat enkel toegang toe tot de database vanaf IP-adressen uit het subnet 192.168.76.0/24.
- Je werkt met het meer moderne `dnf` ipv `yum` waar mogelijk.
- SELinux mag voor deze opdracht default op `permissive` geplaatst worden - je kan de code uit "common.sh" hergebruiken!
- Gebruik idempotente commando's indien mogelijk; indien niet voer je ze enkel uit indien nodig.

### askdb.sh

Maak een script `askdb.sh` dat op een visueel andere manier database (DB) queries vraagt aan een lokaal geïnstalleerde databaseserver. De output van het script kan gestuurd worden met parameters; eveneens kunnen er parameters meegegeven worden om nieuwe data toe te voegen aan de DNS database van deze server. Het script voldoet aan bepaalde randvoorwaarden (zie onder).

- als er geen parameters worden meegegeven met het script, wordt het script gestopt. Er wordt vermeld dat er parameters moeten zijn (zonder help functie):

  ```
    ~$  ./askdb.sh
  Script wordt gestopt - er wordt minstens één parameter verwacht.
  ```

- het script zoekt standaard een voornaam op in de SQL tabel. Het antwoord wordt voorafgegaan door een newline, de datum van vandaag, en opgeleukt met `cowsay`:

  ```
    ~$ ./askdb.sh bert

  Vandaag is het 2026-12-26.
   ______
  < Bert >
   ------
    \
     \
        /\_)o<
       |      \
       | O . O|
        \_____/
  ```

- Indien de voornaam niet gevonden wordt, geef je 'Not Found' weer met een 'Darth Vader like' koe:

  ```
    ~$ ./askdb.sh wouter

   ___________
  < Not Found >
   -----------
          \    ,-^-.
           \   !oYo!
            \ /./=\.\______
                 ##        )\/\
                  ||-----w||
                  ||      ||

                 Cowth Vader
  ```

- een kortere lookup is mogelijk door de optie `-s` (of ook `--short`)- dan wordt de gevonden naam in `digital figlet` style weergegeven. Je hoeft niet na te gaan of een naam voorkomt of niet - geef niks weer als er geen match is.

  ```
  ~$  ./askdb.sh -s martijn
  +-+-+-+-+-+-+-+
  |M|a|r|t|i|j|n|
  +-+-+-+-+-+-+-+
  ```

- De optie `-a` of `--add` voegt een gebruiker toe aan de database table. Entries die toegevoegd worden aan de lokale database worden allemaal in lowercase omgezet en capitalized voor de entry wordt gemaakt. Nadien werkt ook een lookup zoals hierboven beschreven.

  ```
  ~$ ./askdb.sh -a jeroen
  Added Jeroen
  ~$ ./askdb.sh jeroen

  Vandaag is het 2026-12-26.
   ________
  < Jeroen >
   --------
    \
     \
        /\_)o<
       |      \
       | O . O|
        \_____/
  ```

- De optie `-g` of `--gen` selecteert random `N` namen uit het bestand `voornamen.list`, en voegt die toe zoals hierboven. Hergebruik de functie die je uitwerkte voor `--add`! E.g. met `N`=4:

  ```
  ~$ ./askdb.sh -g 4
  Added Brent
  Added Bryan
  Added Jonas
  Added Abdul
  ```

- De optie `-r` of `--range` selecteert alle voornamen uit het bestand `voornamen.list` die beginnen met een bepaalde letter, en zoekt die vervolgens op in de database table (weliswaar gewoon onder de short versie):

  ```
  ~$  ./askdb.sh -r G
  Looking up Gilian
  +-+-+-+-+-+-+
  |G|i|l|i|a|n|
  +-+-+-+-+-+-+
  Looking up Godwin
  Looking up Grzegorz
  ```

### askdb.sh randvoorwaarden

- werk met functies voor de verschillende bovenstaande functionaliteit; het main script is een case die de verschillende opties verwerkt en de bijhorende functie oproept.
- de lijst `voornamen.list` kan je (via `wget`) downloaden van <http://157.193.215.171/voornamen.list> (en bevat quasi alle voornamen van wie deze cursus volgt).
- het script werkt niet als er onbestaande variabelen in het script staan (welke check voer je hier voor in?)
- nodige packages zoals `cowsay` en `figlet` worden automatisch geïnstalleerd door het script, indien ze nog niet aanwezig zouden zijn op de VM (en dit zowel voor debian als voor redhat systemen). Dit gebeurt geruisloos, zonder enige output op het scherm.
- het script werkt op zowel op de AlmaLinux server, als op jouw GUI VM. Zorg dat je vertrouwd bent met het kopiëren van dit script van én naar jouw Mint GUI VM (via `scp`). Het is immers via deze VM dat je op het examen het script zal uploaden naar Chamillo.
- het script kent geen syntaxfouten - zie <https://hogenttin.github.io/linux-slides/06-scripting.html#/fouten-opsporen-2> Op het examen verlies je punten voor fouten & warnings die je met ShellCheck zelf kan zien & verhelpen.

**Bijlagen**

- [ask-skeleton.bash](https://orion.hogent.be/d2l/common/viewFile.d2lfile/Database/Mjc4ODg5/ask-skeleton.bash?ou=16264) (4,07 KB)
- [db-skeleton.bash](https://orion.hogent.be/d2l/common/viewFile.d2lfile/Database/Mjc4ODkw/db-skeleton.bash?ou=16264) (3,47 KB)
