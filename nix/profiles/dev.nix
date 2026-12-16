# Development tools: skippednote only.
#
# Anything shared with skippedbook lives in common.nix instead.
{
  pkgs,
  agentPkgs,
  inputs,
  user,
  ...
}:

{
  home-manager.users.${user}.home.packages =
    with pkgs;
    [
      # python3 carries boto3/botocore because ansible does not run modules in
      # its own environment - it discovers an interpreter and runs them there,
      # which is the python3 on PATH. Putting the libraries in ansible's own
      # closure looked correct and changed nothing; amazon.aws still failed to
      # import them. This is not a general-purpose python install; it exists so
      # the discovered interpreter has what the AWS modules need.
      (python3.withPackages (ps: [
        ps.boto3
        ps.botocore
      ]))

      # Languages and runtimes.
      #
      # The Rust toolchain is the whole toolchain, not just cargo. rustup
      # used to own this: it was curl-installed, sat ahead of Nix on PATH,
      # and decided which rustc every project got. Nothing in the flake could
      # see it, and ~/damrs pinned 1.94.0 through it while Nix carried a
      # different rustc entirely. One source now - rustc from common.nix,
      # these alongside it, all 1.98.1 from the same revision.
      #
      # rustfmt and clippy are not optional extras here: `cargo fmt` and
      # `cargo clippy` are separate binaries, and without them both damrs
      # gates fail with "no such subcommand" rather than with a lint.
      cargo
      clippy
      rustfmt
      rust-analyzer

      # JVM. This was sdkman's job - a curl-installed version manager, its
      # own init block in .zshrc, and its own step in bootstrap.sh, all to
      # hold exactly one JDK. temurin-bin-25 is 25.0.4, the same build
      # sdkman had installed as 25.0.4-tem, so adopting it changed the source
      # and nothing else.
      #
      # nixpkgs' maven wrapper sets JAVA_HOME with --set-default, which only
      # applies when it is unset; .zshrc exports it from whichever java is on
      # PATH, so maven follows this JDK rather than its own closure's.
      temurin-bin-25
      maven

      bun
      uv

      # Files and text
      dust
      tokei
      glow

      # Git, editor and code
      lazygit
      neovim
      golangci-lint
      cargo-binstall
      ruff
      xcodegen

      # Cloud and infrastructure
      # Prebuilt: nixpkgs' copy is unfree, so uncached and built from source.
      # See nix/packages/terraform.nix.
      (callPackage ../packages/terraform.nix { })
      aws-vault
      # `aws ssm start-session` refuses to open a shell without it.
      ssm-session-manager-plugin
      k6
      wrangler
      upsun
      ddev

      # Both vendors call their CLI `acli`. Atlassian's keeps the name;
      # Acquia's (a phar, not in nixpkgs) installs as `acquia-acli`. See
      # nix/packages/atlassian-acli.nix and nix/packages/acquia-acli.nix.
      (callPackage ../packages/atlassian-acli.nix { })
      (callPackage ../packages/acquia-acli.nix { })

      # Disk-usage treemap. Not in nixpkgs; built from source. Upstream is
      # Linux-only but it builds and runs here - except "Move to trash", which
      # lands in ~/.local/share/Trash, not the Finder Trash. See
      # nix/packages/disktree.nix.
      (callPackage ../packages/disktree.nix { })

      # Game-server latency TUI. My own tool; built from the tagged release.
      # See nix/packages/gameping.nix.
      (callPackage ../packages/gameping.nix { })

      # Git worktrees as copy-on-write clones with dependencies warm. Not in
      # nixpkgs; upstream's released binary. See nix/packages/clove.nix.
      (callPackage ../packages/clove.nix { })

      # Secrets
      _1password-cli # unfree

      # Network and data. sshpass leaves Homebrew here, which is what retires
      # the hudochenkov/sshpass tap and the brew-trust target.
      xh
      doggo
      sshpass

      # Docs, media and automation. Top-level `ansible` is ansible-core
      # (2.21.3) rather than the 14.3.1 collection bundle, which is the
      # deliberate trade for keeping it out of a python env.
      markitdown
      yt-dlp
      ansible

      # Agents and tooling
      rtk
      # Spec-driven change workflow; the Contendo repo requires it.
      openspec
      # Issue tracker for agents (`bd`). Replaces a hand `nix profile`
      # install from a local checkout and a stray mise ubi install.
      beads
    ]
    ++ [
      agentPkgs.codex
      agentPkgs.pi-coding-agent # provides `pi`
      inputs.workgents.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
}
