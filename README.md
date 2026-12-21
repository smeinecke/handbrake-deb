# handbrake-deb
Custom HandBrake build container and Debian/Ubuntu APT repository.

This build includes support for **fdk-aac**, **numa**, **Intel QSV**, **NVIDIA NVENC/NVDEC**, **AMD VCE**, and **VAAPI** hardware encoding/decoding.
Note: the normal/stock HandBrake build typically does not include **fdk-aac**, **numa** or **Intel QSV** enabled out of the box.

VAAPI works with the open Mesa drivers on Intel and AMD GPUs. On distributions
shipping Mesa older than 25 (libva < 2.22, e.g. Debian 12/bookworm and older)
VAAPI-encoded output can only be written to MP4, not MKV - this is an upstream
Mesa limitation and only affects the VAAPI encoders.

## Supported distributions
- **APT repository / build flavors**
  - bullseye (CLI only)
  - bookworm
  - trixie
  - focal (CLI only)
  - jammy
  - noble
  - resolute

Flavors marked "CLI only" do not ship the GTK graphical interface (`ghb`);
their base systems are too old for the GTK4 dependency HandBrake requires.

## Use the APT repository
- **One-liner**

```bash
wget -O- https://smeinecke.github.io/handbrake-deb/add-repository.sh | bash
```

The script automatically detects whether your system uses the legacy one-line `.list` format or the modern DEB822 `.sources` format and writes the matching file.

- **Manual setup (legacy)**

For older releases that still use one-line sources (e.g. Debian bookworm, Ubuntu focal/jammy):

```bash
sudo apt-get update
sudo apt-get install -y lsb-release ca-certificates wget
sudo wget -O /usr/share/keyrings/smeinecke.github.io-handbrake-deb.key https://smeinecke.github.io/handbrake-deb/public.key
sudo tee /etc/apt/sources.list.d/smeinecke-handbrake-deb.list >/dev/null <<EOF
deb [signed-by=/usr/share/keyrings/smeinecke.github.io-handbrake-deb.key arch=amd64] https://smeinecke.github.io/handbrake-deb/repo $(lsb_release -sc) main
EOF
sudo apt-get update
```

- **Manual setup (DEB822)**

For releases that have switched to DEB822 sources (e.g. Debian trixie, Ubuntu noble/resolute):

```bash
sudo apt-get update
sudo apt-get install -y lsb-release ca-certificates wget
sudo wget -O /usr/share/keyrings/smeinecke.github.io-handbrake-deb.key https://smeinecke.github.io/handbrake-deb/public.key
sudo tee /etc/apt/sources.list.d/smeinecke-handbrake-deb.sources >/dev/null <<EOF
Types: deb
URIs: https://smeinecke.github.io/handbrake-deb/repo
Suites: $(lsb_release -sc)
Components: main
Signed-By: /usr/share/keyrings/smeinecke.github.io-handbrake-deb.key
Architectures: amd64
EOF
sudo apt-get update
```

Install packages:

```bash
sudo apt-get install -y handbrake handbrake-cli
```

On the CLI-only flavors (bullseye, focal) install just the CLI package:

```bash
sudo apt-get install -y handbrake-cli
```

## Build locally (Docker)
This repository includes a local helper that builds inside a container and copies resulting `*.deb` files into the current directory.

```bash
./build_in_container.sh <deb_flavor> <hb_tag>
```

Example:

```bash
./build_in_container.sh bookworm 1.10.2
```
