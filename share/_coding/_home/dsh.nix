
{ pkgs, ... }:

let
  ymlFormat = pkgs.formats.yaml { };

  # Shared Basalt provider configuration.
  basaltProvider = {
    displayName = "Basalt";
    api = "openai-completions";
    baseURL = "http://192.168.1.11:2001/v1";
    apiKeyEnv = "BASALT_API_KEY";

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

  # Machine-wide Cordis patch.
  # Applies to every profile.
  cordisPatch = [
    {
      id = "llm-pi-ai";
      config = {
        providers.basalt = basaltProvider;
      };
    }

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

  # Shared environment.
  dshEnv = pkgs.writeText "dsh-env" ''
    BASALT_API_KEY=dummy
  '';

  # Profile manifests.
  webPackage = {
    name = "homelab-dsh-web";
    version = "1.0.0";
    private = true;
    dsh.profile.bundles = [
      "@deepseek-ai/dsh-base"
    ];
  };

  tuiPackage = {
    name = "homelab-dsh-tui";
    version = "1.0.0";
    private = true;
    dsh.profile.bundles = [
      "@deepseek-ai/dsh-base"
    ];
    dependencies = {
      "@dsh-tui/dsh-tui" = "latest";
    };
  };

  # Profile-specific patches.
  webPatch = [
    {
      id = "llm-pi-ai";
      config = {
        defaultProvider = "basalt";
        defaultModel = "Qwen4-35B-A3B";
      };
    }
  ];

  tuiPatch = [
    {
      id = "llm-pi-ai";
      config = {
        defaultProvider = "basalt";
        defaultModel = "Qwen4-35B-A3B";
      };
    }
  ];

in
{
  home.packages = with pkgs; [
    deepseek-harness
    nodejs
    chromium
  ];

  home.file = {
    # Global configuration.
    ".dsh/cordis.patch.yml".source =
      ymlFormat.generate "dsh-cordis-patch.yml" cordisPatch;

    ".dsh/.env".source = dshEnv;

    # Web profile.
    ".dsh/profiles/web/package.json".text =
      builtins.toJSON webPackage;

    ".dsh/profiles/web/cordis.patch.yml".source =
      ymlFormat.generate "dsh-web-patch.yml" webPatch;

    # TUI profile.
    ".dsh/profiles/tui/package.json".text =
      builtins.toJSON tuiPackage;

    ".dsh/profiles/tui/cordis.patch.yml".source =
      ymlFormat.generate "dsh-tui-patch.yml" tuiPatch;
  };
}
