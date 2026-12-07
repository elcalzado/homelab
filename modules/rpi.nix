{
  config,
  inputs,
  lib,
  modulesPath,
  pkgs,
  targetConfig,
  ...
}:
let
  inherit (targetConfig) board;
  usbMode = targetConfig.usbMode or null;
  useDisko = targetConfig.useDisko or false;
  firmwareLabel = "FIRMWARE";
  sdRootLabel = "NIXOS_SD";
  firmwareMountPoint = "/boot/firmware";

  raspberryPiCommon = "${inputs.nixos-hardware}/raspberry-pi/common";

  zero2wProfile = {
    imports = [ raspberryPiCommon ];
    hardware.firmware = [
      (pkgs.callPackage "${raspberryPiCommon}/raspberry-pi-wireless-firmware.nix" { })
    ];
    hardware.raspberry-pi.configtxt.deviceTreeOverlays.all = [
      { vc4-kms-v3d.cma-128 = true; }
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

  fileSystems = lib.mkIf (!config.homelab.disk.enable) {
    ${firmwareMountPoint} = {
      device = "/dev/disk/by-label/${firmwareLabel}";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };

    "/" = {
      device = "/dev/disk/by-label/${sdRootLabel}";
      fsType = "ext4";
    };
  };

  disko.devices.nodev = lib.mkIf config.homelab.disk.enable {
    "/boot" = {
      fsType = "ext4";
      device = "/dev/disk/by-label/${sdRootLabel}";
      mountOptions = [ "noatime" ];
    };

    ${firmwareMountPoint} = {
      fsType = "vfat";
      device = "/dev/disk/by-label/${firmwareLabel}";
      mountOptions = [ "umask=0077" ];
    };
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

  image.modules.sd-card = imageConfig: {
    disabledModules = [ "installer/sd-card/sd-image-aarch64.nix" ];
    imports = [ (modulesPath + "/installer/sd-card/sd-image.nix") ];
    homelab.disk.enable = lib.mkImageMediaOverride false;
    boot.growPartition = true;
    fileSystems = {
      "/".autoResize = true;
      ${firmwareMountPoint}.options = lib.mkImageMediaOverride [ "umask=0077" ];
    };
    sdImage = {
      firmwareSize = 256;
      compressImage = false;
      expandOnBoot = false;
      populateRootCommands = ''
        mkdir -p ./files/boot
        ${imageConfig.config.boot.loader.generic-extlinux-compatible.populateCmd} -c ${imageConfig.config.system.build.toplevel} -d ./files/boot
      '';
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
