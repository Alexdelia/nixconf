{ pkgs }:
pkgs.wakatime-cli.overrideAttrs (previousAttrs: {
  patches = (previousAttrs.patches or [ ]) ++ [
    ./skip-markdown-read.patch
    ./lock-file-language.patch
  ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/wakatime/wakatime-cli/pkg/version.Version=<local-build>"
  ];
})
