{ pkgs, ... }:
let
    jsonFormat = pkgs.formats.json { };

    settings = {
        defaultThinkingLevel = "high";
        packages = [
            "npm:pi-token-speed"
            "npm:pi-tool-display"

            "npm:@juicesharp/rpiv-ask-user-question"
            "npm:@narumitw/pi-plan-mode"
            "npm:@narumitw/pi-btw"
            "npm:@narumitw/pi-progress"
            "npm:@jerryan/pi-subagent-lite"

            "npm:@sting8k/pi-vcc"
            "npm:pi-searxng"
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
            ];
        };
    };

    searxng = {
        searxngUrl = "http://192.168.1.11:2002";
        timeoutMs = 30000;
        maxResults = 10;
    };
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
    };
}
