#! /bin/bash
#
# the script installs the Percona DB server 8.4, when not yet installed
# see https://docs.percona.com/percona-server/8.4/
#
# Author: Matthew van Vught

#------------------------------------------------------------------------------
# Bash settings
#------------------------------------------------------------------------------

# Enable "Bash strict mode"
# set -o ...
set -o errexit   # abort on nonzero exitstatus
set -o nounset   # abort on unbound variable
set -o pipefail  # do not mask errors in piped commands

#------------------------------------------------------------------------------
# Variables
#------------------------------------------------------------------------------

# Use these variabels in your scripting below; do not change them
readonly db_dir=/var/lib/percona
readonly db_ip=192.168.76.33
readonly db_root_password='D3@dW31ghtL0st!'
# Database normal user & pass
readonly db_user=exam_user
readonly db_password='R3@dD@t@b@s3'
# Database and table name
readonly db_name=examlist
readonly db_table=examlist_tbl

#------------------------------------------------------------------------------
# Debug messages uitzetten of aanzetten----------------------------------------

# Set to 'yes' if debug messages should be printed.
readonly debug_output='yes'

#------------------------------------------------------------------------------
# Functions
#------------------------------------------------------------------------------


#------------------------------------------------------------------------------
# Helper functions
#------------------------------------------------------------------------------
# Three levels of logging are provided: log (for messages you always want to
# see), debug (for debug output that you only want to see if specified), and
# error (obviously, for error messages).

# Usage: log [ARG]...
#
# Prints all arguments on the standard error stream
log() {
  printf '\e[0;33m[LOG]  %s\e[0m\n' "${*}"
}

# Usage: debug [ARG]...
#
# Prints all arguments on the standard error stream
debug() {
  if [ "${debug_output}" = 'yes' ]; then
    printf '\e[0;36m[DBG] %s\e[0m\n' "${*}"
  fi
}

# Usage: error [ARG]...
#
# Prints all arguments on the standard error stream
error() {
  printf '\e[0;31m[ERR] %s\e[0m\n' "${*}" 1>&2
}

# -------------------------------------

# Set the SQL root password – needed when using rpm package
function set_db_root_password(){
  # Reload the mysql DB without grant tables, containing the password


  # Already set for you, this is not an exam on SQL:
  mysql --user=root <<_EOF_
    FLUSH PRIVILEGES;
    ALTER USER 'root'@'localhost' IDENTIFIED BY '${db_root_password}';
_EOF_

  # Reload the mysql DB with the new password
}
# Initialise a new database;
# add the first three users.
function init_DB_db() {
  local subnet
  # We presume a /24 subnet. Select the first 3 octets from the server IP-address
  subnet=$( .... )
  mysql --user=root --password="${db_root_password}" << _EOF_
  #2> /dev/null << _EOF_
    CREATE DATABASE IF NOT EXISTS ${db_name};
    CREATE USER IF NOT EXISTS '${db_user}'@'${subnet}.%' IDENTIFIED BY '${db_password}';
    GRANT ALL ON ${db_name}.* TO '${db_user}'@'${subnet}.%';
    FLUSH PRIVILEGES;
_EOF_

  mysql --host="${db_ip}" --user="${db_user}" --password="${db_password}" \
    "${db_name}" 2> /dev/null <<_EOF_

    CREATE TABLE IF NOT EXISTS ${db_table} (
      id int(5) NOT NULL AUTO_INCREMENT,
      name varchar(50) DEFAULT NULL,
      PRIMARY KEY(id)
    );
    REPLACE INTO ${db_table} (id,name) VALUES (1,"Bert");
    REPLACE INTO ${db_table} (id,name) VALUES (2,"Andy");
    REPLACE INTO ${db_table} (id,name) VALUES (3,"Martijn");
_EOF_
}

#------------------------------------------------------------------------------
# Provision server
#------------------------------------------------------------------------------

log "=== Installing DB server on ${HOSTNAME} ==="

# TODO
log "SElinux from Enforce to Permissive"

#veiliger als = 'Enforcing' want Disabled is ook een status
if [ "$(getenforce)" != 'Permissive' ]; then
    # Enable SELinux now

    # setenforce 0 of setenforce Permissive
    setenforce Permissive

fi

    # Change the config file (niet in de if want if is alleen de actieve niet de permanente)
    sed -i 's/SELINUX=.*/SELINUX=permissive/' /etc/selinux/config





log "Installing Percona server v8.4"

if ! rpm -q percona-server-server; then

#Install the Percona repository package:

  dnf -y install https://repo.percona.com/yum/percona-release-latest.noarch.rpm

# Enable the Percona Server for MySQL repository:

  percona-release enable-only ps-84-lts release

#Install the server package:

  dnf -y install percona-server-server

else
  log "Percona server was al installed"

fi

# voor duidelijkheid db_dir=/var/lib/percona

log "Set folder to ${db_dir}"

# create the folder if it doesn't exist; change the owner
if [ ! -d "${db_dir}" ]; then
    log "${db_dir} bestaat nog niet | wordt aangemaakt"

    #make directory /var/lib/percona -p maakt ook folders erboven
    mkdir --parents "${db_dir}"
fi


# voorbeeld voor -v changed ownership of '/var/lib/percona' from root to mysql
chown -v mysql "${db_dir}"


# update the DB server config
# 29:datadir=/var/lib/mysql naar 29:datadir=/var/lib/percona veranderen ^ voor alleen als het zo begint
sed -i "s|^datadir=.*|datadir=${db_dir}|" /etc/my.cnf



log "Server to intnet IP-address"
# Make this command idempotent as well!
# What if the keyword might already be in the file, or not?
# Hint: check if the keyword bind-address already is present in my.cnf
# If not, add it first without a value
if ! grep -n '^bind-address=' /etc/my.cnf ; then
    log "bind-address bestaat nog niet | wordt aangemaakt"
    echo 'bind-address=' >> /etc/my.cnf
fi

# sed ... /etc/my.cnf
sed -i "s|^bind-address=.*|bind-address=${db_ip}|" /etc/my.cnf



log "Enable / restart service"

log "Allow mysql through firewall"

log "DB root password already set? If not, updating."
mysql --user=root --password=${db_root_password} -e 'QUIT' 
# can you use this mysql command to verify whether the password already has been set, or not?
#set_db_root_password

log "Initiate the database with 3 users."
init_DB_db

log "All set!"
