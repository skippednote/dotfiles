#!/usr/bin/env bash
# Bootstrap a fresh Mac. Run this once; use `make switch` for every change
# afterwards.
#
# On a fresh Mac, nothing needs cloning first:
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/skippednote/dotfiles/main/bootstrap.sh)"
#
# It installs the Xcode tools (for git), clones this repo to
# ~/Code/personal/dotfiles - the one path the dotfile links point into - and
# re-runs itself from there. In a terminal it then asks which host profile
# to apply; `./bootstrap.sh <host>` skips the question.
#
# Not `curl ... | bash`: that makes the script itself stdin, so there is no
# keyboard for the Xcode prompt or the profile menu.
set -euo pipefail

REPO_URL=https://github.com/skippednote/dotfiles.git
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/Code/personal/dotfiles}"
# Empty under `bash -c "$(curl ...)"`, where there is no script file.
SRC="${BASH_SOURCE[0]:-}"
DIR=""
[ -n "$SRC" ] && [ -f "$SRC" ] && DIR="$(cd "$(dirname "$SRC")" && pwd -P)"

# This script runs under bash and never reads .zshrc, so an already-installed
# Nix would otherwise be invisible to the checks below.
NIX_PROFILE_SH=/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
BREW_BIN=/opt/homebrew/bin/brew
if [ -e "$NIX_PROFILE_SH" ]; then
  # The profile script is not written against `set -u`.
  set +u
  # shellcheck disable=SC1090
  . "$NIX_PROFILE_SH"
  set -u
fi

echo "==> 1/4 Xcode Command Line Tools"
# nix-darwin cannot provide these, and several source builds need them.
if ! xcode-select -p &>/dev/null; then
  xcode-select --install
  echo "    Press Enter once the install has finished."
  read -r
else
  echo "    already installed"
fi

# Everything below runs from the canonical clone. home.nix links dotfiles
# out of ~/Code/personal/dotfiles whatever the flake's own location, so a
# switch from any other checkout would leave every link pointing at a
# directory that does not exist.
if [ "$DIR" != "$(cd "$DOTFILES_DIR" 2>/dev/null && pwd -P)" ]; then
  if [ -d "$DOTFILES_DIR/.git" ]; then
    echo "==> using the existing clone at $DOTFILES_DIR"
  else
    echo "==> cloning dotfiles into $DOTFILES_DIR"
    mkdir -p "$(dirname "$DOTFILES_DIR")"
    git clone "$REPO_URL" "$DOTFILES_DIR"
  fi
  exec "$DOTFILES_DIR/bootstrap.sh" "$@"
fi

# Which configuration to apply. Hosts are the files in nix/hosts/, so a new
# one shows up here as soon as it exists.
HOSTS=()
for f in "$DIR"/nix/hosts/*.nix; do
  h=$(basename "$f" .nix)
  HOSTS+=("$h")
done
DETECTED=$(scutil --get LocalHostName 2>/dev/null || true)
HOST="${1:-}"
if [ -z "$HOST" ] && [ -t 0 ]; then
  echo "==> Which profile?"
  i=1
  for h in "${HOSTS[@]}"; do
    mark=""
    [ "$h" = "$DETECTED" ] && mark="  (this Mac)"
    echo "    $i) $h$mark"
    i=$((i + 1))
  done
  read -r -p "    number or name [${DETECTED:-none}]: " pick
  if [[ "$pick" =~ ^[0-9]+$ ]] && [ "$pick" -ge 1 ] && [ "$pick" -le "${#HOSTS[@]}" ]; then
    HOST="${HOSTS[$((pick - 1))]}"
  else
    HOST="${pick:-$DETECTED}"
  fi
fi
HOST="${HOST:-$DETECTED}"

known=0
for h in "${HOSTS[@]}"; do [ "$h" = "$HOST" ] && known=1; done
if [ "$known" -ne 1 ]; then
  echo "    unknown profile '$HOST'; choose one of: ${HOSTS[*]}"
  exit 1
fi

# A host belongs to one macOS account (mkHost's `user` in flake.nix), and
# applying it from another would set up that person's home, not this one.
# Read from the flake text because Nix may not be installed yet.
WANT_USER=$(awk -v h="$HOST" '
  $1 == h && $2 == "=" && $3 == "mkHost" { f = 1 }
  f && $1 == "user" { gsub(/[";]/, "", $3); print $3; exit }' "$DIR/flake.nix")
if [ -n "$WANT_USER" ] && [ "$WANT_USER" != "$(id -un)" ]; then
  echo "    profile '$HOST' is for macOS user '$WANT_USER', but this is '$(id -un)'"
  exit 1
fi
echo "    profile: $HOST (user $WANT_USER)"

echo "==> 2/4 Determinate Nix"
if command -v nix &>/dev/null; then
  echo "    already installed"
else
  curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix \
    | sh -s -- install --no-confirm
  if [ ! -e "$NIX_PROFILE_SH" ]; then
    echo "    Nix installed but $NIX_PROFILE_SH is missing."
    echo "    Open a new terminal and re-run this script."
    exit 1
  fi
  set +u
  # shellcheck disable=SC1090
  . "$NIX_PROFILE_SH"
  set -u
fi

echo "==> 3/4 Homebrew"
# nix-darwin declares the bundle but never installs brew itself: if
# /opt/homebrew/bin/brew is absent its activation prints one red line and
# carries on, so a fresh Mac would report "Bootstrap complete" with none of
# its 21 casks, 1 formula or 2 App Store apps installed.
if [ -x "$BREW_BIN" ]; then
  echo "    already installed"
else
  NONINTERACTIVE=1 /bin/bash -c \
    "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

echo "==> 4/4 First darwin-rebuild switch"
# darwin-rebuild does not exist yet on a fresh machine, so run it straight from
# the flake this once. sudo resets PATH to a secure default that excludes
# /nix/..., so resolve nix absolutely first.
#
# --inputs-from takes nix-darwin at the revision flake.lock pins, so the
# first switch runs the same darwin-rebuild every later one will, rather
# than whatever master is that day.
NIX_BIN="$(command -v nix)"
sudo "$NIX_BIN" run --inputs-from "$DIR" nix-darwin#darwin-rebuild -- \
  switch --flake "$DIR#$HOST"

cat <<EOF

Bootstrap complete. Remaining manual steps:

  1. Open 1Password, sign in, and enable the SSH agent
     (Settings > Developer). Commit signing and SSH depend on it.
  2. mise install                # per-project tools, inside each project
  3. Restore from 1Password: ~/.ssh private keys, ~/.aws, ~/.kube,
     ~/.config/gcloud, ~/.gnupg, ~/.codex/auth.json
  4. Log out and back in for all macOS defaults to take effect.
EOF
