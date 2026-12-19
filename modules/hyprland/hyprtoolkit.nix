{ config, ... }:
let
  inherit (config.flake) meta;
in
{
  flake.modules.homeManager.hyprland =
    { config, ... }:
    let
      inherit (config.lib.stylix) colors;
      inherit (config.stylix) fonts icons polarity;
      rgb = color: "rgb(${color})";
      inherit (meta.appearance.border) radius;

      # hyprtoolkit sizes are in points like stylix's; scale the others from
      # its default body size of 11 so headings keep their proportions
      size = fonts.sizes.applications;
      scaled = default: toString ((size * default + 5) / 11);
    in
    {
      xdg.configFile."hypr/hyprtoolkit.conf".text = ''
        background = ${rgb colors.base00}
        base = ${rgb colors.base01}
        alternate_base = ${rgb colors.base02}
        text = ${rgb colors.base05}
        bright_text = ${rgb colors.base07}
        link_text = ${rgb colors.base0D}
        accent = ${rgb colors.base0D}
        accent_secondary = ${rgb colors.base0C}

        rounding_large = ${toString radius}
        rounding_small = ${toString (radius / 2)}

        font_size = ${toString size}
        small_font_size = ${scaled 10}
        h1_size = ${scaled 19}
        h2_size = ${scaled 15}
        h3_size = ${scaled 13}

        font_family = ${fonts.sansSerif.name}
        font_family_monospace = ${fonts.monospace.name}
        icon_theme = ${if polarity == "light" then icons.light else icons.dark}
      '';
    };
}
