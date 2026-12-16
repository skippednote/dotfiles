# Aliya's tools, on top of ./base.nix. Picked item by item rather than
# inherited from dev.nix; add here, not there.
{
  pkgs,
  inputs,
  user,
  ...
}:

{
  home-manager.users.${user}.home.packages = with pkgs; [
    # Secrets
    _1password-cli # unfree

    # Xcode project generation; Xcode itself is an App Store app in the host.
    xcodegen

    # Runtimes. node comes from base.nix. pnpm_10, not pnpm (12.x): the
    # PADI Pro Shop repo pins pnpm 10 in packageManager.
    pnpm_10

    # Agents and tooling. rtk backs the Claude Code hook linked in
    # nix/users/aliya/home.nix.
    rtk
    openspec

    # See nix/packages/clove.nix.
    (callPackage ../packages/clove.nix { })
    inputs.workgents.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
