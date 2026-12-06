
{ config, lib, pkgs, basalt, ... }:

let
  stateDir = "/var/lib/basalt";
  modelsDir = "${stateDir}/models";
  readyFile = "${modelsDir}/.ready";

  # Keep Basalt separate from the existing llama.cpp server.
  hostPort = 2002;
  containerPort = 2001;

  packs = [
    {
      repo = "jesdga/Qwen4-35B-A3B-Basalt";
      file = "Qwen4-35B-A3B-NVFP4.basalt";
      alias = "Qwen4-35B-A3B";
      context = 196608;
    }
    {
      repo = "jesdga/Qwen3.8-Flash-Next-Basalt";
      file = "Qwen3.8-FN-NVFP4-DQ6_K.basalt";
      alias = "qwen3.8-flash-next";
      context = 131072;
    }
  ];

  imageHash = builtins.substring 0 12 (
    builtins.hashString "sha256" (toString basalt)
  );

  imageTag = "localhost/basalt:0.7.0-${imageHash}";

  # Fully qualify the CUDA base image so Docker does not need
  # Podman's unqualified-image registry resolution.
  patchedBasalt = pkgs.runCommand "basalt-docker-source" {} ''
    cp -r ${basalt} "$out"
    chmod -R u+w "$out"

    substituteInPlace "$out/Dockerfile" \
      --replace-fail \
      'FROM nvidia/cuda:' \
      'FROM docker.io/nvidia/cuda:'
  '';

  basaltConfig = pkgs.writeText "basalt_config.json" (
    builtins.toJSON {
      version = 2;

      models = map (pack: {
        name = pack.alias;
        path = "/models/${pack.file}";
        gpu = "0";
        kv = "int8";
        max-context = pack.context;
      }) packs;

      engine = {
        resident-experts = true;
      };

      server = {
        host = "0.0.0.0";
        port = containerPort;
      };

      totals-file = "/data/totals.json";
    }
  );

  modelDownloads = lib.concatMapStringsSep "\n" (pack: ''
    destination="${modelsDir}/${pack.file}"

    if [ ! -s "$destination" ]; then
      echo "Downloading ${pack.file}"

      ${pkgs.curl}/bin/curl \
        --fail \
        --location \
        --retry 5 \
        --retry-delay 5 \
        "https://huggingface.co/${pack.repo}/resolve/main/${pack.file}" \
        --output "$destination.tmp"

      mv "$destination.tmp" "$destination"
    else
      echo "Already downloaded: ${pack.file}"
    fi
  '') packs;

in
{
  # ------------------------------------------------------------
  # Docker and NVIDIA
  # ------------------------------------------------------------

  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;

    daemon.settings = {
      features.cdi = true;
    };
  };

  hardware.nvidia-container-toolkit.enable = true;

  # ------------------------------------------------------------
  # Directories
  # ------------------------------------------------------------

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0755 root root -"
    "d ${modelsDir} 0755 root root -"
  ];

  # ------------------------------------------------------------
  # Download models
  # ------------------------------------------------------------

  systemd.services.basalt-pull-models = {
    description = "Download Basalt model files";

    wantedBy = [ "multi-user.target" ];

    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    before = [ "docker-basalt.service" ];

    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Group = "root";
      StateDirectory = "basalt";
      StateDirectoryMode = "0755";
    };

    path = [
      pkgs.curl
      pkgs.coreutils
    ];

    script = ''
      set -euo pipefail

      mkdir -p "${modelsDir}"
      rm -f "${readyFile}"

      ${modelDownloads}

      touch "${readyFile}"
      echo "All Basalt models are available."
    '';
  };

  # ------------------------------------------------------------
  # Build Docker image
  # ------------------------------------------------------------

  systemd.services.basalt-image = {
    description = "Build Basalt Docker image";

    wantedBy = [ "multi-user.target" ];

    wants = [
      "network-online.target"
      "docker.service"
    ];

    requires = [ "docker.service" ];

    after = [
      "network-online.target"
      "docker.service"
    ];

    before = [ "docker-basalt.service" ];

    path = [
      pkgs.docker
    ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      set -euo pipefail

      if docker image inspect "${imageTag}" >/dev/null 2>&1; then
        echo "Basalt image already exists: ${imageTag}"
        exit 0
      fi

      docker build \
        --build-arg BASALT_MODELS=qwen4exp \
        --tag "${imageTag}" \
        "${patchedBasalt}"
    '';
  };

  # ------------------------------------------------------------
  # Basalt container
  # ------------------------------------------------------------

  virtualisation.oci-containers = {
    backend = "docker";

    containers.basalt = {
      image = imageTag;
      pull = "never";
      autoStart = true;

      volumes = [
        "${stateDir}:/data"
        "${modelsDir}:/models:ro"
        "${basaltConfig}:/data/basalt_config.json:ro"
      ];

      ports = [
        "0.0.0.0:${toString hostPort}:${toString containerPort}"
      ];

      extraOptions = [
        "--device=nvidia.com/gpu=all"
        "--cap-add=IPC_LOCK"
        "--ulimit=memlock=-1:-1"
      ];
    };
  };

  # ------------------------------------------------------------
  # Container service dependencies
  # ------------------------------------------------------------

  systemd.services.docker-basalt = {
    requires = [
      "docker.service"
      "basalt-image.service"
      "basalt-pull-models.service"
      "nvidia-container-toolkit-cdi-generator.service"
    ];

    after = [
      "docker.service"
      "basalt-image.service"
      "basalt-pull-models.service"
      "nvidia-container-toolkit-cdi-generator.service"
    ];

    unitConfig.ConditionPathExists = readyFile;
  };
}
