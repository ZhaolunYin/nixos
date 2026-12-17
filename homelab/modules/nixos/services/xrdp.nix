{
    services = {
        xserver = {
            enable = true;
            xkb.layout = "gb"; # Change to your keyboard layout
        };

        xrdp = {
            enable = true;
            defaultWindowManager = "startplasma-x11";
            openFirewall = true;
        };
    };
}

