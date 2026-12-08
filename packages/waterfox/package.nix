# Wrapper around the Waterfox binary, built with nixpkgs' standard Firefox
# wrapper. It provides:
#   * GTK/GDK environment (GSETTINGS_SCHEMAS_PATH, XDG_DATA_DIRS, theme icons)
#   * libGL/libEGL (libglvnd), Vulkan, libgbm  -> WebGL & GPU acceleration
#   * libva + ffmpeg                            -> hardware video decoding
#   * PipeWire                                  -> screen sharing
#   * Wayland enabled by default (MOZ_ENABLE_WAYLAND=1)
#   * desktop entry, icons, policy/pref injection
#
# `extraPolicies`, `extraPrefsFiles` and `cfg` are exposed as arguments so they
# can be set with `.override { … }` (the NixOS module does exactly that).
{
  callPackage,
  wrapFirefox,
  extraPolicies ? { },
  extraPrefsFiles ? [ ],
  cfg ? { },
}:

wrapFirefox (callPackage ./unwrapped.nix { }) {
  pname = "waterfox";
  icon = "waterfox";
  wmClass = "waterfox";

  inherit extraPolicies extraPrefsFiles cfg;
}
