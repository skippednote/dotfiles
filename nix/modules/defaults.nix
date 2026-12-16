# macOS preferences shared by every host, ported from the old defaults.sh.
#
# Every host means Aliya's too, so this holds only what she opted into.
# Dark mode, the text-correction switches and my text replacements are mine
# alone: nix/users/skippednote/defaults.nix.
#
# Settings that depend on an app being installed live in the host files
# instead (or in modules/desktop.nix, for the hosts that have Rectangle and
# Raycast); writing a preference domain on a machine without the app is
# pointless.
#
# Everything nix-darwin models as a real option is set that way. The rest
# goes through CustomUserPreferences, which writes arbitrary domain/key
# pairs - so none of this needs a shell script, and all of it is idempotent.
_:

{
  # Replaces both of the old mechanisms: the hidutil call in defaults.sh and
  # the com.skippednote.capslock-to-control LaunchAgent. nix-darwin emits the
  # same mapping, 0x700000039 -> 0x7000000E0.
  # enableKeyMapping is required, or the remap below is silently a no-op.
  system.keyboard = {
    enableKeyMapping = true;
    remapCapsLockToControl = true;
  };

  # On and enabled on both machines today, but only because someone clicked
  # once - nothing declared it, so a rebuilt machine would come up without
  # either. Asserting what is already true.
  networking.applicationFirewall.enable = true;
  networking.applicationFirewall.enableStealthMode = true;

  system.defaults = {
    dock = {
      autohide = true;
      tilesize = 16;
      orientation = "left";
      show-recents = false;
      minimize-to-application = true;
      mru-spaces = false; # do not auto-rearrange spaces

      # Plain strings are coerced to { app = ...; } and rendered as the same
      # tile-data/_CFURLString plist entries the old array literal spelled out.
      persistent-apps = [
        "/System/Applications/Mail.app"
        "/Applications/Google Chrome.app"
      ];

      # Bottom left opens Quick Note. The other three corners are disabled by
      # setting 0, which this option's type (ints.positive) rejects, so they
      # are set through CustomUserPreferences below.
      wvous-bl-corner = 14;
    };

    finder = {
      ShowPathbar = false;
      ShowStatusBar = false;
      FXPreferredViewStyle = "clmv"; # column view
      NewWindowTarget = "Home";
      FXRemoveOldTrashItems = true; # empty trash after 30 days
      ShowHardDrivesOnDesktop = false;
    };

    # The com.apple.menuextra.clock domain.
    menuExtraClock = {
      ShowDayOfWeek = true;
      ShowAMPM = true;
      ShowDate = 0; # when space allows
      ShowSeconds = false;
    };

    # defaults.sh wrote this with -currentHost, which nix-darwin cannot
    # target; this writes the plain domain instead. Needs a real click to
    # confirm rather than a plist diff.
    NSGlobalDomain."com.apple.mouse.tapBehavior" = 1;

    trackpad.Clicking = true; # tap to click

    # Keys with no nix-darwin option, written by domain.
    CustomUserPreferences = {
      "com.apple.finder".FXPreferredGroupBy = "Kind";

      # 0 disables a hot corner, which the typed options reject.
      "com.apple.dock" = {
        wvous-tl-corner = 0;
        wvous-tr-corner = 0;
        wvous-br-corner = 0;
      };

    };
  };
}
