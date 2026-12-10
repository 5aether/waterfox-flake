# Waterfox wrapper, built with nixpkgs' Firefox wrapper.
# Adds GL/Vulkan, VA-API, ffmpeg and PipeWire.
# `.override { … }` can set extraPolicies, extraPrefsFiles and cfg.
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
