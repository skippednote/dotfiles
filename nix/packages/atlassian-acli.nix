# Atlassian CLI (Jira, Confluence, admin) from upstream's released binary.
# Not in nixpkgs; appfire-cli/atlassian-cli there is an unrelated product.
#
# Installed as plain `acli`, the name Atlassian's docs use. The Acquia CLI
# also ships as `acli`, so ./acquia-acli.nix installs it as `acquia-acli`.
#
# Pinned by version: the unversioned .../latest/... URL would change under the
# hash. To bump: change the version, then get the hash with
#
#   nix store prefetch-file https://acli.atlassian.com/darwin/X.Y.Z-stable/acli_X.Y.Z-stable_darwin_arm64.tar.gz
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "atlassian-acli";
  version = "1.3.42";

  src = fetchurl {
    url = "https://acli.atlassian.com/darwin/${finalAttrs.version}-stable/acli_${finalAttrs.version}-stable_darwin_arm64.tar.gz";
    hash = "sha256-r5hrTrzZvMPGBRW2CzBX964R6ROd7nJQLUYZLGpa/54=";
  };

  installPhase = ''
    runHook preInstall
    install -Dm755 acli $out/bin/acli
    runHook postInstall
  '';

  meta = {
    description = "Atlassian CLI, from upstream's released binary";
    homepage = "https://developer.atlassian.com/cloud/acli/";
    license = lib.licenses.unfree;
    mainProgram = "acli";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
