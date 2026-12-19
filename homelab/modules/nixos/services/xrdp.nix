{ pkgs, ... }:
{
    services = {
        xserver = {
            enable = true;
            xkb.layout = "gb"; # Change to your keyboard layout
            desktopManager.xfce.enable = true;
        };

        xrdp = {
            enable = true;
            defaultWindowManager = "${pkgs.xfce4-session}/bin/startxfce4";
            openFirewall = true;
        };
    };
}

