# skippednote: the personal development laptop.
_:

{
  imports = [
    ../agents/skippednote/press-backup.nix
    ../modules/desktop.nix
    ../users/skippednote/defaults.nix
  ];

  networking = {
    computerName = "skippednote";
    hostName = "skippednote";
    localHostName = "skippednote";
  };

  homebrew = {
    # Declared, not just used in a cask name: cleanup = "zap" untaps
    # anything unlisted.
    taps = [
      "axelerant/tap"
    ];

    brews = [
      "mas" # for `make mas-update`
    ];

    casks = [
      "1password"
      "chatgpt"
      "claude"
      "cleanshot"
      "axelerant/tap/fynn"
      "google-chrome"
      "insta360-link-controller"
      "logi-options+"
      "microsoft-teams"
      "notion-calendar"
      "orbstack"
      "raycast"
      "rectangle"
      "rex-app@snapshot"
      "slack"
      "tailscale-app"
      "whatsapp"
      "wispr-flow"
      "zed"
      "zoom"
    ];

    # Installed by hand from the App Store; mas enumerates through Spotlight
    # and only agrees with reality while that index is healthy.
    masApps = {
      "Developer" = 640199958;
      "Xcode" = 497799835; # keep: onActivation.cleanup = "zap" uninstalls unlisted App Store apps
    };
  };
}
