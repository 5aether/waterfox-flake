# waterfox-flake

Waterfox flake for NixOS. It is native: no FHS.

## Add it to your flake

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    waterfox.url = "github:5aether/waterfox-flake";
  };

  outputs = { nixpkgs, waterfox, ... }: {
    nixosConfigurations.mynixos = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        waterfox.nixosModules.default
      ];
    };
  };
}
```

## Enable it

```nix
# configuration.nix
{
  programs.waterfox.enable = true;

  # Needed for WebGL, GPU acceleration and VA-API.
  hardware.graphics.enable = true;
}
```

Then run `nixos-rebuild switch`.

## What is in this flake

Modules:

- `nixosModules.default` — the NixOS module (`programs.waterfox`).
- `nixosModules.waterfox` — the same module.

Packages:

- `packages.<system>.waterfox` — the browser, wrapped.
- `packages.<system>.waterfox-unwrapped` — the upstream binary, patched.
- `packages.<system>.default` — same as `waterfox`.

Overlay:

- `overlays.default` — adds `pkgs.waterfox` and `pkgs.waterfox-unwrapped`.

## Options

### `programs.waterfox.enable`

Type: boolean. Default: `false`.
Installs Waterfox in `environment.systemPackages`.

### `programs.waterfox.package`

Type: package. Default: the `waterfox` package from this flake, built with the nixpkgs of your system.
The Waterfox package to use.

### `programs.waterfox.wrapperConfig`

Type: attribute set. Default: `{ }`.
Arguments passed to `pkgs.wrapFirefox`. Example: `{ libsecretSupport = true; }`.

### `programs.waterfox.policies`

Type: attribute set (JSON). Default: `{ }`.
Group policies, written to `distribution/policies.json`. See the [Mozilla policy list](https://firefox-admin-docs.mozilla.org/reference/policies/).

Example:

```nix
policies = {
  DisableTelemetry = true;
  ExtensionSettings."uBlock0@raymondhill.net".installation_mode = "force_installed";
};
```

`DisableAppUpdate` is always set, because Nix manages the binary.

### `programs.waterfox.preferences`

Type: attribute set of `bool`, `int` or `str`. Default: `{ }`.
Preferences from `about:config`, applied as a policy.

Example:

```nix
preferences = {
  "media.ffmpeg.vaapi.enabled" = true;
};
```

### `programs.waterfox.preferencesStatus`

Type: one of `"default"`, `"locked"`, `"user"`, `"clear"`. Default: `"locked"`.
The status of the preferences above:

- `"default"`: they look like default values;
- `"locked"`: they look like default values and cannot be changed;
- `"user"`: they look like values changed by the user;
- `"clear"`: they have no effect and reset at each start.

### `programs.waterfox.finalPackage`

Type: package. Read only. Not shown in the docs.
The result of `package` with the policies and preferences applied. This is what gets installed.

## Notes

- Only `x86_64-linux`.
- Auto-update is off. A GitHub Action checks every day at 09:00 UTC. When there is a new Waterfox, it opens a pull request with the new version and sha256. If the release needs new libraries, the Action adds them to `buildInputs` (the map is `.github/scripts/libs.txt`). The pull request lists the changes and says when the build failed.
- License: MPL-2.0.
