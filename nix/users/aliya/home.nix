# Aliya's dotfiles, on aliyabook. Most are the same files as mine - one copy
# in home/, linked into both accounts - so an edit to a shared file reaches
# both machines on the next shell. Only the git identity and signing files
# are hers alone.
{ link, hostname, ... }:

{
  home.file = {
    # Shared shell and git
    ".zshrc".source = link ".zshrc";
    ".gitconfig".source = link ".gitconfig";
    ".gitignore".source = link "gitignore";

    # Hers: name, email, GitHub user.
    ".config/git/user.conf".source = link ".config/git/user-aliya.conf";
    # Hers: 1Password commit signing, off until her key is filled in.
    ".config/git/host.conf".source = link ".config/git/host-${hostname}.conf";
    ".config/git/allowed_signers".source = link ".config/git/allowed_signers";

    # Shared tool configs. Not mise/conf.d: those are my global tools.
    ".config/starship.toml".source = link ".config/starship.toml";
    ".config/atuin/config.toml".source = link ".config/atuin/config.toml";
    ".config/mise/config.toml".source = link ".config/mise/config.toml";
    ".config/clove/config.toml".source = link ".config/clove/config.toml";

    # Shared agent instructions and the rtk hook. ~/.claude/settings.json is
    # not managed: the hook and status line still need registering there.
    ".config/ai/working-preferences.md".source = link ".config/ai/working-preferences.md";
    ".claude/CLAUDE.md".source = link ".claude/CLAUDE.md";
    ".claude/AGENTS.md".source = link ".claude/AGENTS.md";
    ".claude/RTK.md".source = link ".claude/RTK.md";
    ".claude/statusline.sh".source = link ".claude/statusline.sh";
    ".local/bin/rtk-claude-hook".source = link ".local/bin/rtk-claude-hook";

    # Rex keybindings. Rex's other settings are preferences, set in
    # nix/modules/desktop.nix.
    "Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json".source =
      link "Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json";
  };
}
