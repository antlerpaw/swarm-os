{
  description = "SWARM-OS - retro boot CLI that rolls the swarm mission of the day";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs = { self, nixpkgs }: {
    pkgs = import nixpkgs { system = "x86_64-linux"; };
    packages.x86_64-linux.default = derivation {
      name = "swarm-os-0.3";
      system = "x86_64-linux";
      builder = "/bin/sh";
      args = [
        "-c"
        ''
          mkdir -p $out/bin
          sed 's|exec python3 |exec ${self.pkgs.python3}/bin/python3 |' ${./swarm-os.sh} > $out/bin/swarm-os
          cp ${./mission-json.py} $out/bin/mission-json.py
          chmod +x $out/bin/swarm-os
        ''
      ];
    };

    apps.x86_64-linux.default = {
      type = "app";
      program = "${self.packages.x86_64-linux.default}/bin/swarm-os";
    };
  };
}
