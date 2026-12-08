# Waterfox — upstream Linux x86_64 binary release, patched to run on NixOS.
#
# There is no FHS environment here: every bundled ELF gets proper RPATHs via
# autoPatchelfHook, so the browser links against the same GTK/GL/Vulkan/VA-API
# libraries as the rest of the system (hardware acceleration included).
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
  # ---------------------------------------------------------------- upstream
  # Everything version/URL related lives here: bumping a release means touching
  # `version` and `sha512` only.
  version = "6.7.10";
  platform = "Linux_x86_64";

  pname = "waterfox-bin-unwrapped";
  # --------------------------------------------------------------------------

  baseUrl = "https://cdn.waterfox.com/waterfox/releases";
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    url = "${baseUrl}/${version}/${platform}/waterfox-${version}.tar.bz2";
    sha512 = "18a240ded5c17fe5297747186e55ae8afc9eb7d44c28a1478795962ce239523bda23303d7c2e808d32ddfea350620686c310ecaabc9f4fed1e73e525607cf00d";
  };

  strictDeps = true;

  nativeBuildInputs = [
    wrapGAppsHook3
    autoPatchelfHook
    # Mozilla builds are post-processed with "relrhack"; the regular patchelf
    # clobbers their sections and the browser crashes on startup.
    patchelfUnstable
  ];

  # Only the libraries that are *not* shipped in the tarball are needed to
  # satisfy the ELF dependencies; everything else is bundled (libxul, NSS, …).
  buildInputs = [
    gtk3
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    libxtst
  ];

  # Loaded at runtime through dlopen(), so they are not ELF dependencies.
  runtimeDependencies = [
    curl
    libva.out
    pciutils
  ];

  # PipeWire: screen sharing / WebRTC capture under Wayland.
  appendRunpaths = [ "${pipewire}/lib" ];

  patchelfFlags = [ "--no-clobber-old-sections" ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/waterfox-${version}" "$out/bin" "$out/share/icons/hicolor"
    cp -r . "$out/lib/waterfox-${version}"

    # The launcher resolves libxul.so relative to /proc/self/exe.
    ln -s "$out/lib/waterfox-${version}/waterfox" "$out/bin/waterfox"

    # Expose the icons shipped inside the tarball so the desktop file created by
    # the wrapper can find them ($out/share/icons makes the wrapper link this
    # tree instead of guessing paths).
    for icon in "$out"/lib/waterfox-${version}/browser/chrome/icons/default/default*.png; do
      res="$(basename "$icon" .png)"
      res="''${res#default}"
      install -Dm644 "$icon" "$out/share/icons/hicolor/''${res}x''${res}/apps/waterfox.png"
    done

    runHook postInstall
  '';

  passthru = {
    # Consumed by pkgs.wrapFirefox (see ./package.nix).
    binaryName = "waterfox";
    applicationName = "Waterfox";
    libName = "waterfox-${version}";
    inherit version;

    # Optional browser features the wrapper wires up.
    withFFmpeg = true; # H.264 / AAC (system ffmpeg, dlopen'ed by Gecko)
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
    platforms = [ "x86_64-linux" ];
    mainProgram = "waterfox";
    hydraPlatforms = [ ];
  };
}
