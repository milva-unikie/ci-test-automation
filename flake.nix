{
  description = "A flake for for running Robot Framework tests";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    flake-utils.url = "github:numtide/flake-utils";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      git-hooks,
    }:
    let
      systems = with flake-utils.lib.system; [
        x86_64-linux
        aarch64-linux
      ];
    in
    flake-utils.lib.eachSystem systems (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        callPythonPackage = pkgs.python3Packages.callPackage;
        robotframework-robocop = pkgs.robotframework-robocop;
        pre-commit-check = git-hooks.lib.${system}.run {
          src = ./.;
          hooks = {
            robocop = {
              enable = true;
              name = "Robocop";
              entry = "${./githooks/check-robocop.sh}";
              extraPackages = [ robotframework-robocop ];
              files = "\\.(robot|resource)$";
              pass_filenames = true;
            };
          };
        };
      in
      {
        checks.pre-commit = pre-commit-check;

        packages = rec {
          drcontrol = callPythonPackage ./drcontrol/drcontrol.nix { };

          robotframework-retryfailed = callPythonPackage ./pkgs/robotframework-retryfailed { };
          robotframework-seriallibrary = callPythonPackage ./pkgs/robotframework-seriallibrary { };
          robotframework-advancedlogging = callPythonPackage ./pkgs/robotframework-advancedlogging { };
          robotframework-debuglibrary = callPythonPackage ./pkgs/robotframework-debuglibrary { };

          KMTronic = pkgs.callPackage ./KMTronic { };
          ghaf-robot = pkgs.callPackage ./pkgs/ghaf-robot {
            inherit
              robotframework-advancedlogging
              robotframework-retryfailed
              robotframework-seriallibrary
              robotframework-debuglibrary
              ;
          };
          default = ghaf-robot;

          nightly-analyze = pkgs.callPackage ./pkgs/nightly-analyze { };
        };

        # Development shell
        devShell = pkgs.mkShell {
          buildInputs = (with pkgs; [
            file
            grafana-loki
            imagemagick
            ffmpeg
            iperf
            sshpass
            usbutils

            (python3.withPackages (
              ps:
              (with ps; [
                robotframework
                requests
                jinja2
                robotframework-sshlibrary
                pyserial
                pytz
                pandas
                pyscreeze
                pytesseract
                opencv4
                paramiko
                evdev
                matplotlib
                rapidfuzz
              ])
              ++ (with self.packages.${system}; [
                robotframework-retryfailed
                robotframework-seriallibrary
                robotframework-advancedlogging
                robotframework-debuglibrary
                KMTronic
              ])
            ))
          ]) ++ [ robotframework-robocop self.packages.${system}.drcontrol ] ++ pre-commit-check.enabledPackages;

          shellHook = pre-commit-check.shellHook + ''
            export PYTHONPATH="${./Robot-Framework}''${PYTHONPATH:+:$PYTHONPATH}"

            _robocop_default_path() {
              local repo_root
              repo_root=$(git rev-parse --show-toplevel) || return $?
              printf '%s/Robot-Framework\n' "$repo_root"
            }

            robocop-check() {
              if (($# == 0)); then
                local default_path
                default_path=$(_robocop_default_path) || return $?
                set -- "$default_path"
              fi

              local status=0
              robocop format --check --diff "$@" || status=$?
              robocop check --silent "$@" || {
                status=$?
                robocop check --diff "$@" || status=$?
              }
              return "$status"
            }

            robocop-fix() {
              if (($# == 0)); then
                local default_path
                default_path=$(_robocop_default_path) || return $?
                set -- "$default_path"
              fi

              robocop format --overwrite "$@" &&
                robocop check --fix "$@"
            }

            if [ -x ./githooks/install-git-hooks.sh ]; then
              if ! ./githooks/install-git-hooks.sh; then
                echo "Git hooks were not installed. Resolve the hook conflict or run the installer manually." >&2
              fi
            fi
          '';
        };

        # Allows formatting files with `nix fmt`
        formatter = pkgs.nixfmt-tree;
      }
    );
}
