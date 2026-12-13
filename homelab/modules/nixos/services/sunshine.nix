# Sunshine game-streaming host for Moonlight clients (e.g. the thinkpad).
#
# The homelab is headless (no display cable attached), so we synthesize a
# virtual 1920x1080@60 display on the RTX 5070's first DisplayPort connector:
#   - hardware.display.edid.modelines builds a synthetic EDID with
#     edid-generator, exposed to the kernel as edid/homelab60.bin
#   - the kernel params below force the connector on and hand it that EDID
#     (drm.edid_firmware=DP-4:edid/homelab60.bin video=DP-4:e)
# The Plasma session (auto-login user yxk) then renders to this output, and
# Sunshine -- a systemd *user* service started with graphical-session.target --
# captures it (KMS capture via CAP_SYS_ADMIN wrapper; falls back to KWin
# screencast on Plasma) and encodes with NVENC.
#
# Connector names come from `ls /sys/class/drm/`:
#   card1 = Intel iGPU (DP-1..DP-3, HDMI-A-1..HDMI-A-4)
#   card2 = RTX 5070   (DP-4, DP-5, DP-6, HDMI-A-5)
# If the virtual output ever misbehaves, the hardware fallback is a ~$5 HDMI
# dummy plug in any port.
{
    # Virtual 1080p60 display on the NVIDIA card (headless workaround).
    hardware.display = {
        # Synthetic EDID generated from this modeline -> edid/homelab60.bin.
        # Name must be <= 12 characters.
        edid.modelines."homelab60" = "148.50 1920 2008 2052 2200 1080 1084 1089 1125 +hsync -vsync";

        outputs."DP-4" = {
            edid = "homelab60.bin";
            mode = "e"; # force the connector on even with nothing attached
        };
    };

    services.sunshine = {
        enable = true;
        # Moonlight ports: TCP 47984/47989/47990/48010, UDP 47998-48002/48010.
        openFirewall = true;
        # CAP_SYS_ADMIN required for DRM/KMS screen capture.
        capSysAdmin = true;
        # settings/applications left empty on purpose: username, password and
        # resolution are configured from the web UI at https://homelab:47990
        # (self-signed cert; accept it) when pairing from Moonlight.
    };
}