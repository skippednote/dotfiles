#!/usr/bin/env bash
# Harness for bootstrap.sh: simulates machine states with stub binaries and
# asserts what the script actually does. Run with `make test`.
#
# Every external command is stubbed, so this proves control flow - which
# branch runs under which machine state - not that the real installer or
# darwin-rebuild behave as assumed. Both bugs it has caught so far were
# introduced by edits, which is when it earns its keep.
set -uo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd -P)
BASE=$(/usr/bin/mktemp -d)/bs
rm -rf "$BASE"; mkdir -p "$BASE"
PASS=0; FAIL=0

# The printf calls below emit stub scripts, so $* and $CALLLOG must survive
# into the generated file rather than expanding here.
# shellcheck disable=SC2016
make_stubs() {
  local d="$1"; mkdir -p "$d"
  for c in curl sudo launchctl defaults brew; do
    printf '#!/bin/bash\necho "CALL: %s $*" >> "$CALLLOG"\nexit 0\n' "$c" > "$d/$c"
    chmod +x "$d/$c"
  done
  # bootstrap.sh derives the host from scutil, so the stub decides which host
  # each scenario is pretending to be.
  printf '#!/bin/bash\necho "%s"\n' "${FAKE_HOST:-skippednote}" > "$d/scutil"
  chmod +x "$d/scutil"
  # The profile's user is checked against `id -un` (on CI that is "runner"),
  # and `id -Gn` must include admin.
  printf '#!/bin/bash\nif [ "$1" = "-Gn" ]; then echo "staff %s"; else echo "%s"; fi\n' \
    "${FAKE_GROUPS:-admin}" "${FAKE_USER:-skippednote}" > "$d/id"
  chmod +x "$d/id"
  # `git clone URL DEST` leaves a bootstrap.sh at DEST that only records how
  # it was re-executed, which is all the relocation scenario needs to see.
  cat > "$d/git" <<'EOF2'
#!/bin/bash
echo "CALL: git $*" >> "$CALLLOG"
if [ "$1" = "clone" ]; then
  mkdir -p "$3/.git"
  printf '#!/bin/bash\necho "CALL: reexec $*" >> "$CALLLOG"\n' > "$3/bootstrap.sh"
  chmod +x "$3/bootstrap.sh"
fi
exit 0
EOF2
  chmod +x "$d/git"
  if [ "${XCODE_PRESENT:-1}" = "0" ]; then
    printf '#!/bin/bash\necho "CALL: xcode-select $*" >> "$CALLLOG"\n[ "$1" = "-p" ] && exit 1\nexit 0\n' > "$d/xcode-select"
  else
    printf '#!/bin/bash\necho "CALL: xcode-select $*" >> "$CALLLOG"\nexit 0\n' > "$d/xcode-select"
  fi
  chmod +x "$d/xcode-select"
  if [ "${NIX_PRESENT:-1}" = "1" ]; then
    printf '#!/bin/bash\necho "CALL: nix $*" >> "$CALLLOG"\nexit 0\n' > "$d/nix"
    chmod +x "$d/nix"
  fi
  # a realistic installer: creates the profile script and the nix binary
  if [ "${INSTALLER_CREATES_PROFILE:-0}" = "1" ]; then
    cat > "$d/sh" <<EOF
#!/bin/bash
echo "CALL: sh \$*" >> "\$CALLLOG"
printf '#!/bin/bash\\n' > "$CASEDIR/nixprofile.sh"
printf '#!/bin/bash\\necho "CALL: nix \$*" >> "\$CALLLOG"\\nexit 0\\n' > "$CASEDIR/bin/nix"
chmod +x "$CASEDIR/bin/nix"
exit 0
EOF
    chmod +x "$d/sh"
  fi
}

assert() { # name, expect-present|expect-absent, pattern, file
  if [ "$2" = "present" ]; then
    if /usr/bin/grep -q "$3" "$4" 2>/dev/null; then echo "    PASS $1"; PASS=$((PASS+1));
    else echo "    FAIL $1 (expected '$3')"; FAIL=$((FAIL+1)); fi
  else
    if /usr/bin/grep -q "$3" "$4" 2>/dev/null; then echo "    FAIL $1 (unexpected '$3')"; FAIL=$((FAIL+1));
    else echo "    PASS $1"; PASS=$((PASS+1)); fi
  fi
}

run_case() {
  local name="$1"; local dir="$BASE/$name"
  mkdir -p "$dir/bin" "$dir/home"
  export CALLLOG="$dir/calls.log"; : > "$CALLLOG"
  CASEDIR="$dir" make_stubs "$dir/bin"
  sed -e "s|^NIX_PROFILE_SH=.*|NIX_PROFILE_SH=$dir/nixprofile.sh|" \
      -e "s|^BREW_BIN=.*|BREW_BIN=$dir/brew|" \
    "$REPO/bootstrap.sh" > "$dir/bootstrap.sh"
  [ "${BREW_PRESENT:-0}" = "1" ] && { printf '#!/bin/bash\nexit 0\n' > "$dir/brew"; chmod +x "$dir/brew"; }
  # If that substitution ever stops matching - the assignment gets indented or
  # renamed - the harness silently starts testing against the real
  # /nix/var/nix/profiles path, which exists here and on the CI runner, and
  # every scenario becomes meaningless while still passing.
  if ! grep -q "NIX_PROFILE_SH=$dir/nixprofile.sh" "$dir/bootstrap.sh"; then
    echo "    FAIL harness: NIX_PROFILE_SH substitution did not match"
    FAIL=$((FAIL + 1))
  fi
  if ! grep -q "BREW_BIN=$dir/brew" "$dir/bootstrap.sh"; then
    echo "    FAIL harness: BREW_BIN substitution did not match"
    FAIL=$((FAIL + 1))
  fi
  chmod +x "$dir/bootstrap.sh"
  # The profile menu reads host names from nix/hosts and users from flake.nix;
  # the dotfile check reads nix/users.
  mkdir -p "$dir/nix"
  cp -R "$REPO/nix/hosts" "$REPO/nix/users" "$dir/nix/"
  cp "$REPO/flake.nix" "$dir/"
  [ "${NIX_PROFILE:-0}" = "1" ] && printf '#!/bin/bash\n' > "$dir/nixprofile.sh"
  [ -n "${EXISTING_DOTFILE:-}" ] && echo "mine" > "$dir/home/$EXISTING_DOTFILE"
  # DOTFILES_DIR is where bootstrap.sh insists on running from; pointing it
  # at the case directory makes the copy count as the canonical clone.
  ( export PATH="$dir/bin:/usr/bin:/bin"; export HOME="$dir/home"; cd "$dir" || exit 1
    export DOTFILES_DIR="${DOTFILES_AT:-$dir}"
    if [ "${CURL_MODE:-0}" = "1" ]; then
      # shellcheck disable=SC2086
      echo "" | bash -c "$(cat ./bootstrap.sh)" ${ARGS:-} > "$dir/out.log" 2>&1
    else
      # shellcheck disable=SC2086
      echo "" | ./bootstrap.sh ${ARGS:-} > "$dir/out.log" 2>&1
    fi
    echo "$?" > "$dir/exit" )
  echo "  exit=$(/bin/cat "$dir/exit")"
}

echo "SCENARIO 1: fresh machine, installer behaves"
XCODE_PRESENT=0 NIX_PRESENT=0 NIX_PROFILE=0 \
  INSTALLER_CREATES_PROFILE=1 run_case fresh
D=$BASE/fresh
assert "xcode install attempted"  present "xcode-select --install" "$D/calls.log"
assert "nix installer run"        present "install.determinate.systems" "$D/calls.log"
assert "darwin-rebuild switch"    present "darwin-rebuild -- switch --flake" "$D/calls.log"
assert "switch targets #skippednote" present "#skippednote" "$D/calls.log"
assert "homebrew installed"       present "Homebrew/install" "$D/calls.log"
assert "no uv-tools step"         absent  "uv-tools" "$D/out.log"
assert "exit 0"                   present "^0$" "$D/exit"

echo "SCENARIO 2: fresh machine, installer leaves no profile script"
XCODE_PRESENT=0 NIX_PRESENT=0 NIX_PROFILE=0 \
  INSTALLER_CREATES_PROFILE=0 run_case broken
D=$BASE/broken
assert "explains the failure" present "is missing" "$D/out.log"
assert "tells you what to do" present "new terminal" "$D/out.log"
assert "does not switch"      absent  "darwin-rebuild" "$D/calls.log"
assert "exit 1"               present "^1$" "$D/exit"

echo "SCENARIO 3: already configured"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 BREW_PRESENT=1 run_case configured
D=$BASE/configured
assert "xcode skipped"       present "already installed" "$D/out.log"
assert "brew not reinstalled" absent  "Homebrew/install"  "$D/calls.log"
assert "no reinstall of nix" absent  "install.determinate.systems" "$D/calls.log"
assert "still switches"      present "darwin-rebuild -- switch" "$D/calls.log"
assert "exit 0"              present "^0$" "$D/exit"

# The host is no longer a branch inside the script - the only per-host step
# was sdkman, and the JDK is now a package in the skippednote profile. What
# is still worth asserting is that the detected host reaches the flake, since
# that is what decides which configuration a virgin machine builds.
echo "SCENARIO 4: host is skippedbook - the switch follows the detected host"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 FAKE_HOST=skippedbook run_case book
D=$BASE/book
assert "switch targets #skippedbook" present "#skippedbook" "$D/calls.log"
assert "exit 0"                      present "^0$"               "$D/exit"

echo "SCENARIO 5: Aliya's laptop, profile given as an argument"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 FAKE_HOST=MacBook-Air FAKE_USER=aliya \
  ARGS=aliyabook run_case aliya
D=$BASE/aliya
assert "switch targets #aliyabook" present "#aliyabook" "$D/calls.log"
assert "exit 0"                    present "^0$"        "$D/exit"

echo "SCENARIO 6: profile for another person's account is refused"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 FAKE_USER=skippednote \
  ARGS=aliyabook run_case wronguser
D=$BASE/wronguser
assert "explains the mismatch" present "is for macOS user 'aliya'" "$D/out.log"
assert "does not switch"       absent  "darwin-rebuild" "$D/calls.log"
assert "exit 1"                present "^1$" "$D/exit"

echo "SCENARIO 7: unknown profile is refused"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 ARGS=nosuchhost run_case unknown
D=$BASE/unknown
assert "lists the choices" present "choose one of" "$D/out.log"
assert "does not switch"   absent  "darwin-rebuild" "$D/calls.log"
assert "exit 1"            present "^1$" "$D/exit"

echo "SCENARIO 8: run from outside the canonical path - clones there and re-runs"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 ARGS=skippednote \
  DOTFILES_AT="$BASE/elsewhere-home/Code/personal/dotfiles" run_case elsewhere
D=$BASE/elsewhere
assert "clones the repo"           present "git clone https://github.com/skippednote/dotfiles.git" "$D/calls.log"
assert "re-runs from the clone"    present "reexec skippednote" "$D/calls.log"
assert "no switch from the stray copy" absent "darwin-rebuild" "$D/calls.log"

# The way a fresh Mac actually runs it: `bash -c "$(curl ...)"`, so there is
# no script file and no clone yet. This was missed by every other scenario,
# which all run a file, and it shipped broken: the profile menu showed "1) *".
echo "SCENARIO 8b: run from curl on a Mac with no clone yet"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 CURL_MODE=1 \
  DOTFILES_AT="$BASE/curl-home/Code/personal/dotfiles" run_case curl
D=$BASE/curl
assert "clones the repo"        present "git clone https://github.com/skippednote/dotfiles.git" "$D/calls.log"
assert "re-runs from the clone" present "reexec" "$D/calls.log"
assert "no empty profile menu"  absent  ") \*" "$D/out.log"
assert "no switch without a clone" absent "darwin-rebuild" "$D/calls.log"

echo "SCENARIO 9: not an administrator"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 FAKE_GROUPS=everyone run_case notadmin
D=$BASE/notadmin
assert "says why"        present "is not an administrator" "$D/out.log"
assert "does not switch" absent  "darwin-rebuild" "$D/calls.log"
assert "exit 1"          present "^1$" "$D/exit"

# No terminal in the harness, so this is the "cannot ask" path: it must stop
# and name the file, not move it and not carry on into a failing switch.
echo "SCENARIO 10: an existing ~/.zshrc would be replaced, nobody to ask"
XCODE_PRESENT=1 NIX_PRESENT=1 NIX_PROFILE=1 EXISTING_DOTFILE=.zshrc run_case dotfile
D=$BASE/dotfile
# The output prints the path as ~/.zshrc, so the tilde is literal here.
# shellcheck disable=SC2088
assert "names the file"      present "~/.zshrc" "$D/out.log"
assert "leaves it in place"  present "mine" "$D/home/.zshrc"
assert "does not install nix" absent "install.determinate.systems" "$D/calls.log"
assert "does not switch"     absent  "darwin-rebuild" "$D/calls.log"
assert "exit 1"              present "^1$" "$D/exit"

echo ""
echo "════ $PASS passed, $FAIL failed ════"
[ "$FAIL" -eq 0 ]
