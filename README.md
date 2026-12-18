# PHP 7.4.33-43 for Ubuntu 18.04, with the latest security fixes

[![Build and release](https://github.com/guanting112/php7.4-bionic-backport/actions/workflows/release.yml/badge.svg)](https://github.com/guanting112/php7.4-bionic-backport/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/guanting112/php7.4-bionic-backport?label=release)](https://github.com/guanting112/php7.4-bionic-backport/releases/latest)
[![Build provenance](https://img.shields.io/badge/build%20provenance-attested-2ea44f?logo=githubactions&logoColor=white)](https://github.com/guanting112/php7.4-bionic-backport/attestations)
![PHP 7.4.33](https://img.shields.io/badge/PHP-7.4.33-777BB4?logo=php&logoColor=white)
![Ubuntu 18.04](https://img.shields.io/badge/Ubuntu-18.04%20bionic%2C%20amd64-E95420?logo=ubuntu&logoColor=white)
![Unofficial](https://img.shields.io/badge/status-unofficial-lightgrey)

English | [繁體中文](README.zh-TW.md)

![PHP 7.4 for Ubuntu 18.04 bionic: security-patched php7.4 from Ondřej Surý's source, rebuilt as .deb packages](.github/social-preview.png)

Unofficial rebuilds of Ondřej Surý's `php7.4` packages ([packages.sury.org](https://packages.sury.org/php/), formerly [his PPA](https://launchpad.net/~ondrej/+archive/ubuntu/php)) for **Ubuntu 18.04 LTS (bionic), amd64**.

Every release is built and tested in public by [GitHub Actions](.github/workflows/release.yml), and comes with a signed build provenance attestation that you can verify.

> [!IMPORTANT]
> **Use `7.4.33-43`. It already includes the latest PHP 7.4 security fixes.**
> It contains the fixes backported to PHP 7.4.33 up to PHP 8.2.37 (2026-12-17). Among them:
>
> - **13 CVEs fixed in `-43`** (from PHP 8.2.37). They include SQL injection through mysqlnd escaping with the gb18030 charset, command injection through shell escaping with legacy charsets, use-after-free and memory corruption in the Apache module, and flaws in mysqlnd, SOAP, sessions and OPcache.
> - **12 CVEs fixed in `-36`** (from PHP 8.2.36). They include remote code execution through sessions and the timezone cache, PHP-FPM request smuggling and privilege escalation, PHP-CGI out-of-bounds access, a PHAR signature bypass and SOAP flaws.
> - **CVE-2024-11235**, fixed in `-32`: a use-after-free in `php_request_shutdown`.
>
> For the full list, see [What changed from -31 to -43](#what-changed-from--31-to--43).

## Download and verify

Use **`7.4.33-43`**. `7.4.33-37` and `7.4.33-31` are kept only as rollback targets and lack some or all of the security fixes above.

On the 18.04 server:

```bash
V=7.4.33-43
wget "https://github.com/guanting112/php7.4-bionic-backport/releases/download/$V/php7.4-bionic-$V-amd64.tar"
tar xf "php7.4-bionic-$V-amd64.tar"
cd "php7.4-bionic-$V"
sha256sum -c SHA256SUMS
```

To verify where the file came from, run this on any machine with the [GitHub CLI](https://cli.github.com/). The server itself doesn't need it.

```bash
gh attestation verify php7.4-bionic-7.4.33-43-amd64.tar --repo guanting112/php7.4-bionic-backport
```

A successful check proves that the file was built by this repository's workflow, from a specific commit, on GitHub's runners. The output links to the commit and the workflow run, where you can read the full build log. Nobody's personal machine is involved in building released files.

If you plan to upgrade, also download the `7.4.33-37` tarball now. Then you can roll back even if the server can't reach GitHub.

Run the commands below in **bash**, Ubuntu's default shell. In zsh, `$pk` is not split into separate words; write `${=pk}` instead.

## Check a server before upgrading

[`check-upgrade.sh`](check-upgrade.sh) picks the same packages as the upgrade commands below, runs the same dry run, and reports what the upgrade would change on this server. It only reads: it changes nothing and doesn't need root.

```bash
wget https://raw.githubusercontent.com/guanting112/php7.4-bionic-backport/main/check-upgrade.sh
bash check-upgrade.sh php7.4-bionic-7.4.33-43
```

It ends with `READY`, `UP TO DATE`, `NOT INSTALLED` or `ATTENTION` (exit status 1), and lists:

- whether `php-common` is kept or replaced, and the installed packages that the bundled one `Breaks`, such as old `php-redis` or `php-imagick` builds from the PPA;
- the packages the dry run would remove, and the PHP 7.4 extensions (`.so` files) that would go with them;
- held packages, other PHP versions, and the services that restart during the upgrade.

To check many servers, add `--brief` for one line per server. Unpack the release on each server first:

```bash
for h in $(cat hosts.txt); do
  ssh "$h" 'bash -s -- --brief ~/php7.4-bionic-7.4.33-43' < check-upgrade.sh
done
```

## Upgrade an existing PHP 7.4 install

This works on servers that already have php7.4, for example the last PPA builds for bionic or an older release from this repository.
It upgrades only the packages already installed on the server and never adds new ones, so you can run the same steps on every server.

```bash
cd php7.4-bionic-7.4.33-43
sha256sum -c SHA256SUMS

# Back up the configuration
sudo cp -a /etc/php/7.4 /root/etc-php-7.4.bak-$(date +%F)

# Select only the packages that are already installed on this server
pk=$(for f in *.deb; do n=${f%%_*}; [ "$n" = php-common ] && continue; dpkg-query -W -f='${Status}' "$n" 2>/dev/null | grep -q 'ok installed' && echo "./$f"; done)
# Add the bundled php-common only if the installed one is older than php7.4-common requires
need=$(dpkg-deb -f php7.4-common_*.deb Depends | sed -n 's/.*php-common (>= \([^)]*\)).*/\1/p')
dpkg --compare-versions "$(dpkg-query -W -f='${Version}' php-common 2>/dev/null)" ge "$need" || pk="$pk $(ls ./php-common_*.deb)"
echo "$pk"

# Dry run. Go on only if it prints "dry run OK"; it prints any package apt would remove
sim=$(apt-get install -s $pk) && ! grep '^Remv' <<<"$sim" && echo "dry run OK"

sudo UCF_FORCE_CONFFOLD=1 apt-get install -o Dpkg::Options::=--force-confold $pk

dpkg-query -W php7.4-cli php7.4-fpm      # expect 1:7.4.33-43+ubuntu18.04.1+local1
sudo php-fpm7.4 -t && sudo systemctl status php7.4-fpm --no-pager
```

- `UCF_FORCE_CONFFOLD=1` and `--force-confold` keep your edited `php.ini`, `www.conf` and other config files, and stop the config-file prompts.
- Before you confirm, read apt's summary. It should only list upgrades, with nothing to remove. The dry run checks the same thing first.
- php-fpm restarts during the upgrade, and so does Apache if you use `libapache2-mod-php7.4`. Expect a short interruption.
- Upgrade one server first, check your sites, then do the rest.

## Fresh install (no PHP yet)

```bash
cd php7.4-bionic-7.4.33-43
sha256sum -c SHA256SUMS
sudo apt-get update
sudo apt-get install ./php-common_*.deb \
  ./php7.4-{common,json,opcache,readline,cli,fpm,mysql,mbstring,xml,curl,gd,zip,bcmath,intl}_*.deb
```

Add or remove extensions from the `{…}` list as needed. apt installs the remaining dependencies from the Ubuntu 18.04 archive.

## Roll back to -37

Download and unpack the `7.4.33-37` tarball the same way as above, with `V=7.4.33-37`. Then:

```bash
cd php7.4-bionic-7.4.33-37
sha256sum -c SHA256SUMS
pk=$(for f in *.deb; do n=${f%%_*}; [ "$n" = php-common ] && continue; dpkg-query -W -f='${Status}' "$n" 2>/dev/null | grep -q 'ok installed' && echo "./$f"; done)
echo "$pk"
sudo UCF_FORCE_CONFFOLD=1 apt-get install --allow-downgrades -o Dpkg::Options::=--force-confold $pk

dpkg-query -W php7.4-cli php7.4-fpm      # expect 1:7.4.33-37+ubuntu18.04.1+local1
sudo php-fpm7.4 -t && sudo systemctl status php7.4-fpm --no-pager
```

`php-common` stays at the newer version. `-37` works with it; the upgrade and rollback test checks this.

## Which build am I running?

`php -v` prints only `PHP 7.4.33`, without the `-NN` revision. The packaging tries to patch `EXTRA_VERSION` in `configure.ac`, but PHP 7.4's `configure.ac` no longer has that line, so the patch has no effect.

Use either of these instead:

- `dpkg-query -W php7.4-cli php7.4-fpm`
- The `built:` time in `php -v`. Each release lists it in its notes and in `BUILD-INFO.txt`.

Because the version in `php -v` never changes, vulnerability scanners that only compare version numbers may keep reporting CVEs that `-43` has already fixed. To see which fixes are installed, read the changelog: `zcat /usr/share/doc/php7.4-common/changelog.Debian.gz | less`.

## Versions

| Release | Package version | Rebuilt from | Use it for |
|---|---|---|---|
| [`7.4.33-43`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-43) | `1:7.4.33-43+ubuntu18.04.1+local1` | `1:7.4.33-43+debsuryorg12.1+1` (packages.sury.org) | **Recommended.** New installs and upgrades |
| [`7.4.33-37`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-37) | `1:7.4.33-37+ubuntu18.04.1+local1` | `1:7.4.33-37+ubuntu22.04.1+deb.sury.org+1` (PPA) | Rollback target only. Doesn't have the fixes from `-38` to `-43` |
| [`7.4.33-31`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-31) | `1:7.4.33-31+ubuntu18.04.1+local1` | `1:7.4.33-31+ubuntu22.04.1+deb.sury.org+1` (PPA) | Rollback target only. Doesn't have the fixes from `-32` to `-43` |

Each release contains:

| File | Contents |
|---|---|
| `php7.4-bionic-7.4.33-NN-amd64.tar` | Everything below in one file. **Download this one.** |
| `*.deb` | All 38 binary packages built from the `php7.4` source (`cli`, `fpm`, `cgi`, `libapache2-mod-php7.4`, `dev` and every extension), plus `php-common`. Debug symbol packages are not included. |
| `SHA256SUMS` | Checksums of the `.deb` files |
| `BUILD-INFO.txt` | Package version, source version, `php -v` output, git commit and workflow run |
| `*.buildinfo`, `*.changes` | Debian build metadata |

The `.deb` files are also attached one by one, but GitHub renames assets that contain `~`: `php-common_101~+…` becomes `php-common_101.+…`, which no longer matches `SHA256SUMS`. The tarball keeps the original names, so use it.

### What changed from -31 to -43

From the Debian changelog (`zcat /usr/share/doc/php7.4-common/changelog.Debian.gz`):

| Revision | Changes |
|---|---|
| `-32` | Fix for a segfault in `fpm_status_export_to_zval` (from 8.1.27). Fix for CVE-2024-11235, a use-after-free in `php_request_shutdown` (from 8.3.19). |
| `-33` | `openssl_csr_get_public_key()` no longer returns the private key with OpenSSL 3. `imagetruecolortopalette()` no longer uses libimagequant. Test suite fixes. |
| `-34` | imap `utf8_to_mutf7()` configure check fixed. `enchant_dict_is_in_session()` kept as an alias. |
| `-35` | Multiple fixes in `fpm_get_status()`. |
| `-36` | **12 security fixes from 8.2.36** in PHP-CGI, PHP-FPM, sessions, PHAR, SOAP and the HTTP/FTP stream wrappers. |
| `-37` | The upstream test suite runs under autopkgtest instead of during the build. No code changes. |
| `-38` | Faster cleanup of old symlinks in the maintainer scripts. `preinst` no longer cleans up the unversioned `/etc/php/mods-available`. Upstream fix for a SOAP DTD node being matched as an element. |
| `-39` | Fixes for gaps in earlier security backports and for a `DatePeriod` error handling regression. `php-litespeed.init` `PIDFILE` substitution fixed. `php7.4-dev` depends on pkgconf or pkg-config. |
| `-40` | `tzdata-legacy` is suggested instead of recommended. |
| `-41` | Upstream fix for an OPcache range inference hang (GH-19679). |
| `-42` | Build fixes for OpenSSL 4.0, and the openssl tests adjusted to it. |
| `-43` | **13 security fixes from 8.2.37** in the Apache module, mysqlnd, shell escaping, sessions, SOAP, OPcache, PDO Firebird and the PHP-FPM status page. |

<details>
<summary>CVEs fixed in -43</summary>

As listed in the changelog:

- CVE-2026-151113: PHP Apache module use-after-free during internal redirects
- CVE-2026-150630: PHP Apache module memory corruption after an included script is aborted
- CVE-2024-8928: temporary files left behind by aborted requests can fill the disk
- CVE-2026-150387: PHP-FPM sample status page XSS via status values inserted as HTML
- CVE-2026-151070: MySQL string escaping bypass with the gb18030 charset can lead to SQL injection
- CVE-2026-151083: mysqlnd over-reads in greeting and column definition packets
- CVE-2026-150690: OPcache shared cache type confusion can crash PHP workers
- CVE-2026-151112: PDO Firebird BLOB fetch can return uninitialized memory
- CVE-2026-150728: session files handler leaks path existence in strict mode
- CVE-2026-151055: SOAP WSDL schema attribute that refers to itself can crash PHP
- CVE-2026-151056: SOAP WSDL schema group references resolved without a depth limit can crash PHP
- CVE-2026-128988: shell escaping bypass with legacy charsets can lead to command injection
- CVE-2026-150185: stale multibyte state in shell escaping can hang requests on ZTS builds

PHP 8.2.37 has two more advisories that `-43` does not carry: the JIT one (CVE-2026-150691; PHP 7.4 has no JIT) and the `DateTimeZone::getTransitions()` loop (CVE-2026-150739), which the maintainers have not backported to 8.0 or 7.4.

</details>

<details>
<summary>CVEs fixed in -36</summary>

As listed in the changelog:

- CVE-2026-129538: PHP-CGI out-of-bounds read and write during `PATH_INFO` correction
- CVE-2026-129496: timezone cache use-after-free can lead to remote code execution
- CVE-2026-129289: PHP-FPM request smuggling through an unread HTTP request body
- CVE-2026-129292: PHP-FPM status endpoint XSS via unescaped user and script fields
- CVE-2026-129291: PHP-FPM epoll use-after-free can lead to local privilege escalation
- CVE-2026-128090: PHAR OpenSSL signature bypass via algorithm downgrade
- CVE-2026-126714: partially overwritten session files can lead to remote code execution
- CVE-2026-115560: session serializer mismatch can lead to remote code execution
- CVE-2026-15353: SOAP information disclosure through malformed array dimensions
- CVE-2026-129506: SOAP use-after-free when processing DTD entity references
- CVE-2026-128064: mixed-case HTTPS and FTPS URLs can expose data in plaintext
- CVE-2026-127960: denial of service through folded HTTP response headers

</details>

## Why this exists

- The PPA (`ppa:ondrej/php`) no longer publishes php7.4 for bionic (18.04) or focal (20.04).
- Ondřej Surý still backports PHP security fixes to 7.4.33, as `1:7.4.33-NN`. They reach [packages.sury.org](https://packages.sury.org/php/) (his repository for Debian) first, and the PPA's jammy and noble builds later, if at all.
- Up to `-37` this project took the source package from the PPA. From `-43` on it takes it from packages.sury.org. It is the same source package: same upstream tarball, same patches, same `.dsc` signing key. Only the top changelog entry differs.
- The source is rebuilt **unmodified** inside an `ubuntu:18.04` container. Only the version number changes; the source, `debian/control` and patches are untouched.
- The resulting packages link against the 18.04 libraries (`libssl1.1`, `libsodium23`, …) and install with plain `apt-get`.

## How releases are built and tested

[`.github/workflows/release.yml`](.github/workflows/release.yml) runs when the maintainer starts it by hand. For each revision it:

1. Runs [`build-php74-bionic.sh`](build-php74-bionic.sh) on a GitHub-hosted runner.
2. Runs [`tests/fresh-install.sh`](tests/fresh-install.sh) in a clean `ubuntu:18.04` container: a fresh install with the bundled `php-common`.
3. Creates the tarball and a build provenance attestation for it and for every `.deb`. You can check these with [`gh attestation verify`](https://cli.github.com/manual/gh_attestation_verify).

It also runs [`tests/upgrade-rollback.sh`](tests/upgrade-rollback.sh) from the newest earlier release of this repository to the new build:

- Install the earlier release with its own `php-common`, including `libapache2-mod-php7.4` and the `php7.4` metapackage.
- Edit `php.ini` and `www.conf`.
- Upgrade, then roll back, with the exact commands from this README.
- Fail if an edited setting is lost, a config-file prompt appears, or apt removes anything.

After each step, the tests check:

- the installed package versions
- `php -v`
- `php-fpm7.4 -t` reports `test is successful`
- mbstring, gd, curl, bcmath, pdo_mysql, intl and `password_hash(PASSWORD_ARGON2ID)` all work

A release is published only if every step passes.

## Notes

### php-common

- `php7.4-common` requires a minimum `php-common` version, and it can rise between revisions: `-37` needs `>= 1:81~`, `-43` needs `>= 2:103~`. Check with `dpkg-deb -f php7.4-common_*.deb Depends`.
- The upgrade commands read that requirement and add the bundled `php-common` only when the installed one is older. Otherwise they leave `php-common` alone.
- That matters for `-37`: its bundled `php-common_101~+ubuntu18.04.1+local1_all.deb` sorts lower than the PPA's `2:101~+ubuntu22.04.1+deb.sury.org+1` (`ubuntu18.04` < `ubuntu22.04`), so installing it over the PPA's would be a downgrade. The commands do not pick it there.
- The bundled `php-common` declares `Breaks:` on old builds of PECL packages such as `php-imagick` and `php-redis`. If the dry run lists them under `Remv`, that is the reason. Stop there, and upgrade or rebuild those extensions first.
- Rebuilding `php-defaults` also produces `php`, `php-cli`, `php-mysql` and other metapackages. They point at PHP 8.x, so the releases include only `php-common`.

### PECL extensions

Extensions you compiled with `pecl` (for example `imagick.so`) don't need recompiling between 7.4.33 revisions. They all share PHP API `20190902`.
Websites run through FPM, which loads its own `conf.d`, so check with `sudo php-fpm7.4 -m`, not `php -m`.

## Build it yourself

You need:

- An amd64 machine running Ubuntu 22.04 or 24.04. Any release that can run Docker will do, because the build runs inside `ubuntu:18.04` and the host release doesn't affect the result.
- Root access. The script installs `docker.io` if it is missing.
- About 15 minutes on 8 cores.

```bash
sudo ./build-php74-bionic.sh                      # the revision now on packages.sury.org
sudo PHP74_REVISION=43 ./build-php74-bionic.sh    # the same, but stop unless it is -43
sudo SOURCE_ONLY=1 ./build-php74-bionic.sh        # only download and verify the source
# Packages and SHA256SUMS are written to /root/php74-bionic-debs/ (set OUT_DIR to change it)
```

What the script does inside the `ubuntu:18.04` container:

1. Fetches the packages.sury.org signing key and checks its fingerprint.
2. Adds the bookworm `deb-src` of packages.sury.org and runs `apt-get source php7.4`. apt verifies the source through the signed index.
3. Fetches the `.dsc` signing key and checks that it signed this apt-verified `.dsc`.
4. Extracts the source with `dpkg-source --require-valid-signature`, which checks the `.dsc` signature and every file's checksum.
5. Runs `apt-get build-dep ./`. Every build dependency is available on 18.04.
6. Runs `dch -b -v '1:7.4.33-NN+ubuntu18.04.1+local1' -D bionic`.
7. Runs `DEB_BUILD_OPTIONS="parallel=$(nproc) nocheck" dpkg-buildpackage -b -us -uc`.
8. Repeats the build for `php-defaults` to produce `php-common`.

packages.sury.org keeps only the current revision, so an older one cannot be built again. Keep the source of any build you may need to repeat.

The changelog entry is signed `Local backport build <root@localhost>` so that no personal details end up in the packages.

| Key | Fingerprint |
|---|---|
| packages.sury.org signing key (`InRelease`, DEB.SURY.ORG Automatic Signing Key) | `15058500A0235D97F5D10063B188E2B695BD4743` |
| `.dsc` signing key (Ondřej Surý, Automated PPA Upload Key) | `6A1AAD7AE5B401C6E259A7B257067BAA1314C7FC` |

### Build gotchas

- **`dch -b`** lets the version be set whatever suffix the source has. It was needed with the PPA's source, because `ubuntu18.04` sorts lower than its `ubuntu22.04`.
- **`apt-get source` warns `Download is performed unsandboxed as root`.** This is harmless.
- **apt can no longer find bionic.** If `archive.ubuntu.com` ever drops it, point the container's sources at `old-releases.ubuntu.com`.
- **The build passes `nocheck`.** Since `-37`, the packaging runs the upstream test suite under autopkgtest instead of at build time.

## For maintainers: publishing a release

1. Check the php7.4 revision on packages.sury.org:

   ```bash
   curl -s https://packages.sury.org/php/dists/bookworm/main/source/Sources.gz \
     | gunzip | awk '/^Package: php7\.4$/{f=1} f&&/^Version:/{print $2; exit}'
   ```

2. Open **Actions → Build and release → Run workflow**.
3. Leave the revision empty, or fill in the one from step 1 to make sure that is what gets built. packages.sury.org keeps no older revisions, so no other one can be built.
4. Wait for the run to finish, about 20 minutes. It also runs the upgrade and rollback test from the newest earlier release to the new build.

Notes:

- The repository must be public, because artifact attestations aren't available for private repositories on GitHub's free plans.
- An existing release is never overwritten. To rebuild one, delete the release and its tag first.
- The new release is marked as the latest release.

## Disclaimer

- This is an **unofficial** rebuild. It is not affiliated with or endorsed by Ondřej Surý, the PHP project, Debian or Canonical. Please don't report problems with these builds to them.
- PHP 7.4 reached upstream end of life on 2022-11-28, and Ubuntu 18.04 standard support ended on 2023-05-31. Treat these packages as a stopgap while you plan a migration.
- They are provided as is, with no warranty. Test before deploying.
- All the packaging and security backports are the work of Ondřej Surý and the Debian PHP team. If these packages help you, consider supporting their work: <https://deb.sury.org/>.

PHP is distributed under the PHP License 3.01. The license of each package is in `/usr/share/doc/<package>/copyright`.

## Repository layout

```
build-php74-bionic.sh           Build script (runs the build in an ubuntu:18.04 container)
check-upgrade.sh                Read-only check of a server before upgrading
tests/                          Install tests run by CI in clean ubuntu:18.04 containers
.github/workflows/release.yml   Build, test, attest and publish releases
.github/social-preview.*        Cover image and its HTML source
```

The `.deb` files are published only as release assets, never committed to git.
