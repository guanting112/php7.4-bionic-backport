#!/bin/bash
# Pre-upgrade check for a php7.4-bionic release. Read-only: it never installs,
# removes or edits anything, and it does not need root.
#
#   bash check-upgrade.sh [--brief] [RELEASE_DIRECTORY]
#
# RELEASE_DIRECTORY is an unpacked php7.4-bionic-7.4.33-NN directory; the default
# is the current directory. --brief prints one line, for checking many servers:
#
#   ssh web01 'bash -s -- --brief ~/php7.4-bionic-7.4.33-43' < check-upgrade.sh
#
# Exit status: 0 ready (or already up to date), 1 needs attention, 2 cannot check.

set -u
export LC_ALL=C

brief=0
dir=.
for arg in "$@"; do
  case $arg in
    --brief) brief=1 ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown option: $arg" >&2; exit 2 ;;
    *) dir=$arg ;;
  esac
done

cd "$dir" 2>/dev/null || { echo "cannot open $dir" >&2; exit 2; }
deb_of() { ls ./"$1"_*.deb 2>/dev/null | head -1; }
bundle_common=$(deb_of php7.4-common)
bundle_phpcommon=$(deb_of php-common)
if [ -z "$bundle_common" ] || [ -z "$bundle_phpcommon" ]; then
  echo "$PWD is not an unpacked php7.4-bionic release (php7.4-common or php-common .deb missing)" >&2
  exit 2
fi
command -v dpkg-deb >/dev/null && command -v apt-get >/dev/null || { echo "needs dpkg and apt" >&2; exit 2; }

issues=()   # things to resolve before upgrading
notes=()    # worth knowing, not blocking
issue() { issues+=("$*"); }
note() { notes+=("$*"); }

installed_version() { # prints the version if the package is installed
  dpkg-query -W -f='${db:Status-Status} ${Version}\n' "$1" 2>/dev/null | awk '$1 == "installed" { print $2; exit }'
}
origin() {
  case $1 in
    *+local1) echo "this project" ;;
    *deb.sury.org*) echo "ppa:ondrej/php" ;;
    *ubuntu*) echo "Ubuntu" ;;
    *) echo "other" ;;
  esac
}

# --- System -----------------------------------------------------------------
os_id=$(. /etc/os-release 2>/dev/null; echo "${ID:-?} ${VERSION_ID:-?}")
arch=$(dpkg --print-architecture)
[ "$os_id" = "ubuntu 18.04" ] || issue "This release is for Ubuntu 18.04; this system is $os_id."
[ "$arch" = amd64 ] || issue "This release is for amd64; this system is $arch."

# --- Release ----------------------------------------------------------------
target=$(dpkg-deb -f "$bundle_common" Version)
need=$(dpkg-deb -f "$bundle_common" Depends | sed -n 's/.*php-common (>= \([^)]*\)).*/\1/p')
bundled_phpcommon=$(dpkg-deb -f "$bundle_phpcommon" Version)
sums=skipped
if [ -f SHA256SUMS ]; then
  if sha256sum -c --quiet SHA256SUMS >/dev/null 2>&1; then sums=OK; else sums=FAILED; issue "sha256sum -c SHA256SUMS fails: the release files are damaged or incomplete."; fi
fi

# --- What is installed now ----------------------------------------------------
php_pkgs=$(dpkg-query -W -f='${db:Status-Status} ${binary:Package} ${Version}\n' 'php*' 'libapache2-mod-php*' 'libphp*' 2>/dev/null \
  | awk '$1 == "installed" { sub(/:.*/, "", $2); print $2, $3 }' | sort)
current=$(installed_version php7.4-common)
state=fresh
if [ -n "$current" ]; then
  if dpkg --compare-versions "$current" lt "$target"; then state=upgrade
  elif dpkg --compare-versions "$current" eq "$target"; then state=current
  else state=newer; note "php7.4 $current is newer than this release ($target)."
  fi
fi

# Packages from this release that are installed (the README's upgrade list)
pk=()
for f in ./*.deb; do
  n=${f#./}; n=${n%%_*}
  [ "$n" = php-common ] && continue
  [ -n "$(installed_version "$n")" ] && pk+=("$f")
done

# php7.4 packages that this release does not contain (PECL extensions and the like)
not_in_release=()
while read -r n v; do
  [ -z "$n" ] && continue
  case $n in php7.4*|libapache2-mod-php7.4|libphp7.4*) ;; *) continue ;; esac
  [ -n "$(deb_of "$n")" ] || not_in_release+=("$n $v")
done <<<"$php_pkgs"

other_versions=$(awk '{ if (match($1, /^(php|libapache2-mod-php|libphp)[0-9]+\.[0-9]+/)) { v = substr($1, RSTART, RLENGTH); sub(/^[a-z2-]*php/, "", v); if (v != "7.4") print v } }' <<<"$php_pkgs" | sort -uV | tr '\n' ' ')
[ -n "$other_versions" ] && note "Other PHP versions are installed ($other_versions). They share php-common with php7.4."

# --- php-common ----------------------------------------------------------------
installed_phpcommon=$(installed_version php-common)
common_action=keep
if [ "$state" != current ] && [ "$state" != newer ]; then
  if [ -z "$installed_phpcommon" ]; then
    common_action=install
  elif dpkg --compare-versions "$installed_phpcommon" lt "$need"; then
    common_action=upgrade
  fi
fi

# Installed packages that the bundled php-common declares Breaks: on
broken=()
if [ "$common_action" != keep ]; then
  while IFS= read -r rel; do
    rel=$(echo "$rel" | sed 's/^ *//; s/ *$//')
    [ -z "$rel" ] && continue
    name=${rel%% *}
    op=$(echo "$rel" | sed -n 's/^[^ ]* (\([<>=]*\) .*/\1/p')
    ver=$(echo "$rel" | sed -n 's/^[^ ]* ([<>=]* \(.*\))$/\1/p')
    v=$(installed_version "$name")
    [ -z "$v" ] && continue
    if [ -z "$op" ]; then broken+=("$name $v (breaks: any version)"); continue; fi
    case $op in '<<') cmp=lt ;; '<=') cmp=le ;; '=') cmp=eq ;; '>=') cmp=ge ;; '>>') cmp=gt ;; *) continue ;; esac
    dpkg --compare-versions "$v" "$cmp" "$ver" && broken+=("$name $v (php-common breaks $op $ver)")
  done < <(dpkg-deb -f "$bundle_phpcommon" Breaks | tr ',' '\n')
fi

# --- Held packages ----------------------------------------------------------------
held=$(apt-mark showhold 2>/dev/null | grep -E '^(php|libapache2-mod-php|libphp)' | paste -sd' ' -)
[ -n "$held" ] && issue "Held packages block the upgrade: $held (apt-mark unhold them first, or keep this server on its current release)."

# --- Simulated upgrade --------------------------------------------------------------
removed=()
lost_ext=()
sim_result="not run"
if [ "$state" = upgrade ]; then
  args=("${pk[@]}")
  [ "$common_action" != keep ] && args+=("$bundle_phpcommon")
  sim=$(apt-get install -s "${args[@]}" 2>&1); rc=$?
  if [ $rc -ne 0 ]; then
    sim_result="FAILED"
    issue "The simulated upgrade fails: $(grep -E '^(E:| [^ ].*: Depends|.*: Breaks)' <<<"$sim" | head -5 | tr '\n' ' ')"
  else
    # "Remv name [version] ..." (apt may append more bracketed details)
    while read -r n v; do removed+=("${n%%:*} $v"); done < <(sed -n 's/^Remv \([^ ]*\) \[\([^]]*\)\].*/\1 \2/p' <<<"$sim")
    sim_result="OK, $(grep -c '^Inst ' <<<"$sim") packages upgraded or installed, ${#removed[@]} removed"
    if [ ${#removed[@]} -gt 0 ]; then
      issue "The upgrade would remove: $(printf '%s, ' "${removed[@]%% *}" | sed 's/, $//')."
      # PHP 7.4 extensions (API 20190902) that would go with them
      for so in /usr/lib/php/20190902/*.so; do
        [ -e "$so" ] || continue
        owner=$(dpkg -S "$so" 2>/dev/null | head -1 | cut -d: -f1)
        for r in "${removed[@]}"; do
          [ "${r%% *}" = "$owner" ] && lost_ext+=("$(basename "$so" .so) (from $owner)")
        done
      done
      if [ ${#lost_ext[@]} -gt 0 ]; then
        issue "PHP 7.4 would lose these extensions: $(printf '%s, ' "${lost_ext[@]}" | sed 's/, $//')."
      else
        note "No PHP 7.4 extension (.so in /usr/lib/php/20190902) belongs to the removed packages."
      fi
    fi
  fi
elif [ "$state" = fresh ]; then
  note "php7.4 is not installed. Use the README's fresh install steps."
fi

# --- Services and edited config ---------------------------------------------------
services=()
systemctl is-active --quiet php7.4-fpm 2>/dev/null && services+=("php7.4-fpm")
[ -e /etc/apache2/mods-enabled/php7.4.load ] && systemctl is-active --quiet apache2 2>/dev/null && services+=("apache2 (mod_php7.4)")
[ ${#services[@]} -gt 0 ] && [ "$state" = upgrade ] && note "These services restart during the upgrade: ${services[*]}."
edited=0
if [ -n "$current" ]; then
  mapfile -t conf_pkgs < <(awk '$1 ~ /^(php7\.4|libapache2-mod-php7\.4|php-common$)/ { print $1 }' <<<"$php_pkgs")
  while read -r path sum _; do
    [ -f "$path" ] || continue
    [ "$(md5sum "$path" | cut -d' ' -f1)" = "$sum" ] || edited=$((edited + 1))
  done < <(dpkg-query -W -f='${Conffiles}\n' "${conf_pkgs[@]}" 2>/dev/null | awk 'NF >= 2')
  [ $edited -gt 0 ] && note "$edited edited config file(s) under /etc are kept by the README's --force-confold upgrade."
fi

# --- Verdict ------------------------------------------------------------------------
if [ ${#issues[@]} -gt 0 ]; then verdict=ATTENTION; status=1
elif [ "$state" = current ]; then verdict="UP TO DATE"; status=0
elif [ "$state" = fresh ]; then verdict="NOT INSTALLED"; status=0
elif [ "$state" = newer ]; then verdict="NEWER INSTALLED"; status=0
else verdict=READY; status=0
fi

case $common_action in
  keep) common_text="keep ${installed_phpcommon:-none}" ;;
  install) common_text="install $bundled_phpcommon" ;;
  upgrade) common_text="$installed_phpcommon -> $bundled_phpcommon" ;;
esac

if [ $brief -eq 1 ]; then
  lost=$(printf '%s,' "${lost_ext[@]%% *}" | sed 's/,$//')
  rem=$(printf '%s,' "${removed[@]%% *}" | sed 's/,$//')
  echo "$(hostname) | $verdict | php7.4 ${current:-none} -> $target | php-common $common_text | removes: ${rem:--} | loses ext: ${lost:--} | held: ${held:--}"
  exit $status
fi

line() { printf '  %-22s %s\n' "$1" "$2"; }
echo "== System"
line "host" "$(hostname)"
line "OS / arch" "$os_id / $arch"
echo
echo "== Release in $PWD"
line "php7.4" "$target"
line "requires php-common" ">= $need"
line "bundled php-common" "$bundled_phpcommon"
line "SHA256SUMS" "$sums"
echo
echo "== Installed"
if [ -z "$php_pkgs" ]; then
  echo "  (no PHP packages)"
else
  while read -r n v; do printf '  %-28s %-44s %s\n' "$n" "$v" "[$(origin "$v")]"; done <<<"$php_pkgs"
fi
echo
echo "== Upgrade plan"
line "php7.4" "${current:-not installed} -> $target ($state)"
case $common_action in
  keep) line "php-common" "${installed_phpcommon:-none}: kept (>= $need)" ;;
  install) line "php-common" "not installed: the bundled $bundled_phpcommon is installed" ;;
  upgrade) line "php-common" "$installed_phpcommon is older than $need: upgraded to the bundled $bundled_phpcommon" ;;
esac
[ "$state" = upgrade ] && line "packages to upgrade" "${#pk[@]}"
line "dry run" "$sim_result"
if [ ${#not_in_release[@]} -gt 0 ]; then
  echo "  php7.4 packages not in this release (left as they are):"
  printf '    %s\n' "${not_in_release[@]}"
fi
if [ ${#broken[@]} -gt 0 ]; then
  echo "  installed packages that the bundled php-common breaks:"
  printf '    %s\n' "${broken[@]}"
  for b in "${broken[@]}"; do
    n=${b%% *}
    so=$(dpkg -L "$n" 2>/dev/null | grep -E '^/usr/lib/php/[0-9]+/.*\.so$' | tr '\n' ' ')
    [ -n "$so" ] && echo "      $n contains: $so"
  done
fi
if [ ${#removed[@]} -gt 0 ]; then
  echo "  the dry run removes:"
  printf '    %s\n' "${removed[@]}"
fi
if [ ${#lost_ext[@]} -gt 0 ]; then
  echo "  PHP 7.4 extensions lost with them:"
  printf '    %s\n' "${lost_ext[@]}"
fi
echo
echo "== Result: $verdict"
for i in "${issues[@]}"; do echo "  ! $i"; done
for n in "${notes[@]}"; do echo "  - $n"; done
if [ "$verdict" = READY ]; then
  echo "  Next: run the README's upgrade commands in this directory."
fi
exit $status
