{
  description = "SWARM-OS - retro boot CLI that rolls the swarm mission of the day";

  # No inputs on purpose: Frankenstein-grade, builds anywhere.
  outputs = { self }: {
    packages.x86_64-linux.default = derivation {
      name = "swarm-os-0.3";
      system = "x86_64-linux";
      builder = "/bin/sh";
      args = [
        "-c"
        ''
          mkdir -p $out/bin
          cp ${./swarm-os.sh} $out/bin/swarm-os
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
