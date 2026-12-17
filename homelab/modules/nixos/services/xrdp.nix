{ pkgs, ... }:
{
    services = {
        xserver = {
            enable = true;
            xkb.layout = "gb"; # Change to your keyboard layout
        };

        xrdp = {
            enable = true;
            defaultWindowManager = "${pkgs.kdePackages.plasma-workspace}/bin/startplasma-x11";
            openFirewall = true;
        };
    };
}

