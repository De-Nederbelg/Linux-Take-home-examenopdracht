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

short_lookup Bert
short_lookup Hans
short_lookup bert




