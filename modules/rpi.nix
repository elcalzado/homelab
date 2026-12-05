{
  inputs,
  lib,
  pkgs,
  targetConfig,
  ...
}:
let
  inherit (targetConfig) board;
  usbMode = targetConfig.usbMode or null;
  useDisko = targetConfig.useDisko or false;

  raspberryPiCommon = "${inputs.nixos-hardware}/raspberry-pi/common";

  zero2wProfile = {
    imports = [ raspberryPiCommon ];
    hardware.firmware = [
      (pkgs.callPackage "${raspberryPiCommon}/raspberry-pi-wireless-firmware.nix" { })
    ];
  };

  boardProfile =
    {
      rpi-zero2w = zero2wProfile;
      rpi-4 = inputs.nixos-hardware.nixosModules.raspberry-pi-4;
      rpi-5 = inputs.nixos-hardware.nixosModules.raspberry-pi-5;
    }
    .${board};

  boardDeviceTrees =
    {
      rpi-zero2w = "bcm2837-rpi-zero-2-w.dtb";
      rpi-4 = "bcm2711-rpi-4-b.dtb";
      rpi-5 = "bcm2712*-rpi-5-b.dtb";
    }
    .${board};

  boardCompatible =
    {
      rpi-zero2w = "raspberrypi,model-zero-2-w";
      rpi-4 = "raspberrypi,4-model-b";
      rpi-5 = "raspberrypi,5-model-b";
    }
    .${board};

  zero2wGpioSerialConsole = "console=ttyS1,115200n8";

  firmwareMountPoint = if useDisko then "/boot" else "/boot/firmware";

  zero2wUsbRoleOverlay = {
    name = "zero2w-usb-dr-mode";
    dtsText = ''
      /dts-v1/;
      /plugin/;

      / {
        compatible = "${boardCompatible}";

        fragment@0 {
          target-path = "/soc/usb@7e980000";
          __overlay__ {
            dr_mode = "${usbMode}";
          };
        };
      };
    '';
  };
in
{
  imports = [
    boardProfile
    ./disk.nix
  ];

  boot = {
    kernelPackages = pkgs.linuxPackages;
    loader = {
      grub.enable = false;
      generic-extlinux-compatible = {
        enable = true;
        useGenerationDeviceTree = true;
        configurationLimit = 8;
      };
    };
    zfs.forceImportRoot = false;
    kernelParams = lib.mkIf (board == "rpi-zero2w") [ zero2wGpioSerialConsole ];
  };

  hardware = {
    deviceTree = {
      enable = true;
      filter = boardDeviceTrees;
      overlays = lib.optional (board == "rpi-zero2w" && usbMode != null) zero2wUsbRoleOverlay;
    };

    raspberry-pi.firmware = {
      enable = true;
      path = firmwareMountPoint;
      uboot.enable = true;
    };
  };

  fileSystems = {
    "/boot/firmware" = lib.mkIf (!useDisko) {
      device = "/dev/disk/by-label/FIRMWARE";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };

    "/" = lib.mkIf (!useDisko) {
      device = "/dev/disk/by-label/NIXOS_SD";
      fsType = "ext4";
    };
  };

  disko.devices.nodev."/boot" = lib.mkIf useDisko {
    fsType = "vfat";
    device = "/dev/disk/by-label/FIRMWARE";
    mountOptions = [ "umask=0077" ];
  };

  homelab.disk = {
    enable = useDisko;
    defaultDevice = lib.mkDefault "/dev/mmcblk0";
    roleContent.root = lib.mkDefault {
      type = "filesystem";
      format = "ext4";
      mountpoint = "/";
      mountOptions = [ "noatime" ];
    };
  };

  assertions = [
    {
      assertion =
        usbMode == null
        || builtins.elem usbMode [
          "host"
          "otg"
          "peripheral"
        ];
      message = "usbMode must be one of \"host\", \"otg\", or \"peripheral\" (got: ${toString usbMode})";
    }
  ];
}
