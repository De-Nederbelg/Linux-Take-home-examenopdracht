#!/bin/bash
# Eindtest van de take-home: uitvoeren vanuit Debian.
# Gebruik: bash testen/eindtest.sh [--offline]
# Wijzigt de originele scripts niet; verwijdert eigen testrecords achteraf.
set -o nounset
set -o pipefail

ok=0
fout=0
waarschuwingen=0

pass() { printf '[OK] %s\n' "$1"; ok=$((ok + 1)); }
fail() { printf '[FOUT] %s\n' "$1"; fout=$((fout + 1)); }
warn() { printf '[LET OP] %s\n' "$1"; waarschuwingen=$((waarschuwingen + 1)); }

# Lees de bestaande readonly-variabelen, zonder het script uit te voeren.
get_var() {
  local waarde
  waarde=$(sed -n "s/^readonly ${1}=//p" "$2")
  waarde=${waarde#\'}; waarde=${waarde%\'}
  waarde=${waarde#\"}; waarde=${waarde%\"}
  printf '%s' "$waarde"
}

check() {
  local label="$1"
  shift
  if "$@" >"$checklog" 2>&1; then
    pass "$label"
  else
    fail "$label"
    tail -n 6 "$checklog"
  fi
}

same() {
  local label="$1" verwacht="$2" werkelijk="$3"
  if [[ "$werkelijk" == "$verwacht" ]]; then
    pass "$label"
  else
    fail "$label"
    printf '  Verwacht: %s\n  Gekregen: %s\n' "$verwacht" "$werkelijk"
  fi
}

summary() {
  printf '\n%s: %s OK, %s fouten, %s aandachtspunten\n' "$1" "$ok" "$fout" "$waarschuwingen"
  [[ "$fout" -eq 0 ]]
}

# SQL-controles gebruiken dezelfde database-instellingen als askdb.sh.
sql() {
  mysql -Ns "$ssl_option" --host="$db_ip" --user="$db_user" \
    --password="$db_password" "$db_name" --execute="$1" 2>"$work/sql.err"
}

root_sql() {
  mysql -Ns --user=root --password="$root_password" --execute="$1" 2>"$work/sql.err"
}

sql_value() {
  local label="$1" query="$2" expected="$3" result
  if result=$(sql "$query"); then
    same "$label" "$expected" "$result"
  else
    fail "$label"
    cat "$work/sql.err"
  fi
}

# Alleen de specifieke MySQL-waarschuwing uit de skeleton is toegestaan.
stderr_ok() { ! grep -Eqv '^mysql: \[Warning\] Using a password on the command line interface can be insecure\.$|^[[:space:]]*$' "$work/stderr"; }

run_ask() {
  status=0
  timeout 180 bash "$ask" "$@" >"$work/stdout" 2>"$work/stderr" || status=$?
  output=$(cat "$work/stdout")
}

show_output() {
  printf '  Exitstatus: %s\n' "$status"
  cat "$work/stdout" "$work/stderr"
}

expect() {
  local label="$1" exitcode="$2" expected="$3"
  shift 3
  run_ask "$@"
  if [[ "$status" -eq "$exitcode" && "$output" == "$expected" ]] && stderr_ok; then
    pass "$label"
  else
    fail "$label"
    printf '  Verwacht: %s\n' "$expected"
    show_output
  fi
}

# Controleer echt hoeveel records toegevoegd zijn en of ze uit de subset komen.
test_gen() {
  local option="$1" number="$2" groep="$3" i rows added name valid=1
  : > voornamen.list
  for i in a b c d e; do
    printf '%s%s%s\n' "$prefix" "$groep" "$i" >> voornamen.list
  done
  run_ask "$option" "$number"
  added=$(sed -n 's/^Added //p' "$work/stdout" | sort)
  if ! rows=$(sql "SELECT name FROM $db_table WHERE name LIKE '${prefix}${groep}%' ORDER BY name;"); then
    fail "$option $number: databasecontrole"
    cat "$work/sql.err"
    return
  fi
  while IFS= read -r name; do
    grep -Fxq "$name" voornamen.list || valid=0
  done <<< "$added"
  if [[ "$status" -eq 0 && "$valid" -eq 1 && -n "$added" && "$added" == "$rows" ]] \
    && [[ "$(grep -c '^Added ' "$work/stdout")" -eq "$number" ]] \
    && [[ "$(printf '%s\n' "$added" | sort -u | wc -l)" -eq "$number" ]] \
    && [[ "$(wc -l < "$work/stdout")" -eq "$number" ]] && stderr_ok; then
    pass "$option $number: juiste aantal unieke namen uit voornamen.list, ook in SQL"
  else
    fail "$option $number: aantal, selectie of database klopt niet"
    show_output
    printf '  SQL-resultaat:\n%s\n' "$rows"
  fi
}

# Voorkom dat testrecords achterblijven; alleen onze unieke prefix wordt verwijderd.
cleanup_sql() {
  local remaining
  if sql "DELETE FROM $db_table WHERE name LIKE '${prefix}%';" >/dev/null \
    && remaining=$(sql "SELECT COUNT(*) FROM $db_table WHERE name LIKE '${prefix}%';") \
    && [[ "$remaining" == 0 ]]; then
    cleanup_needed=0
    return 0
  fi
  return 1
}

cleanup_work() {
  local rc=$?
  if [[ "$cleanup_needed" -eq 1 ]]; then
    if cleanup_sql; then
      printf '[OK] Testrecords opgeruimd\n'
    else
      printf '[FOUT] Opruimen mislukt. Controleer testrecords met prefix %s.\n' "$prefix" >&2
      rc=1
    fi
  fi
  rm -rf -- "$work"
  exit "$rc"
}

server_checks() {
  local version actual listeners root_password
  root_password=$(get_var db_root_password "$bundle/dbx.sh")
  printf '\n--- DBX provisioning: actuele toestand ---\n'
  version=$(rpm -q --qf '%{VERSION}' percona-server-server 2>/dev/null) || version='niet geïnstalleerd'
  if [[ "$version" == 8.4.* ]]; then pass "Percona Server $version"; else fail "Percona Server: $version (verwacht 8.4)"; fi
  check 'mysqld actief' systemctl is-active --quiet mysqld
  check 'mysqld enabled' systemctl is-enabled --quiet mysqld
  check 'Datamap bestaat' test -d /var/lib/percona
  same 'Eigenaar datamap' mysql "$(stat -c '%U' /var/lib/percona 2>/dev/null || true)"
  check 'Datadir in /etc/my.cnf' grep -Fxq 'datadir=/var/lib/percona' /etc/my.cnf
  check 'Bind-address in /etc/my.cnf' grep -Fxq "bind-address=$db_ip" /etc/my.cnf
  check 'Intnet-adres /24' grep -Fq " $db_ip/24 " <(ip -o -4 addr show)
  listeners=$(ss -H -ltn 'sport = :3306' | awk '{print $4}')
  same 'Poort 3306 alleen op intnet-IP' "$db_ip:3306" "$listeners"
  check 'Firewall 3306/tcp actief' sudo firewall-cmd --query-port=3306/tcp
  check 'Firewall 3306/tcp permanent' sudo firewall-cmd --permanent --query-port=3306/tcp
  same 'SELinux actief' Permissive "$(getenforce)"
  check 'SELinux permanent permissive' grep -Fxq 'SELINUX=permissive' /etc/selinux/config
  if [[ -n "$root_password" ]] && actual=$(root_sql 'SELECT 1;') && [[ "$actual" == 1 ]]; then
    pass 'SQL-root-wachtwoord werkt'
    if actual=$(root_sql 'SELECT @@datadir;'); then
      same 'Werkelijke MySQL-datadir' /var/lib/percona "${actual%/}"
    else fail 'Werkelijke MySQL-datadir'; fi
    if actual=$(root_sql 'SELECT @@bind_address;'); then
      same 'Werkelijke MySQL bind-address' "$db_ip" "$actual"
    else fail 'Werkelijke MySQL bind-address'; fi
    if actual=$(root_sql "SELECT Host FROM mysql.user WHERE User='$db_user' ORDER BY Host;"); then
      same 'DB-gebruiker alleen uit het juiste subnet' "${db_ip%.*}.%" "$actual"
    else fail 'DB-gebruiker in mysql.user'; fi
  else
    fail 'SQL-root-wachtwoord werkt niet'
    [[ ! -s "$work/sql.err" ]] || cat "$work/sql.err"
  fi
}

# Test in tijdelijke werkdirectory: originele voornamen.list blijft onaangeroerd.
client_suite() {
  local mode="$1" offline="$2" bundle ask work checklog db_ip db_user db_password db_name db_table ssl_option
  local prefix cleanup_needed=0 status output name_a name_b missing expected actual
  bundle=$(cd -- "$(dirname -- "$0")" && pwd) || return 1
  ask="$bundle/askdb.sh"
  work=$(mktemp -d) || return 1
  checklog="$work/check.log"
  prefix="Zzexamtest$(date +%s)${RANDOM}${RANDOM}"
  trap cleanup_work EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  cd "$work" || exit 1
  db_ip=$(get_var db_ip "$ask")
  db_user=$(get_var db_user "$ask")
  db_password=$(get_var db_password "$ask")
  db_name=$(get_var db_name "$ask")
  db_table=$(get_var db_table "$ask")
  if [[ -z "$db_ip" || -z "$db_password" || ! "$db_user" =~ ^[a-zA-Z0-9_]+$ \
    || ! "$db_name" =~ ^[a-zA-Z0-9_]+$ || ! "$db_table" =~ ^[a-zA-Z0-9_]+$ ]]; then
    fail 'Kan de DB-variabelen in askdb.sh niet lezen'
    exit 1
  fi
  if ! command -v mysql >/dev/null; then
    fail 'MySQL-client ontbreekt'; exit 1
  fi
  if ! sudo -v; then fail 'sudo niet beschikbaar'; exit 1; fi
  if mysql --version | grep -qi MariaDB; then ssl_option=--skip-ssl; else ssl_option=--ssl-mode=DISABLED; fi
  printf '\n=== %s (%s) ===\n' "$mode" "$(hostname)"
  if [[ "$mode" == AlmaLinux ]]; then server_checks; fi
  if ! actual=$(sql 'SELECT 1;') || [[ "$actual" != 1 ]]; then
    fail 'SQL-verbinding vanaf deze VM'; cat "$work/sql.err"; exit 1
  fi
  pass 'SQL-verbinding vanaf deze VM'
  sql_value 'Correcte SQL-gebruiker en subnet' 'SELECT CURRENT_USER();' "$db_user@${db_ip%.*}.%"
  sql_value 'Originele drie seed-records' "SELECT CONCAT(id,':',name) FROM $db_table WHERE id IN (1,2,3) ORDER BY id;" $'1:Bert\n2:Andy\n3:Martijn'
  if ! actual=$(sql "SELECT COUNT(*) FROM $db_table WHERE name LIKE '${prefix}%';") || [[ "$actual" != 0 ]]; then
    fail 'Unieke testprefix is niet beschikbaar'; exit 1
  fi
  cleanup_needed=1
  name_a="${prefix}a"; name_b="${prefix}b"; missing="${prefix}z"
  expect 'Zonder parameters: melding en exitstatus 1' 1 'Script wordt gestopt - er wordt minstens één parameter verwacht.'
  run_ask -a
  if [[ "$status" -ne 0 ]]; then pass 'Ontbrekende tweede parameter: script stopt'; else fail 'Ontbrekende tweede parameter'; show_output; fi
  check 'cowsay beschikbaar' command -v cowsay
  check 'figlet beschikbaar' command -v figlet
  if [[ "$mode" == AlmaLinux ]]; then check 'EPEL geïnstalleerd' rpm -q epel-release; fi
  if ! command -v cowsay >/dev/null || ! command -v figlet >/dev/null; then
    fail 'Kan de visuele tests niet uitvoeren'; exit 1
  fi
  expected=$(printf '\nVandaag is het %s.\n' "$(date +%Y-%m-%d)"; cowsay -f hellokitty Bert)
  expect 'Fancy lookup: Bert, datum, newline, Hello Kitty' 0 "$expected" bert
  expect 'Fancy lookup: hoofdletterongevoelig' 0 "$expected" bErT
  expected=$(cowsay -f vader 'Not Found')
  run_ask "$missing"
  if [[ "$status" -eq 0 ]] && stderr_ok && [[ "$output" == "$expected" || "$output" == $'\n'"$expected" ]]; then
    pass 'Onbekende naam: Not Found met Vader'
    if [[ "$output" == "$expected" ]]; then warn 'Not Found heeft geen voorafgaande lege regel (verschil met voorbeeld)'; fi
  else fail 'Not Found'; show_output; fi
  expected=$(figlet -f digital Martijn)
  expect 'Korte lookup -s' 0 "$expected" -s martijn
  expect 'Korte lookup --short' 0 "$expected" --short mArTiJn
  # Beide short-opties moeten werkelijk niets op stdout geven bij geen match.
  run_ask -s "$missing"
  if [[ "$status" -eq 0 && ! -s "$work/stdout" ]] && stderr_ok; then pass '-s: helemaal geen uitvoer bij geen match'; else fail '-s: geen match'; show_output; fi
  run_ask --short "$missing"
  if [[ "$status" -eq 0 && ! -s "$work/stdout" ]] && stderr_ok; then pass '--short: helemaal geen uitvoer bij geen match'; else fail '--short: geen match'; show_output; fi
  expect 'Toevoegen -a: normalisatie' 0 "Added $name_a" -a "${name_a^^}"
  expect 'Toevoegen --add: normalisatie' 0 "Added $name_b" --add "${name_b,,}"
  sql_value 'Beide genormaliseerde namen exact opgeslagen' "SELECT name FROM $db_table WHERE name LIKE '${prefix}%' ORDER BY name;" "$name_a"$'\n'"$name_b"
  expected=$(printf '\nVandaag is het %s.\n' "$(date +%Y-%m-%d)"; cowsay -f hellokitty "$name_a")
  expect 'Lookup na toevoegen' 0 "$expected" "${name_a,,}"
  test_gen -g 4 kort
  test_gen --gen 3 lang
  # Bewust ongesorteerde lijst: twee bestaande, een ontbrekende naam en Bert.
  printf '%s\n' "$missing" "$name_b" Bert "$name_a" > voornamen.list
  expected=$(printf 'Looking up %s\n' "$name_a"; figlet -f digital "$name_a"; printf 'Looking up %s\n' "$name_b"; figlet -f digital "$name_b"; printf 'Looking up %s\n' "$missing")
  expect 'Range -r: sortering, match, niet-match, filter' 0 "$expected" -r Z
  expect 'Range --range: lowercase letter' 0 "$expected" --range z
  if [[ "$offline" == yes ]]; then
    warn 'Downloadtest overgeslagen (--offline)'
  else
    # N=0 test de downloadtak van generate zonder echte namen toe te voegen.
    rm -f -- voornamen.list
    run_ask -g 0
    if [[ "$status" -eq 0 && -s voornamen.list ]] && ! grep -q '^Added ' "$work/stdout" && ! grep -Ei 'mysql: \[ERROR\]|^ERROR [0-9]+' "$work/stderr" >/dev/null; then
      pass 'Generate: downloadt ontbrekende voornamen.list'
    else fail 'Generate: download van voornamen.list'; show_output; fi
    rm -f -- voornamen.list
    run_ask --range G
    if [[ "$status" -eq 0 && -s voornamen.list ]] && ! grep -Ei 'mysql: \[ERROR\]|^ERROR [0-9]+' "$work/stderr" >/dev/null \
      && [[ -n "$(grep -i '^G' voornamen.list)" ]] \
      && [[ "$(grep '^Looking up ' "$work/stdout" | sed 's/^Looking up //')" == "$(grep -i '^G' voornamen.list | sort)" ]]; then
      pass 'Range: downloadt ontbrekende voornamen.list en zoekt de juiste namen op'
    else fail 'Range: download of lookup van voornamen.list'; show_output; fi
  fi
  if cleanup_sql; then pass 'Eigen testrecords verwijderd'; else fail 'Testrecords opruimen'; fi
  summary "$mode"
  exit $?
}

# Dezelfde test draait lokaal en via SSH op AlmaLinux.
# Interne opties zijn alleen voor de gekopieerde testmap.
case "${1:-}" in
  --client) client_suite Debian "${2:-no}" ;;
  --server) client_suite AlmaLinux "${2:-no}" ;;
esac

case "${1:-}" in
  '') offline=no ;;
  --offline) offline=yes ;;
  *) printf 'Gebruik: bash testen/eindtest.sh [--offline]\n' >&2; exit 2 ;;
esac

script_path=$(cd -- "$(dirname -- "$0")" && pwd)/$(basename -- "$0")
project=$(cd -- "$(dirname -- "$script_path")/.." && pwd) || exit 1
cd "$project" || exit 1
if [[ ! -f askdb.sh || ! -f provisioning/dbx.sh || ! -f vagrant-hosts.yml ]]; then
  printf 'Plaats eindtest.sh in de map testen/ van je project.\n' >&2
  exit 1
fi
bundle=$(mktemp -d /tmp/linux-eindtest.XXXXXXXX) || exit 1
trap 'rm -rf -- "$bundle"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
checklog="$bundle/check.log"
printf '%s\n' '=== Projectcontrole ==='
check 'askdb.sh: bash -n' bash -n askdb.sh
check 'dbx.sh: bash -n' bash -n provisioning/dbx.sh
if grep -q $'\r' askdb.sh provisioning/dbx.sh; then fail 'Windows-regeleindes in de scripts'; else pass 'Unix-regeleindes (LF)'; fi
if command -v shellcheck >/dev/null; then
  check 'ShellCheck askdb.sh en dbx.sh' shellcheck askdb.sh provisioning/dbx.sh
else
  warn 'ShellCheck ontbreekt op Debian'
fi
check 'box: bento/almalinux-10' grep -Eq '^ *box: bento/almalinux-10$' vagrant-hosts.yml
check 'Naam dbx in YAML' grep -Eq '^ *- name: dbx$' vagrant-hosts.yml
check 'RAM: 1536 MB' grep -Eq '^ *memory: 1536$' vagrant-hosts.yml
check 'Intnet-IP' grep -Eq '^ *ip: 192\.168\.76\.33$' vagrant-hosts.yml
check 'intnet actief in YAML' grep -Eq '^ *intnet: true$' vagrant-hosts.yml
check 'Originele voornamen.list aanwezig' test -s voornamen.list
if ! cp -- askdb.sh "$bundle/askdb.sh" || ! cp -- provisioning/dbx.sh "$bundle/dbx.sh" || ! cp -- "$script_path" "$bundle/eindtest.sh" 2>/dev/null; then
  fail 'Tijdelijke testmap maken'
  exit 1
fi
project_failed=0
summary Project || project_failed=1

debian_failed=0
bash "$bundle/eindtest.sh" --client "$offline" || debian_failed=1

printf '\n=== Kopiëren en testen op AlmaLinux ===\n'
server_failed=0
remote_dir="/tmp/$(basename -- "$bundle")"
# Geen aanpassing aan ~/askdb.sh of de bestaande serverbestanden.
if scp -r "$bundle" "vagrant@192.168.76.33:/tmp/"; then
  if ! ssh -t vagrant@192.168.76.33 "bash '$remote_dir/eindtest.sh' --server '$offline'; rc=\$?; rm -rf -- '$remote_dir'; exit \$rc"; then
    server_failed=1
    printf '[LET OP] Bij een verbroken SSH-verbinding kan de tijdelijke map %s zijn achtergebleven.\n' "$remote_dir"
  fi
else
  server_failed=1
  printf '[FOUT] SCP mislukt. Controleer SSH, eventueel de hostsleutel (EXAMEN-START.md).\n'
fi
printf '\n=== EINDRESULTAAT ===\n'
for onderdeel in Project Debian AlmaLinux; do
  case "$onderdeel" in Project) rc=$project_failed;; Debian) rc=$debian_failed;; AlmaLinux) rc=$server_failed;; esac
  if [[ "$rc" -eq 0 ]]; then printf '[OK] %s\n' "$onderdeel"; else printf '[FOUT] %s\n' "$onderdeel"; fi
done
printf '%s\n' 'Fresh install / herprovisioning: apart op Windows testen met vagrant up en vagrant provision; deze test vernietigt of herstart geen VM.'
printf '%s\n' 'Package-installatie vanaf afwezigheid wordt niet geforceerd; de test controleert dat de vereiste packages beschikbaar zijn.'
if [[ "$offline" == yes ]]; then printf '%s\n' 'Downloadtests overgeslagen.'; fi
printf '%s\n' 'Testrecords worden verwijderd; de AUTO_INCREMENT-teller kan wel gestegen zijn.'
(( project_failed == 0 && debian_failed == 0 && server_failed == 0 ))
