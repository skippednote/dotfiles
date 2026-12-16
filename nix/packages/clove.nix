# clove: ready git worktrees, copy-on-write clones of a warmed "golden" copy of
# the repo (dependencies installed, .env in place). Used for every agent and
# lane worktree instead of `git worktree add`. https://clove.fast
#
# Not in nixpkgs. The npm package (@pborck/clove) is younger than mise's
# minimumPackageAge, so this takes upstream's released darwin binary instead,
# pinned by hash (it matches the release's checksums.txt).
#
# To bump: change the version, then get the hash with
#
#   nix store prefetch-file https://github.com/pierre-borckmans/clove/releases/download/vX.Y.Z/clove-vX.Y.Z-aarch64-apple-darwin.tar.gz
#
# `clove upgrade` only knows Homebrew; upgrade here instead.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "clove";
  version = "0.1.49";

  src = fetchurl {
    url = "https://github.com/pierre-borckmans/clove/releases/download/v${finalAttrs.version}/clove-v${finalAttrs.version}-aarch64-apple-darwin.tar.gz";
    hash = "sha256-8vpgFQsks4uzO8N/bN4dNfiFGf0BsxQIwKNNyYrbj2U=";
  };

  installPhase = ''
    runHook preInstall
    install -Dm755 clove $out/bin/clove
    runHook postInstall
  '';

  meta = {
    description = "Ready git worktrees from copy-on-write clones of a warmed golden image";
    homepage = "https://clove.fast";
    license = lib.licenses.mit;
    mainProgram = "clove";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
