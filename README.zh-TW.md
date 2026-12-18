# Ubuntu 18.04 用的 PHP 7.4.33-43，已含最新安全修補

[![Build and release](https://github.com/guanting112/php7.4-bionic-backport/actions/workflows/release.yml/badge.svg)](https://github.com/guanting112/php7.4-bionic-backport/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/guanting112/php7.4-bionic-backport?label=release)](https://github.com/guanting112/php7.4-bionic-backport/releases/latest)
[![Build provenance](https://img.shields.io/badge/build%20provenance-attested-2ea44f?logo=githubactions&logoColor=white)](https://github.com/guanting112/php7.4-bionic-backport/attestations)
![PHP 7.4.33](https://img.shields.io/badge/PHP-7.4.33-777BB4?logo=php&logoColor=white)
![Ubuntu 18.04](https://img.shields.io/badge/Ubuntu-18.04%20bionic%2C%20amd64-E95420?logo=ubuntu&logoColor=white)
![Unofficial](https://img.shields.io/badge/status-unofficial-lightgrey)

[English](README.md) | 繁體中文

![PHP 7.4 for Ubuntu 18.04 bionic：從 Ondřej Surý 的原始碼重新編譯、含安全修補的 php7.4 deb 套件](.github/social-preview.png)

把 Ondřej Surý 的 `php7.4` 套件（[packages.sury.org](https://packages.sury.org/php/)，之前是[他的 PPA](https://launchpad.net/~ondrej/+archive/ubuntu/php)），重新編譯給 **Ubuntu 18.04 LTS (bionic)、amd64** 使用。這是非官方的版本。

每個版本都由 [GitHub Actions](.github/workflows/release.yml) 公開編譯和測試，並附上可以自行驗證的 build provenance attestation（建置來源證明）。

> [!IMPORTANT]
> **請使用 `7.4.33-43`，它已經包含 PHP 7.4 最新的安全修補。**
> 到 PHP 8.2.37（2026-12-17）為止、移植到 PHP 7.4.33 的修補都在裡面，其中包括：
>
> - **`-43` 修補的 13 個 CVE**（來自 PHP 8.2.37）：包含 mysqlnd 在 gb18030 編碼下的 SQL injection、舊式字元集下 shell escaping 被繞過造成的指令注入、Apache 模組的 use-after-free 和記憶體損毀，以及 mysqlnd、SOAP、session、OPcache 的漏洞。
> - **`-36` 修補的 12 個 CVE**（來自 PHP 8.2.36）：包含 session 和時區快取可能造成的遠端執行程式碼、PHP-FPM 的 request smuggling 和權限提升、PHP-CGI 越界讀寫、PHAR 簽章繞過，以及 SOAP 的漏洞。
> - **`-32` 修補的 CVE-2024-11235**：`php_request_shutdown` 的 use-after-free。
>
> 完整清單見 [-31 到 -43 改了什麼](#-31-到--43-改了什麼)。

## 下載和驗證

請使用 **`7.4.33-43`**。`7.4.33-37` 和 `7.4.33-31` 只留給退版用，缺少上面部分或全部的安全修補。

在 18.04 主機上：

```bash
V=7.4.33-43
wget "https://github.com/guanting112/php7.4-bionic-backport/releases/download/$V/php7.4-bionic-$V-amd64.tar"
tar xf "php7.4-bionic-$V-amd64.tar"
cd "php7.4-bionic-$V"
sha256sum -c SHA256SUMS
```

要確認檔案的來源，在任何一台裝了 [GitHub CLI](https://cli.github.com/) 的電腦上執行下面的指令，主機本身不用裝：

```bash
gh attestation verify php7.4-bionic-7.4.33-43-amd64.tar --repo guanting112/php7.4-bionic-backport
```

驗證通過代表這個檔案是本 repo 的 workflow，在 GitHub 的機器上，從某個特定 commit 編出來的。
輸出裡會附上 commit 和 workflow 執行紀錄的連結，完整的編譯 log 都看得到。發佈的檔案不是在任何人自己的電腦上編的。

如果要升級，建議**同時下載 `7.4.33-37`**。這樣就算主機連不到 GitHub，也還能退版。

下面的指令請用 **bash** 執行（Ubuntu 預設就是 bash）。zsh 不會把 `$pk` 拆成多個參數，要改寫成 `${=pk}`。

## 升級前先檢查主機

[`check-upgrade.sh`](check-upgrade.sh) 會用和下面升級指令相同的方式挑選套件、跑一樣的模擬，告訴你這台主機升級時會有什麼變動。它只讀取，不會改任何東西，也不需要 root。

```bash
wget https://raw.githubusercontent.com/guanting112/php7.4-bionic-backport/main/check-upgrade.sh
bash check-upgrade.sh php7.4-bionic-7.4.33-43
```

最後會印出 `READY`、`UP TO DATE`、`NOT INSTALLED` 或 `ATTENTION`（結束碼 1），並列出：

- `php-common` 會保留還是被換掉，以及附的 php-common 宣告 `Breaks` 的已安裝套件，例如 PPA 舊版的 `php-redis`、`php-imagick`；
- 模擬升級時會被移除的套件，以及會跟著消失的 PHP 7.4 擴充（`.so` 檔）；
- 被 hold 的套件、其他 PHP 版本，以及升級時會重啟的服務。

要檢查很多台主機時加上 `--brief`，每台只印一行。每台主機要先解開 Release：

```bash
for h in $(cat hosts.txt); do
  ssh "$h" 'bash -s -- --brief ~/php7.4-bionic-7.4.33-43' < check-upgrade.sh
done
```

## 升級現有的 PHP 7.4

適用於已經裝了 php7.4 的主機，例如 PPA 最後一批給 18.04 的版本，或本 repo 較舊的版本。
指令只會升級這台**已經裝了**的套件，不會多裝，所以每台主機都可以用同一套步驟。

```bash
cd php7.4-bionic-7.4.33-43
sha256sum -c SHA256SUMS

# 備份設定檔
sudo cp -a /etc/php/7.4 /root/etc-php-7.4.bak-$(date +%F)

# 只挑這台主機已經裝了的套件
pk=$(for f in *.deb; do n=${f%%_*}; [ "$n" = php-common ] && continue; dpkg-query -W -f='${Status}' "$n" 2>/dev/null | grep -q 'ok installed' && echo "./$f"; done)
# 主機上的 php-common 比 php7.4-common 要求的舊，才把附的 php-common 加進去
need=$(dpkg-deb -f php7.4-common_*.deb Depends | sed -n 's/.*php-common (>= \([^)]*\)).*/\1/p')
dpkg --compare-versions "$(dpkg-query -W -f='${Version}' php-common 2>/dev/null)" ge "$need" || pk="$pk $(ls ./php-common_*.deb)"
echo "$pk"

# 先模擬一次。有印出 "dry run OK" 才繼續；apt 要移除的套件會被列出來
sim=$(apt-get install -s $pk) && ! grep '^Remv' <<<"$sim" && echo "dry run OK"

sudo UCF_FORCE_CONFFOLD=1 apt-get install -o Dpkg::Options::=--force-confold $pk

dpkg-query -W php7.4-cli php7.4-fpm      # 要看到 1:7.4.33-43+ubuntu18.04.1+local1
sudo php-fpm7.4 -t && sudo systemctl status php7.4-fpm --no-pager
```

- `UCF_FORCE_CONFFOLD=1` 和 `--force-confold` 會保留你改過的 `php.ini`、`www.conf` 等設定檔，也不會跳出設定檔詢問。
- 按下確認前，先看 apt 列出的清單：應該只有升級，沒有要移除的套件。前面的模擬就是先檢查這件事。
- 升級時 php-fpm 會重啟，有用 `libapache2-mod-php7.4` 的話 Apache 也會重啟，會有短暫中斷。
- 建議先升一台，確認網站正常再升其他台。

## 全新安裝

主機上還沒有 PHP 時：

```bash
cd php7.4-bionic-7.4.33-43
sha256sum -c SHA256SUMS
sudo apt-get update
sudo apt-get install ./php-common_*.deb \
  ./php7.4-{common,json,opcache,readline,cli,fpm,mysql,mbstring,xml,curl,gd,zip,bcmath,intl}_*.deb
```

`{…}` 裡的擴充可以依需要增減，其他相依套件 apt 會從 Ubuntu 18.04 的套件庫自動安裝。

## 退回 -37

照上面「下載和驗證」的步驟，把 `V` 改成 `7.4.33-37`，下載並解開 tarball，然後：

```bash
cd php7.4-bionic-7.4.33-37
sha256sum -c SHA256SUMS
pk=$(for f in *.deb; do n=${f%%_*}; [ "$n" = php-common ] && continue; dpkg-query -W -f='${Status}' "$n" 2>/dev/null | grep -q 'ok installed' && echo "./$f"; done)
echo "$pk"
sudo UCF_FORCE_CONFFOLD=1 apt-get install --allow-downgrades -o Dpkg::Options::=--force-confold $pk

dpkg-query -W php7.4-cli php7.4-fpm      # 要看到 1:7.4.33-37+ubuntu18.04.1+local1
sudo php-fpm7.4 -t && sudo systemctl status php7.4-fpm --no-pager
```

`php-common` 會維持在新版，不會退回。`-37` 可以搭配新版的 `php-common` 使用，升級和退版測試有驗證這一點。

## 怎麼確認目前裝的是哪一版

`php -v` 只會顯示 `PHP 7.4.33`，看不到 `-NN`。
這是因為打包時會去改 `configure.ac` 的 `EXTRA_VERSION`，但 PHP 7.4 的 `configure.ac` 已經沒有這一行，所以改不到。

請改用下面任一種方法：

- `dpkg-query -W php7.4-cli php7.4-fpm`
- 看 `php -v` 的 `built:` 時間。每個 Release 的說明和 `BUILD-INFO.txt` 都有列出。

因為 `php -v` 的版號一直是 `7.4.33`，只比對版號的弱點掃描工具，可能還是會回報 `-43` 已經修好的 CVE。要確認裝了哪些修補，請看 changelog：`zcat /usr/share/doc/php7.4-common/changelog.Debian.gz | less`。

## 提供的版本

| Release | 套件版號 | 來源 | 用途 |
|---|---|---|---|
| [`7.4.33-43`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-43) | `1:7.4.33-43+ubuntu18.04.1+local1` | `1:7.4.33-43+debsuryorg12.1+1`（packages.sury.org） | **建議使用**，全新安裝和升級 |
| [`7.4.33-37`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-37) | `1:7.4.33-37+ubuntu18.04.1+local1` | `1:7.4.33-37+ubuntu22.04.1+deb.sury.org+1`（PPA） | 只給退版用，沒有 `-38` 到 `-43` 的修補 |
| [`7.4.33-31`](https://github.com/guanting112/php7.4-bionic-backport/releases/tag/7.4.33-31) | `1:7.4.33-31+ubuntu18.04.1+local1` | `1:7.4.33-31+ubuntu22.04.1+deb.sury.org+1`（PPA） | 只給退版用，沒有 `-32` 到 `-43` 的修補 |

每個 Release 裡有：

| 檔案 | 內容 |
|---|---|
| `php7.4-bionic-7.4.33-NN-amd64.tar` | 下面所有檔案打包成一個檔。**下載這個就好。** |
| `*.deb` | `php7.4` 原始碼編出的全部 38 個套件（`cli`、`fpm`、`cgi`、`libapache2-mod-php7.4`、`dev` 和所有擴充），加上 `php-common`。不含除錯符號套件。 |
| `SHA256SUMS` | 所有 `.deb` 的 checksum |
| `BUILD-INFO.txt` | 套件版號、來源版號、`php -v` 的輸出、git commit、workflow 執行紀錄 |
| `*.buildinfo`、`*.changes` | Debian 的編譯資訊 |

`.deb` 也有一個一個附在 Release 上，但 GitHub 會把檔名裡的 `~` 改成 `.`：`php-common_101~+…` 會變成 `php-common_101.+…`，跟 `SHA256SUMS` 對不起來。tarball 裡的檔名是原本的，所以請下載 tarball。

### -31 到 -43 改了什麼

整理自 Debian changelog（`zcat /usr/share/doc/php7.4-common/changelog.Debian.gz`）：

| 版本 | 內容 |
|---|---|
| `-32` | 修正 `fpm_status_export_to_zval` 的 segfault（來自 8.1.27）。修正 CVE-2024-11235，`php_request_shutdown` 的 use-after-free（來自 8.3.19）。 |
| `-33` | 修正 OpenSSL 3 下 `openssl_csr_get_public_key()` 會回傳私鑰的問題。`imagetruecolortopalette()` 不再使用 libimagequant。修正測試。 |
| `-34` | 修正 imap `utf8_to_mutf7()` 的 configure 檢查。保留 `enchant_dict_is_in_session()` 別名。 |
| `-35` | 修正 `fpm_get_status()` 的多個問題。 |
| `-36` | **從 8.2.36 移植 12 個安全修補**，涵蓋 PHP-CGI、PHP-FPM、session、PHAR、SOAP，以及 HTTP/FTP stream wrapper。 |
| `-37` | 上游測試改到 autopkgtest 跑，不在編譯時跑。程式碼沒有變動。 |
| `-38` | 加快維護腳本清理舊 symlink 的速度。`preinst` 不再清理沒有版號的 `/etc/php/mods-available`。上游修正 SOAP 把 DTD 節點當成元素的問題。 |
| `-39` | 補上之前安全修補移植時的遺漏，修正 `DatePeriod` 錯誤處理的回歸。修正 `php-litespeed.init` 的 `PIDFILE` 替換。`php7.4-dev` 改成依賴 pkgconf 或 pkg-config。 |
| `-40` | `tzdata-legacy` 從建議安裝（Recommends）改成選用（Suggests）。 |
| `-41` | 上游修正 OPcache range inference 卡住的問題（GH-19679）。 |
| `-42` | 修正在 OpenSSL 4.0 下編譯失敗的問題，並調整 openssl 測試。 |
| `-43` | **從 8.2.37 移植 13 個安全修補**，涵蓋 Apache 模組、mysqlnd、shell escaping、session、SOAP、OPcache、PDO Firebird 和 PHP-FPM status 頁面。 |

<details>
<summary>-43 修補的 CVE</summary>

以 changelog 的原文為準：

- CVE-2026-151113：Apache 模組處理內部重新導向時 use-after-free
- CVE-2026-150630：Apache 模組在 include 的程式被中止後記憶體損毀
- CVE-2024-8928：被中止的 request 留下暫存檔，可能塞滿磁碟
- CVE-2026-150387：PHP-FPM 範例 status 頁面把狀態值當 HTML 插入，造成 XSS
- CVE-2026-151070：使用 gb18030 編碼時 MySQL 字串跳脫可被繞過，可能導致 SQL injection
- CVE-2026-151083：mysqlnd 處理 greeting 和欄位定義封包時越界讀取
- CVE-2026-150690：OPcache 共用快取 type confusion，可能讓 PHP worker 當掉
- CVE-2026-151112：PDO Firebird 讀取 BLOB 時可能回傳未初始化的記憶體
- CVE-2026-150728：strict mode 下 session files handler 洩漏路徑是否存在
- CVE-2026-151055：SOAP WSDL schema 的 attribute 參照自己時，可能讓 PHP 當掉
- CVE-2026-151056：SOAP WSDL schema 的 group 參照沒有深度限制，可能讓 PHP 當掉
- CVE-2026-128988：使用舊式字元集時 shell escaping 可被繞過，可能導致指令注入
- CVE-2026-150185：shell escaping 殘留的多位元組狀態，可能讓 ZTS 版本的 request 卡住

PHP 8.2.37 另外還有兩個安全公告，`-43` 沒有收：JIT 的那個（CVE-2026-150691，PHP 7.4 沒有 JIT），以及 `DateTimeZone::getTransitions()` 的無限迴圈（CVE-2026-150739），維護者沒有移植到 8.0 和 7.4。

</details>

<details>
<summary>-36 修補的 CVE</summary>

以 changelog 的原文為準：

- CVE-2026-129538：PHP-CGI 修正 `PATH_INFO` 時越界讀寫
- CVE-2026-129496：時區快取 use-after-free，可能導致遠端執行程式碼
- CVE-2026-129289：PHP-FPM 透過未讀取的 HTTP request body 進行 request smuggling
- CVE-2026-129292：PHP-FPM status 頁面沒有跳脫 user 和 script 欄位，造成 XSS
- CVE-2026-129291：PHP-FPM epoll use-after-free，可能導致本機權限提升
- CVE-2026-128090：PHAR OpenSSL 簽章可透過演算法降級繞過
- CVE-2026-126714：session 檔案被部分覆寫時，可能導致遠端執行程式碼
- CVE-2026-115560：session serializer 不一致，可能導致遠端執行程式碼
- CVE-2026-15353：SOAP 處理格式錯誤的陣列維度時洩漏資訊
- CVE-2026-129506：SOAP 處理 DTD entity reference 時 use-after-free
- CVE-2026-128064：大小寫混用的 HTTPS、FTPS 網址可能以明文傳送資料
- CVE-2026-127960：折行的 HTTP response header 造成阻斷服務

</details>

## 為什麼要做這個

- PPA（`ppa:ondrej/php`）已經不再為 18.04 和 20.04 出 php7.4。
- Ondřej Surý 還持續把 PHP 的安全修補移植到 7.4.33，版號是 `1:7.4.33-NN`。新版會先出現在 [packages.sury.org](https://packages.sury.org/php/)（他給 Debian 用的套件庫），之後才可能出現在 PPA 的 jammy、noble。
- 到 `-37` 為止，這個專案從 PPA 取原始碼套件；從 `-43` 開始改從 packages.sury.org 取。兩邊是同一份原始碼套件：上游 tarball、patch、`.dsc` 的簽章金鑰都一樣，只差 changelog 最上面一筆。
- 原始碼**原封不動**，放進 `ubuntu:18.04` 容器重新編譯。除了版號，原始碼、`debian/control` 和 patch 都沒有改。
- 編出來的套件連結的是 18.04 的函式庫（`libssl1.1`、`libsodium23`…），可以直接用 `apt-get` 安裝。

## 編譯和測試流程

[`.github/workflows/release.yml`](.github/workflows/release.yml) 由維護者手動執行，每個版本會做這些事：

1. 在 GitHub 的機器上執行 [`build-php74-bionic.sh`](build-php74-bionic.sh)。
2. 在乾淨的 `ubuntu:18.04` 容器裡跑 [`tests/fresh-install.sh`](tests/fresh-install.sh)，用附的 `php-common` 做全新安裝。
3. 打包 tarball，並替 tarball 和每個 `.deb` 產生 build provenance attestation，可以用 [`gh attestation verify`](https://cli.github.com/manual/gh_attestation_verify) 檢查。

還會跑 [`tests/upgrade-rollback.sh`](tests/upgrade-rollback.sh)，從本 repo 上一個 Release 升到這次編的版本，再退回：

- 先裝上一個 Release，用它自己附的 `php-common`，包含 `libapache2-mod-php7.4` 和 `php7.4` metapackage。
- 修改 `php.ini` 和 `www.conf`。
- 用這份 README 裡**一模一樣的指令**升級，再退版。
- 只要有改過的設定不見、跳出設定檔詢問，或 apt 移除了任何套件，就算失敗。

每一步做完都會檢查：

- 安裝的套件版號
- `php -v`
- `php-fpm7.4 -t` 顯示 `test is successful`
- mbstring、gd、curl、bcmath、pdo_mysql、intl、`password_hash(PASSWORD_ARGON2ID)` 都正常

全部通過才會發佈 Release。

## 注意事項

### php-common

- `php7.4-common` 對 `php-common` 有最低版本要求，而且不同版本會提高：`-37` 要 `>= 1:81~`，`-43` 要 `>= 2:103~`。可以用 `dpkg-deb -f php7.4-common_*.deb Depends` 查。
- 升級指令會讀出這個要求，只有主機上的 `php-common` 比較舊時，才會一起裝附的 `php-common`，否則不動它。
- 這對 `-37` 很重要：它附的 `php-common_101~+ubuntu18.04.1+local1_all.deb`，依字串排序比 PPA 的 `2:101~+ubuntu22.04.1+deb.sury.org+1` 小（`ubuntu18.04` < `ubuntu22.04`），裝上去等於降版。這種主機上指令不會選它。
- 附的 `php-common` 對舊版的 PECL 套件（例如 `php-imagick`、`php-redis`）宣告了 `Breaks:`。如果模擬時這些套件出現在 `Remv`，原因就在這裡。請先停下來，把這些擴充升級或重編後再升級。
- 重編 `php-defaults` 也會產出 `php`、`php-cli`、`php-mysql` 等 metapackage。它們指向 PHP 8.x，所以 Release 裡只放 `php-common`。

### PECL 擴充

用 `pecl` 自己編的擴充（例如 `imagick.so`），在 7.4.33 各版之間不用重編，因為 PHP API 版本都是 `20190902`。
網站走的是 fpm，fpm 有自己的 `conf.d`，所以要用 `sudo php-fpm7.4 -m` 檢查，不是 `php -m`。

## 自己編譯

需要：

- 一台 amd64、Ubuntu 22.04 或 24.04 的機器。其實只要能跑 Docker 都可以，因為編譯是在 `ubuntu:18.04` 容器裡進行，跟主機是哪一版無關。
- root 權限。沒有 Docker 的話，script 會自己裝 `docker.io`。
- 8 核心約 15 分鐘。

```bash
sudo ./build-php74-bionic.sh                      # packages.sury.org 上目前的版本
sudo PHP74_REVISION=43 ./build-php74-bionic.sh    # 同上，但不是 -43 就停止
sudo SOURCE_ONLY=1 ./build-php74-bionic.sh        # 只下載並驗證原始碼，不編譯
# 產出在 /root/php74-bionic-debs/（可用 OUT_DIR 指定）
```

script 在 `ubuntu:18.04` 容器裡會做這些事：

1. 下載 packages.sury.org 的簽章金鑰，檢查指紋。
2. 加入 packages.sury.org 的 bookworm `deb-src`，執行 `apt-get source php7.4`。apt 會透過有簽章的套件清單驗證原始碼。
3. 下載 `.dsc` 的簽章金鑰，確認這份 apt 驗證過的 `.dsc` 是它簽的。
4. 用 `dpkg-source --require-valid-signature` 解開原始碼，同時檢查 `.dsc` 簽章和每個檔案的 checksum。
5. 執行 `apt-get build-dep ./`。18.04 上所有編譯相依套件都裝得到。
6. 執行 `dch -b -v '1:7.4.33-NN+ubuntu18.04.1+local1' -D bionic`。
7. 執行 `DEB_BUILD_OPTIONS="parallel=$(nproc) nocheck" dpkg-buildpackage -b -us -uc`。
8. 用同樣方式編 `php-defaults`，產出 `php-common`。

packages.sury.org 只保留目前的版本，舊版沒辦法再編一次。之後可能要重編的版本，請自己留一份原始碼。

changelog 的簽名固定是 `Local backport build <root@localhost>`，套件裡不會留下個人資料。

| 金鑰 | 指紋 |
|---|---|
| packages.sury.org 套件庫簽章（`InRelease`，DEB.SURY.ORG Automatic Signing Key） | `15058500A0235D97F5D10063B188E2B695BD4743` |
| `.dsc` 簽章（Ondřej Surý, Automated PPA Upload Key） | `6A1AAD7AE5B401C6E259A7B257067BAA1314C7FC` |

### 編譯時會遇到的狀況

- **`dch -b`**：不管原始碼的版號後綴是什麼，都能設定新版號。用 PPA 的原始碼時一定要加，因為 `ubuntu18.04` 依字串排序比它的 `ubuntu22.04` 小。
- **`apt-get source` 出現 `Download is performed unsandboxed as root` 警告**，不影響結果。
- **apt 找不到 bionic。** 如果哪天 `archive.ubuntu.com` 移除了 bionic，把容器的套件來源改成 `old-releases.ubuntu.com`。
- **編譯時帶了 `nocheck`。** 從 `-37` 開始，上游測試改由 autopkgtest 執行，不在編譯時跑。

## 給維護者：發佈新版本

1. 查 packages.sury.org 上 php7.4 目前的版本：

   ```bash
   curl -s https://packages.sury.org/php/dists/bookworm/main/source/Sources.gz \
     | gunzip | awk '/^Package: php7\.4$/{f=1} f&&/^Version:/{print $2; exit}'
   ```

2. 打開 **Actions → Build and release → Run workflow**。
3. 版本留空，或填第 1 步查到的版本，確保編的是它。packages.sury.org 不保留舊版，所以沒辦法編其他版本。
4. 等它跑完，約 20 分鐘。過程中也會跑一次「從上一個 Release 升到新版再退回」的測試。

注意：

- repo 必須是**公開**的。GitHub 免費方案的私人 repo 不能使用 artifact attestation。
- 已經存在的 Release 不會被覆蓋。要重編同一個版本，請先刪掉那個 Release 和它的 tag。
- 新發佈的版本會被標成 Latest release。

## 免責聲明

- 這是**非官方**的重新打包，跟 Ondřej Surý、PHP 官方、Debian、Canonical 都沒有關係。這些套件有問題，請不要去回報給他們。
- PHP 7.4 已在 2022-11-28 停止官方支援，Ubuntu 18.04 的標準支援也在 2023-05-31 結束。請把這些套件當作過渡用，並盡早規劃升級。
- 不提供任何保證，上線前請自行測試。
- 打包和安全修補都是 Ondřej Surý 和 Debian PHP 團隊的成果。如果這些套件對你有幫助，請考慮支持他們：<https://deb.sury.org/>。

PHP 採用 PHP License 3.01。每個套件的授權寫在 `/usr/share/doc/<套件名稱>/copyright`。

## 目錄

```
build-php74-bionic.sh           編譯 script（在 ubuntu:18.04 容器裡編）
check-upgrade.sh                升級前的主機檢查（只讀取，不改任何東西）
tests/                          CI 在乾淨的 ubuntu:18.04 容器裡跑的安裝測試
.github/workflows/release.yml   編譯、測試、產生 attestation、發佈 Release
.github/social-preview.*        封面圖和它的 HTML 原始檔
```

`.deb` 只會放在 Release 上，不會放進 git。
