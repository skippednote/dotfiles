# Dotfile placement.
#
# Every link is an out-of-store symlink into the worktree rather than a copy
# into /nix/store, because several of these files are written by the tools
# that read them: .zshrc (LM Studio appends a PATH block), .gitconfig (gh
# auth writes credential helpers), .ssh/config (the Upsun CLI writes a cert
# block) and nvim's lazy-lock.json (lazy.nvim). Store copies are read-only
# and would break them.
#
# Only .config/nvim is linked as a directory. Everything else is linked file
# by file, because the directories involved hold state this repo must not
# own: ~/.ssh has private keys, ~/.claude has daemon logs and caches,
# ~/.codex has auth and state, ~/.local/bin has hand-installed binaries.
{
  config,
  lib,
  user,
  ...
}:

let
  repo = "${config.home.homeDirectory}/Code/personal/dotfiles/home";
  # mkOutOfStoreSymlink takes a string; nix never looks at it. Renaming a
  # file under home/ therefore produced a dangling link that flake check, the
  # package lock and the test harness all passed - which is exactly how the
  # gh config, the ssh config and commit signing each broke silently. The
  # assert turns that into an eval-time failure, so CI catches it.
  link =
    path:
    assert lib.pathExists (../../home + "/${path}") || throw "home/${path} does not exist";
    # Avoid Bash/gettext consulting macOS locale preferences after fork,
    # which crashes during builder initialization on macOS 27.
    (config.lib.file.mkOutOfStoreSymlink "${repo}/${path}").overrideAttrs (_: {
      LC_ALL = "C";
    });
in

{
  # Which files get linked is per person: nix/users/<user>/home.nix. This
  # module only owns the mechanism, so a file both people share is still
  # linked from the same home/ path, and an edit reaches both machines.
  imports = [ ../users/${user}/home.nix ];

  _module.args.link = link;

  home = {
    username = user;
    homeDirectory = "/Users/${user}";

    # Set once when home-manager adopted this account. Not a version to bump.
    stateVersion = "26.11";
  };
}
