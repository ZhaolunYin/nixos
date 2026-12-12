
{ pkgs, ... }:

let
  ymlFormat = pkgs.formats.yaml { };

  # Machine-wide Cordis patch: shared by every DSH profile.
  cordisPatch = [
    {
      insert = [
        {
          id = "mcp-playwright";
          name = "@deepseek-ai/dsh-mcp-client";
          config = {
            serverName = "playwright";
            transport = "stdio";
            command = "${pkgs.nodejs}/bin/npx";
            args = [
              "-y"
              "@playwright/mcp@latest"
              "--executable-path"
              "${pkgs.chromium}/bin/chromium"
              "--isolated"
              "--no-sandbox"
            ];
          };
        }
      ];
    }
  ];

  # Dynamic provider configuration.
  settings = {
    "llm-pi-ai" = {
      providers.basalt = {
        displayName = "Basalt";
        api = "openai-completions";
        baseURL = "http://192.168.1.11:2001/v1";
        apiKey = "dummy";

        models = [
          {
            id = "Qwen4-35B-A3B";
            name = "Qwen4 35B A3B";
            contextWindow = 262144;
            input = [ "text" "image" ];
          }
          {
            id = "qwen4-35B-A3B-MXFP8";
            name = "Qwen4 35B A3B MXFP8";
            contextWindow = 262144;
            input = [ "text" "image" ];
          }
          {
            id = "qwen3.8-flash-next";
            name = "Qwen3.8 Flash Next";
            contextWindow = 131072;
          }
          {
            id = "qwen4-35B-a3b-uncensored";
            name = "Qwen4 35B A3B Uncensored";
            contextWindow = 262144;
            input = [ "text" "image" ];
          }
        ];
      };
    };
  };

in
{
  home.packages = with pkgs; [
    deepseek-harness
    nodejs
    chromium
  ];

  home.file = {
    ".dsh/cordis.patch.yml".source =
      ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;

    ".dsh/settings.yaml".source =
      ymlFormat.generate "dsh-settings.yml" settings;
  };
}
