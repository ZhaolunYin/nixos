{ pkgs, ... }:
{
    # Virtual 2880x1800@60 display on the NVIDIA card (headless workaround).
    hardware.display = {
        edid.modelines."homelab1800" = "337.75 2880 2928 2960 3040 1800 1803 1809 1852 +hsync -vsync";

        outputs."DP-4" = {
            edid = "homelab1800.bin";
            mode = "e"; # force the connector on even with nothing attached
        };
    };

    services.sunshine = {
        enable = true;
        autoStart = false;
        package = pkgs.sunshine.override { cudaSupport = true; };
        openFirewall = true;
        settings = {
            capture = "kwin";
            output_name = "DP-4";
            csrf_allowed_origins = "https://192.168.1.11:47990,https://homelab.local:47990,https://homelab:47990";
        };
        capSysAdmin = false;
    };
    systemd.user.services.sunshine.environment.LD_LIBRARY_PATH = "/run/opengl-driver/lib";
    systemd.user.services.sunshine.environment.WAYLAND_DISPLAY = "wayland-1";
}
