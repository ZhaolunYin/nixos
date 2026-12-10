{ pkgs, ... }:
let
    jsonFormat = pkgs.formats.json { };

    settings = {
        defaultThinkingLevel = "high";
        packages = [
            # Interface
            "npm:pi-token-speed"
            "npm:pi-tool-display"
            # Planning and interaction
            "npm:@juicesharp/rpiv-ask-user-question"
            "npm:@juicesharp/rpiv-todo"
            "npm:@narumitw/pi-plan-mode"
            "npm:@narumitw/pi-btw"
            "npm:@narumitw/pi-progress"
            "npm:@sting8k/pi-vcc"
            # Multi-agent
            "npm:pi-subagents"
            "npm:pi-interactive-shell"
            # Code intelligence
            "npm:@harms-haus/pi-lens"
            "npm:@nicknisi/pi-ast-grep"
            # Research
            "npm:pi-searxng"
            # Browser
            # "npm:pi-playwright"
        ];
    };

    models = {
        providers.basalt = {
            baseUrl = "http://192.168.1.11:2001/v1";
            api = "openai-completions";
            apiKey = "dummy";
            models = [
                {
                    id = "Qwen4-35B-A3B";
                    name = "Qwen4 35B A3B (basalt)";
                    contextWindow = 262144;
                    input = [ "text" "image" ];
                }
                {
                    id = "qwen3.8-flash-next";
                    name = "Qwen3.8 Flash Next (basalt)";
                    contextWindow = 131072;
                }
                {
                    id = "qwen4-35B-a3b-uncensored";
                    name = "Qwen4 35B A3B Uncensored (basalt)";
                    contextWindow = 262144;
                }
            ];
        };
    };

    searxng = {
        searxngUrl = "http://192.168.1.11:2002";
        timeoutMs = 30000;
        maxResults = 10;
    };

    mcp = {
        mcpServers.playwright = {
            command = "npx";
            args = [
                "-y" "@playwright/mcp@latest"
                "--executable-path" "${pkgs.chromium}/bin/chromium"
                "--isolated"
                "--no-sandbox"
            ];
        };
    };
    # Playwright's downloaded browsers are FHS binaries and cannot find their
    # libraries on NixOS, so drive nixpkgs' patched Chromium instead. The store
    # path is registered as a reference of the generated file below, and Nix
    # rewrites that file on every rebuild, so it never goes stale.
    /*
    playwright = {
        browser = {
            browserName = "chromium";
            launchOptions = {
                executablePath = "${pkgs.chromium}/bin/chromium";
                chromiumSandbox = false;
            };
        };
    };
    */
in
{
    home.packages = with pkgs; [
        pi-coding-agent
        nodejs
    ];

    home.file = {
        ".pi/agent/settings.json".source = jsonFormat.generate "pi-settings.json" settings;
        ".pi/agent/models.json".source = jsonFormat.generate "pi-models.json" models;
        ".pi/searxng.json".source = jsonFormat.generate "pi-searxng.json" searxng;
        ".pi/agent/mcp.json".source = jsonFormat.generate "pi-mcp.json" mcp;
        # ".playwright/cli.config.json".text = builtins.toJSON playwright;
    };
}
