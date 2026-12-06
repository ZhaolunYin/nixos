{
    programs.vesktop = {
        enable = true;

        settings = {
            discordBranch = "stable";
            minimizeToTray = true;
            arRPC = true;
            hardwareAcceleration = true;
            checkUpdates = false;
            splashTheming = true;
        };
        vencord.settings = {
            autoUpdate = false;
            autoUpdateNotification = false;
            notifyAboutUpdates = false;
            useQuickCss = true;
            disableMinSize = true;
            frameless = false;
            transparent = false;

            enabledThemes = [ ];
            themeLinks = [
                "https://catppuccin.github.io/discord/dist/catppuccin-mocha-mauve.theme.css"
            ];

            plugins = {
                ClearURLs.enabled = true;
                FixYoutubeEmbeds.enabled = true;
                WebScreenShareFixes.enabled = true;
                MessageLogger = {
                    enabled = true;
                    logDeletes = true;
                    logEdits = true;
                    ignoreSelf = false;
                    deleteStyle = "text";
                };
                ShowHiddenChannels.enabled = true;
                PlatformIndicators.enabled = true;
                CallTimer.enabled = true;
                ImageZoom.enabled = true;
                FavoriteEmojiFirst.enabled = true;
                NoTrack.enabled = true;
                Settings.enabled = true;
                WhoReacted.enabled = true;
                ReverseImageSearch.enabled = true;
                BetterFolders.enabled = true;
                VolumeBooster.enabled = true;
                ViewIcons.enabled = true;
                SilentTyping.enabled = true;
                FakeNitro.enabled = false;
            };
        };
        vencord.useSystem = false;
    };
}
