{
  description = "Flutter development environment for Linux and Android";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      in
      {
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            flutter
            jdk17
            gradle
            cmake
            ninja
            pkg-config
            clang
            gtk3
            glib
            libsysprof-capture
            libepoxy
            pcre2
            mesa
            libGL
            vulkan-loader
          ];

          shellHook = ''
            export JAVA_HOME="${pkgs.jdk17.home}"
            export ANDROID_HOME="$HOME/Android/Sdk"
            export ANDROID_SDK_ROOT="$ANDROID_HOME"
            export LD_LIBRARY_PATH="${pkgs.lib.makeLibraryPath [ pkgs.libGL pkgs.mesa pkgs.vulkan-loader pkgs.gtk3 pkgs.libepoxy ]}:''${LD_LIBRARY_PATH:-}"
            export PATH="$PATH:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:''${PUB_CACHE:-$HOME/.pub-cache}/bin"
          '';
        };
      });
}