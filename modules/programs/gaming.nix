{ ... }:
{
  flake.nixosModules.gaming = {
    programs.steam.enable = true;
    programs.gamemode = {
      enable = true;
      settings = {
        cpu = {
          pin_cores = "yes";
          park_cores = "yes";
        };
      };
    };
  };

  flake.homeModules.gaming =
    { pkgs, ... }:
    let
      quiver =
        let
          pname = "quiver-launcher";
          version = "4.3.0";
          appimage = pkgs.fetchurl {
            url = "https://github.com/QuiverLauncher/quiver-launcher/releases/download/v${version}/QuiverLauncher_${version}_amd64.AppImage";
            hash = "sha256-GV9XKHSdS66PA73I+LDSNKUrcMT9ev5MsJA/poGegYg=";
          };
          extracted = pkgs.runCommand "${pname}-${version}-extracted" { } ''
            mkdir $out
            ${pkgs.dwarfs}/bin/dwarfsextract --image-offset=auto -i ${appimage} -o $out
          '';
        in
        pkgs.appimageTools.wrapAppImage {
          inherit pname version;
          src = extracted;
          # Ports are built on Debian/Ubuntu and need libcurl's CURL_OPENSSL_4 symbols
          # (e.g. sm64coopdx). appimageTools' default curlWithGnuTls also provides
          # libcurl.so.4 but only exports CURL_GNUTLS_4, so this one needs priority.
          extraPkgs = pkgs: [ (pkgs.lib.hiPrio pkgs.curl) ];
          extraInstallCommands = ''
            install -Dm444 "${extracted}/Quiver Launcher.desktop" $out/share/applications/${pname}.desktop
            install -Dm444 "${extracted}/Quiver Launcher.png" $out/share/icons/hicolor/256x256/apps/${pname}.png
          '';
        };
    in
    {
      home.packages = with pkgs; [
        quiver
        gamescope
        lutris
        mangohud
        prismlauncher
        protonplus
        wineWow64Packages.staging
        winetricks
        xrandr
      ];

      xdg.configFile."MangoHud/MangoHud.conf".text = ''
        gpu_stats
        cpu_stats
        fps
        frametime
        # frame_timing_detailed
        dynamic_frame_timing
        fps_metrics=avg,0.01,0.001
        toggle_logging=Shift_L+F2
        output_folder=/home/x0lie/mangologs
      '';
    };
}
