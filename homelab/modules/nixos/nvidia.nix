{ config, ... }:

{
    nix.settings = {
        extra-substituters = [
            "https://cache.nixos-cuda.org"
        ];
        extra-trusted-public-keys = [
            "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        ];
    };

    boot.kernelModules = [ "nvidia" "nvidia_uvm" ];

    nixpkgs.config.allowUnfree = true;

    hardware.graphics.enable = true;

    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
        # Required for modern NVIDIA drivers
        modesetting.enable = true;

        open = true;

        nvidiaSettings = true;

        # Use the latest stable driver packaged with your kernel
        package = config.boot.kernelPackages.nvidiaPackages.stable;

        # Keep the driver initialized while idle so the first request doesn't
        # pay a cold-start (basalt.service orders after nvidia-persistenced).
        nvidiaPersistenced = true;
    };
}
