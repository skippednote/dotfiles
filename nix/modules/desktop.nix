# Desktop setup for the laptops a person sits at: skippednote and aliyabook.
# Not skippedbook, which is driven over SSH and has neither app.
#
# Moved out of nix/hosts/skippednote.nix when Aliya chose the same Rectangle
# and Raycast setup. Both hosts must also list the rectangle and raycast
# casks; preferences for an absent app are pointless.
{ pkgs, ... }:

{
  # Replaces the font-fira-code-nerd-font cask. The shared starship prompt
  # draws Nerd Font glyphs, so every desktop needs it; skippedbook, reached
  # over SSH, does not.
  fonts.packages = [ pkgs.nerd-fonts.fira-code ];

  system.defaults = {
    # Native tiling off; Rectangle handles window management.
    WindowManager = {
      GloballyEnabled = false;
      EnableTiledWindowMargins = false;
      EnableTilingByEdgeDrag = false;
      EnableTilingOptionAccelerator = false;
      EnableTopTilingByEdgeDrag = false;
      HideDesktop = true;
    };

    CustomUserPreferences = {
      "com.knollsoft.Rectangle" = {
        launchOnLogin = true;
        hideMenubarIcon = true;
        alternateDefaultShortcuts = true;
        allowAnyShortcut = true;
        subsequentExecutionMode = 1;
      };
      # Cmd+Space, replacing Spotlight.
      "com.raycast.macos".raycastGlobalHotkey = "Command-49";
    };
  };
}
