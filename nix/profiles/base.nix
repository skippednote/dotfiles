# Tools every machine gets, whoever it belongs to.
#
# Split out of common.nix when aliyabook arrived: common.nix was "every
# machine" while there were only my two, and half of it (go, rust, aws,
# sops...) was never going to be hers. This is the part all three share -
# what the shared .zshrc and .gitconfig call on startup, plus gh, node and
# Claude Code.
{
  lib,
  pkgs,
  agentPkgs,
  user,
  ...
}:

{
  home-manager.users.${user}.home.packages =
    with pkgs;
    [
      # Shell, prompt and navigation. The shared .zshrc initialises starship,
      # zoxide, atuin and mise unconditionally and aliases ls/cat to lsd/bat,
      # so these are what that file needs, not a preference.
      starship
      zoxide
      zsh-autosuggestions
      fzf
      lsd
      bat
      fd
      # The shared .gitconfig pages through delta.
      delta

      # Upstream's prebuilt 18.21.0, because nixpkgs cannot build it yet
      # (18.21 needs rustc 1.98 and no revision has it) and its history
      # database will not downgrade. See nix/packages/atuin.nix.
      (callPackage ../packages/atuin.nix { })

      # Files, text and inspection
      ripgrep
      bottom

      nodejs

      # git. The shared .gitconfig uses `gh auth git-credential` for GitHub.
      gh

      # Kept installed purely to serve per-project mise.toml files.
      mise
    ]
    ++ [
      # From the separate nixpkgs-agents input so it can be updated on its
      # own cadence. skippedbook was running 2.1.150 against skippednote's
      # 2.1.258 under `latest`; one pinned revision ends that drift.
      # The Darwin system store can omit public roots. Restore Claude's
      # default trust sources instead of nixpkgs' system-only default.
      #
      # The assert is there because replaceStrings matches nothing silently:
      # if upstream rewords the wrapper line, this would go back to the
      # system-only store without a word.
      (agentPkgs.claude-code.overrideAttrs (
        oldAttrs:
        let
          upstream = "--set-default CLAUDE_CODE_CERT_STORE system";
        in
        assert
          lib.hasInfix upstream oldAttrs.installPhase
          || throw "claude-code: wrapper no longer contains '${upstream}'; update the override in nix/profiles/base.nix";
        {
          installPhase =
            builtins.replaceStrings [ upstream ] [ "--set-default CLAUDE_CODE_CERT_STORE bundled,system" ]
              oldAttrs.installPhase;
        }
      )) # provides `claude`
    ];
}
