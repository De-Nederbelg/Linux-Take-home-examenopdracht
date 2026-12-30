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
#namesfile=voornamen.list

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
  # --skip-ssl vervangen door "${ssl_option}" voor beide VMs
  resultaat=$(mysql -Ns --skip-ssl --host="${db_ip}" --user="${db_user}" --password="${db_password}" "${db_name}" \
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

fancy_lookup Bert
fancy_lookup Hans
fancy_lookup bert
#cowsay -f vader "$(fancy_lookup "bert")"
 #sudo apt install cowsay


#cowsay -f vader "$(fancy_lookup "hans")"
#cowsay -f hellokitty "Bert"
