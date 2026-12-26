{
  config,
  lib,
  pkgs,
  ...
}:
with lib; let
  cfg = config.my.forgejo;
  exe = lib.getExe config.services.forgejo.package;

  # `forgejo admin auth add-oauth` fetches the discovery document, so syncing
  # the (DB-backed) auth source on every start also validates that Authelia is
  # reachable before the web service starts; a failure fails preStart and
  # systemd retries. The CLI only takes --secret inline (no *_FILE flag), so
  # the sops files are read into shell variables: the values are visible in
  # /proc/<pid>/cmdline for the few seconds preStart runs (local users only).
  # Login restriction: only users whose `groups` claim contains the allowed
  # group may sign in via this source. Local-password login is unaffected.
  requiredClaimArgs = optionalString (cfg.oidc.allowedGroup != null)
    "--required-claim-name=groups --required-claim-value=${cfg.oidc.allowedGroup}";

  oidcScript = optionalString cfg.oidc.enable ''
    OIDC_CLIENT_SECRET="$(cat ${cfg.oidc.clientSecretFile})"
    AUTH_SOURCE_ID="$(${exe} admin auth list | ${pkgs.gawk}/bin/awk '$2 == "${cfg.oidc.sourceName}" { print $1; exit }')"
    AUTH_ARGS="--name=${cfg.oidc.sourceName} --key=${cfg.oidc.clientId} --secret=$OIDC_CLIENT_SECRET --auto-discover-url=${cfg.oidc.discoveryUrl} ${concatMapStringsSep " " (scope: "--scopes=${scope}") cfg.oidc.scopes} ${requiredClaimArgs}"
    if [ -n "$AUTH_SOURCE_ID" ]; then
      ${exe} admin auth update-oauth --id="$AUTH_SOURCE_ID" $AUTH_ARGS
    else
      ${exe} admin auth add-oauth --provider=openidConnect $AUTH_ARGS
    fi
    unset OIDC_CLIENT_SECRET AUTH_SOURCE_ID AUTH_ARGS
  '';

  # Create-only bootstrap admin (local break-glass login, e.g. if Authelia is
  # down). Rotating the password afterwards is deliberately not declarative:
  # use `forgejo admin user change-password` or the admin UI.
  adminScript = optionalString (cfg.admin.passwordFile != null) ''
    if ! ${exe} admin user list | ${pkgs.gawk}/bin/awk '$2 == "${cfg.admin.username}" { found=1 } END { exit(found ? 0 : 1) }'; then
      ${exe} admin user create --username=${cfg.admin.username} --email=${cfg.admin.email} --password="$(cat ${cfg.admin.passwordFile})" --admin --must-change-password=false
    fi
  '';
in {
  options.my.forgejo = {
    enable = mkEnableOption "Forgejo (tailnet-only, behind host nginx, Authelia OIDC)";

    package = mkPackageOption pkgs "forgejo" {
      extraDescription = "Mainline forgejo, not the forgejo-lts package upstream defaults to.";
    };

    dataDir = mkOption {
      type = types.str;
      description = "Forgejo state dir (service data; DB, repos, LFS, config all live under it).";
      default = "/srv/array0/services/forgejo";
    };

    domain = mkOption {
      type = types.str;
      description = ''
        External hostname Forgejo is served on (e.g. forgejo.<domain> whose
        DNS A record points at this host's tailnet IP, like lldap/calibre).
        Used for ROOT_URL, the auth-source callback
        (https://<domain>/user/oauth2/<oidc.sourceName>/callback) and the
        nginx serverName.
      '';
    };

    httpPort = mkOption {
      type = types.port;
      description = "Loopback port Forgejo listens on behind nginx. Never binds non-loopback.";
      default = 3000;
    };

    sshPort = mkOption {
      type = types.port;
      description = ''
        Port for Forgejo's built-in SSH server (git-over-SSH), both the
        listen port and the port advertised in clone URLs. Must differ
        from the host sshd's port (22), which does not know about
        Forgejo account keys. The SSH user is the service OS user
        ("forgejo"), not "git".
      '';
      default = 2222;
    };

    sslCertificate = mkOption {
      type = types.str;
      description = "TLS certificate for the nginx vhost (host passes the LE wildcard on oak-1).";
      default = "/var/lib/tailscale-tls/cert.crt";
    };

    sslCertificateKey = mkOption {
      type = types.str;
      description = "TLS key for the nginx vhost.";
      default = "/var/lib/tailscale-tls/key.key";
    };

    admin = {
      username = mkOption {
        type = types.str;
        description = ''
          Bootstrap local admin username, created on first start if absent.
          Must not be a Forgejo-reserved name (e.g. "admin" is rejected at
          user creation, which fails preStart).
        '';
        default = "forgejo-admin";
      };

      email = mkOption {
        type = types.str;
        description = "Bootstrap local admin email.";
        default = "no_reply@${cfg.domain}";
      };

      passwordFile = mkOption {
        type = types.nullOr types.path;
        description = ''
          SOPS-decrypted bootstrap admin password. If null, no local admin is
          created (first OIDC user is a regular user; promote via admin UI/CLI).
        '';
        default = null;
      };
    };

    oidc = {
      enable = mkEnableOption ''
        Authelia OIDC login. Requires the matching client registered on the
        Authelia side (see my.nps in nps.nix for oak-1), sharing the same
        client secret. The Forgejo auth source is synced declaratively from
        these options on every start (forgejo admin auth add/update-oauth).
      '';

      sourceName = mkOption {
        type = types.str;
        description = ''
          Forgejo auth source name (no spaces; used to look the source up in
          `admin auth list`). Determines the callback path
          /user/oauth2/<sourceName>/callback, which must match the Authelia
          client's redirect_uri.
        '';
        default = "authelia";
      };

      clientId = mkOption {
        type = types.str;
        description = "OIDC client ID (must match the Authelia client registration).";
        default = "forgejo";
      };

      clientSecretFile = mkOption {
        type = types.path;
        description = ''
          File with the plaintext OIDC client secret (same value that
          Authelia hashes into its config). Read by the forgejo preStart.
        '';
      };

      discoveryUrl = mkOption {
        type = types.str;
        description = "OIDC discovery URL, e.g. https://authelia.<domain>/.well-known/openid-configuration.";
      };

      scopes = mkOption {
        type = types.listOf types.str;
        description = "OIDC scopes requested from Authelia (must be granted to the client).";
        default = ["openid" "email" "profile" "groups"];
      };

      allowedGroup = mkOption {
        type = types.nullOr types.str;
        description = ''
          If set, restrict OIDC login to users whose `groups` claim contains
          this group (e.g. an LLDAP group provisioned via Authelia), enforced
          with --required-claim-name=groups --required-claim-value=<group> on
          the Forgejo auth source. Null means any authenticated user may log
          in. Does not affect local-password (break-glass admin) login.
        '';
        default = null;
      };
    };

    githubMirrors = {
      enable = mkEnableOption ''
        Daily reconciliation of a GitHub user's public repos into a Forgejo
        organization as pull mirrors (Forgejo-native mirroring, git data
        only). A systemd timer runs a sync as `user`, using that user's
        existing fj login for Forgejo API auth; GitHub is queried
        unauthenticated, so only public repos are mirrored. Existing mirrors
        are left alone (Forgejo pulls them on `mirrorInterval`); repos that
        vanish from GitHub are reported, not deleted.
      '';

      sourceOwner = mkOption {
        type = types.str;
        description = "GitHub user whose public repositories are mirrored.";
        default = "nikolarobottesla";
      };

      targetOrg = mkOption {
        type = types.str;
        description = "Forgejo organization the pull mirrors are created in.";
        default = "github-mirrors";
      };

      mirrorInterval = mkOption {
        type = types.str;
        description = "Forgejo mirror_interval for created mirrors (Go duration string).";
        default = "24h";
      };

      includeForks = mkOption {
        type = types.bool;
        description = "Also mirror repositories that are forks on GitHub (subject to forkMaxSizeKB when set).";
        default = false;
      };

      forkMaxSizeKB = mkOption {
        type = types.nullOr types.int;
        description = ''
          If set and includeForks is enabled, only mirror forks whose
          GitHub-reported size (KB, 1024-byte units) is <= this value.
          Null means no size limit for forks. Does not apply to non-forks.
        '';
        default = null;
      };

      includeArchived = mkOption {
        type = types.bool;
        description = "Also mirror archived repositories on GitHub.";
        default = true;
      };

      calendar = mkOption {
        type = types.str;
        description = "systemd OnCalendar schedule for reconciliation runs.";
        default = "daily";
      };

      user = mkOption {
        type = types.str;
        description = ''
          OS user the sync service runs as. Uses this user's fj login token
          (~/.local/share/forgejo-cli/keys.json) for Forgejo API calls.
        '';
        default = "deer";
      };
    };
  };

  config = mkIf cfg.enable {
    services.forgejo = {
      enable = true;
      package = cfg.package;
      stateDir = cfg.dataDir;
      database.type = "sqlite3";
      lfs.enable = true;

      settings = mkMerge [
        {
          server = {
            DOMAIN = cfg.domain;
            ROOT_URL = "https://${cfg.domain}/";
            HTTP_ADDR = "127.0.0.1";
            HTTP_PORT = cfg.httpPort;

            # Built-in SSH server for git-over-SSH. Keys added to a Forgejo
            # account in the web UI are only honoured here; the host sshd
            # (port 22, occupied) knows nothing about them. SSH_LISTEN_PORT
            # is where it binds; SSH_PORT is the port advertised in clone
            # URLs (same value here — no NAT/proxy in between).
            START_SSH_SERVER = true;
            SSH_LISTEN_PORT = cfg.sshPort;
            SSH_PORT = cfg.sshPort;
            SSH_DOMAIN = cfg.domain;
          };

          # TLS is terminated by nginx, so cookies must be Secure.
          session.COOKIE_SECURE = true;

          service = {
            # Local self-registration off; registration only via the external
            # (OIDC) source below, with auto-created accounts. Internal
            # sign-in stays on for the bootstrap/break-glass admin.
            DISABLE_REGISTRATION = false;
            ALLOW_ONLY_EXTERNAL_REGISTRATION = true;
            SHOW_REGISTRATION_BUTTON = false;
            REQUIRE_SIGNIN_VIEW = true;
            ENABLE_INTERNAL_SIGNIN = true;
          };

          # Generic (URL-based) OpenID is not used; the OAuth2 source is the
          # only external sign-in/registration path.
          openid = {
            ENABLE_OPENID_SIGNIN = false;
            ENABLE_OPENID_SIGNUP = false;
          };
        }
        (mkIf cfg.oidc.enable {
          # USERNAME left at its default ("nickname", which falls back to
          # the preferred_username claim for OIDC providers).
          oauth2_client = {
            ENABLE_AUTO_REGISTRATION = true;
          };
        })
      ];
    };

    # Runs after upstream's preStart (migrate + hooks), before `web` starts.
    systemd.services.forgejo.preStart = mkAfter (oidcScript + adminScript);

    # Tailnet-facing listener: host nginx terminates TLS on *:443 (SNI
    # serverName cfg.domain; its DNS A record points at the tailnet IP, like
    # the lldap/calibre vhosts) and proxies to the loopback-only HTTP
    # service. (The built-in SSH server above binds cfg.sshPort separately;
    # no firewall opening is added for it, so like the *:443 tailnet vhosts
    # it stays off the LAN.)
    services.nginx.enable = true;
    services.nginx.virtualHosts."forgejo-tailnet" = {
      serverName = cfg.domain;
      addSSL = true;
      listen = [
        {
          addr = "*";
          port = 443;
          ssl = true;
        }
        {
          addr = "[::0]";
          port = 443;
          ssl = true;
        }
      ];
      sslCertificate = cfg.sslCertificate;
      sslCertificateKey = cfg.sslCertificateKey;
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString cfg.httpPort}";
        proxyWebsockets = true;
        extraConfig = ''
          # git pushes / LFS uploads over HTTPS can exceed nginx's 1m default.
          client_max_body_size 0;
          proxy_set_header Host $host;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto https;
          proxy_set_header X-Real-IP $remote_addr;
        '';
      };
    };

    # Daily reconciliation (dynamic discovery): create Forgejo pull mirrors
    # for any public GitHub repos of githubMirrors.sourceOwner that are not
    # in githubMirrors.targetOrg yet. Runs as githubMirrors.user using their
    # fj login token; GitHub is treated as unauthenticated (public repos).
    # Forgejo's own mirror cron does the daily pulling thereafter.
    systemd.services.forgejo-github-mirrors-sync = mkIf cfg.githubMirrors.enable {
        description = "Reconcile public GitHub repos into Forgejo org ${cfg.githubMirrors.targetOrg} as pull mirrors";
        after = ["network-online.target"];
        wants = ["network-online.target"];
        script = ''
          CURL=${pkgs.curl}/bin/curl
          JQ=${pkgs.jq}/bin/jq
          FJ_KEYS="$HOME/.local/share/forgejo-cli/keys.json"
          API="http://127.0.0.1:${toString cfg.httpPort}/api/v1"
          ORG="${cfg.githubMirrors.targetOrg}"
          OWNER="${cfg.githubMirrors.sourceOwner}"
          INTERVAL="${cfg.githubMirrors.mirrorInterval}"

          "$JQ" -e --arg h "${cfg.domain}" '.hosts[$h].token' "$FJ_KEYS" >/dev/null 2>&1 || {
            echo "no fj login token for ${cfg.domain} in $FJ_KEYS (run as ${cfg.githubMirrors.user}: fj auth add-token)" >&2
            exit 1
          }
          FJ_TOKEN=$("$JQ" -r --arg h "${cfg.domain}" '.hosts[$h].token' "$FJ_KEYS")

          WORKLIST=$(mktemp)
          FORGEJOLIST=$(mktemp)
          trap 'rm -f "$WORKLIST" "$FORGEJOLIST"' EXIT
          failures=0

          page=1
          while :; do
            repos=$("$CURL" -fsSL -H "Accept: application/vnd.github+json" -H "User-Agent: forgejo-github-mirrors-sync" "https://api.github.com/users/$OWNER/repos?type=owner&per_page=100&page=$page") || {
              echo "failed to list GitHub repos for $OWNER (page $page)" >&2
              exit 1
            }
            [ "$(printf '%s' "$repos" | "$JQ" 'length')" = "0" ] && break
            names=$(printf '%s' "$repos" | "$JQ" -r --argjson forks ${boolToString cfg.githubMirrors.includeForks} --argjson maxForkSize ${if cfg.githubMirrors.forkMaxSizeKB == null then "null" else toString cfg.githubMirrors.forkMaxSizeKB} --argjson arch ${boolToString cfg.githubMirrors.includeArchived} '.[] | select(((.fork == false) or ($forks and ($maxForkSize == null or .size <= $maxForkSize))) and ($arch or .archived == false)) | .name')
            for repo in $names; do
              echo "$repo" >> "$WORKLIST"
              code=$("$CURL" -s -o /dev/null -w '%{http_code}' -H "Authorization: token $FJ_TOKEN" "$API/repos/$ORG/$repo")
              case "$code" in
                200) echo "exists: $repo" ;;
                404)
                  echo "creating pull mirror: $repo"
                  payload=$("$JQ" -n --arg owner "$OWNER" --arg org "$ORG" --arg repo "$repo" --arg interval "$INTERVAL" '{service:"git", clone_addr:("https://github.com/" + $owner + "/" + $repo + ".git"), lfs_endpoint:("https://github.com/" + $owner + "/" + $repo + ".git/info/lfs"), repo_owner:$org, repo_name:$repo, mirror:true, mirror_interval:$interval, private:false, lfs:true}')
                  resp=$(mktemp)
                  http=$("$CURL" -s -o "$resp" -w '%{http_code}' -X POST -H "Authorization: token $FJ_TOKEN" -H 'Content-Type: application/json' -d "$payload" "$API/repos/migrate")
                  if [ "$http" = "201" ]; then
                    echo "created: $repo"
                  else
                    echo "FAILED creating mirror for $repo (HTTP $http): $(cat "$resp")" >&2
                    failures=$((failures + 1))
                  fi
                  rm -f "$resp"
                  ;;
                *) echo "unexpected HTTP $code checking $repo" >&2; failures=$((failures + 1)) ;;
              esac
            done
            page=$((page + 1))
          done

          # Report Forgejo org repos with no GitHub counterpart (left in place).
          page=1
          while :; do
            orgrepos=$("$CURL" -fsSL -H "Authorization: token $FJ_TOKEN" "$API/orgs/$ORG/repos?limit=100&page=$page" 2>/dev/null) || break
            [ "$(printf '%s' "$orgrepos" | "$JQ" 'length')" = "0" ] && break
            printf '%s\n' "$orgrepos" | "$JQ" -r '.[].name' >> "$FORGEJOLIST"
            page=$((page + 1))
          done
          stale=$(comm -13 <(sort -u "$WORKLIST") <(sort -u "$FORGEJOLIST"))
          if [ -n "$stale" ]; then
            echo "in $ORG but no longer on GitHub (left in place):" >&2
            printf '%s\n' "$stale" >&2
          fi

          if [ "$failures" -gt 0 ]; then
            echo "forgejo-github-mirrors-sync: $failures failure(s)" >&2
            exit 1
          fi
          echo "forgejo-github-mirrors-sync: complete"
        '';
        serviceConfig = {
          Type = "oneshot";
          User = cfg.githubMirrors.user;
          Environment = ["HOME=/home/${cfg.githubMirrors.user}"];
        };
    };

    systemd.timers = mkIf cfg.githubMirrors.enable {
      forgejo-github-mirrors-sync = {
        wantedBy = ["timers.target"];
        timerConfig = {
          OnCalendar = cfg.githubMirrors.calendar;
          RandomizedDelaySec = "2h";
          Persistent = true;
          Unit = "forgejo-github-mirrors-sync.service";
        };
      };
    };
  };
}
