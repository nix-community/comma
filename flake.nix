{
  description = "runs programs without installing them";

  inputs = {
    naersk = {
      url = "github:nix-community/naersk/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    utils.url = "github:numtide/flake-utils";
    flake-compat = {
      url = "github:edolstra/flake-compat";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      utils,
      naersk,
      flake-compat,
    }:
    let
      inherit (nixpkgs) lib;
      # comma, which runs nix, nix-env, nix-locate and fzy from PATH, unless
      # their variables in src/tools.rs name other programs
      commaUnwrappedLambda =
        pkgs:
        pkgs.callPackage (
          {
            stdenv,
            callPackage,
            rustPackages,
            installShellFiles,
            buildPackages,
          }:
          let
            naersk-lib = callPackage naersk { };
          in
          naersk-lib.buildPackage {
            name = "comma-unwrapped";
            src = self;

            nativeBuildInputs = [
              installShellFiles
            ];
            overrideMain = _: {
              postInstall =
                let
                  emulator = stdenv.hostPlatform.emulator buildPackages;
                in
                ''
                  ln -s $out/bin/comma $out/bin/,

                  mkdir -p $out/share/comma

                  cp $src/etc/command-not-found.sh $out/share/comma
                  cp $src/etc/command-not-found.nu $out/share/comma
                  cp $src/etc/command-not-found.fish $out/share/comma

                  patchShebangs $out/share/comma/command-not-found.sh
                  substituteInPlace \
                    "$out/share/comma/command-not-found.sh" \
                    "$out/share/comma/command-not-found.nu" \
                    "$out/share/comma/command-not-found.fish" \
                    --replace-fail "comma --ask" "$out/bin/comma --ask"

                ''
                + lib.optionalString (stdenv.hostPlatform.emulatorAvailable buildPackages) ''
                  ${emulator} "$out/bin/comma" --mangen > comma.1
                  installManPage comma.1

                  installShellCompletion --cmd comma \
                    --bash <(${emulator} $out/bin/comma --print-completions bash) \
                    --fish <(${emulator} $out/bin/comma --print-completions fish) \
                    --zsh <(${emulator} $out/bin/comma --print-completions zsh)

                  installShellCompletion --cmd , \
                    --bash <(${emulator} $out/bin/, --print-completions bash) \
                    --fish <(${emulator} $out/bin/, --print-completions fish) \
                    --zsh <(${emulator} $out/bin/, --print-completions zsh)
                '';
            };
            checkInputs = [ rustPackages.clippy ];
            doCheck = true;
            cargoTestCommands =
              x:
              x
              ++ [
                ''
                  cargo clippy --all --all-features --tests -- \
                                  -D warnings || true''
              ];
          }
        ) { };

      # comma-unwrapped with the store paths of the programs that it runs in
      # their variables. They aren't put in PATH, because the programs that
      # comma runs would get that PATH. The programs are arguments, so that
      # e.g. `comma.override { nix = lix; }` gives comma with Lix, without
      # building comma again
      commaLambda =
        pkgs: unwrapped:
        pkgs.callPackage (
          {
            comma-unwrapped,
            symlinkJoin,
            makeBinaryWrapper,
            nix,
            fzy,
            nix-index-unwrapped,
          }:
          symlinkJoin {
            pname = "comma";
            inherit (comma-unwrapped) version;
            paths = [ comma-unwrapped ];
            nativeBuildInputs = [ makeBinaryWrapper ];

            postBuild = ''
              rm $out/bin/comma $out/bin/,
              makeBinaryWrapper ${comma-unwrapped}/bin/comma $out/bin/comma \
                --inherit-argv0 \
                --set-default COMMA_NIX ${lib.getExe nix} \
                --set-default COMMA_NIX_ENV ${lib.getExe' nix "nix-env"} \
                --set-default COMMA_NIX_LOCATE ${lib.getExe' nix-index-unwrapped "nix-locate"} \
                --set-default COMMA_PICKER ${lib.getExe fzy}
              ln -s $out/bin/comma $out/bin/,

              # The command-not-found handlers run comma by its store path
              for handler in ${comma-unwrapped}/share/comma/command-not-found.*; do
                name=$(basename "$handler")
                rm "$out/share/comma/$name"
                substitute "$handler" "$out/share/comma/$name" \
                  --replace-fail ${comma-unwrapped}/bin/comma $out/bin/comma
              done
            '';

            meta = comma-unwrapped.meta // {
              mainProgram = "comma";
            };
          }
        ) { comma-unwrapped = unwrapped; };
    in
    utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages = {
          default = self.packages."${system}".comma;
          comma-unwrapped = commaUnwrappedLambda pkgs;
          comma = commaLambda pkgs self.packages."${system}".comma-unwrapped;
        };

        apps.default = utils.lib.mkApp {
          drv = self.packages."${system}".default;
        };

        devShells.default =
          with pkgs;
          mkShell {
            nativeBuildInputs = [
              cargo
              cargo-edit
              nix-index
              rustc
              rustfmt
              rustPackages.clippy
              fzy
            ];
            RUST_SRC_PATH = rustPlatform.rustLibSrc;
          };

        formatter = pkgs.nixfmt-tree;
      }
    )
    // {
      overlays.default = (
        final: prev: {
          comma-unwrapped = commaUnwrappedLambda prev;
          comma = commaLambda final final.comma-unwrapped;
        }
      );
    };
}
