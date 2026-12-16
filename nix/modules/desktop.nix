# Desktop setup for the laptops a person sits at: skippednote and aliyabook.
# Not skippedbook, which is driven over SSH and has neither app.
#
# Moved out of nix/hosts/skippednote.nix when Aliya chose the same Rectangle
# and Raycast setup, and later Rex. Both hosts must also list the rectangle,
# raycast and rex-app@snapshot casks; preferences for an absent app are
# pointless.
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
      # Rex's settings window. Only settings: the plist also holds window
      # frames, the last focused session, synced servers and activity
      # history, which belong to the machine. Sidebar width and collapsed
      # state are left out too, as they change with every drag and toggle.
      # Keybindings are a file, linked from each user's home.nix.
      "com.superlogical.rex" = {
        RexAppUpdateChannel = "snapshot";
        "rex.agents.names-sessions" = false;
        "Workspace.activityGrouping" = "priority";
        "Workspace.activityGroupingResetToPriority" = true;
        "Workspace.animationStyle" = "snappy";
        "Workspace.appIcon" = "default";
        "Workspace.appIconVisibility" = "dockOnly";
        "Workspace.appearance" = "system";
        "Workspace.cursorShader" = "warp";
        "Workspace.cursorShadersEnabled" = true;
        "Workspace.darkThemeID" = "merino-dark";
        "Workspace.darkUsesExtendedThemePalette" = true;
        "Workspace.inactivePaneFadeMode" = "both";
        "Workspace.interfaceStyle" = "useTheme";
        "Workspace.lightThemeID" = "merino-light";
        "Workspace.lightUsesExtendedThemePalette" = true;
        "Workspace.notificationPosition" = "bottom-right";
        "Workspace.paneDensity" = "compact";
        "Workspace.paneHeaderVisibility" = "always";
        "Workspace.showsPaneHeaders" = true;
        "Workspace.sidebarPosition" = "left";
        "Workspace.sidebarShowsActivity" = false;
        "Workspace.sidebarShowsOnlyOnlineHosts" = false;
        "Workspace.sidebarTextPointSize" = 13.0;
        "Workspace.tabIconTintMode" = "off";
        "Workspace.tabStyle" = "vertical";
        "Workspace.terminalCursorStyle" = "block";
        # From the fonts.packages entry above.
        "Workspace.terminalFontName" = "FiraCode Nerd Font Mono";
        "Workspace.terminalFontPointSize" = 14.0;
        "Workspace.terminalSelectionBackground" = "theme";
        "Workspace.terminalSmoothScrolling" = true;
        "Workspace.usesPaneGlass" = true;
        "Workspace.usesStandardInactiveWindowPaneStyles" = true;
      };
    };
  };
}
