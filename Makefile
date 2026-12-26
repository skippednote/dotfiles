.PHONY: bootstrap switch check update skills-update mas-update test fmt drift packages packages-lock


# Picked from the machine itself, so `make switch` needs no flag and cannot
# be pointed at the wrong host by accident.
HOST := $(shell scutil --get LocalHostName)
FLAKE := $(shell pwd)

# First run on a Mac, from an existing clone: installs Nix and Homebrew, asks
# which profile to apply, and does the first switch. On a Mac with nothing
# yet, use the curl one-liner at the top of bootstrap.sh instead - it clones
# into ~/Code/personal/dotfiles first. `make bootstrap PROFILE=aliyabook`
# skips the question.
bootstrap:
	@./bootstrap.sh $(PROFILE)

# Apply the configuration. This is the only command needed day to day.
switch:
	@sudo darwin-rebuild switch --flake "$(FLAKE)#$(HOST)"

# Evaluate and dry-build without touching the system.
check:
	@nix flake check --no-build
	@nix build "$(FLAKE)#darwinConfigurations.$(HOST).system" --dry-run

# Move everything forward. Homebrew upgrades are deliberate rather than part
# of every activation, so they happen here instead of in onActivation.
#
# There is no global `mise upgrade`: [tools] is empty on both machines, so it
# would be a no-op. Project tools upgrade inside their own directories.
#
# The skills-* inputs are left where they are. They are instructions agents
# run with my privileges, two of them from other people's repos, so they move
# only through `make skills-update`, where the change is the whole diff.
update:
	@nix flake update $$(nix flake metadata --json | jq -r '.locks.nodes.root.inputs | keys[] | select(startswith("skills-") | not)')
	@$(MAKE) --no-print-directory switch
	@brew upgrade
	@$(MAKE) --no-print-directory packages-lock
	@$(MAKE) --no-print-directory mas-update

# Move only the skills-* inputs, so a skill can be picked up (say, after a
# push to skippednote/skills) without dragging nixpkgs along.
skills-update:
	@nix flake update $$(nix flake metadata --json | jq -r '.locks.nodes.root.inputs | keys[] | select(startswith("skills-"))')
	@$(MAKE) --no-print-directory switch

# homebrew.masApps installs but does not upgrade.
# mas is declared on skippednote only, and cleanup = "zap" actively removes
# it from skippedbook - so an unguarded `mas upgrade` made `make update` fail
# there on its last line, after the switch had already run.
mas-update:
	@command -v mas >/dev/null 2>&1 && mas upgrade || echo "  mas not installed on $(HOST); skipped"


# Stubbed harness for bootstrap.sh (proves control flow, not behaviour), and
# the wait hook run as Claude Code runs it.
test:
	@bash tests/bootstrap.sh
	@python3 tests/claude_wait_hook.py

# Format the nix files.
fmt:
	@nix fmt

# Report where this machine has drifted from the repo.
drift:
	@bash scripts/drift-check.sh

# List the Nix packages actually installed in this machine's user profile.
# Reads the live profile rather than the flake, so it shows what is there
# rather than what should be.
packages:
	@nix-store -q --references /etc/profiles/per-user/$(USER) \
	  | xargs -n1 nix-store -q --references \
	  | sed 's|/nix/store/[a-z0-9]*-||' \
	  | grep -vE -- '-(man|doc|info|dev|debug)$$' \
	  | sort -u

# Regenerate packages.lock. Run this whenever the package set changes, and
# commit the result alongside the change.
packages-lock:
	@bash scripts/packages-lock.sh
