{ pkgs, ... }:
{
    services = {
        xserver = {
            enable = true;
            xkb.layout = "gb"; # Change to your keyboard layout

            # Plasma 6 dropped its X11 session (only startplasma-wayland ships
            # now), so RDP sessions can't launch it. XFCE gives us a working
            # X11 desktop over xrdp; the local console keeps using Plasma.
            desktopManager.xfce.enable = true;
        };

        xrdp = {
            enable = true;
            defaultWindowManager = "${pkgs.xfce4-session}/bin/startxfce4";
            openFirewall = true;
        };
    };
}

