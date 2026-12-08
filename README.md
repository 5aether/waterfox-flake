# Waterfox per NixOS

Flake che pacchettizza il binario ufficiale di [Waterfox](https://www.waterfox.com/)
(versione **6.7.10**, `Linux_x86_64`) e fornisce il modulo NixOS
`programs.waterfox`.

Nessun `buildFHSEnv`: il tarball upstream viene patchato con `autoPatchelfHook`
e avvolto con `pkgs.wrapFirefox`, quindi il browser usa le librerie di sistema
(GTK, Mesa/libglvnd, Vulkan, VA-API, PipeWire, ffmpeg) come qualsiasi altro
programma impacchettato in nixpkgs. WebGL, accelerazione GPU (NVIDIA e AMD) e
decodifica video hardware funzionano senza FHS.

## Struttura

```
flake.nix                          # outputs: packages, overlay, nixosModules
packages/waterfox/unwrapped.nix    # binario upstream: version, URL, hash, patch
packages/waterfox/package.nix      # wrapper (wrapFirefox): GL, VA-API, desktop entry…
modules/waterfox.nix               # modulo NixOS: programs.waterfox.*
```

Nome del pacchetto, versione, piattaforma e hash vivono tutti in cima a
`packages/waterfox/unwrapped.nix`.

## Build

```console
$ nix build            # → ./result
$ ./result/bin/waterfox
```

Oppure senza clonare:

```console
$ nix run path:/home/aether/waterfox-flake
```

## Uso su NixOS (flake)

`flake.nix` della tua configurazione di sistema:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    waterfox.url = "path:/home/aether/waterfox-flake";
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

`configuration.nix`:

```nix
{
  programs.waterfox.enable = true;

  # Necessario per WebGL, accelerazione GPU e VA-API su NixOS:
  hardware.graphics.enable = true;
}
```

Con `nixos-rebuild switch` Waterfox finisce in `environment.systemPackages`.

### Opzioni del modulo

```nix
programs.waterfox = {
  enable = true;

  # Pacchetto alternativo (default: quello di questa flake, compilato con la
  # nixpkgs del sistema valutato).
  package = pkgs.waterfox;              # con overlay applicato

  # Policy aziendali/dichiarative (distribution/policies.json).
  policies = {
    DisableTelemetry = true;
    ExtensionSettings."uBlock0@raymondhill.net".installation_mode = "force_installed";
  };

  # Preferenze da about:config, applicate come policy (default: locked).
  preferences = {
    "media.ffmpeg.vaapi.enabled" = true;
    "widget.use-xdg-desktop-portal.file-picker" = 1;
  };
  preferencesStatus = "locked";         # default | locked | user | clear

  # Argomenti extra per pkgs.wrapFirefox (es. { libsecretSupport = true; }).
  wrapperConfig = { };
};
```

## Overlay

```nix
{
  nixpkgs.overlays = [ waterfox.overlays.default ];
  environment.systemPackages = [ pkgs.waterfox ];
}
```

## Accelerazione hardware

Il wrapper porta già in `LD_LIBRARY_PATH` libglvnd (GL/EGL), Vulkan,
`libgbm`, `libva`, PipeWire e ffmpeg; Wayland è abilitato di default
(`MOZ_ENABLE_WAYLAND=1`). A livello di sistema serve solo:

- **AMD**: `hardware.graphics.enable = true;` (Mesa + RADV/rusticl);
- **NVIDIA**: driver proprietari (`hardware.nvidia.*`) oppure nouveau;
  `hardware.graphics.enable` deve restare attivo;
- decodifica video: `hardware.graphics.extraPackages` con i driver VA-API
  (`vaapiVdpau`, `nvidia-vaapi-driver` o `intel-media-driver`).

Per verificare: `about:support` → *WebGL 1/2 Driver Renderer* e
*Media → FFmpeg/VA-API*. Se VA-API non parte, imposta la preferenza
`media.ffmpeg.vaapi.enabled = true` e avvia con
`MOZ_ENABLE_WAYLAND=1 waterfox` (già impostato dal wrapper).

## Problemi noti

### `MESA-EGL: warning: ... driver (null)` / `failed to create dri2 screen`

Con GPU NVIDIA questi warning significano che il vendor EGL di NVIDIA non è
utilizzabile e libglvnd ripiega su Mesa. La causa più comune su NixOS è un
**disallineamento tra modulo kernel e userspace NVIDIA** (devono avere la
stessa identica versione):

```console
$ nvidia-smi
Failed to initialize NVML: Driver/library version mismatch
NVML library version: 620.73
$ cat /sys/module/nvidia/version
620.85.02
$ ls /run/opengl-driver/lib/libnvidia-glcore.so.*
/run/opengl-driver/lib/libnvidia-glcore.so.620.73.04
```

Succede tipicamente quando si attiva una generazione con kernel/NVIDIA diversi
da quelli con cui si è avviato il sistema (`nixos-rebuild switch` senza reboot).
Soluzione:

```console
$ sudo nixos-rebuild boot   # scrive l'entry di boot della nuova generazione
$ reboot                    # ricarica kernel + modulo nvidia allineati
$ nvidia-smi                # deve funzionare senza "version mismatch"
```

Se usi un kernel esterno (es. CachyOS) con moduli NVIDIA propri, imposta
`hardware.nvidia.package` sulla **stessa** versione fornita da quel kernel,
altrimenti usa il kernel di nixpkgs e lascia che sia `hardware.nvidia` a
generare modulo e userspace insieme.

Waterfox non c'entra: libglvnd cerca già `/run/opengl-driver/share/glvnd/egl_vendor.d`
per impostazione predefinita, quindi una volta allineato il driver il renderer
NVIDIA viene usato senza variabili d'ambiente aggiuntive.

### `Failed to enumerate devices of org.freedesktop.UPower`

Avviso innocuo: il servizio UPower non è attivo. Per farlo tacere:

```nix
services.upower.enable = true;
```

## Aggiornare Waterfox

1. cambia `version` (e, se serve, `platform`) in `packages/waterfox/unwrapped.nix`;
2. aggiorna l'hash:

   ```console
   $ nix-prefetch-url --type sha512 \
       "https://cdn.waterfox.com/waterfox/releases/<VERSIONE>/Linux_x86_64/waterfox-<VERSIONE>.tar.bz2"
   ```

   oppure metti un hash finto e lascia che `nix build` stampi quello corretto.

## Note

- Solo `x86_64-linux` (è l'unico tarball pubblicato per questa release).
- Gli aggiornamenti automatici del browser sono disabilitati via policy
  (`DisableAppUpdate`): gli aggiornamenti passano da `nix flake update` +
  `nixos-rebuild` (o dal bump di versione descritto sopra).
- Licenza del pacchetto: MPL-2.0 (il binario upstream contiene anche codice e
  marchi di terze parti).
