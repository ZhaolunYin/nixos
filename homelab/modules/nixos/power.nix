{
    networking.networkmanager.wifi.powersave = false;

    powerManagement = {
        enable = true;
        cpuFreqGovernor = "performance";
        powertop.enable = false;
    };

    systemd.sleep.settings.Sleep = {
        AllowSuspend = "no";
        AllowHibernation = "no";
        AllowHybridSleep = "no";
        AllowSuspendThenHibernate = "no";
    };

    services.tlp.enable = false;
    services.auto-cpufreq.enable = false;
}
