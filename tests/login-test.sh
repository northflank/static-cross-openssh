#!/bin/bash
# Usage: login-test.sh OPENSSH_TARBALL
# Start the built sshd and log in to it with each key type and key exchange.
# Run this as root in a disposable container: it extracts the archive into /.
# Results go to stdout as Markdown. Logs of failed logins go to stderr.

set -uo pipefail

DEFAULT_KEX=mlkem768x25519-sha256
KEY_TYPES="rsa ecdsa ed25519 mldsa44-ed25519"
OTHER_KEXES="sntrup761x25519-sha512 curve25519-sha256 ecdh-sha2-nistp256"

tarball="$1"
prefix="/$(tar -tzf "$tarball" | sed -n 's|/sbin/sshd$||p')"
tar -xzf "$tarball" -C / || exit 1

work="$(mktemp -d)"
cd "$work" || exit 1
port=2200
failures=0

report() {
  local result="$1"
  shift
  printf '| %s | %s | %s | %s |\n' "$result" "$@"
}

start_sshd() {
  port=$((port + 1))
  : > sshd.log
  # No config file, so that only the compiled-in defaults apply
  "$prefix/sbin/sshd" -D -f /dev/null -h "$work/host_$1" -p "$port" -E "$work/sshd.log" \
    -o ListenAddress=127.0.0.1 -o AuthorizedKeysFile="$work/authorized_keys" \
    -o StrictModes=no -o PidFile=none -o PasswordAuthentication=no \
    -o KbdInteractiveAuthentication=no &
  sshd_pid=$!

  for _ in $(seq 100); do
    grep -q 'Server listening' sshd.log && return 0
    kill -0 "$sshd_pid" 2>/dev/null || return 1
    sleep 0.1
  done
  return 1
}

stop_sshd() {
  kill "$sshd_pid" 2>/dev/null
  wait "$sshd_pid" 2>/dev/null
}

login() {
  local user_key="$1"
  shift
  timeout 30 "$prefix/bin/ssh" -v -F /dev/null -i "user_$user_key" -p "$port" \
    -o IdentitiesOnly=yes -o IdentityAgent=none -o BatchMode=yes \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "$@" \
    root@127.0.0.1 'echo login-ok' 2> ssh.log
}

# try_login HOST_KEY USER_KEY EXPECTED_KEX [SSH_OPTION...]
try_login() {
  local host_key="$1" user_key="$2" expected_kex="$3" output kex shown_kex result=FAIL
  shift 3
  : > ssh.log
  output=""

  if start_sshd "$host_key"; then
    output="$(login "$user_key" "$@")" || output=""
  fi
  stop_sshd

  kex="$(sed -n 's/.*kex: algorithm: //p' ssh.log | tr -d '\r')"
  if [ "$output" = login-ok ] && [ "$kex" = "$expected_kex" ]; then
    result=PASS
  else
    failures=$((failures + 1))
    echo "--- FAIL: host key $host_key, user key $user_key, expected $expected_kex" >&2
    cat ssh.log sshd.log >&2
  fi
  shown_kex="$expected_kex"
  [ "$kex" = "$expected_kex" ] || shown_kex="$expected_kex (got ${kex:-none})"
  report "$result" "$host_key" "$user_key" "$shown_kex"
}

# A server that accepts any key would also pass the login tests
try_unknown_key() {
  local result=FAIL
  : > ssh.log

  if start_sshd ed25519 && ! login unknown > /dev/null && grep -q 'Permission denied' ssh.log; then
    result=PASS
  else
    failures=$((failures + 1))
    echo "--- FAIL: a key that is not authorized was not refused" >&2
    cat ssh.log sshd.log >&2
  fi
  stop_sshd
  report "$result" ed25519 "not authorized (must be refused)" -
}

echo "### $(uname -m): $("$prefix/bin/ssh" -V 2>&1)"
echo
echo "| Result | Host key | User key | Key exchange |"
echo "| --- | --- | --- | --- |"

for type in $KEY_TYPES; do
  "$prefix/bin/ssh-keygen" -q -t "$type" -N '' -f "host_$type" >&2
  "$prefix/bin/ssh-keygen" -q -t "$type" -N '' -f "user_$type" >&2
done
"$prefix/bin/ssh-keygen" -q -t ecdsa -N '' -f user_unknown >&2
for type in $KEY_TYPES; do
  cat "user_$type.pub"
done > authorized_keys

for type in $KEY_TYPES; do
  try_login "$type" "$type" "$DEFAULT_KEX"
done
for kex in $OTHER_KEXES; do
  for type in $KEY_TYPES; do
    try_login "$type" "$type" "$kex" -o "KexAlgorithms=$kex"
  done
done
try_unknown_key

echo
echo "Failures: $failures"
[ "$failures" -eq 0 ]
