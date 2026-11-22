{ lib, ... }: {
  options.hostOption.backspace = lib.mkOption {
    description = "backspace key types backspace instead of `<` (caps lock is backspace either way)";

    type = lib.types.bool;

    default = false;
  };
}
