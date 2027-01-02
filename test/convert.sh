#!/bin/bash
# The converter against a made-up User Scripts folder. Needs root, jq, cron, flock and node:
# run it through ../test.sh, in a container.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
prog=$here/bin/mos-userscripts
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
checks=0
ok() { checks=$((checks + 1)); }
die() { echo "FAIL: $*"; exit 1; }
check() { jq -e "$2" "$1" >/dev/null || { cat "$1"; die "$3"; }; ok; }

# Loads cron.json into the real crontab the way mos-cron_update of MOS 0.6.4 does.
cat >"$w/cron_update" <<'CRON'
#!/bin/bash
tab="SHELL=/bin/bash"'\n'
jobs=$(jq -r . "$CRON_JSON")
IFS=$'\n'
for id in $(jq -r '.[] | select(.enabled == true) | .id' <<<"$jobs"); do
	name=$(jq -r ".[] | select(.id == \"$id\") | .name" <<<"$jobs")
	at=$(jq -r ".[] | select(.id == \"$id\") | .schedule" <<<"$jobs")
	cmd=$(jq -r ".[] | select(.id == \"$id\") | .command" <<<"$jobs")
	tab="$tab# $name:"'\n'"$at $cmd"'\n'
done
echo -e "$tab" | awk 'NF' | crontab -
CRON
chmod 755 "$w/cron_update"

src="$w/user scripts"
export SETTINGS=$w/settings.json CRON_JSON=$w/cron.json SCRIPTS=$w/cron CRON_UPDATE=$w/cron_update LOCKS=$w
jq -n --arg s "$src" '{source: $s}' >"$SETTINGS"
reset() {
	rm -rf "$src" "$SCRIPTS" "$CRON_JSON" "$w/ran"
	mkdir -p "$src/scripts"
	echo '{}' >"$src/schedule.json"
}
add() { # folder frequency custom content
	mkdir -p "$src/scripts/$1"
	printf '%b' "$4" >"$src/scripts/$1/script"
	jq --arg k "/boot/config/plugins/user.scripts/scripts/$1/script" --arg f "$2" --arg c "$3" \
		'.[$k] = {frequency: $f, custom: $c}' "$src/schedule.json" >"$w/s" && mv "$w/s" "$src/schedule.json"
}
run() { bash "$prog" "$@"; }
job() { echo "(.[] | select(.name == \"$1\"))"; }
s() { echo "(.scripts[] | select(.name == \"$1\"))"; }

echo "== schedules, names, what needs Unraid"
reset
add "Backup Photos" daily "" '#!/bin/bash\r\necho ran >>'"$w"'/ran\r\n'
add noshebang custom "5 */2 * * *" 'echo plain\n'
add parity weekly "" '#!/bin/bash\n/usr/local/sbin/mdcmd status\n'
add share daily "" 'rsync -a --delete /mnt/user/photos/ /tmp/x/\n'
add off disabled "" 'echo off\n'
add atstop stop "" 'echo stop\n'
add bad custom "; reboot" 'echo bad\n'
add range custom "99 * * * *" 'echo bad\n'
add newline custom '* * * * *\n* * * * * reboot' 'echo bad\n'
add names custom "0 4 * jan mon" 'echo names\n'
add js boot "" '#!/usr/bin/env node\nrequire("fs").appendFileSync("'"$w"'/ran", "node\\n")\n'
add nointerp daily "" '#!/usr/bin/env nosuchthing\nx\n'
add taken hourly "" 'echo taken\n'
add args daily "" '#argumentDescription=a path\necho "$1"\n'
echo '[{"id":"1","name":"taken","schedule":"@daily","command":"true","enabled":true}]' >"$CRON_JSON"
cp "$CRON_JSON" "$w/before"
run plan >"$w/plan.json"
{ cmp -s "$w/before" "$CRON_JSON" && [ ! -e "$SCRIPTS" ]; } || die "plan wrote something"
ok
run apply >"$w/apply.json"
check "$CRON_JSON" "length == 14" "13 jobs are added to the one there was"
check "$CRON_JSON" "$(job 'Backup Photos') | .enabled and .schedule == \"40 4 * * *\"" daily
check "$CRON_JSON" "$(job noshebang) | .enabled and .schedule == \"5 */2 * * *\"" custom
check "$CRON_JSON" "$(job names) | .enabled" "month and day names"
for j in parity share off atstop bad range newline nointerp args; do
	check "$CRON_JSON" "$(job $j) | .enabled == false" "$j arrives off"
done
for j in bad range newline; do check "$CRON_JSON" "$(job $j) | .schedule == \"@daily\"" "$j: schedule not used"; done
check "$w/apply.json" "$(s share) | .needs == [\"/mnt/user\"]" "Unraid share path found"
check "$w/apply.json" "$(s nointerp) | .note | contains(\"needs nosuchthing\")" "missing interpreter named"
check "$CRON_JSON" "$(job js) | .enabled and .schedule == \"@reboot\"" boot
check "$CRON_JSON" "$(job taken) | .command == \"true\"" "an existing job is untouched"
crontab -l >"$w/crontab"
grep -q '^40 4 \* \* \* bash .*/backup_photos.sh' "$w/crontab" || die "cron did not get the job"
ok
# The cron page runs "bash file"; nothing may depend on the execute bit (FAT boot drive).
chmod 600 "$SCRIPTS"/*
bash "$SCRIPTS/backup_photos.sh"
bash "$SCRIPTS/js.sh"
[ "$(tr '\n' ' ' <"$w/ran")" = "ran node " ] || die "converted scripts do not run: $(cat "$w/ran")"
ok
[ "$(head -n1 "$SCRIPTS/noshebang.sh")" = '#!/bin/bash' ] || die "no shebang added"
ok
cp "$CRON_JSON" "$w/before"
run apply >"$w/again.json"
cmp -s "$w/before" "$CRON_JSON" || die "a second run changed cron.json"
check "$w/again.json" 'all(.scripts[]; .action == "skip")' "a second run skips everything"

echo "== options on the first line are kept, or the job arrives off"
reset
# A failing command must stop these before the second line.
stops() { add "$1" daily "" "$2"'\ncd /nowhere\necho '"$1"' >>'"$w"'/ran\n'; }
stops e '#!/bin/bash -e'
stops eu '#!/bin/bash -eu'
stops split '#!/usr/bin/env -S bash -e'
stops envword '#!/usr/bin/env bash -e'
stops sh '#!/bin/sh -e'
stops words '#!/bin/bash -e -u'
stops long '#!/bin/bash -euo pipefail'
add pipe daily "" '#!/bin/bash -o pipefail\nfalse | true || exit 0\necho pipe >>'"$w"'/ran\n'
add trace daily "" '#!/bin/bash -x\ntrue\n'
add login daily "" '#!/bin/bash -l\ntrue\n'
add odd daily "" '#!/bin/bash --posix -e\ntrue\n'
add badname daily "" '#!/bin/bash -o nosuch\ntrue\n'
run apply >"$w/opts.json"
for j in e eu split envword sh words long pipe; do
	check "$CRON_JSON" "$(job $j) | .enabled" "$j arrives on"
	bash "$SCRIPTS/$j.sh" >/dev/null 2>&1 || true
done
[ ! -e "$w/ran" ] || die "an option of the first line is lost: $(tr '\n' ' ' <"$w/ran")"
ok
bash "$SCRIPTS/trace.sh" 2>&1 | grep -q '^+ true' || die "-x is lost"
ok
for j in login odd badname; do
	check "$CRON_JSON" "$(job $j) | .enabled == false" "$j arrives off"
	check "$w/opts.json" "$(s $j) | .note | contains(\"cannot be kept\")" "$j: told why"
done
check "$w/opts.json" "$(s login) | .note | contains(\"-l,\")" "the option is named"

echo "== every accepted schedule is one the real cron takes"
reset
i=0
for at in '* * * * *' '*/5 * * * *' '0-59/2 0-23 1-31 1-12 0-7' '1,2,3 4 * * *' '0 4 * DEC Sun' '@weekly' '  5   4 * * 1-5  ' '09 08 * * *'; do
	i=$((i + 1))
	add "s$i" custom "$at" 'true\n'
done
run apply >"$w/sched.json"
check "$CRON_JSON" "length == $i and all(.[]; .enabled)" "good schedules accepted and loaded by crontab"
reset
i=0
for at in '* * * *' '60 * * * *' '* 24 * * *' '* * 0 * *' '* * * 13 *' '* * * * 8' '5-1 * * * *' '*/0 * * * *' '5/2 * * * *' '1,,2 * * * *' '* * * * mon-' 'a b c d e' '@often' '* * * * * reboot'; do
	i=$((i + 1))
	add "s$i" custom "$at" 'true\n'
done
run apply >"$w/sched.json"
check "$CRON_JSON" "length == $i and all(.[]; .enabled == false and .schedule == \"@daily\")" "bad schedules refused"

echo "== hostile names"
reset
for f in 'with space' "it's \"quoted\"" '-rf' '..hidden' 'semi;colon $(id) `id`'; do add "$f" daily "" 'true\n'; done
add evil daily "" 'true\n'
printf 'x\\n* * * * * touch %s/pwned #\n' "$w" >"$src/scripts/evil/name"
add dots daily "" 'true\n'
echo '..' >"$src/scripts/dots/name"
add slash daily "" 'true\n'
echo '../../etc/passwd' >"$src/scripts/slash/name"
add long daily "" 'true\n'
printf 'n%.0s' $(seq 3000) >"$src/scripts/long/name"
add twin daily "" 'echo one\n'
add Twin daily "" 'echo two\n'
run apply >"$w/names.json"
check "$CRON_JSON" "length == 11" "all added"
check "$CRON_JSON" 'all(.[]; (.name | test("[\\\\\\n\"/]") | not) and (.name | length <= 100) and .name != "..")' "names cleaned"
check "$CRON_JSON" 'all(.[]; .scriptPath | ltrimstr($ENV.SCRIPTS + "/") | test("^[a-z0-9_][a-z0-9_-]*\\.sh$"))' "file names safe, inside the folder"
check "$CRON_JSON" '[.[] | .id] | length == (unique | length)' "ids unique"
crontab -l >"$w/crontab"
! grep -q '^\* \* \* \* \* touch' "$w/crontab" || die "a name added a crontab line"
ok
[ "$(ls -A "$SCRIPTS" | wc -l)" = 11 ] || die "script files: $(ls -A "$SCRIPTS")"
ok

echo "== never twice at once"
reset
add slow daily "" 'echo start >>'"$w"'/ran\nsleep 2\n'
add slowjs daily "" '#!/usr/bin/env node\nrequire("fs").appendFileSync("'"$w"'/ran", "js\\n"); setTimeout(() => {}, 2000)\n'
add leaves daily "" 'echo bg >>'"$w"'/ran\nsleep 5 >/dev/null 2>&1 &\n'
run apply >/dev/null
for f in slow slowjs; do
	bash "$SCRIPTS/$f.sh" &
	sleep 0.7
	if bash "$SCRIPTS/$f.sh"; then die "$f ran twice at once"; fi
	wait
done
[ "$(grep -c -e start -e js "$w/ran")" = 2 ] || die "runs: $(cat "$w/ran")"
ok
bash "$SCRIPTS/leaves.sh"
bash "$SCRIPTS/leaves.sh" || die "a background child keeps the lock"
ok

echo "== two imports at once"
reset
for i in $(seq 8); do add "p$i" daily "" 'true\n'; done
run apply >"$w/a.json" &
a=$!
run apply >"$w/b.json" &
b=$!
wait $a
wait $b
check "$CRON_JSON" 'length == 8' "no job twice"

echo "== files that are refused"
reset
mkdir -p "$src/scripts/link" "$src/scripts/big" "$src/scripts/binary" "$src/scripts/fifo"
ln -s /etc/shadow "$src/scripts/link/script"
head -c 1100000 /dev/zero | tr '\0' a >"$src/scripts/big/script"
printf '\177ELF\0\0' >"$src/scripts/binary/script"
mkfifo "$src/scripts/fifo/script"
run apply >"$w/refused.json"
check "$w/refused.json" '.scripts | length == 4 and all(.action == "refuse")' refused
{ [ ! -e "$CRON_JSON" ] && [ ! -e "$SCRIPTS" ]; } || die "a refused file was written"
ok

echo "== failures change nothing"
reset
add one daily "" 'true\n'
refuses() { # what text
	if run apply >"$w/out" 2>"$w/err"; then die "$1 was accepted"; fi
	check "$w/err" ".error | contains(\"$2\")" "$1: reason on stderr"
}
for bad in 'not json' '{}' '[1]'; do
	echo "$bad" >"$CRON_JSON"
	refuses "cron list $bad" "cannot be read"
	[ "$(cat "$CRON_JSON")" = "$bad" ] || die "broken cron.json overwritten"
done
echo '[]' >"$CRON_JSON"
printf '#!/bin/sh\nif grep -q userscripts "$CRON_JSON"; then echo "bad minute"; exit 1; fi\n' >"$w/refusing"
chmod 755 "$w/refusing"
CRON_UPDATE=$w/refusing refuses "cron refusing the list" "bad minute"
[ "$(cat "$CRON_JSON")" = '[]' ] || die "old cron list not put back"
[ -z "$(ls -A "$SCRIPTS")" ] || die "script left without a job"
ok
# Stopped midway, as MOS does after 60 seconds: nothing stays behind.
printf '#!/bin/sh\nkill -TERM "$PPID"; sleep 1\n' >"$w/killer"
chmod 755 "$w/killer"
if CRON_UPDATE=$w/killer run apply >/dev/null 2>&1; then die "killed run succeeded"; fi
ok
rm -rf "$SCRIPTS"
echo '[]' >"$CRON_JSON"
# A script left by a run that died, the same as what would be written, is taken up.
run apply >/dev/null
echo '[]' >"$CRON_JSON"
run apply >"$w/leftover.json"
check "$w/leftover.json" "$(s one) | .action == \"add\"" "own leftover is used"
echo '[]' >"$CRON_JSON"
echo 'mine' >"$SCRIPTS/one.sh"
run apply >"$w/other.json"
check "$w/other.json" "$(s one) | .action == \"skip\"" "another script of the name is kept"
[ "$(cat "$SCRIPTS/one.sh")" = mine ] || die "script overwritten"
ok
echo '{broken' >"$src/schedule.json"
run plan >"$w/warn.json"
check "$w/warn.json" '(.warning | contains("schedule.json")) and all(.scripts[]; .enabled == false)' "broken schedule.json"
echo '{"source": "relative"}' >"$SETTINGS"
refuses "a relative folder" "full path"
echo '{"source": "/nowhere"}' >"$SETTINGS"
run plan >"$w/missing.json"
check "$w/missing.json" '.missing == true and .source == "/nowhere" and .scripts == []' "a missing folder is told, not an error"
if run apply >"$w/out" 2>"$w/err"; then die "apply without a folder accepted"; fi
grep -q "No scripts folder" "$w/err" || die "apply without a folder: reason missing"
ok
echo 'x' >"$SETTINGS"
refuses "broken settings" "settings file"
if run nonsense 2>"$w/err"; then die "unknown mode accepted"; fi
ok
echo "ALL $checks CHECKS PASSED"
