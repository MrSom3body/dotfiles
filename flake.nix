{
  description = "MrSom3body's dotfiles";

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack { overrides = args.tackOverrides or { }; }) // {
        inherit self;
      };

      # flake-parts reads `self.inputs` (e.g. for `inputs'`), which is empty now that
      # the pins live in .tack, so hand it a self that carries the tack inputs
      extendedSelf = self // {
        inherit inputs;
      };
    in
    inputs.flake-parts.lib.mkFlake {
      inherit inputs;
      self = extendedSelf;
    } (inputs.import-tree ./modules);
}
