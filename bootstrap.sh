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
#
# Before changing anything it checks for what would make the first switch
# fail or destroy something - dotfiles it would collide with, apps installed
# by hand that a cask would collide with, Homebrew packages the switch would
# uninstall, an App Store it cannot install from - and asks what to do about
# each. Without a terminal to ask in, it stops and says what is wrong.
set -euo pipefail

REPO_URL=https://github.com/skippednote/dotfiles.git
DOTFILES_DIR="${DOTFILES_DIR:-$HOME/Code/personal/dotfiles}"
# Empty under `bash -c "$(curl ...)"`, where there is no script file.
SRC="${BASH_SOURCE[0]:-}"
DIR=""
[ -n "$SRC" ] && [ -f "$SRC" ] && DIR="$(cd "$(dirname "$SRC")" && pwd -P)"

# ask "question" Y|N - 0 for yes, 1 for no. With no terminal there is nobody
# to answer, so it returns 2 and the caller stops with instructions instead
# of guessing.
ask() {
  [ -t 0 ] || return 2
  local hint="y/N" a
  [ "$2" = "Y" ] && hint="Y/n"
  read -r -p "    $1 [$hint] " a
  a="${a:-$2}"
  case "$a" in [Yy]*) return 0 ;; *) return 1 ;; esac
}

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

echo "==> 1/6 Xcode Command Line Tools"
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
#
# DIR is empty under `bash -c "$(curl ...)"`, and so is the resolved
# DOTFILES_DIR before the clone exists - two empty strings compare equal,
# which once sent a fresh Mac straight past the clone with no repo at all.
# So an empty DIR always means "clone and re-run".
if [ -z "$DIR" ] || [ "$DIR" != "$(cd "$DOTFILES_DIR" 2>/dev/null && pwd -P)" ]; then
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
  [ -f "$f" ] || continue
  h=$(basename "$f" .nix)
  HOSTS+=("$h")
done
if [ "${#HOSTS[@]}" -eq 0 ]; then
  echo "    no profiles found in $DIR/nix/hosts - is $DIR a complete clone?"
  exit 1
fi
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

echo "==> 2/6 Checking this Mac"
# sudo is needed for Nix, Homebrew and the switch.
if ! id -Gn | tr ' ' '\n' | grep -qx admin; then
  echo "    '$(id -un)' is not an administrator. Make it one in System Settings >"
  echo "    Users & Groups, then re-run."
  exit 1
fi
echo "    administrator account"

# Home-manager refuses to replace a file it did not create, and stops the
# switch halfway when it finds one. The files this profile links are listed
# in nix/users/<user>/home.nix; one that exists and is not already a link
# into /nix/store is in the way.
COLLIDING=()
while IFS= read -r t; do
  f="$HOME/$t"
  if [ -L "$f" ]; then
    case "$(readlink "$f")" in /nix/store/*) continue ;; esac
  fi
  if [ -e "$f" ] || [ -L "$f" ]; then COLLIDING+=("$t"); fi
done < <(sed -n 's/^ *"\([^"]*\)"\.source.*/\1/p' "$DIR/nix/users/$WANT_USER/home.nix")
if [ "${#COLLIDING[@]}" -eq 0 ]; then
  echo "    no existing dotfiles in the way"
else
  echo "    These files already exist and would be replaced by links:"
  for t in "${COLLIDING[@]}"; do echo "      ~/$t"; done
  rc=0
  ask "Rename them to <name>.before-dotfiles and continue?" Y || rc=$?
  if [ "$rc" -eq 0 ]; then
    for t in "${COLLIDING[@]}"; do
      dest="$HOME/$t.before-dotfiles"
      [ -e "$dest" ] && dest="$dest.$(date +%s)"
      mv "$HOME/$t" "$dest"
      echo "      ~/$t -> ${dest/#$HOME/~}"
    done
  else
    echo "    Nothing changed. Move or delete them yourself, then re-run."
    exit 1
  fi
fi

echo "==> 3/6 Determinate Nix"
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

echo "==> 4/6 Homebrew"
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

echo "==> 5/6 Checking apps against the profile"
# The profile's Homebrew and App Store lists, one "kind name" per line.
DECLARED=$(nix eval --raw "$DIR#darwinConfigurations.$HOST.config.homebrew" --apply 'h:
  builtins.concatStringsSep "\n" (
    (map (x: "tap " + x.name) h.taps)
    ++ (map (x: "brew " + x.name) h.brews)
    ++ (map (x: "cask " + x.name) h.casks)
    ++ (map (x: "mas " + x) (builtins.attrNames h.masApps)))')
declared() { printf '%s\n' "$DECLARED" | grep -qx "$1 $2"; }
# Casks are declared as either "name" or "tap/name"; brew lists the bare name.
declared_cask() { printf '%s\n' "$DECLARED" | grep -qE "^cask (.*/)?$1\$"; }

if [ -x "$BREW_BIN" ]; then
  # cleanup = "zap": the switch uninstalls anything Homebrew has that the
  # profile does not list, along with its settings and app data.
  UNDECLARED=()
  while IFS= read -r f; do
    [ -n "$f" ] && ! declared brew "$f" && UNDECLARED+=("formula $f")
  done < <("$BREW_BIN" leaves 2>/dev/null)
  while IFS= read -r c; do
    [ -n "$c" ] && ! declared_cask "$c" && UNDECLARED+=("app     $c")
  done < <("$BREW_BIN" list --cask 2>/dev/null)
  while IFS= read -r t; do
    case "$t" in "" | homebrew/*) continue ;; esac
    declared tap "$t" || UNDECLARED+=("tap     $t")
  done < <("$BREW_BIN" tap 2>/dev/null)
  if [ "${#UNDECLARED[@]}" -eq 0 ]; then
    echo "    nothing installed with Homebrew outside the profile"
  else
    echo "    Installed with Homebrew but not in nix/hosts/$HOST.nix - the switch"
    echo "    would UNINSTALL these, settings and data included:"
    for u in "${UNDECLARED[@]}"; do echo "      $u"; done
    rc=0
    ask "Uninstall them?" N || rc=$?
    if [ "$rc" -ne 0 ]; then
      echo "    Nothing changed. Add the ones to keep to nix/hosts/$HOST.nix"
      echo "    (homebrew.brews / casks / taps), then re-run."
      exit 1
    fi
  fi

  # A cask will not install over an app that is already in /Applications but
  # came from somewhere else - the switch fails on it. --adopt hands the
  # existing app to Homebrew in place, keeping it and its data.
  MISSING=()
  while IFS= read -r line; do
    case "$line" in cask\ *) ;; *) continue ;; esac
    c="${line#cask }"
    "$BREW_BIN" list --cask "${c##*/}" &>/dev/null || MISSING+=("$c")
  done <<<"$DECLARED"
  CONFLICTS=()
  if [ "${#MISSING[@]}" -gt 0 ]; then
    while IFS=$'\t' read -r c app; do
      [ -e "/Applications/$app" ] && CONFLICTS+=("$c"$'\t'"$app")
    done < <("$BREW_BIN" info --cask --json=v2 "${MISSING[@]}" 2>/dev/null |
      /usr/bin/python3 -I -c 'import json, sys
for c in json.load(sys.stdin)["casks"]:
    for art in c["artifacts"]:
        for a in art.get("app", []):
            if isinstance(a, str): print(c["full_token"] + "\t" + a)' 2>/dev/null || true)
  fi
  if [ "${#CONFLICTS[@]}" -eq 0 ]; then
    echo "    no hand-installed apps in the way"
  else
    echo "    Already in /Applications, but not installed by Homebrew:"
    for x in "${CONFLICTS[@]}"; do echo "      ${x#*$'\t'}"; done
    rc=0
    ask "Hand them over to Homebrew? Keeps each app and its data." Y || rc=$?
    if [ "$rc" -ne 0 ]; then
      echo "    Nothing changed. Delete these apps (your data in ~/Library stays),"
      echo "    then re-run."
      exit 1
    fi
    for x in "${CONFLICTS[@]}"; do
      c="${x%%$'\t'*}"
      app="${x#*$'\t'}"
      if "$BREW_BIN" install --cask --adopt "$c" >/dev/null 2>&1; then
        echo "      $app: adopted"
        continue
      fi
      # Usually a version mismatch: Homebrew only adopts the exact version it
      # would install.
      echo "      $app: Homebrew could not adopt this version."
      rc=0
      ask "Move $app to the Trash so Homebrew installs a fresh copy? Its data stays." Y || rc=$?
      if [ "$rc" -ne 0 ]; then
        echo "    Stopped. Quit and delete $app yourself, then re-run."
        exit 1
      fi
      osascript -e 'tell application "Finder" to delete POSIX file "/Applications/'"$app"'"' >/dev/null
      echo "      $app: moved to the Trash"
    done
  fi
fi

# App Store apps need an Apple ID signed in to the App Store, and there is no
# longer a way to check that from a script (mas lost `account` on macOS 12).
# Only matters for apps not installed yet.
MAS_NEEDED=()
while IFS= read -r line; do
  case "$line" in mas\ *) ;; *) continue ;; esac
  name="${line#mas }"
  [ -e "/Applications/$name.app" ] || MAS_NEEDED+=("$name")
done <<<"$DECLARED"
if [ "${#MAS_NEEDED[@]}" -gt 0 ]; then
  echo "    From the App Store: ${MAS_NEEDED[*]}"
  echo "    These install only if you are signed in to the App Store."
  if [ -t 0 ]; then
    open -a "App Store" || true
    echo "    The App Store is open: sign in (Store > Sign In) if you are not, then"
    read -r -p "    press Enter to continue. " _
  else
    echo "    WARNING: cannot check the sign-in without a terminal. If you are not"
    echo "    signed in, the switch fails at the App Store step - sign in and re-run."
  fi
fi

echo "==> 6/6 First darwin-rebuild switch"
echo "    It asks for your password. If macOS asks to let Terminal manage apps,"
echo "    allow it."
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

echo
echo "==> Finishing up"
# Sign-ins need her own credentials, and 1Password's SSH agent has no setting
# a script can flip, so these cannot be done for her. In a terminal they are
# walked through one at a time: open the app, say what to click, wait.
# Without one, they are printed as a list instead.
n=1
finish() { # app-to-open (or ""), instructions
  if [ -t 0 ]; then
    echo "  $n. $2"
    [ -n "$1" ] && { open -a "$1" 2>/dev/null || echo "     (could not open $1 - open it yourself)"; }
    read -r -p "     Press Enter when done. " _
  else
    echo "  $n. $2"
  fi
  n=$((n + 1))
}
if declared_cask 1password; then
  finish 1Password "1Password is opening: sign in, then Settings > Developer > turn on 'Use the SSH agent'."
fi
if declared_cask tailscale-app; then
  finish Tailscale "Tailscale is opening: sign in from its menu bar icon, so this Mac joins the tailnet."
fi
if [ "$WANT_USER" = skippednote ]; then
  finish "" "Restore from 1Password: ~/.ssh keys, ~/.aws, ~/.kube, ~/.config/gcloud, ~/.gnupg, ~/.codex/auth.json"
fi

echo
echo "From now on: cd ~/Code/personal/dotfiles && git pull && make switch"

# Dock, keyboard and some other settings only apply to a new login session.
rc=0
ask "Log out now so every setting takes effect? Save open work first." Y || rc=$?
if [ "$rc" -eq 0 ]; then
  osascript -e 'tell application "System Events" to log out' >/dev/null 2>&1 || \
    echo "    Could not log out automatically - use the Apple menu > Log Out."
else
  echo "    Log out and back in when convenient; some settings wait for it."
fi
