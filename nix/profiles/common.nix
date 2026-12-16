# Tools both of my machines get, on top of ./base.nix.
#
# The split was drawn from a real inventory of both machines rather than
# guessed: 13 of these were already installed on both, and the seven shell
# tools were on skippednote only - skippedbook had no prompt, no fuzzy
# finder, no directory jumping and no better cat/ls/diff, which is worth
# fixing everywhere rather than treating as a developer luxury. Those, and
# anything else Aliya's laptop shares, now live in base.nix.
{ pkgs, user, ... }:

{
  imports = [ ./base.nix ];

  home-manager.users.${user}.home.packages = with pkgs; [
    # Runtimes both machines use
    go
    pnpm
    rustc

    # Cloud and secrets both machines use
    awscli2
    cloudflared
    sops
  ];
}
