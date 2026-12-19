# Waterfox: upstream x86_64 binary, patched for NixOS.
# No FHS: autoPatchelfHook sets the RPATHs.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  patchelfUnstable,
  adwaita-icon-theme,
  alsa-lib,
  curl,
  dbus-glib,
  gtk3,
  libva,
  libxtst,
  pciutils,
  pipewire,
}:

let
  # The update workflow changes version and hash.
  version = "6.7.10";

  sources = {
    x86_64-linux = {
      platform = "Linux_x86_64";
      hash = "sha256-4isA7CxStT2NgnkUcqDn02yC7o74j3qmwRJXdFOqrrc=";
    };

    aarch64-linux = {
      platform = "Linux_aarch64";
      hash = "sha256-7hzW50YEIXRyyMVYge+9ORXWk5ftkHnlspVI3tCufTY=";
    };
  };

  sourceInfo = 
    sources.${stdenv.hostPlatform.system}
      or (throw "unsupported platform: ${stdenv.hostPlatform.system}");

  pname = "waterfox-bin-unwrapped";

  baseUrl = "https://cdn.waterfox.com/waterfox/releases";
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    url = "${baseUrl}/${version}/${sourceInfo.platform}/waterfox-${version}.tar.bz2";
    hash = sourceInfo.hash;
  };

  strictDeps = true;

  nativeBuildInputs = [
    wrapGAppsHook3
    autoPatchelfHook
    # Mozilla uses relrhack: normal patchelf breaks the build.
    patchelfUnstable
  ];

  # Only the libraries the tarball does not ship.
  buildInputs = [
    gtk3
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    libxtst
  ];

  # Loaded with dlopen(), so not ELF dependencies.
  runtimeDependencies = [
    curl
    libva.out
    pciutils
  ];

  # PipeWire: screen sharing on Wayland.
  appendRunpaths = [ "${pipewire}/lib" ];

  patchelfFlags = [ "--no-clobber-old-sections" ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/waterfox-${version}" "$out/bin" "$out/share/icons/hicolor"
    cp -r . "$out/lib/waterfox-${version}"

    # The launcher finds libxul.so from /proc/self/exe.
    ln -s "$out/lib/waterfox-${version}/waterfox" "$out/bin/waterfox"

    # Icons for the desktop entry.
    for icon in "$out"/lib/waterfox-${version}/browser/chrome/icons/default/default*.png; do
      res="$(basename "$icon" .png)"
      res="''${res#default}"
      install -Dm644 "$icon" "$out/share/icons/hicolor/''${res}x''${res}/apps/waterfox.png"
    done

    runHook postInstall
  '';

  passthru = {
    # Used by pkgs.wrapFirefox.
    binaryName = "waterfox";
    applicationName = "Waterfox";
    libName = "waterfox-${version}";
    inherit version;

    # Features the wrapper turns on.
    withFFmpeg = true; # H.264 / AAC
    withGSSAPI = true;
    withALSA = true;
    withPipewire = true;

    gtk3 = gtk3;
  };

  meta = {
    description = "Waterfox web browser (upstream binary release)";
    homepage = "https://www.waterfox.com/";
    downloadPage = "https://www.waterfox.com/download/";
    changelog = "https://github.com/BrowserWorks/Waterfox/releases";
    license = lib.licenses.mpl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = ["x86_64-linux" "aarch64-linux"];
    mainProgram = "waterfox";
    hydraPlatforms = [ ];
  };
}
