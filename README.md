# Playntoo

A community-oriented Gentoo overlay for a Steam-console-style
Linux machine that doubles as a local AI inference box. It
carries native game ports, gaming tools, inference engines,
drivers and diverse utilities.

## Installing the overlay

Install the repository management tool:

```bash
sudo emerge -av app-eselect/eselect-repository
```

Add Playntoo:

```bash
sudo eselect repository add playntoo git \
  https://github.com/mvidaldp/playntoo.git

sudo emaint sync -r playntoo
```

## Packages

See the package directories for available ebuilds.

Packages are maintained independently from the official Gentoo
repository and GURU.

## Development

The overlay follows Gentoo ebuild conventions.

Package validation:

```bash
pkgcheck scan --net
```

Pull requests and contributions are welcome.

## Disclaimer

Playntoo is an unofficial community project, not an official
Gentoo distribution.

Commercial game files, copyrighted ROMs and game dumps are
not distributed by this repository.
