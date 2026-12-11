# Kali Linux container exposing the official Kali MCP server
# (https://www.kali.org/tools/mcp-kali-server/) to MCP clients on the LAN.
#
# The container runs as root and hosts two processes:
#   - kali-server-mcp: executes commands, bound to 127.0.0.1:5000 (internal)
#   - kali-mcp-bridge-http.py: serves the package's MCP tool definitions
#     (client.py) over streamable HTTP on 0.0.0.0:2004, published to the LAN.
#
# OpenCode (or any MCP client) connects with:
#   mcp.kali = {
#     type = "remote";
#     url = "http://192.168.1.11:2004/mcp";
#     enabled = true;
#   };
{ pkgs, config, ... }:
let
  # Tag the image with a hash of the build context, so editing the
  # Dockerfile/scripts above changes the tag, which changes the
  # docker-kali unit and makes nixos-rebuild restart the container
  # with the new image (no manual `docker rmi` needed).
  imageName = "kali-mcp:${builtins.substring 11 32 buildCtx.outPath}";

  dockerfile = pkgs.writeText "Dockerfile" ''
    FROM kalilinux/kali-rolling
    USER root

    RUN apt-get update && apt-get install -y --no-install-recommends kali-linux-default mcp-kali-server curl && rm -rf /var/lib/apt/lists/*

    COPY kali-mcp-bridge-http.py /usr/local/bin/kali-mcp-bridge-http.py
    COPY kali-mcp-entrypoint.sh /usr/local/bin/kali-mcp-entrypoint.sh
    RUN chmod +x /usr/local/bin/kali-mcp-bridge-http.py /usr/local/bin/kali-mcp-entrypoint.sh

    EXPOSE 2004
    ENTRYPOINT ["/usr/local/bin/kali-mcp-entrypoint.sh"]
  '';

  # The mcp-kali-server package ships `mcp-server` (client.py) as a stdio MCP
  # server. This wrapper imports the same tool definitions and serves them
  # over streamable HTTP so LAN clients can connect directly. client.py is
  # located at runtime (dpkg fallback) to stay robust across package layouts.
  bridge = pkgs.writeText "kali-mcp-bridge-http.py" ''
    #!/usr/bin/env python3
    import importlib.util
    import os
    import subprocess
    import sys

    API_URL = os.environ.get("KALI_API_URL", "http://127.0.0.1:5000")
    HOST = "0.0.0.0"
    PORT = int(os.environ.get("KALI_MCP_PORT", "2004"))


    def find_client_script():
        for candidate in (
            "/usr/share/mcp-kali-server/client.py",
            "/usr/lib/mcp-kali-server/client.py",
            "/usr/libexec/mcp-kali-server/client.py",
        ):
            if os.path.isfile(candidate):
                return candidate
        try:
            listed = subprocess.run(
                ["dpkg", "-L", "mcp-kali-server"],
                capture_output=True,
                text=True,
                check=True,
            ).stdout.splitlines()
            for line in listed:
                if line.endswith("/client.py"):
                    return line
        except Exception:
            pass
        sys.exit("kali-mcp: cannot locate client.py from mcp-kali-server")


    def main():
        spec = importlib.util.spec_from_file_location("kali_mcp_client", find_client_script())
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)

        client = module.KaliToolsClient(API_URL)
        mcp = module.setup_mcp_server(client)

        # The SDK's DNS-rebinding protection only allows localhost Host
        # headers by default, rejecting LAN clients with HTTP 421. Note:
        # allowed_hosts=["*"] does NOT work as a glob in this SDK version
        # (only exact matches or "host:*" port patterns), so disable the
        # protection outright. This server is deliberately LAN-facing
        # (port published on the homelab, container-isolated).
        try:
            from mcp.server.transport_security import TransportSecuritySettings

            mcp.settings.transport_security = TransportSecuritySettings(
                enable_dns_rebinding_protection=False,
            )
            mcp.settings.host = HOST
        except Exception:
            pass

        if hasattr(mcp, "streamable_http_app"):
            import uvicorn

            # Serves MCP at the SDK's default path (/mcp).
            uvicorn.run(mcp.streamable_http_app(), host=HOST, port=PORT)
        else:
            # Older SDK: use the built-in runner (SDK default host/port).
            mcp.run(transport="streamable-http")


    if __name__ == "__main__":
        main()
  '';

  entrypoint = pkgs.writeText "kali-mcp-entrypoint.sh" ''
    #!/bin/sh
    set -eu

    # Internal command-execution API (not published to the host).
    kali-server-mcp --ip 127.0.0.1 --port 5000 &
    api_pid=$!

    # Best effort: wait for the API server before starting the bridge. The
    # bridge re-checks health per request, so a slow start is not fatal.
    attempts=0
    while [ "$attempts" -lt 30 ]; do
        if curl -sf http://127.0.0.1:5000/health >/dev/null 2>&1; then
            break
        fi
        if ! kill -0 "$api_pid" 2>/dev/null; then
            echo "kali-mcp: API server failed to start" >&2
            exit 1
        fi
        attempts=$((attempts + 1))
        sleep 1
    done

    export KALI_API_URL="http://127.0.0.1:5000"
    export KALI_MCP_PORT="2004"
    exec python3 /usr/local/bin/kali-mcp-bridge-http.py
  '';

  # NOTE: real files, not symlinks (linkFarm). Docker BuildKit does not
  # follow symlinks pointing outside the build context, which makes the
  # Dockerfile silently vanish ("open Dockerfile: no such file or directory").
  buildCtx = pkgs.runCommand "kali-mcp-build-context" { } ''
    mkdir -p $out
    cp ${dockerfile} $out/Dockerfile
    cp ${bridge} $out/kali-mcp-bridge-http.py
    cp ${entrypoint} $out/kali-mcp-entrypoint.sh
  '';
in
{
  virtualisation.docker.enable = true;

  virtualisation.oci-containers = {
    backend = "docker";
    containers.kali = {
      image = imageName;
      user = "root";
      autoStart = true;
      # Published on the LAN (see firewall.nix); MCP clients connect to
      # http://192.168.1.11:2004/mcp
      ports = [ "2004:2004" ];
      # nmap's binary carries file capabilities incl. cap_net_admin
      # (cap_net_bind_service,cap_net_admin,cap_net_raw=eip); without
      # NET_ADMIN in the bounding set, execve fails with EPERM
      # ("exec: /usr/lib/nmap/nmap: Operation not permitted").
      capabilities.NET_ADMIN = true;
    };
  };

  # Builds the image on boot/switch. Always runs `docker build`, but
  # BuildKit layer caching makes unchanged builds finish in seconds;
  # only changed layers (e.g. apt packages) are rebuilt.
  systemd.services.kali-image = {
    wantedBy = [ "multi-user.target" ];
    before = [ "docker-kali.service" ];
    requires = [ "docker.service" ];
    after = [
      "docker.service"
      "docker.socket"
      "network-online.target"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [ config.virtualisation.docker.package ];
    script = ''
      exec docker build -t ${imageName} ${buildCtx}
    '';
  };

  # Don't start the container until the image exists.
  systemd.services."docker-kali".requires = [ "kali-image.service" ];
}
