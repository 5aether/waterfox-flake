# NixOS module: `programs.waterfox.enable = true;`
#
# The package is built against the nixpkgs of the evaluated system (callPackage
# below), so enabling the module does not pull in a second copy of nixpkgs.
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
    When this option is in use, Waterfox will inform you that "your browser
    is managed by your organisation". That message appears because NixOS
    installs what you have declared here such that it cannot be overridden
    through the user interface. It does not mean that someone else has been
    given control of your browser, unless of course they also control your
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
        The Waterfox package to use. Builds against the nixpkgs of the
        evaluated system by default.
      '';
      relatedPackages = [ "waterfox" ];
    };

    finalPackage = lib.mkOption {
      type = lib.types.package;
      visible = false;
      readOnly = true;
      description = "Resulting customized Waterfox package.";
    };

    wrapperConfig = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "Arguments passed to the Firefox wrapper (`pkgs.wrapFirefox`).";
    };

    policies = lib.mkOption {
      type = policyFormat.type;
      default = { };
      description = ''
        Group policies to install (`distribution/policies.json`).

        See [Mozilla's documentation](https://firefox-admin-docs.mozilla.org/reference/policies/)
        for the available options. This can be used to install extensions
        declaratively, check the `ExtensionSettings` policy.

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

        - `"default"`: preferences appear as default;
        - `"locked"`: preferences appear as default and cannot be changed;
        - `"user"`: preferences appear as changed;
        - `"clear"`: value has no effect, reset to defaults on each start.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.finalPackage ];

    programs.waterfox.finalPackage = cfg.package.override {
      extraPolicies = {
        # The binary is managed by Nix: never let it update itself.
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
