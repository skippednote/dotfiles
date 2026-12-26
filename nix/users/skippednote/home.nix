# My dotfiles, on skippednote and skippedbook. `link` comes from
# nix/modules/home.nix; see there for why everything is out-of-store.
{ link, hostname, ... }:

{
  imports = [ ../../modules/skills.nix ];

  home.file = {
    # Shell and git
    ".zshrc".source = link ".zshrc";
    ".gitconfig".source = link ".gitconfig";

    # Kept un-dotted in the repo: as home/.gitignore its contents would
    # become an active gitignore governing the whole home/ tree.
    ".gitignore".source = link "gitignore";

    # XDG config
    ".config/starship.toml".source = link ".config/starship.toml";

    # Lets git verify SSH signatures, not just create them.
    ".config/git/allowed_signers".source = link ".config/git/allowed_signers";

    # The per-person half of .gitconfig: name, email, GitHub user.
    ".config/git/user.conf".source = link ".config/git/user-skippednote.conf";

    # The machine-specific half of .gitconfig, which includes this path.
    # Signing needs 1Password and it is only installed on skippednote.
    ".config/git/host.conf".source = link ".config/git/host-${hostname}.conf";

    # Application configs that are hand-authored text. Tracked as single
    # files, never whole directories: ~/.config/zed/prompts is an LMDB
    # database.
    ".config/zed/settings.json".source = link ".config/zed/settings.json";
    ".config/atuin/config.toml".source = link ".config/atuin/config.toml";
    ".config/mise/config.toml".source = link ".config/mise/config.toml";
    # My global mise tools. mise reads conf.d/*.toml after config.toml; kept
    # out of the shared file because they are cargo tools and Aliya has no
    # Rust toolchain.
    ".config/mise/conf.d/skippednote.toml".source = link ".config/mise/conf.d/skippednote.toml";
    # Not the directory: clove keeps per-repo state in ~/.config/clove/repos.
    ".config/clove/config.toml".source = link ".config/clove/config.toml";
    # .config/gh/config.yml is deliberately not linked: gh rewrites the whole
    # file on any config change, and the only content that was not a default
    # was one alias. Recreate it with `gh alias set co 'pr checkout'`.
    ".config/ai/working-preferences.md".source = link ".config/ai/working-preferences.md";
    # Telemetry off and no git operations; bd writes nothing else here.
    ".config/bd/config.yaml".source = link ".config/bd/config.yaml";

    # The whole LazyVim tree, including the lockfile nvim rewrites.
    ".config/nvim".source = link ".config/nvim";

    # Agents. settings.local.json, config.toml, auth and state stay unmanaged.
    # .claude/settings.json is not linked: Claude Code rewrites it, and it
    # carries machine-specific state (enabled plugins, auto-mode environment).
    ".claude/CLAUDE.md".source = link ".claude/CLAUDE.md";
    ".claude/AGENTS.md".source = link ".claude/AGENTS.md";
    ".claude/RTK.md".source = link ".claude/RTK.md";
    # Vendored from github.com/daniel3303/ClaudeCodeStatusLine at 5da9695.
    # settings.json still needs statusLine pointed at it on each machine.
    ".claude/statusline.sh".source = link ".claude/statusline.sh";
    ".codex/AGENTS.md".source = link ".codex/AGENTS.md";
    ".codex/RTK.md".source = link ".codex/RTK.md";
    ".codex/hooks.json".source = link ".codex/hooks.json";

    # Rex keybindings. Rex's other settings are preferences, set in
    # nix/modules/desktop.nix.
    "Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json".source =
      link "Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json";

    # Skills, including my own, are linked by ../../modules/skills.nix from
    # the repos listed in nix/skills.nix.

    # Only the config; private keys are never managed here. Per host, because
    # skippednote routes identities through the 1Password agent and
    # skippedbook has no 1Password - pointing IdentityAgent at its absent
    # socket broke every outbound ssh there - while skippedbook needs
    # OrbStack's Include first in the file.
    ".ssh/config".source = link ".ssh/config-${hostname}";

    # Executable bits come from the worktree, which is why rtk-claude-hook
    # is tracked 755.
    ".local/bin/imgcat".source = link ".local/bin/imgcat";
    ".local/bin/rtk-claude-hook".source = link ".local/bin/rtk-claude-hook";
    ".local/bin/claude-wait-hook".source = link ".local/bin/claude-wait-hook";
  };
}
