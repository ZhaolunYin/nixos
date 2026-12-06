
{
  pkgs,
  lib,
  basalt,
  ...
}:

let
  stateDir = "/var/lib/basalt";
  modelsDir = "${stateDir}/models";
  readyFile = "${modelsDir}/.ready";

  containerService = "podman-basalt";
  imageBuildService = "basalt-image";

  # Pin the source through flake.lock.
  basaltVersion = "0.7.0";
  sourceHash = builtins.substring 0 12 (
    builtins.hashString "sha256" "${basalt}"
  );

  imageTag = "localhost/basalt:${basaltVersion}-${sourceHash}";

  # Model sizes are approximate.
  # Qwen4: 43 GiB; QFN: 122 GiB.
  packs = [
    {
      repo = "jesdga/Qwen4-35B-A3B-Basalt";
      file = "Qwen4-35B-A3B-NVFP4.basalt";
      alias = "Qwen4-35B-A3B";
      context = 196608;
      expectedBytes = 46200000000;
      revision = "main";
    }
    {
      repo = "jesdga/Qwen3.8-Flash-Next-Basalt";
      file = "Qwen3.8-FN-NVFP4-DQ6_K.basalt";
      alias = "qwen3.8-flash-next";
      context = 131072;
      expectedBytes = 131000000000;
      revision = "main";
    }
  ];

  serverConfig = builtins.toJSON {
    version = 2;

    models = map (p: {
      inherit (p) alias;
      model = "/models/${p.file}";
      gpu = "0";
      kv = "int8";
      max-context = p.context;
      idle-sleep = 3600;
    }) packs;

    engine = {
      resident-experts = true;
    };

    server = {
      host = "0.0.0.0";
      port = 2002;
      totals-file = "/data/totals.json";
    };
  };

  configFile = pkgs.writeText "basalt_config.json" serverConfig;

  hf = "${pkgs.python3Packages.huggingface-hub}/bin/hf";

  pullModels = pkgs.writeShellScriptBin "basalt-pull-models" ''
    set -euo pipefail

    mkdir -p ${modelsDir}

    # Require 190 GiB free for the two packs plus download overhead.
    available=$(${pkgs.coreutils}/bin/df \
      --output=avail -B1 ${stateDir} | ${pkgs.coreutils}/bin/tail -n1)

    required=$((190 * 1024 * 1024 * 1024))

    if (( available < required )); then
      echo "Insufficient free space in ${stateDir}"
      echo "Available: $((available / 1024 / 1024 / 1024)) GiB"
      echo "Required: 190 GiB"
      exit 1
    fi

    # Do not modify files while the inference engine has them open.
    ${pkgs.systemd}/bin/systemctl stop ${containerService}.service || true

    rm -f ${readyFile}

    ${lib.concatMapStringsSep "\n" (p: ''
      echo "Downloading ${p.repo}/${p.file}"

      ${hf} download \
        ${lib.escapeShellArg p.repo} \
        ${lib.escapeShellArg p.file} \
        --revision ${lib.escapeShellArg p.revision} \
        --local-dir ${modelsDir}

      file="${modelsDir}/${p.file}"

      if [ ! -s "$file" ]; then
        echo "Missing or empty model: $file"
        exit 1
      fi

      actual=$(${pkgs.coreutils}/bin/stat -c %s "$file")

      if (( actual != ${toString p.expectedBytes} )); then
        echo "Unexpected file size for $file"
        echo "Expected: ${toString p.expectedBytes}"
        echo "Actual: $actual"
        exit 1
      fi
    '') packs}

    # Publish readiness only after every pack has passed validation.
    touch ${readyFile}

    echo "All Basalt models are ready."

    ${pkgs.systemd}/bin/systemctl start ${containerService}.service
  '';

in
{
  virtualisation.podman.enable = true;

  hardware.nvidia-container-toolkit.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";

    containers.basalt = {
      image = imageTag;
      pull = "never";
      autoStart = true;

      volumes = [
        "${stateDir}:/data"
        "${modelsDir}:/models:ro"
        "${configFile}:/data/basalt_config.json:ro"
      ];

      # Keep the existing llama.cpp port 2001.
      # Only expose Basalt locally; use Caddy for remote access.
      ports = [
        "127.0.0.1:2002:2002"
      ];

      devices = [
        "nvidia.com/gpu=all"
      ];

      extraOptions = [
        "--cap-add=IPC_LOCK"
        "--ulimit=memlock=-1:-1"
      ];
    };
  };

  # Build the image once per pinned source revision.
  systemd.services.${imageBuildService} = {
    description = "Build Basalt CUDA container image";

    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    before = [ "${containerService}.service" ];

    path = [ pkgs.podman ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      if ${pkgs.podman}/bin/podman image exists ${lib.escapeShellArg imageTag}; then
        echo "Basalt image already exists: ${imageTag}"
        exit 0
      fi

      exec ${pkgs.podman}/bin/podman build \
        --build-arg BASALT_MODELS=qwen4exp \
        --tag ${lib.escapeShellArg imageTag} \
        ${basalt}
    '';
  };

  # Extend the NixOS-generated Podman unit.
  systemd.services.${containerService} = {
    requires = [
      "${imageBuildService}.service"
      "nvidia-container-toolkit-cdi-generator.service"
    ];

    after = [
      "${imageBuildService}.service"
      "nvidia-container-toolkit-cdi-generator.service"
    ];

    serviceConfig = {
      StateDirectory = "basalt";

      # A single condition: both models must have been provisioned.
      ConditionPathExists = readyFile;
    };
  };

  environment.systemPackages = [
    pullModels
  ];
}
