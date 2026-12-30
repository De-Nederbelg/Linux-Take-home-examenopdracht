#!/bin/bash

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
namesfile=voornamen.list
#


# De functie neemt een naam als input ($1), en voegt deze toe aan de SQL tabel.
# De naam wordt steeds omgezet in lower-case, en dan 'capitalized', gezien het een voornaam is.
function add_sql_entry {

  local Name="${1}"
  #alles kleine letters
  Name="${Name,,}"
  # eerste letter hoofdletter
  Name="${Name^}"


  # --skip-ssl vervangen door "${ssl_option}" voor beide VMs
  mysql --skip-ssl --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}"\
     --execute="INSERT INTO ${db_table} (name) VALUES ('${Name^}');"

  echo "Added ${Name}"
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


generate_entries 4
