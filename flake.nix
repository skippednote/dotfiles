{
  description = "skippednote's macOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # nix-darwin and home-manager release branches pair with nixpkgs
    # releases, so tracking nixpkgs-unstable means tracking master here.
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # A second nixpkgs, deliberately not following the first, so the agent
    # CLIs can be moved with `nix flake update nixpkgs-agents` without
    # dragging the other 58 packages along. They ship far more often than
    # everything else here.
    nixpkgs-agents.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # My own TUI for turning Jira/GitHub issues into agent sessions. Was a
    # hand `nix profile install`, invisible to this flake. Follows nixpkgs so
    # it does not drag a second copy in.
    workgents.url = "github:skippednote/workgents";
    workgents.inputs.nixpkgs.follows = "nixpkgs";

    # Repos that agent skills are pulled from; nix/skills.nix picks which.
    # My own skills. Tracks main: edits land by pushing there and running
    # `nix flake update skills-skippednote`.
    skills-skippednote = {
      url = "github:skippednote/skills";
      flake = false;
    };
    skills-mattpocock = {
      url = "github:mattpocock/skills/v1.3.2";
      flake = false;
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nixpkgs-agents,
      nix-darwin,
      home-manager,
      ...
    }:
    let
      system = "aarch64-darwin";

      # claude-code is unfree, so this needs its own config rather than
      # legacyPackages.
      agentPkgs = import nixpkgs-agents {
        inherit system;
        config.allowUnfree = true;
      };

      # `make switch` picks the host from `scutil --get LocalHostName`, which
      # already returns skippednote / skippedbook on the respective machines,
      # so no flag can be got wrong.
      #
      # `user` is the macOS account the host belongs to. Everything per-person
      # (dotfiles, git identity, personal macOS defaults) hangs off it via
      # nix/users/<user>/, so a host for someone else is one more entry below.
      mkHost =
        {
          hostname,
          user,
          profiles,
        }:
        nix-darwin.lib.darwinSystem {
          specialArgs = {
            inherit
              user
              hostname
              agentPkgs
              inputs
              ;
          };
          modules = [
            ./nix/modules/system.nix
            ./nix/modules/gc.nix
            ./nix/modules/homebrew.nix
            ./nix/modules/defaults.nix
            ./nix/hosts/${hostname}.nix
            home-manager.darwinModules.home-manager
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                extraSpecialArgs = { inherit user hostname inputs; };
                users.${user} = import ./nix/modules/home.nix;
              };

              # No backupFileExtension. It was needed once, for the chezmoi
              # adoption, and left armed afterwards - which is the wrong
              # default now: it silently moves a colliding file aside instead
              # of failing, and that is how ~/.claude/settings.json lost its
              # rtk hook, permissions, env and model keys for three days
              # without a word. A collision should now stop the switch.
              #
              # It also had a latent failure of its own: with the 22 stale
              # .pre-nix files still in place, any new collision would abort
              # activation outright, because home-manager refuses to
              # overwrite an existing backup.
            }
          ]
          ++ profiles;
        };
    in
    {
      # `nix fmt` / `make fmt`
      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-tree;

      # `nix flake check` does not force home.file.<name>.source, and neither
      # does building system.build.toplevel - verified by renaming a tracked
      # file in a scratch copy and watching every check still pass. So the
      # existence assert in nix/modules/home.nix only fires if something
      # forces those values. This does, for every host.
      checks.${system}.home-file-targets =
        let
          sourcesOf =
            host:
            let
              cfg = self.darwinConfigurations.${host}.config;
            in
            builtins.attrValues (
              builtins.mapAttrs (_: f: f.source) cfg.home-manager.users.${cfg.system.primaryUser}.home.file
            );
          all = builtins.concatMap sourcesOf (builtins.attrNames self.darwinConfigurations);
        in
        nixpkgs.legacyPackages.${system}.runCommandLocal "home-file-targets" {
          inherit all;
        } "echo ok > $out";

      darwinConfigurations = {
        skippednote = mkHost {
          hostname = "skippednote";
          user = "skippednote";
          profiles = [
            ./nix/profiles/common.nix
            ./nix/profiles/dev.nix
          ];
        };

        skippedbook = mkHost {
          hostname = "skippedbook";
          user = "skippednote";
          profiles = [
            ./nix/profiles/common.nix
            ./nix/profiles/ops.nix
          ];
        };

        # Aliya's laptop. Shares the base tools and most of the shell setup;
        # identity, apps and the rest are hers. See nix/users/aliya/.
        aliyabook = mkHost {
          hostname = "aliyabook";
          user = "aliya";
          profiles = [
            ./nix/profiles/base.nix
            ./nix/profiles/aliya.nix
          ];
        };
      };
    };
}
