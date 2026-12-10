# NixOS module: programs.waterfox.enable = true;
# Uses the system nixpkgs: no second copy of nixpkgs.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.waterfox;

  policyFormat = pkgs.formats.json { };

  organisationInfo = ''
    With this option Waterfox says "your browser is managed by your
    organisation". The message appears because NixOS installs the values you
    declare here and the user interface cannot change them. It does not mean
    that someone else controls your browser, unless they also control your
    NixOS configuration.
  '';
in
{
  options.programs.waterfox = {
    enable = lib.mkEnableOption "the Waterfox web browser";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../packages/waterfox/package.nix { };
      defaultText = lib.literalMD "the `waterfox` package from this flake";
      description = ''
        The Waterfox package to use. By default it is built with the nixpkgs of
        the evaluated system.
      '';
      relatedPackages = [ "waterfox" ];
    };

    finalPackage = lib.mkOption {
      type = lib.types.package;
      visible = false;
      readOnly = true;
      description = "Waterfox package with the policies and preferences applied.";
    };

    wrapperConfig = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "Arguments for the Firefox wrapper (`pkgs.wrapFirefox`).";
    };

    policies = lib.mkOption {
      type = policyFormat.type;
      default = { };
      description = ''
        Group policies to install (`distribution/policies.json`).

        See [Mozilla's documentation](https://firefox-admin-docs.mozilla.org/reference/policies/)
        for the list of policies. Use `ExtensionSettings` to install extensions.

        ${organisationInfo}
      '';
    };

    preferences = lib.mkOption {
      type =
        with lib.types;
        attrsOf (oneOf [
          bool
          int
          str
        ]);
      default = { };
      description = ''
        Preferences to set from `about:config`, applied as a locked policy.

        ${organisationInfo}
      '';
      example = lib.literalExpression ''
        {
          "media.ffmpeg.vaapi.enabled" = true;
        }
      '';
    };

    preferencesStatus = lib.mkOption {
      type = lib.types.enum [
        "default"
        "locked"
        "user"
        "clear"
      ];
      default = "locked";
      description = ''
        The status of `programs.waterfox.preferences`:

        - `"default"`: they look like default values;
        - `"locked"`: they look like default values and cannot be changed;
        - `"user"`: they look like values changed by the user;
        - `"clear"`: they have no effect and reset at each start.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.finalPackage ];

    programs.waterfox.finalPackage = cfg.package.override {
      extraPolicies = {
        # Nix manages the binary: no self-update.
        DisableAppUpdate = true;

        Preferences = lib.mapAttrs (_: value: {
          Value = value;
          Status = cfg.preferencesStatus;
        }) cfg.preferences;
      } // cfg.policies;

      cfg = cfg.wrapperConfig;
    };
  };

  meta.maintainers = [ ];
}
