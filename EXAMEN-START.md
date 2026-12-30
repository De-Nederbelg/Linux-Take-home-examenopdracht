# Linux — start en werkwijze examen

## Vooraf in orde zetten

- Debian 13 GUI-VM, Kate, terminal, `man`, ShellCheck, SSH/SCP en de lokale cursus-PDF's en labo's klaarzetten.
- Beide werkende take-home scripts lokaal bewaren. Controleer of het Windows-project (Vagrant) en de Debian-repository dezelfde versie bevatten. Verlaat je niet op een online GitHub-repository tijdens het examen.
- Vagrant-box lokaal klaar hebben. Ik gebruik `bento/almalinux-10`, zoals in de take-home opgave. `hogenttin/almalinux-10` blijft beschikbaar als workaround van de lector via Orion. Controleer dat beide projectkopieën dezelfde box gebruiken.
- Test de gedeelde map `LinuxToHost` en bewaar een back-up van de werkende versie. Neem eventueel een snapshot vóór het examen.
- Controleer vóór het schriftelijk examen de aanmelding op Ans en zet Debian GUI full-screen (`Host+F` in VirtualBox). Sluit communicatie-applicaties en AI-tools af. Gebruik lokale, toegelaten bronnen.

## Onderdelen volgens de studiewijzer

| Onderdeel | Aandeel | Duur |
|---|---:|---:|
| Gequoteerde troubleshooting (apart, volgens de regeling van de student) | 15% | 1,5 uur |
| Scripting (change requests) | 45% | 1,5 uur |
| Schriftelijk openboekexamen in Ans | 40% | 1 uur |

Tijdens scripting worden **de gevraagde wijzigingen (`CR-nn`)** beoordeeld, niet het opnieuw indienen van de oorspronkelijke take-home oplossing. Volg de actuele examenopgave. Gebruik geen online bronnen of AI tijdens het examen; de studiewijzer laat lokale cursus-PDF's, man-pages, eigen nota's en lokale repositories toe. Voor de schriftelijke vragen raadpleeg je de leerdoelen en het lesmateriaal van de cursus; topics aangeduid als achtergrondinformatie zijn volgens de studiewijzer niet te kennen.

## 1. Windows: Vagrant voorbereiden

Open PowerShell in de projectmap waarin `Vagrantfile` staat. In mijn huidige opstelling:

```powershell
cd C:\Users\matth\Documents\Hogeschool\Jaar3\Linux\selfwork
vagrant validate
vagrant box list
vagrant status dbx
Get-Content .\vagrant-hosts.yml
```

Start de bestaande server indien nodig:

```powershell
vagrant up dbx
```

`vagrant up` provisiont een nieuwe machine automatisch. Voor een bestaande machine is dat normaal niet opnieuw nodig. Controleer de box en IP-configuratie; voor de take-home opdracht is het intnet-adres `192.168.76.33`.

## 2. Debian: project openen

Open Kate en de terminal vanuit het project:

```bash
cd ~/Linux-Take-home-examenopdracht
kate askdb.sh provisioning/dbx.sh Take_home_examenopdracht.md &
```

Of gebruik de snelkoppeling **Take-home opdracht** op het bureaublad. Open de opgave, de lokale slides en de twee scripts naast elkaar. Bewaar wijzigingen telkens met `Ctrl+S`.

Controleer de verbinding:

```bash
ping -c 3 192.168.76.33
nc -vz -w 3 192.168.76.33 3306
```

## 3. Change requests aanpakken

1. Lees de gevraagde CR's en noteer op welk script en welke functie ze betrekking hebben.
2. Test zo nodig een klein voorbeeld in `testen/` of rechtstreeks in de terminal. Hergebruik de werkende code.
3. Pas de juiste functie aan in het definitieve script; geen onnodige herstructurering.
4. Bewaar, controleer en test na iedere relevante aanpassing.
5. Houd voldoende tijd over voor een laatste controle en indiening.

```bash
bash -n askdb.sh
bash -n provisioning/dbx.sh
shellcheck askdb.sh provisioning/dbx.sh
```

`git diff -- askdb.sh provisioning/dbx.sh` toont lokaal wat je gewijzigd hebt. Geen netwerkverbinding nodig.

### Oefenbestanden: welke SSL-optie?

`testen/addsql.sh`, `testen/generate.sh`, `testen/mysql.sh`, `testen/shortlookup.sh` en `testen/voornaamsearch.sh` zijn losse oefeningen, geen automatische tests van het definitieve script. Ze bevatten oorspronkelijk `--skip-ssl` en zijn bedoeld voor Debian/MariaDB.

- Debian/MariaDB: `--skip-ssl`.
- AlmaLinux/Percona 8.4: `--ssl-mode=DISABLED` is het equivalent.
- In `askdb.sh` bepaalt de `if` op `mysql --version` de variabele `ssl_option`; die wordt in alle drie MySQL-commando's gebruikt.
- `--loose-skip-ssl` is getest als alternatief op beide, maar Percona geeft een extra waarschuwing en negeert de optie.
- Losse oefeningen installeren niet noodzakelijk alle vereiste packages. Het definitieve script doet dit zelf via `check_package`, met EPEL uitsluitend wanneer `dnf` beschikbaar is.

### Als je `askdb.sh` aanpast

Test lokaal vanuit de projectmap op Debian. `voornamen.list` is een relatief pad ten opzichte van de huidige werkdirectory.

```bash
bash askdb.sh bert
bash askdb.sh -s martijn
bash askdb.sh NietBestaandeTestNaam
bash askdb.sh --short NietBestaandeTestNaam
bash askdb.sh --range G
```

Toevoegen en genereren veranderen de database. Test die opties indien relevant en gebruik een nieuwe naam per test om dubbele records te vermijden:

```bash
bash askdb.sh --add mArLoEs
bash askdb.sh marloes
bash askdb.sh --gen 4
```

Kopieer en test op AlmaLinux:

```bash
scp askdb.sh vagrant@192.168.76.33:~/
ssh vagrant@192.168.76.33
bash askdb.sh bert
bash askdb.sh -s martijn
exit
```

### Als je `dbx.sh` aanpast

Let op: in mijn opstelling draait Vagrant op Windows, terwijl ik de scripts in Debian bewerk. Een wijziging in de Debian-repo komt niet automatisch in de Windows-repo terecht.

Als `dbx` draait en `/vagrant` de bedoelde gedeelde Windows-projectmap is, controleer eerst het pad en kopieer dan bewust over het bestand in die map:

```bash
ssh vagrant@192.168.76.33 'ls -l /vagrant/provisioning/dbx.sh'
scp provisioning/dbx.sh vagrant@192.168.76.33:/vagrant/provisioning/dbx.sh
```

Alternatief: kopieer het gewijzigde script via `LinuxToHost` naar `provisioning/dbx.sh` in het juiste Windows-project. Zo werkt het ook wanneer de server niet draait.

Daarna in PowerShell, vanuit het Windows-project:

```powershell
vagrant provision dbx
```

Controleer de database opnieuw vanuit Debian. Als de CR over opstarten of netwerkconfiguratie (!) gaat en een herstart nodig is, gebruik je `vagrant reload dbx` (met `--provision` als de provisioning ook opnieuw uitgevoerd moet worden).

## 4. Wanneer destroy gebruiken?

| Situatie | Commando/aanpak |
|---|---|
| Wijziging in `askdb.sh` | Script opnieuw uitvoeren en eventueel `scp` |
| Wijziging in normale provisioningcode | `vagrant provision dbx` |
| Wijziging die een VM-herstart vereist | `vagrant reload dbx` of `vagrant reload dbx --provision` indien nodig |
| Expliciete clean-installtest of nieuwe box | Pas dan `vagrant destroy -f dbx`, daarna `vagrant up dbx` |

Een destroy verwijdert de VM met database, lokaal geïnstalleerde packages, gekopieerde bestanden in de VM en daar ingestelde SSH-sleutels. De bestanden in de gedeelde **hostmap** blijven behouden. Een nieuwe installatie kost tijd en kan downloads nodig hebben. Test vóór het examen bewust minstens één keer vanaf nul (`vagrant destroy -f dbx`, daarna `vagrant up dbx`) en test daarna ook herhaalde provisioning. Tijdens de CR’s: provision tussendoor; doe een clean-installtest wanneer de CR dit vereist of wanneer je de installatie vanaf nul wilt verifiëren en er voldoende tijd is.

### SSH/SCP na destroy en up

PowerShell, vanuit het Vagrant-project (alleen als een clean-installtest nodig is):

```powershell
vagrant destroy -f dbx
vagrant up dbx
```

Debian, vanuit de projectmap:

```bash
cd ~/Linux-Take-home-examenopdracht
scp askdb.sh vagrant@192.168.76.33:~/
```

Bij `REMOTE HOST IDENTIFICATION HAS CHANGED`: de nieuwe VM heeft een nieuwe hostsleutel, maar hetzelfde IP-adres. Controleer de fingerprint via PowerShell:

```powershell
vagrant ssh dbx
```

Op AlmaLinux:

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
exit
```

Komt de fingerprint overeen met de SSH-waarschuwing? Verwijder dan de oude registratie op Debian en probeer opnieuw:

```bash
ssh-keygen -R 192.168.76.33
scp askdb.sh vagrant@192.168.76.33:~/
ssh vagrant@192.168.76.33
```

Bevestig de gecontroleerde nieuwe sleutel met `yes`. Test op AlmaLinux:

```bash
bash askdb.sh bert
bash askdb.sh -s martijn
```

`~/.ssh/known_hosts` bewaart de gekende serversleutels; je hoeft zelf geen nieuwe sleutel te genereren. Zie compacte slides, p. 64–65 (SSH key checking).

### Troubleshooting als SQL onbereikbaar is

Werk stapsgewijs: IP/verbinding, transportpoort, service, configuratie/logs en zo nodig SELinux. Bij een eerdere VM-herstart luisterde MySQL nog niet op de intnet-interface omdat deze bij de servicestart nog niet klaar was.

Op AlmaLinux via SSH:

```bash
ip -br a
sudo ss -lntp
systemctl status mysqld --no-pager
sudo journalctl -u mysqld -b --no-pager -n 40
sudo firewall-cmd --list-all
getenforce
```

Pas nadat je de oorzaak vastgesteld hebt: als de intnet-interface intussen bereikbaar is, kan `sudo systemctl restart mysqld` het eerder waargenomen opstartprobleem oplossen. Test poort 3306 daarna opnieuw vanuit Debian.

## 5. Eindcontrole en indiening

Volg de actuele examenopgave voor welke scripts je moet afgeven. De studiewijzer noemt een automatische screening met `.sh.txt`, Unix-regeleindes (LF), geldige shebang en foutloze syntax; de take-home opgave noemt Chamilo terwijl de studiewijzer Ans vermeldt. Volg de indieninstructie die je op het examen zelf krijgt.

```bash
bash -n askdb.sh && bash -n provisioning/dbx.sh
shellcheck --severity=error askdb.sh provisioning/dbx.sh
shellcheck askdb.sh provisioning/dbx.sh
file askdb.sh provisioning/dbx.sh
head -n 1 askdb.sh provisioning/dbx.sh
```

In Kate: gebruik UTF-8 en Unix-regeleindes (LF), niet Windows CRLF. Test de gewijzigde functionaliteiten op de VM's die de CR voorschrijft. Een runtimefout kan punten kosten; controleer ook de uitvoer. Zorg dat je de **gewijzigde examenversie** indient, niet de originele skeleton of take-home versie.

Indien beide bestanden volgens de actuele instructie als `.sh.txt` moeten worden ingediend, maak dan kopieën (laat de werkende `.sh`-bestanden intact):

```bash
mkdir -p ~/examen-inleveren
cp askdb.sh ~/examen-inleveren/askdb.sh.txt
cp provisioning/dbx.sh ~/examen-inleveren/dbx.sh.txt
ls -l ~/examen-inleveren
```

Upload vanuit de Linux GUI-VM via de aangewezen interface. Controleer de bestandsnaam en het juiste bestand vóór je indient.

## Belangrijk

Tijdens het examen: werk vooral in de GUI-VM, raadpleeg je lokaal toegelaten materiaal, gebruik SSH/SCP en test kleine wijzigingen. De voorbereiding is een startpunt; blijf gefocust op de CR's én de theorie voor de schriftelijke vragen. Bewaar de definitieve werkende scripts los van experimentele oefenbestanden.
