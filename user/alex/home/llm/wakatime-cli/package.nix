{ pkgs }:
pkgs.wakatime-cli.overrideAttrs (previousAttrs: {
  patches = (previousAttrs.patches or [ ]) ++ [
    ./skip-markdown-read.patch
    ./lock-file-language.patch
    ./skip-git-internal.patch
    ./manifest-language.patch
    ./skip-unknown-language-read.patch
  ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/wakatime/wakatime-cli/pkg/version.Version=<local-build>"
  ];
})
