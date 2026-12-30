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



# De short lookup geeft enkel de naam weer in 'digital figlet' letters.
# Je hoeft niet na te gaan of een naam voorkomt of niet.
# Hint: man figlet
function short_lookup {
  local Name="${1}"
  local resultaat

  # --skip-ssl vervangen door "${ssl_option}" voor beide VMs
  resultaat=$(mysql -Ns --skip-ssl --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}" \
    --execute="SELECT name FROM ${db_table} WHERE name LIKE '${Name}';")


    # -n voor controleren niet lege string
    # -z is omgekeerde dus wel leeg als leeg runt hij eerste if
    if [[ -n "${resultaat}" ]]; then
    figlet -f digital "${resultaat}"


    fi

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
echo "-------"

range_search m
echo "-------"
range_search M
echo "-------"

range_search G
echo "-------"

range_search g
echo "-------"

