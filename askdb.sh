#!/bin/bash
#
# Nice DB: the script offers options to populate and ask questions to a table 
# on the installed DB server/daemon.
#
#
# Author: Matthew van Vught
# versie met connectie linux

# Stop het script bij een onbestaande variabele
set -o nounset

### Algemene variabelen worden eerst gedefinieerd
readonly db_ip=192.168.76.33
# Database root password
#readonly db_root_password='D3@dW31ghtL0st!'
# Database normal user & pass
readonly db_user=exam_user
readonly db_password='R3@dD@t@b@s3'
# Database and table name
readonly db_name=examlist
readonly db_table=examlist_tbl
### Input file
### relatief pad naar voornamen.list in dezelfde map als askdb
namesfile=voornamen.list

#------------------------------------------------------------------------------
# # Usage Functions
#------------------------------------------------------------------------------

# Usage: check_package PACKAGE...
#   nodige packages worden automatisch geïnstalleerd, indien ze nog niet aanwezig zijn 
#   (en dit zowel voor debian als voor redhat systemen). 
check_package() {
  # Deterimine the package manager and set $packtool to the appropriate
  # installation command
  local packtool=""
  which apt &> /dev/null && packtool=apt
  which dnf &> /dev/null && packtool=dnf
  if [ "${packtool}" == "" ] ; then
    echo "No package manager found, exiting" >&2
    exit 1
  fi

  # Installeer alle pakketten die als argument aan deze functie zijn meegegeven,
  # met het hierboven bepaalde installatiecommando. Onderdruk alle output.
  while [ "$#" -gt 0 ]; do
    sudo "${packtool}" -y install "${1}" &> /dev/null
    shift
  done
}


# De functie neemt een naam als input ($1), en voegt deze toe aan de SQL tabel.
# De naam wordt steeds omgezet in lower-case, en dan 'capitalized', gezien het een voornaam is.
function add_sql_entry {

  local Name="${1}"
  #alles kleine letters
  Name="${Name,,}"
  # eerste letter hoofdletter
  Name="${Name^}"

#versie die alleen werkt in debian en niet alma (optie vervang --skip-ssl door --loose-skip-ssl gekozen voor if else)

#mysql --skip-ssl --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}"\
#     --execute="INSERT INTO ${db_table} (name) VALUES ('${Name^}');"


  mysql "${ssl_option}" --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}"\
     --execute="INSERT INTO ${db_table} (name) VALUES ('${Name^}');"

  echo "Added ${Name}"
}

# Zoek een naam in de DB table - geef enkel het resultaat weer.
# Deze fancy lookup geeft eerst een newline, de datum, 
# en dan het resultaat tekstballon van Hello Kitty
# Indien er geen resultaat in de DB gevonden wordt, geef je 'Not Found' weer 
# met een 'Darth Vader like' koe. 
# Hint: cowsay
function fancy_lookup {
  local Name="${1}"
  local resultaat
  local VANDAAG

  # De SQL string levert je wat je zoekt, maar gebruik het resultaat om je functie uit te werken.
  #-N voor geen kolomnaam en -s voor silent/geen kolommen

# --skip-ssl vervangen door variabele want niet ondersteund door percona
  resultaat=$(mysql -Ns "${ssl_option}" --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}" \
    --execute="SELECT name FROM ${db_table} WHERE name LIKE '${Name}';")

#----------------------------------------------

VANDAAG=$(date +%Y-%m-%d)

# -n voor controleren niet lege string
# -z is omgekeerde dus wel leeg als leeg runt hij eerste if
if [[ -n "${resultaat}" ]]; then
# -e voor herkennen backslach
echo -e "\nVandaag is het ${VANDAAG}."
cowsay -f hellokitty "${resultaat}"

else
#extra witruimte is duidelijker
echo
cowsay -f vader "Not Found"

fi
}

# De short lookup geeft enkel de naam weer in 'digital figlet' letters.
# Je hoeft niet na te gaan of een naam voorkomt of niet.
# Hint: man figlet
function short_lookup {
  local Name="${1}"
  local resultaat

  # --skip-ssl vervangen door variabele (ssl_option) want niet ondersteund door percona dus if else nodig

  resultaat=$(mysql -Ns "${ssl_option}" --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}" \
    --execute="SELECT name FROM ${db_table} WHERE name LIKE '${Name}';")


    # -n voor controleren niet lege string
    # -z is omgekeerde dus wel leeg als leeg runt hij eerste if
    if [[ -n "${resultaat}" ]]; then
    figlet -f digital "${resultaat}"


    fi

}

# Gebruik de bovengaande functie om N aantal records toe te voegen aan het
# opgegeven domain. De lijst met namen is opnieuw een globale variabele.
# Bemerk: werken met een tempfile is slechts één mogelijkheid.
# Een oplossing met een array van namen is een andere.
function generate_entries {
  local Number="${1}"
  local tempfile
  tempfile=$(mktemp)

  # -f in een if kijkt of een pad bestaat en een bestand is.
  if [ ! -f "${namesfile}" ]; then

    echo "Het bestand bestaat nog niet en wordt gedownload!"
    # download de lijst voornamen.list met alle voornamen
    wget http://157.193.215.171/voornamen.list

  fi



  #... maak een subset in een tijdelijk bestand  > "${tempfile}"
  #...
  # tests:
  # shuffelt de lijst en pakt de eerste 5
  # shuf voornamen.list | head -5

  # shuffelt de lijst en pakt er maar -n aantal en dit wordt in tempfile gezet
  shuf -n "${Number}" "${namesfile}" > "${tempfile}"


  local Name=""
  # Itereren over lijnen in een bestand
  # -r voor raw imput zodat hij backslash \ niet leest als exit
  while read -r Name ; do

	add_sql_entry "${Name}"
  #echo "persoon ${Name} is toegevoegd"

  done < "${tempfile}"

  #remove tempfile
  rm "${tempfile}"

}

# Deze functie neemt als input een (hoofd)letter;
# de namenlijst is opnieuw een globale variabele.
# Alle namen beginnend met de letter worden (short) opgezocht
function range_search {

  local Hoofdletter="${1}"
  local tempfile
  tempfile=$(mktemp)

  # -f in een if kijkt of een pad bestaat en een bestand is.
  if [ ! -f "${namesfile}" ]; then

    echo "Het bestand bestaat nog niet en wordt gedownload!"
    # download de lijst voornamen.list met alle voornamen
    wget http://157.193.215.171/voornamen.list

  fi



  #... maak een subset in een tijdelijk bestand  > "${tempfile}"

  # shuffelt de lijst en pakt er maar -n aantal en dit wordt in tempfile gezet
  # grep "^${Hoofdletter^}" "${namesfile}"| shuf > "${tempfile}"

  # hierboven als niet op alphabetische volgorde, -i niet hoofdlettergevoelig,
  grep -i "^${Hoofdletter}" "${namesfile}"| sort > "${tempfile}"


  #local variable aanmaken voor de while iteratie
  local Name=""
  # Itereren over lijnen in een bestand
  # -r voor raw imput zodat hij backslash \ niet leest als exit
  while read -r Name ; do

  echo "Looking up ${Name}"
	short_lookup "${Name}"

  done < "${tempfile}"

  #remove tempfile
  rm "${tempfile}"

}


#------------------------------------------------------------------------------
# # Main - Voer de opeenvolgende taken uit
#------------------------------------------------------------------------------

# Installeer de packages die nodig zijn voor dit script.
# epel-release is nodig voor figlet en cowsay te kunnen installeren op Almalinux
# epel-release is enkel nodig op Alma en niet compatibel met debian
#checkt of dnf op het systeem staat (alleen alma heeft dnf) als exitstatus 0 is zoals op alma dan wordt epel geinstalleerd
if which dnf &> /dev/null; then
  check_package epel-release
fi

check_package figlet
check_package cowsay

# Ga na of er argumenten zijn of niet; zoniet onderbreek je het script.
if [ ${#} -eq 0 ]; then
  echo "Script wordt gestopt - er wordt minstens één parameter verwacht."
  exit 1
fi



# MariaDB en Percona zijn niet exact hetzelfde percona ondersteund --skip-ssl niet
if mysql --version | grep -qi "MariaDB"; then
  ssl_option="--skip-ssl"
else
  ssl_option="--ssl-mode=DISABLED"
fi

# Andere optie werkt op beide VM's maar geeft een waarschuwing op Alma kan rechtsteeks hoeft niet als variabele dan
# loose voor onbekende optie negeren
# ssl_option="--loose-skip-ssl"

# main verloop opties:

# Controleer met een 'case'-instructie of de positionele parameters
# overeenkomen met een van de opties die het script begrijpt.
case "${1}" in
 -a| --add)
  add_sql_entry "${2}"
  ;;
  -s | --short)
  short_lookup "${2}"
  ;;
  -g | --gen)
  generate_entries "${2}"
  ;;
  -r | --range)
  range_search "${2}"
  ;;
  *)
  fancy_lookup "${1}"
  ;;
esac

# Einde script
