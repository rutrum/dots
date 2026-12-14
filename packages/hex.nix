# Hex — offline voice dictation (https://github.com/anomalyco/hex)
#
# Not packaged in nixpkgs (the `anomaly-hex` there is stuck on 3.4.0, which
# negotiates a 960-frame audio buffer that several USB microphone drivers —
# e.g. the Microsoft LifeCam — reject with a fixed range of 1024..=1024,
# glitching every capture). Upstream's 3.8.x audio rework fixes it, so this
# packages the official release binary directly.

{
  pkgs,
  system,
  ...
}:
let
  version = "3.8.1";

  platforms = {
    x86_64-linux = {
      name = "hex-${version}-linux-x64";
      hash = "sha256-lfi1AGkb6QjJ5QHyuiDMh13r1ymr2fdLqyqkV8ssx+U=";
    };
    aarch64-linux = {
      name = "hex-${version}-linux-arm64";
      hash = "sha256-YHM+INh5z+RK2pbuR2doxgYdJ9xoMYO377NhEEoyx5I=";
    };
  };

  platform = platforms.${system} or (throw "Unsupported system: ${system}");

  src = pkgs.fetchurl {
    url = "https://github.com/anomalyco/hex/releases/download/v${version}/${platform.name}";
    hash = platform.hash;
  };
in
pkgs.stdenv.mkDerivation {
  pname = "hex";
  inherit version src;

  nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    pkgs.autoPatchelfHook
    pkgs.makeWrapper
  ];

  buildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    pkgs.stdenv.cc.cc.lib
    pkgs.alsa-lib
    pkgs.libxkbcommon
    pkgs.vulkan-loader
    pkgs.openssl
    pkgs.dbus
    # dlopened at runtime by the binary, so invisible to autoPatchelfHook:
    pkgs.wayland
    pkgs.pipewire
    pkgs.fontconfig
    pkgs.libva
    pkgs.openblas
    pkgs.libx11
    pkgs.libxcb
    pkgs.libxcursor
    pkgs.libxrandr
    pkgs.libxi
  ];

  dontUnpack = true;

  installPhase = ''
    install -Dm755 $src $out/bin/hex
  '';

  # The binary dlopens Wayland, PipeWire, VA-API, etc. at runtime, so they are
  # invisible to autoPatchelfHook; put them on LD_LIBRARY_PATH like the
  # nixpkgs package does. Paste fallback tools go on PATH.
  postFixup = ''
    wrapProgram $out/bin/hex \
      --prefix PATH : ${
        pkgs.lib.makeBinPath [
          pkgs.wl-clipboard
          pkgs.wtype
        ]
      } \
      --prefix LD_LIBRARY_PATH : ${
        pkgs.lib.makeLibraryPath [
          pkgs.vulkan-loader
          pkgs.openblas
          pkgs.alsa-lib
          pkgs.wayland
          pkgs.libxkbcommon
          pkgs.fontconfig
          pkgs.pipewire
          pkgs.libva
          pkgs.libx11
          pkgs.libxcb
          pkgs.libxcursor
          pkgs.libxrandr
          pkgs.libxi
        ]
      }
  '';
}
