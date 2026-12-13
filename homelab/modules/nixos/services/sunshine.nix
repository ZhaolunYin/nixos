# Sunshine game-streaming host for Moonlight clients (e.g. the thinkpad).
#
# The homelab is headless (no display cable attached), so we synthesize a
# virtual 2880x1800@60 display on the RTX 5070's first DisplayPort connector:
#   - hardware.display.edid.modelines builds a synthetic EDID with
#     edid-generator, exposed to the kernel as edid/homelab1800.bin
#   - the kernel params below force the connector on and hand it that EDID
#     (drm.edid_firmware=DP-4:edid/homelab1800.bin video=DP-4:e)
# The Plasma session (auto-login user lab) then renders to this output, and
# Sunshine -- a systemd *user* service started with graphical-session.target --
# captures it and encodes with NVENC.
#
# Connector names come from `ls /sys/class/drm/`:
#   card1 = Intel iGPU (DP-1..DP-3, HDMI-A-1..HDMI-A-4)
#   card2 = RTX 5070   (DP-4, DP-5, DP-6, HDMI-A-5)
# If the virtual output ever misbehaves, the hardware fallback is a ~$5 HDMI
# dummy plug in any port.
{
    # Virtual 2880x1800@60 display on the NVIDIA card (headless workaround).
    hardware.display = {
        # Synthetic EDID generated from this modeline -> edid/homelab1800.bin.
        # Name must be <= 12 characters. Timing is the standard reduced-
        # blanking 2880x1800@60 (337.75 MHz, 16:10) used by edid-generator's
        # own Retina-MacBook-Pro sample.
        edid.modelines."homelab1800" = "337.75 2880 2928 2960 3040 1800 1803 1809 1852 +hsync -vsync";

        outputs."DP-4" = {
            edid = "homelab1800.bin";
            mode = "e"; # force the connector on even with nothing attached
        };
    };

    services.sunshine = {
        enable = true;
        # Moonlight ports: TCP 47984/47989/47990/48010, UDP 47998-48002/48010.
        openFirewall = true;

        # Capture backend: "kwin".
        # KMS capture cannot work headless: KWin never modesets the virtual
        # DP-4 connector (its CRTCs stay inactive), so no DRM plane carries a
        # framebuffer and Sunshine's KMS backend finds no capture sources.
        # The xdg-desktop-portal backend hangs waiting for a screen-cast
        # consent nobody can grant in an autologin session (lizardbyte#6080).
        # The "kwin" backend talks to KWin directly over
        # zkde_screencast_unstable_v1 + PipeWire, bypassing the portal; it
        # auto-creates a one-time permission desktop file and then needs no
        # further interaction. Verified: "[kwingrab] Found output: DP-4".
        settings.capture = "kwin";

        # Web UI CSRF check prefix-matches the browser's Origin/Referer
        # against csrf_allowed_origins; the built-in defaults only cover
        # localhost/127.0.0.1/[::1], so opening the UI by LAN IP or mDNS
        # name gets every form POST rejected ("CSRF Protection Error").
        # Comma-separated list; each entry must start with https://.
        settings.csrf_allowed_origins =
          "https://192.168.1.11:47990,https://homelab.local:47990,https://homelab:47990";

        # No CAP_SYS_ADMIN wrapper: with file capabilities the kernel sets
        # AT_SECURE and the dynamic loader ignores LD_LIBRARY_PATH, which
        # breaks NVENC's dlopen of libcuda.so.1 (see below). KWin capture
        # does not need it. (KMS's privilege helper logs one harmless
        # "Failed to gain CAP_SYS_ADMIN" per session without it.)
        capSysAdmin = false;
    };

    # NVENC: FFmpeg dlopens libcuda.so.1, which lives in /run/opengl-driver/lib
    # (from hardware.graphics / the NVIDIA driver) and is not on the default
    # loader search path. With capSysAdmin = false above, this environment
    # variable is honored and h264/hevc/av1_nvenc initialize.
    systemd.user.services.sunshine.environment.LD_LIBRARY_PATH = "/run/opengl-driver/lib";

    # Note: setting `settings.capture` makes the module pass a read-only
    # store config file to sunshine, so advanced settings are no longer
    # editable from the web UI -- that is intended. Username, password and
    # PIN pairing live in separate state files and keep working.
}
