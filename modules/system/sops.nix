{ inputs, ... }:
{
  # Decrypts secrets/<host>.yaml to /run/secrets, using the host's own SSH key. Each secret
  # is declared by the module that uses it, with sops.secrets.<name>.
  flake.nixosModules.sops =
    { config, ... }:
    {
      imports = [ inputs.sops-nix.nixosModules.sops ];

      sops.defaultSopsFile = ../../secrets + "/${config.networking.hostName}.yaml";
    };
}
