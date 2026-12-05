{ inputs, ... }: {
  imports = [
    ../../system

    inputs.disko.nixosModules.disko
    ./disko.nix
    ./crash-capture.nix
    ./nvidia.nix
    # ./docker.nix

    ./opentabletdriver.nix
    ./ssh.nix

    ./sound
  ];

  hostOption = {
    type = "full";

    keyheat = true;

    backspace = true;

    spec = {
      monitor = {
        "DP-1" = {
          width = 2560;
          height = 1440;
          refresh = "144.003";
          x = 0;
          y = 0;
          primary = true;
          adaptiveSync = true;
        };

        "HDMI-A-1" = {
          width = 1920;
          height = 1080;
          x = 2560;
          y = 0;
          media = true;
        };
      };
    };

    entertainment = {
      music = true;
      video = true;
      gaming = true;
    };

    vault = {
      usb = "fbfd899c-34e6-44a7-913c-95b32d55b80f";
      hdd = "/mnt/hdd/vault";
    };
  };

  boot = {
    loader = {
      grub = {
        enable = true;
        # useOSProber = true;
        efiSupport = true;
        efiInstallAsRemovable = true;
      };

      # systemd-boot.enable = true;
      # efi.canTouchEfiVariables = true;
    };

    # `8` = probe-order ATA port (DVD drive)
    # /!\ motherboard/CPU/GPU change can reorder ports
    # recheck number with `journalctl -b | grep ata`
    kernelParams = [
      "libata.force=8:disable"

      # 990 PRO root nvme dropped off the bus (all reads EIO, then panic), smart log clean
      # suspect power state transitions
      "nvme_core.default_ps_max_latency_us=0"
      "pcie_aspm=off"
    ];
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
}
