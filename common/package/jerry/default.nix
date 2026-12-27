{ inputs, final, ... }:
(final.unstable.callPackage "${inputs.jerry}/nix/package.nix" {
  withRofi = true;
  imagePreviewSupport = true;
  infoSupport = true;
}).overrideAttrs
  (old: {
    runtimeInputs = old.runtimeInputs ++ [
      final.unstable.libnotify
      final.unstable.util-linux
      (import ./source { pkgs = final.unstable; })
    ];
    patches = (old.patches or [ ]) ++ [
      ./zokoanime-provider.patch
      ./anime-menu.patch
    ];
  })
