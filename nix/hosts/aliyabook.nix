# aliyabook: Aliya's laptop.
#
# Gets the shared macOS defaults (nix/modules/defaults.nix) and the same
# Rectangle/Raycast desktop as skippednote, but none of my personal defaults.
_:

{
  imports = [ ../modules/desktop.nix ];

  networking = {
    computerName = "aliyabook";
    hostName = "aliyabook";
    localHostName = "aliyabook";
  };

  homebrew = {
    # Declared, not just used in a cask name: cleanup = "zap" untaps
    # anything unlisted.
    taps = [
      "axelerant/tap"
    ];

    brews = [
      "mas" # installs masApps below
    ];

    casks = [
      "1password" # also the SSH agent and commit signing
      "claude"
      "axelerant/tap/fynn"
      "google-chrome"
      "orbstack"
      "raycast"
      "rectangle"
      "rex-app@snapshot"
      "slack"
      # On my tailnet, so I can reach this machine for support.
      "tailscale-app"
      "whatsapp"
      "wispr-flow"
      "zed"
      "zoom"
    ];

    masApps = {
      "Developer" = 640199958;
      "Xcode" = 497799835;
    };
  };
}
