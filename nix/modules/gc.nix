# Store garbage collection.
#
# nix-darwin's `nix.gc` options are unavailable here: Determinate owns the
# daemon and nix.conf, so `nix.enable = false`, which disables that whole
# module. Nothing else collects, and the store had grown to 12 GB with 1,970
# dead paths and 16 system generations before this existed.
#
# A system-level launchd daemon rather than a user agent, because deleting
# generations needs root.
_:

{
  launchd.daemons.nix-gc = {
    serviceConfig = {
      Label = "org.nixos.gc";

      # Weekly, Sunday 04:00 - after skippedbook's 03:30 backup and its
      # 04:15 restore check would be a collision, so this sits between them
      # only on the day they all coincide; GC is interruptible and holds no
      # lock those need.
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 4;
          Minute = 0;
        }
      ];

      StandardOutPath = "/var/log/nix-gc.log";
      StandardErrorPath = "/var/log/nix-gc.log";
    };

    # Two steps, deliberately in this order. Deleting old generations first
    # is what makes their closures collectable; running gc alone would free
    # almost nothing while 16 generations still root everything.
    #
    # Keeps the last 5 generations - far more than the "did the last switch
    # break something" window generations actually get used for.
    #
    # Determinate's own nix, not pkgs.nix: the daemon and the store belong to
    # it, and nixpkgs' client warned about eval-cores and lazy-trees on every
    # run and would stop working outright on a store schema it does not know.
    #
    # pipefail, or `| tail` reports success for a gc that failed.
    script = ''
      set -euo pipefail
      export PATH=/nix/var/nix/profiles/default/bin:$PATH
      echo "=== $(date) ==="
      nix-env --profile /nix/var/nix/profiles/system --delete-generations +5
      nix store gc --verbose 2>&1 | tail -5
      echo "store now: $(du -sh /nix/store 2>/dev/null | cut -f1)"
    '';
  };
}
