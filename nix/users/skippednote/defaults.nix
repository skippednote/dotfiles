# My macOS preferences, on skippednote and skippedbook. Shared ones are in
# nix/modules/defaults.nix; these are the ones Aliya did not want, plus my
# text replacements, which carry my addresses.
_:

{
  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";

      # Text corrections off, except period substitution.
      NSAutomaticSpellingCorrectionEnabled = false;
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = true;

    };

    # `with` is a Nix keyword, hence the quoting.
    CustomUserPreferences.NSGlobalDomain.NSUserDictionaryReplacementItems = [
      {
        on = 1;
        replace = "@lin";
        "with" = "https://www.linkedin.com/in/skippednote";
      }
      {
        on = 1;
        replace = "fe";
        "with" = "frontend";
      }
      {
        on = 1;
        replace = "@p";
        "with" = "mail@skippednote.dev";
      }
      {
        on = 1;
        replace = "upi";
        "with" = "skippednote@okhdfcbank";
      }
      {
        on = 1;
        replace = "@c";
        "with" = "bassam@axelerant.com";
      }
      {
        on = 1;
        replace = "@z";
        "with" = "https://axelerant.zoom.us/my/skippednote";
      }
      {
        on = 1;
        replace = "ahd";
        "with" = "Alhamdullialh";
      }
      {
        on = 1;
        replace = "@@";
        "with" = "skippednote@gmail.com";
      }
      {
        on = 1;
        replace = "asa";
        "with" = "Assalamu Alaikum";
      }
      {
        on = 1;
        replace = "ws";
        "with" = "Wa-Alaikum-Salaam";
      }
      {
        on = 1;
        replace = "isa";
        "with" = "In Sha Allah";
      }
    ];
  };
}
