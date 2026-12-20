#!/usr/bin/env bash

SCRIPT_VERSION="2.6.5"
HEADER_WIDTH=103

DEPENDENCIES=("jq" "curl" "util-linux")
USER_AGENT="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36"
SPINNER_SERVICE_FILE=$(mktemp "${TMPDIR:-/tmp}/ipregion_spinner_XXXXXX")

SPOTIFY_API_KEY="142b583129b2df829de3656f9eb484e6"
SPOTIFY_CLIENT_ID="9a8d2f0ce77a4e248bb71fefcb557637"

VERBOSE=false
SHOW_IP=false
JSON_OUTPUT=false
GROUPS_TO_SHOW="all"
CURL_TIMEOUT=6
CURL_RETRIES=1
IPV4_ONLY=false
IPV6_ONLY=false
PROXY_ADDR=""
INTERFACE_NAME=""
SOURCE_IP=""
THREADS=8
SINGLE=false

RESULT_JSON=""
ARR_PRIMARY=()
ARR_CUSTOM=()
ARR_CDN=()

COLOR_HEADER="1;36"
COLOR_SERVICE="0;92"
COLOR_HEART="1;31"
COLOR_URL="1;90"
COLOR_ASN="1;33"
COLOR_TABLE_HEADER="1;97"
COLOR_TABLE_VALUE="1"
COLOR_NULL="0;90"
COLOR_ERROR="1;31"
COLOR_WARN="1;33"
COLOR_INFO="1;36"
COLOR_RESET="0"

LOG_INFO="INFO"
LOG_WARN="WARNING"
LOG_ERROR="ERROR"

SELECTED_DOH_URL=""

declare -A DEPENDENCY_COMMANDS=(
  [jq]="jq"
  [curl]="curl"
  [util-linux]="column"
)

declare -A COUNTRY_NAMES=(
  [AF]="Afghanistan"
  [AX]="Åland Islands"
  [AL]="Albania"
  [DZ]="Algeria"
  [AS]="American Samoa"
  [AD]="Andorra"
  [AO]="Angola"
  [AI]="Anguilla"
  [AQ]="Antarctica"
  [AG]="Antigua and Barbuda"
  [AR]="Argentina"
  [AM]="Armenia"
  [AW]="Aruba"
  [AU]="Australia"
  [AT]="Austria"
  [AZ]="Azerbaijan"
  [BS]="Bahamas"
  [BH]="Bahrain"
  [BD]="Bangladesh"
  [BB]="Barbados"
  [BY]="Belarus"
  [BE]="Belgium"
  [BZ]="Belize"
  [BJ]="Benin"
  [BM]="Bermuda"
  [BT]="Bhutan"
  [BO]="Bolivia"
  [BQ]="Bonaire, Sint Eustatius and Saba"
  [BA]="Bosnia and Herzegovina"
  [BW]="Botswana"
  [BV]="Bouvet Island"
  [BR]="Brazil"
  [IO]="British Indian Ocean Territory"
  [BN]="Brunei Darussalam"
  [BG]="Bulgaria"
  [BF]="Burkina Faso"
  [BI]="Burundi"
  [CV]="Cabo Verde"
  [KH]="Cambodia"
  [CM]="Cameroon"
  [CA]="Canada"
  [KY]="Cayman Islands"
  [CF]="Central African Republic"
  [TD]="Chad"
  [CL]="Chile"
  [CN]="China"
  [CX]="Christmas Island"
  [CC]="Cocos (Keeling) Islands"
  [CO]="Colombia"
  [KM]="Comoros"
  [CG]="Congo"
  [CD]="Congo (Democratic Republic of the)"
  [CK]="Cook Islands"
  [CR]="Costa Rica"
  [CI]="Côte d'Ivoire"
  [HR]="Croatia"
  [CU]="Cuba"
  [CW]="Curaçao"
  [CY]="Cyprus"
  [CZ]="Czech Republic"
  [DK]="Denmark"
  [DJ]="Djibouti"
  [DM]="Dominica"
  [DO]="Dominican Republic"
  [EC]="Ecuador"
  [EG]="Egypt"
  [SV]="El Salvador"
  [GQ]="Equatorial Guinea"
  [ER]="Eritrea"
  [EE]="Estonia"
  [SZ]="Eswatini"
  [ET]="Ethiopia"
  [FK]="Falkland Islands (Malvinas)"
  [FO]="Faroe Islands"
  [FJ]="Fiji"
  [FI]="Finland"
  [FR]="France"
  [GF]="French Guiana"
  [PF]="French Polynesia"
  [TF]="French Southern Territories"
  [GA]="Gabon"
  [GM]="Gambia"
  [GE]="Georgia"
  [DE]="Germany"
  [GH]="Ghana"
  [GI]="Gibraltar"
  [GR]="Greece"
  [GL]="Greenland"
  [GD]="Grenada"
  [GP]="Guadeloupe"
  [GU]="Guam"
  [GT]="Guatemala"
  [GG]="Guernsey"
  [GN]="Guinea"
  [GW]="Guinea-Bissau"
  [GY]="Guyana"
  [HT]="Haiti"
  [HM]="Heard Island and McDonald Islands"
  [VA]="Holy See"
  [HN]="Honduras"
  [HK]="Hong Kong"
  [HU]="Hungary"
  [IS]="Iceland"
  [IN]="India"
  [ID]="Indonesia"
  [IR]="Iran"
  [IQ]="Iraq"
  [IE]="Ireland"
  [IM]="Isle of Man"
  [IL]="Israel"
  [IT]="Italy"
  [JM]="Jamaica"
  [JP]="Japan"
  [JE]="Jersey"
  [JO]="Jordan"
  [KZ]="Kazakhstan"
  [KE]="Kenya"
  [KI]="Kiribati"
  [KP]="Korea (Democratic People's Republic of)"
  [KR]="Korea (Republic of)"
  [KW]="Kuwait"
  [KG]="Kyrgyzstan"
  [LA]="Lao People's Democratic Republic"
  [LV]="Latvia"
  [LB]="Lebanon"
  [LS]="Lesotho"
  [LR]="Liberia"
  [LY]="Libya"
  [LI]="Liechtenstein"
  [LT]="Lithuania"
  [LU]="Luxembourg"
  [MO]="Macao"
  [MG]="Madagascar"
  [MW]="Malawi"
  [MY]="Malaysia"
  [MV]="Maldives"
  [ML]="Mali"
  [MT]="Malta"
  [MH]="Marshall Islands"
  [MQ]="Martinique"
  [MR]="Mauritania"
  [MU]="Mauritius"
  [YT]="Mayotte"
  [MX]="Mexico"
  [FM]="Micronesia (Federated States of)"
  [MD]="Moldova"
  [MC]="Monaco"
  [MN]="Mongolia"
  [ME]="Montenegro"
  [MS]="Montserrat"
  [MA]="Morocco"
  [MZ]="Mozambique"
  [MM]="Myanmar"
  [NA]="Namibia"
  [NR]="Nauru"
  [NP]="Nepal"
  [NL]="Netherlands"
  [NC]="New Caledonia"
  [NZ]="New Zealand"
  [NI]="Nicaragua"
  [NE]="Niger"
  [NG]="Nigeria"
  [NU]="Niue"
  [NF]="Norfolk Island"
  [MK]="North Macedonia"
  [MP]="Northern Mariana Islands"
  [NO]="Norway"
  [OM]="Oman"
  [PK]="Pakistan"
  [PW]="Palau"
  [PS]="Palestine"
  [PA]="Panama"
  [PG]="Papua New Guinea"
  [PY]="Paraguay"
  [PE]="Peru"
  [PH]="Philippines"
  [PN]="Pitcairn"
  [PL]="Poland"
  [PT]="Portugal"
  [PR]="Puerto Rico"
  [QA]="Qatar"
  [RE]="Réunion"
  [RO]="Romania"
  [RU]="Russia"
  [RW]="Rwanda"
  [BL]="Saint Barthélemy"
  [SH]="Saint Helena"
  [KN]="Saint Kitts and Nevis"
  [LC]="Saint Lucia"
  [MF]="Saint Martin (French part)"
  [PM]="Saint Pierre and Miquelon"
  [VC]="Saint Vincent and the Grenadines"
  [WS]="Samoa"
  [SM]="San Marino"
  [ST]="Sao Tome and Principe"
  [SA]="Saudi Arabia"
  [SN]="Senegal"
  [RS]="Serbia"
  [SC]="Seychelles"
  [SL]="Sierra Leone"
  [SG]="Singapore"
  [SX]="Sint Maarten (Dutch part)"
  [SK]="Slovakia"
  [SI]="Slovenia"
  [SB]="Solomon Islands"
  [SO]="Somalia"
  [ZA]="South Africa"
  [GS]="South Georgia and the South Sandwich Islands"
  [SS]="South Sudan"
  [ES]="Spain"
  [LK]="Sri Lanka"
  [SD]="Sudan"
  [SR]="Suriname"
  [SJ]="Svalbard and Jan Mayen"
  [SE]="Sweden"
  [CH]="Switzerland"
  [SY]="Syrian Arab Republic"
  [TW]="Taiwan"
  [TJ]="Tajikistan"
  [TZ]="Tanzania"
  [TH]="Thailand"
  [TL]="Timor-Leste"
  [TG]="Togo"
  [TK]="Tokelau"
  [TO]="Tonga"
  [TT]="Trinidad and Tobago"
  [TN]="Tunisia"
  [TR]="Turkey"
  [TM]="Turkmenistan"
  [TC]="Turks and Caicos Islands"
  [TV]="Tuvalu"
  [UG]="Uganda"
  [UA]="Ukraine"
  [AE]="United Arab Emirates"
  [GB]="United Kingdom"
  [US]="United States"
  [UM]="United States Minor Outlying Islands"
  [UY]="Uruguay"
  [UZ]="Uzbekistan"
  [VU]="Vanuatu"
  [VE]="Venezuela"
  [VN]="Vietnam"
  [VG]="Virgin Islands (British)"
  [VI]="Virgin Islands (U.S.)"
  [WF]="Wallis and Futuna"
  [EH]="Western Sahara"
  [YE]="Yemen"
  [ZM]="Zambia"
  [ZW]="Zimbabwe"
  [XK]="Kosovo"
  [EU]="European Union"
  [WW]="Worldwide"
)

declare -A PRIMARY_SERVICES=(
  [MAXMIND]="maxmind.com|geoip.maxmind.com|/geoip/v2.1/city/me"
  [RIPE]="rdap.db.ripe.net|rdap.db.ripe.net|/ip/{ip}"
  [IPINFO_IO]="ipinfo.io|ipinfo.io|/widget/demo/{ip}"
  [IPREGISTRY]="ipregistry.co|api.ipregistry.co|/{ip}?hostname=true&key=sb69ksjcajfs4c"
  [IPAPI_CO]="ipapi.co|ipapi.co|/{ip}/json"
  [CLOUDFLARE]="cloudflare.com|www.cloudflare.com|/cdn-cgi/trace"
  [IPLOCATION_COM]="iplocation.com|iplocation.com"
  [COUNTRY_IS]="country.is|api.country.is|/{ip}"
  [GEOAPIFY_COM]="geoapify.com|api.geoapify.com|/v1/ipinfo?&ip={ip}&apiKey=b8568cb9afc64fad861a69edbddb2658"
  [GEOJS_IO]="geojs.io|get.geojs.io|/v1/ip/country.json?ip={ip}"
  [IPAPI_IS]="ipapi.is|api.ipapi.is|/?q={ip}"
  [IPBASE_COM]="ipbase.com|api.ipbase.com|/v2/info?ip={ip}"
  [IPQUERY_IO]="ipquery.io|api.ipquery.io|/{ip}"
  [IPWHO_IS]="ipwho.is|ipwho.is|/{ip}"
  [IPAPI_COM]="ip-api.com|demo.ip-api.com|/json/{ip}?fields=countryCode"
  [2IP]="2ip.io|api.2ip.io"
)

PRIMARY_SERVICES_ORDER=(
  "MAXMIND"
  "RIPE"
  "IPINFO_IO"
  "CLOUDFLARE"
  "IPREGISTRY"
  "IPAPI_CO"
  "IPLOCATION_COM"
  "COUNTRY_IS"
  "GEOAPIFY_COM"
  "GEOJS_IO"
  "IPAPI_IS"
  "IPBASE_COM"
  "IPQUERY_IO"
  "IPWHO_IS"
  "IPAPI_COM"
  "2IP"
)

declare -A PRIMARY_SERVICES_CUSTOM_HANDLERS=(
  [CLOUDFLARE]="lookup_cloudflare"
  [IPLOCATION_COM]="lookup_iplocation_com"
  [2IP]="lookup_2ip"
)

declare -A SERVICE_HEADERS=(
  [IPREGISTRY]="Origin: https://ipregistry.co"
  [MAXMIND]="Referer: https://www.maxmind.com"
  [IPAPI_COM]="Origin: https://ip-api.com"
  [IPAPI_CO]="Referer: https://ipapi.co/"
)

declare -A CUSTOM_SERVICES=(
  [AI_CHATGPT_WEB]="ChatGPT (Web)"
  [AI_CHATGPT_APP]="ChatGPT (App)"
  [AI_OPENAI_API]="OpenAI API"
  [AI_GEMINI_WEB]="Gemini (Web)"
  [AI_GEMINI_API]="Gemini API"
  [AI_NOTEBOOKLM]="NotebookLM"
  [AI_CLAUDE_WEB]="Claude (Web)"
  [AI_CLAUDE_API]="Claude API"
  [AI_GROK_WEB]="Grok (Web)"
  [AI_GROK_API]="Grok API"
  [AI_DEEPSEEK_WEB]="DeepSeek (Web)"
  [AI_DEEPSEEK_API]="DeepSeek API"
  [AI_QWEN_API]="Qwen API"
  [AI_KIMI_API]="Kimi API"
  [AI_GLM_API]="GLM API"
  [AI_MINIMAX_API]="MiniMax API"
  [AI_MISTRAL_API]="Mistral API"
  [AI_PERPLEXITY_WEB]="Perplexity (Web)"

  [GOOGLE]="Google"
  [GOOGLE_SEARCH_CAPTCHA]="Google Search Captcha"
  [YOUTUBE]="YouTube"
  [YOUTUBE_PREMIUM]="YouTube Premium"
  [YOUTUBE_MUSIC]="YouTube Music"
  [TWITCH]="Twitch"
  [CHATGPT]="ChatGPT"
  [NETFLIX]="Netflix"
  [NETFLIX_LICENSED]="Netflix (Licensed)"
  [NETFLIX_ORIGINALS]="Netflix (Originals)"
  [SPOTIFY]="Spotify"
  [SPOTIFY_SIGNUP]="Spotify Signup"
  [DEEZER]="Deezer"
  [REDDIT]="Reddit"
  [REDDIT_GUEST_ACCESS]="Reddit (Guest Access)"
  [AMAZON_PRIME]="Amazon Prime"
  [APPLE]="Apple"
  [STEAM]="Steam"
  [BLIZZARD]="Blizzard (Battle.net)"
  [EPIC]="Epic Games"
  [RIOT]="Riot Games"
  [EA]="EA"
  [UBISOFT]="Ubisoft"
  [XBOX]="Xbox"
  [DISCORD]="Discord"
  [PLAYSTATION]="PlayStation"
  [TIKTOK]="Tiktok"
  [TIKTOK_WEB]="TikTok (Web)"
  [YOUTUBE_CDN]="YouTube CDN"
  [OOKLA_SPEEDTEST]="Ookla Speedtest"
  [JETBRAINS]="JetBrains"
  [BING]="Microsoft (Bing)"
)

CUSTOM_SERVICES_ORDER=(
  "AI_CHATGPT_WEB"
  "AI_CHATGPT_APP"
  "AI_OPENAI_API"
  "AI_GEMINI_WEB"
  "AI_GEMINI_API"
  "AI_NOTEBOOKLM"
  "AI_CLAUDE_WEB"
  "AI_CLAUDE_API"
  "AI_GROK_WEB"
  "AI_GROK_API"
  "AI_DEEPSEEK_WEB"
  "AI_DEEPSEEK_API"
  "AI_QWEN_API"
  "AI_KIMI_API"
  "AI_GLM_API"
  "AI_MINIMAX_API"
  "AI_MISTRAL_API"
  "AI_PERPLEXITY_WEB"

  "GOOGLE"
  "GOOGLE_SEARCH_CAPTCHA"
  "YOUTUBE"
  "YOUTUBE_PREMIUM"
  "YOUTUBE_MUSIC"
  "CHATGPT"
  "NETFLIX"
  "NETFLIX_LICENSED"
  "NETFLIX_ORIGINALS"
  "SPOTIFY"
  "SPOTIFY_SIGNUP"
  "DEEZER"
  "REDDIT"
  "REDDIT_GUEST_ACCESS"
  "AMAZON_PRIME"
  "APPLE"
  "TIKTOK"
  "TIKTOK_WEB"
  "OOKLA_SPEEDTEST"
  "JETBRAINS"
  "BING"
)

declare -A CUSTOM_SERVICES_HANDLERS=(
  [AI_CHATGPT_WEB]="lookup_ai_chatgpt_web"
  [AI_CHATGPT_APP]="lookup_ai_chatgpt_app"
  [AI_OPENAI_API]="lookup_ai_openai_api"
  [AI_GEMINI_WEB]="lookup_ai_gemini_web"
  [AI_GEMINI_API]="lookup_ai_gemini_api"
  [AI_NOTEBOOKLM]="lookup_ai_notebooklm"
  [AI_CLAUDE_WEB]="lookup_ai_claude_web"
  [AI_CLAUDE_API]="lookup_ai_claude_api"
  [AI_GROK_WEB]="lookup_ai_grok_web"
  [AI_GROK_API]="lookup_ai_grok_api"
  [AI_DEEPSEEK_WEB]="lookup_ai_deepseek_web"
  [AI_DEEPSEEK_API]="lookup_ai_deepseek_api"
  [AI_QWEN_API]="lookup_ai_qwen_api"
  [AI_KIMI_API]="lookup_ai_kimi_api"
  [AI_GLM_API]="lookup_ai_glm_api"
  [AI_MINIMAX_API]="lookup_ai_minimax_api"
  [AI_MISTRAL_API]="lookup_ai_mistral_api"
  [AI_PERPLEXITY_WEB]="lookup_ai_perplexity_web"

  [GOOGLE]="lookup_google"  
  [GOOGLE_SEARCH_CAPTCHA]="lookup_google_search_captcha"
  [YOUTUBE]="lookup_youtube"
  [YOUTUBE_PREMIUM]="lookup_youtube_premium"
  [YOUTUBE_MUSIC]="lookup_youtube_music"
  [TWITCH]="lookup_twitch"
  [CHATGPT]="lookup_chatgpt"
  [NETFLIX]="lookup_netflix"
  [NETFLIX_LICENSED]="lookup_netflix_licensed"
  [NETFLIX_ORIGINALS]="lookup_netflix_originals"
  [SPOTIFY]="lookup_spotify"
  [SPOTIFY_SIGNUP]="lookup_spotify_signup"
  [DEEZER]="lookup_deezer"
  [REDDIT]="lookup_reddit"
  [REDDIT_GUEST_ACCESS]="lookup_reddit_guest_access"
  [AMAZON_PRIME]="lookup_amazon_prime"
  [APPLE]="lookup_apple"
  [STEAM]="lookup_steam"
  [BLIZZARD]="lookup_blizzard"
  [DISCORD]="lookup_discord"
  [XBOX]="lookup_xbox"
  [UBISOFT]="lookup_ubisoft"
  [EA]="lookup_ea"
  [RIOT]="lookup_riot"
  [EPIC]="lookup_epic"
  [PLAYSTATION]="lookup_playstation"
  [TIKTOK]="lookup_tiktok"
  [TIKTOK_WEB]="lookup_tiktok_web"
  [CLOUDFLARE_CDN]="lookup_cloudflare_cdn"
  [YOUTUBE_CDN]="lookup_youtube_cdn"
  [NETFLIX_CDN]="lookup_netflix_cdn"
  [OOKLA_SPEEDTEST]="lookup_ookla_speedtest"
  [JETBRAINS]="lookup_jetbrains"
  [BING]="lookup_bing"
)

declare -A CDN_SERVICES=(
  [CLOUDFLARE_CDN]="Cloudflare CDN"
  [YOUTUBE_CDN]="YouTube CDN"
  [NETFLIX_CDN]="Netflix CDN"
)

CDN_SERVICES_ORDER=(
  "CLOUDFLARE_CDN"
  "YOUTUBE_CDN"
  "NETFLIX_CDN"
)

declare -A SERVICE_GROUPS=(
  [primary]="${PRIMARY_SERVICES_ORDER[*]}"
  [custom]="${CUSTOM_SERVICES_ORDER[*]}"
  [gaming]="STEAM BLIZZARD EPIC RIOT EA UBISOFT XBOX PLAYSTATION DISCORD TWITCH"
  [cdn]="${CDN_SERVICES_ORDER[*]}"
)

EXCLUDED_SERVICES=(
  # "IPINFO_IO"
  # "IPREGISTRY"
  # "IPAPI_CO"
)




get_tmpdir() {
  if [[ -n "$TMPDIR" ]]; then
    echo "$TMPDIR"
  elif [[ -d /data/data/com.termux/files/usr/tmp ]]; then
    echo "/data/data/com.termux/files/usr/tmp"
  else
    echo "/tmp"
  fi
}

color() {
  local color_name="$1"
  local text="$2"
  local code

  case "$color_name" in
    HEADER) code="$COLOR_HEADER" ;;
    SERVICE) code="$COLOR_SERVICE" ;;
    HEART) code="$COLOR_HEART" ;;
    URL) code="$COLOR_URL" ;;
    ASN) code="$COLOR_ASN" ;;
    TABLE_HEADER) code="$COLOR_TABLE_HEADER" ;;
    TABLE_VALUE) code="$COLOR_TABLE_VALUE" ;;
    NULL) code="$COLOR_NULL" ;;
    ERROR) code="$COLOR_ERROR" ;;
    WARN) code="$COLOR_WARN" ;;
    INFO) code="$COLOR_INFO" ;;
    RESET) code="$COLOR_RESET" ;;
    *) code="$color_name" ;;
  esac

  printf "\033[%sm%s\033[0m" "$code" "$text"
}

bold() {
  local text="$1"
  printf "\033[1m%s\033[0m" "$text"
}

get_timestamp() {
  local format="$1"
  date +"$format"
}

log() {
  local log_level="$1"
  local message="${*:2}"
  local timestamp

  if [[ "$VERBOSE" == true ]]; then
    local color_code

    timestamp=$(get_timestamp "%d.%m.%Y %H:%M:%S")

    case "$log_level" in
      "$LOG_ERROR") color_code=ERROR ;;
      "$LOG_WARN") color_code=WARN ;;
      "$LOG_INFO") color_code=INFO ;;
      *) color_code=RESET ;;
    esac

    printf "[%s] [%s]: %s\n" "$timestamp" "$(color $color_code "$log_level")" "$(mask_text "$message")" >&2
  fi
}

error_exit() {
  local message="$1"
  local exit_code="${2:-1}"
  printf "%s %s\n" "$(color ERROR '[ERROR]')" "$(color TABLE_HEADER "$(mask_text "$message")")" >&2
  display_help
  exit "$exit_code"
}

display_help() {
  cat <<EOF

Usage: $0 [OPTIONS]

IPRegion — determines your IP geolocation using various GeoIP services and popular websites

Options:
  --source IP         Bind to a specific local IPv4 address
  --show-ip           Show full IP addresses (masked by default)
  --single            Check only the default route
  --threads N         Parallel checks (default: 8)
  -h, --help           Show this help message and exit
  -v, --verbose        Enable verbose logging
  -j, --json           Output results in JSON format
  -g, --group GROUP    Run only one group: 'primary', 'custom', 'gaming', 'cdn', or 'all' (default: all)
  -t, --timeout SEC    Set curl request timeout in seconds (default: $CURL_TIMEOUT)
  -4, --ipv4           Test only IPv4
  -6, --ipv6           Test only IPv6
  -p, --proxy ADDR     Use SOCKS5 proxy (format: host:port)
  -i, --interface IF   Use specified network interface (e.g. eth1)

Examples:
  $0                       # Check all services with default settings
  $0 -g primary            # Check only GeoIP services
  $0 -g custom             # Check only popular websites
  $0 -g cdn                # Check only CDN endpoints
  $0 -4                    # Test only IPv4
  $0 -6                    # Test only IPv6
  $0 -p 127.0.0.1:1080     # Use SOCKS5 proxy
  $0 -i eth1               # Use network interface eth1
  $0 -j                    # Output result as JSON
  $0 -v                    # Enable verbose logging

EOF
}

is_installed() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1
}

check_missing_dependencies() {
  local missing_pkgs=()
  local cmd

  for pkg in "${DEPENDENCIES[@]}"; do
    cmd="${DEPENDENCY_COMMANDS[$pkg]:-$pkg}"
    if ! is_installed "$cmd"; then
      missing_pkgs+=("$pkg")
    fi
  done

  echo "${missing_pkgs[@]}"
}

prompt_for_installation() {
  local missing_pkgs=("$@")

  echo "Missing dependencies: ${missing_pkgs[*]}"
  read -r -p "Do you want to install them? [y/N]: " answer
  answer=${answer,,}

  case "${answer,,}" in
    y | yes)
      return 0
      ;;
    *)
      exit 0
      ;;
  esac
}

get_package_manager() {
  # Check if the script is running in Termux
  if [[ -d /data/data/com.termux ]]; then
    echo "termux"
    return
  fi

  if [[ -f /etc/os-release ]]; then
    . /etc/os-release
    case "$ID" in
      debian | ubuntu)
        echo "apt"
        ;;
      arch)
        echo "pacman"
        ;;
      fedora)
        echo "dnf"
        ;;
      *)
        error_exit "Unknown distribution: $ID. Please install dependencies manually."
        ;;
    esac
  else
    error_exit "File /etc/os-release not found, unable to determine distribution. Please install dependencies manually."
  fi
}

install_with_package_manager() {
  local pkg_manager="$1"
  local packages=("${@:2}")
  local use_sudo=""

  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    use_sudo="sudo"
    log "$LOG_INFO" "Running as non-root user, using sudo"
  fi

  case "$pkg_manager" in
    *apt)
      $use_sudo "$pkg_manager" update
      if [[ " ${packages[*]} " == *" util-linux "* ]]; then
        $use_sudo env NEEDRESTART_MODE=a "$pkg_manager" install -y util-linux bsdmainutils
      fi
      $use_sudo env NEEDRESTART_MODE=a "$pkg_manager" install -y "${packages[@]}"
      ;;
    *pacman)
      $use_sudo "$pkg_manager" -Syy --noconfirm "${packages[@]}"
      ;;
    *dnf)
      $use_sudo "$pkg_manager" install -y "${packages[@]}"
      ;;
    termux)
      apt update
      apt install -y "${packages[@]}"
      ;;
    *)
      error_exit "Unknown package manager: $pkg_manager"
      ;;
  esac
}

install_dependencies() {
  local missing_packages
  local pkg_manager

  log "$LOG_INFO" "Checking for dependencies"
  read -r -a missing_packages <<<"$(check_missing_dependencies)"

  if [[ ${#missing_packages[@]} -eq 0 ]]; then
    log "$LOG_INFO" "All dependencies are installed"
    return 0
  fi

  prompt_for_installation "${missing_packages[@]}" </dev/tty

  pkg_manager=$(get_package_manager)
  log "$LOG_INFO" "Detected package manager: $pkg_manager"

  log "$LOG_INFO" "Installing missing dependencies"
  install_with_package_manager "$pkg_manager" "${missing_packages[@]}"
}

is_valid_json() {
  local json="$1"
  jq -e . >/dev/null 2>&1 <<<"$json"
}

process_json() {
  local json="$1"
  local jq_filter="$2"
  jq -r "$jq_filter" <<<"$json"
}

format_value() {
  local value="$1"
  local not_available="$2"

  if [[ "$value" == "$not_available" || "$value" == "N/S" ]]; then
    color NULL "$value"
  else
    bold "$value"
  fi
}

print_value_or_colored() {
  local value="$1"
  local color_name="$2"

  if [[ "$JSON_OUTPUT" == true ]]; then
    echo "$value"
    return
  fi

  color "$color_name" "$value"
}

# Redact only presentation, never network arguments.
mask_text() {
  if [[ $SHOW_IP == true ]]; then printf '%s' "$1"; return; fi
  printf '%s' "$1" | sed -E 's/([0-9]{1,3}\.[0-9]{1,3})\.[0-9]{1,3}\.[0-9]{1,3}/\1.*.*/g; s/([[:xdigit:]]{1,4}):([[:xdigit:]]{1,4}):[[:xdigit:]:]+/\1:\2:*:*:*:*:*:*/g; s/(::)[[:xdigit:]:]+/\1*/g'
}

mask_json() {
  if [[ $SHOW_IP == true ]]; then jq .; return; fi
  jq 'walk(if type == "string" then gsub("(?<prefix>[0-9]{1,3}\\.[0-9]{1,3})\\.[0-9]{1,3}\\.[0-9]{1,3}"; "\(.prefix).*.*") | gsub("(?<prefix>[a-fA-F0-9]{1,4}:[a-fA-F0-9]{1,4}):[a-fA-F0-9:]+"; "\(.prefix):*:*:*:*:*:*") | gsub("::[a-fA-F0-9:]+"; "::*") else . end)'
}

parse_arguments() {
  while [[ $# -gt 0 ]]; do
    case $1 in
      --source)
        [[ -n "$2" ]] || error_exit "Missing source IP"
        SOURCE_IP="$2"; shift 2 ;;
      --show-ip) SHOW_IP=true; shift ;;
      --single) SINGLE=true; shift ;;
      --threads)
        [[ "$2" =~ ^([1-9]|[12][0-9]|3[0-2])$ ]] || error_exit "Threads must be 1-32"
        THREADS="$2"; shift 2 ;;
      -h | --help)
        display_help
        exit 0
        ;;
      -v | --verbose)
        VERBOSE=true
        shift
        ;;
      -j | --json)
        JSON_OUTPUT=true
        shift
        ;;
      -g | --group)
        GROUPS_TO_SHOW="$2"
        shift 2
        ;;
      -t | --timeout)
        if [[ "$2" =~ ^[0-9]+$ ]]; then
          CURL_TIMEOUT="$2"
        else
          error_exit "Invalid timeout value: $2. Timeout must be a positive integer"
        fi
        shift 2
        ;;
      -4 | --ipv4)
        IPV4_ONLY=true
        shift
        ;;
      -6 | --ipv6)
        IPV6_ONLY=true
        shift
        ;;
      -p | --proxy)
        PROXY_ADDR="$2"
        log "$LOG_INFO" "Using SOCKS5 proxy: $PROXY_ADDR"
        shift 2
        ;;
      -i | --interface)
        INTERFACE_NAME="$2"
        log "$LOG_INFO" "Using interface: $INTERFACE_NAME"
        shift 2
        ;;
      *)
        error_exit "Unknown option: $1"
        ;;
    esac
  done
}

check_ip_support() {
  local version="$1"
  log "$LOG_INFO" "Checking for IPv${version} support"

  if ip -${version} addr show scope global 2>/dev/null | grep -q "inet${version//4/ }"; then
    log "$LOG_INFO" "IPv${version} is supported"
    return 0
  fi

  log "$LOG_WARN" "IPv${version} is not supported on this system"
  return 1
}

IDENTITY_SERVICES=(
  "api64.ipify.org"
  "ident.me"
  "ifconfig.me/ip"
  "www.cloudflare.com/cdn-cgi/trace"
  "icanhazip.com"
)

# Compare numeric addresses, including different IPv6 compression spellings.
identity_ip_key() {
  local family="$1" ip="$2" part left right key="" missing i
  local -a parts=() lhs=() rhs=()
  if [[ "$family" == 4 ]]; then
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    IFS=. read -ra parts <<<"$ip"
    for part in "${parts[@]}"; do
      ((10#$part <= 255)) || return 1
      key+=".$((10#$part))"
    done
    key=${key#.}
    public_ipv4 "$key" || return 1
    printf '%s' "$key"
    return
  fi
  ip=${ip,,}
  [[ "$ip" =~ ^[0-9a-f:]+$ && "$ip" == *:* && "$ip" != *:::* ]] || return 1
  if [[ "$ip" == *::* ]]; then
    left=${ip%%::*}; right=${ip#*::}
    [[ "$right" != *::* && "$left" != :* && "$right" != *: ]] || return 1
    [[ -z "$left" ]] || IFS=: read -ra lhs <<<"$left"
    [[ -z "$right" ]] || IFS=: read -ra rhs <<<"$right"
    missing=$((8-${#lhs[@]}-${#rhs[@]}))
    ((missing>0)) || return 1
    parts=("${lhs[@]}")
    for ((i=0;i<missing;i++)); do parts+=(0); done
    parts+=("${rhs[@]}")
  else
    [[ "$ip" != :* && "$ip" != *: ]] || return 1
    IFS=: read -ra parts <<<"$ip"
  fi
  ((${#parts[@]}==8)) || return 1
  for part in "${parts[@]}"; do
    [[ "$part" =~ ^[0-9a-f]{1,4}$ ]] || return 1
    printf -v key '%s:%04x' "$key" "$((16#$part))"
  done
  key=${key#:}
  [[ "$key" =~ ^[23] ]] || return 1
  printf '%s' "$key"
}

identity_probe() {
  local family="$1" service="$2" answer
  if [[ "$service" == www.cloudflare.com/cdn-cgi/trace ]]; then
    answer=$(cached_probe_get cloudflare "$family" "https://$service")
    answer=$(sed -nE 's/^ip=([^[:space:]]+)\r?$/\1/p' <<<"$answer" | head -n1)
  else
    answer=$(make_request GET "https://$service" --ip-version "$family")
  fi
  answer=${answer//$'\r'/}
  answer=$(sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' <<<"$answer")
  # No response IP can be inferred from local interfaces.
  identity_ip_key "$family" "$answer" >/dev/null || return 1
  printf '%s' "$answer"
}

external_ip_family() (
  local family="$1" dir i answer key best="" best_count=0
  local -a pids=() order=()
  local -A counts=() values=()
  dir=$(mktemp -d) || return 1
  trap 'rm -rf -- "$dir"' EXIT
  for i in "${!IDENTITY_SERVICES[@]}"; do
    identity_probe "$family" "${IDENTITY_SERVICES[i]}" > "$dir/$i" 2>/dev/null &
    pids+=("$!")
  done
  for i in "${pids[@]}"; do wait "$i" || :; done
  for i in "${!IDENTITY_SERVICES[@]}"; do
    answer=$(<"$dir/$i")
    key=$(identity_ip_key "$family" "$answer") || continue
    if [[ -z ${counts[$key]:-} ]]; then order+=("$key"); values[$key]="$answer"; fi
    counts[$key]=$((${counts[$key]:-0}+1))
  done
  for key in "${order[@]}"; do
    if (( counts[$key] > best_count )); then best="$key"; best_count=${counts[$key]}; fi
  done
  [[ -n "$best" ]] || return 0
  log "$LOG_INFO" "IPv$family identity: $best_count matching public-IP sources"
  printf '%s' "${values[$best]}"
)

get_external_ip() {
  EXTERNAL_IPV4=""; EXTERNAL_IPV6=""
  if [[ "$IPV6_ONLY" != true ]]; then EXTERNAL_IPV4=$(external_ip_family 4); fi
  if [[ "$IPV6_ONLY" == true ]] || { [[ "$IPV6_SUPPORTED" -eq 0 ]] && [[ "$IPV4_ONLY" != true ]]; }; then
    EXTERNAL_IPV6=$(external_ip_family 6)
  fi
}


# Small, private per-connection cache. No cross-route reuse.
cached_probe_get() {
  local name="$1" family="$2" url="$3" file="" data
  if [[ -n ${PROBE_CACHE_DIR:-} && -d "$PROBE_CACHE_DIR" ]]; then
    file="$PROBE_CACHE_DIR/$name.$family"
    if [[ -f "$file" ]]; then cat "$file"; return; fi
  fi
  data=$(make_request GET "$url" --ip-version "$family")
  # Do not cache failures or invalid bootstrap responses.
  if [[ -n "$file" ]]; then
    case "$name" in
      fast) if jq -e '(.client|type)=="object" and (.targets|type)=="array"' >/dev/null 2>&1 <<<"$data"; then printf '%s' "$data" > "$file"; fi;;
      cloudflare) if grep -Eq '^ip=[^[:space:]]+' <<<"$data" && grep -Eq '^colo=[A-Z]{3}' <<<"$data"; then printf '%s' "$data" > "$file"; fi;;
    esac
  fi
  printf '%s' "$data"
}

get_asn() {
  local ip ip_version response

  if [[ -n "$EXTERNAL_IPV4" ]]; then
    ip="$EXTERNAL_IPV4"
    ip_version=4
  else
    ip="$EXTERNAL_IPV6"
    ip_version=6
  fi

  log "$LOG_INFO" "Getting ASN info for IP $ip"

  response=$(make_request GET "https://ipinfo.check.place/$ip" --ip-version "$ip_version" 2>/dev/null)
  asn=$(process_json "$response" ".ASN.AutonomousSystemNumber")
  asn_name=$(process_json "$response" ".ASN.AutonomousSystemOrganization")

  if [[ -z "$asn" || "$asn" == "null" || -z "$asn_name" || "$asn_name" == "null" ]]; then
    log "$LOG_INFO" "Primary source failed, trying backup source"
    response=$(make_request GET "https://geoip.oxl.app/api/ip/$ip" --ip-version "$ip_version")
    asn=$(process_json "$response" ".asn")
    asn_name=$(process_json "$response" ".organization.name")
    asn_name=${asn_name#null}
    log "$LOG_INFO" "ASN info (backup source): AS$asn $asn_name"
  else
    log "$LOG_INFO" "ASN info (primary source): AS$asn $asn_name"
  fi
}

# CDN airport / metro lookup from GeoCheck v0.3.0 (MIT; notice below).
declare -A IATA_COUNTRIES=(
  [AMS]=NL [RTM]=NL [EIN]=NL [FRA]=DE [MUC]=DE [DUS]=DE [HAM]=DE [BER]=DE [TXL]=DE [STR]=DE
  [LHR]=GB [LON]=GB [LGW]=GB [MAN]=GB [EDI]=GB [GLA]=GB [BHX]=GB [CDG]=FR [PAR]=FR [ORY]=FR
  [MRS]=FR [LYS]=FR [BOD]=FR [LIL]=FR [MAD]=ES [BCN]=ES [VLC]=ES [AGP]=ES [PMI]=ES [BIO]=ES
  [MXP]=IT [MIL]=IT [LIN]=IT [FCO]=IT [ROM]=IT [NAP]=IT [PMO]=IT [VCE]=IT [BLQ]=IT [VIE]=AT
  [ZRH]=CH [GVA]=CH [BSL]=CH [PRG]=CZ [WAW]=PL [KRK]=PL [GDN]=PL [POZ]=PL [WRO]=PL [BUD]=HU
  [OTP]=RO [BUH]=RO [CLJ]=RO [SOF]=BG [ATH]=GR [SKG]=GR [IST]=TR [SAW]=TR [ADB]=TR [ESB]=TR
  [AYT]=TR [ARN]=SE [STO]=SE [GOT]=SE [MMA]=SE [CPH]=DK [OSL]=NO [SVG]=NO [HEL]=FI [KEF]=IS
  [DUB]=IE [ORK]=IE [LIS]=PT [OPO]=PT [BRU]=BE [LUX]=LU [ZAG]=HR [BEG]=RS [SKP]=MK [TIA]=AL
  [LJU]=SI [BTS]=SK [SJJ]=BA [TGD]=ME [PRN]=XK [RIX]=LV [VNO]=LT [TLL]=EE [SVO]=RU [DME]=RU
  [VKO]=RU [MOW]=RU [LED]=RU [KZN]=RU [SVX]=RU [OVB]=RU [KJA]=RU [ROV]=RU [AER]=RU [KHV]=RU
  [VVO]=RU [KBP]=UA [IEV]=UA [ODS]=UA [LWO]=UA [HRK]=UA [MSQ]=BY [KIV]=MD [TBS]=GE [EVN]=AM
  [GYD]=AZ [MLA]=MT [LCA]=CY [NIC]=CY [IAD]=US [DCA]=US [BWI]=US [WDC]=US [JFK]=US [EWR]=US
  [LGA]=US [NYC]=US [BUF]=US [ROC]=US [ORD]=US [MDW]=US [CHI]=US [IND]=US [CMH]=US [CLE]=US
  [DTW]=US [MKE]=US [LAX]=US [BUR]=US [SNA]=US [ONT]=US [SAN]=US [SJC]=US [SFO]=US [OAK]=US
  [SEA]=US [PDX]=US [BOI]=US [SLC]=US [DEN]=US [ABQ]=US [PHX]=US [TUS]=US [LAS]=US [DFW]=US
  [DAL]=US [IAH]=US [HOU]=US [AUS]=US [SAT]=US [ELP]=US [OKC]=US [TUL]=US [ATL]=US [MIA]=US
  [TPA]=US [MCO]=US [JAX]=US [CLT]=US [RDU]=US [RIC]=US [ORF]=US [BOS]=US [PHL]=US [PIT]=US
  [MSP]=US [MCI]=US [STL]=US [OMA]=US [BNA]=US [MEM]=US [ANC]=US [HNL]=US [SJU]=PR [YYZ]=CA
  [YUL]=CA [YVR]=CA [YYC]=CA [YEG]=CA [YOW]=CA [YWG]=CA [YHZ]=CA [YQM]=CA [YXE]=CA [MEX]=MX
  [QRO]=MX [GDL]=MX [MTY]=MX [TIJ]=MX [CUN]=MX [GRU]=BR [SAO]=BR [CGH]=BR [VCP]=BR [GIG]=BR
  [RIO]=BR [BSB]=BR [POA]=BR [CWB]=BR [FOR]=BR [REC]=BR [SSA]=BR [MAO]=BR [CNF]=BR [BEL]=BR
  [FLN]=BR [EZE]=AR [BUE]=AR [AEP]=AR [COR]=AR [SCL]=CL [LIM]=PE [BOG]=CO [MDE]=CO [CLO]=CO
  [BAQ]=CO [UIO]=EC [GYE]=EC [CCS]=VE [ASU]=PY [MVD]=UY [LPB]=BO [VVI]=BO [PTY]=PA [SJO]=CR
  [GUA]=GT [SAL]=SV [TGU]=HN [MGA]=NI [BZE]=BZ [SDQ]=DO [STI]=DO [KIN]=JM [CUR]=CW [POS]=TT
  [HAV]=CU [NAS]=BS [BGI]=BB [NRT]=JP [HND]=JP [TYO]=JP [KIX]=JP [ITM]=JP [OSA]=JP [NGO]=JP
  [FUK]=JP [CTS]=JP [OKA]=JP [SDJ]=JP [ICN]=KR [SEL]=KR [GMP]=KR [PUS]=KR [CJU]=KR [HKG]=HK
  [MFM]=MO [TPE]=TW [KHH]=TW [TSA]=TW [SIN]=SG [KUL]=MY [JHB]=MY [PEN]=MY [BKI]=MY [KCH]=MY
  [BKK]=TH [DMK]=TH [CNX]=TH [HKT]=TH [HAN]=VN [SGN]=VN [DAD]=VN [MNL]=PH [CEB]=PH [DVO]=PH
  [CGK]=ID [JKT]=ID [DPS]=ID [SUB]=ID [MES]=ID [UPG]=ID [PNH]=KH [RGN]=MM [VTE]=LA [BWN]=BN
  [DIL]=TL [BOM]=IN [DEL]=IN [MAA]=IN [BLR]=IN [HYD]=IN [CCU]=IN [AMD]=IN [PNQ]=IN [NAG]=IN
  [COK]=IN [JAI]=IN [LKO]=IN [PAT]=IN [IXC]=IN [BBI]=IN [CMB]=LK [DAC]=BD [CGP]=BD [KTM]=NP
  [MLE]=MV [PBH]=BT [KHI]=PK [LHE]=PK [ISB]=PK [KBL]=AF [PEK]=CN [PKX]=CN [PVG]=CN [SHA]=CN
  [CAN]=CN [SZX]=CN [CTU]=CN [HGH]=CN [TSN]=CN [WUH]=CN [XIY]=CN [CKG]=CN [KMG]=CN [SHE]=CN
  [TAO]=CN [NKG]=CN [FOC]=CN [XMN]=CN [CGO]=CN [CSX]=CN [HRB]=CN [URC]=CN [LHW]=CN [ULN]=MN
  [ALA]=KZ [NQZ]=KZ [TSE]=KZ [FRU]=KG [TAS]=UZ [DYU]=TJ [ASB]=TM [DXB]=AE [AUH]=AE [SHJ]=AE
  [FJR]=AE [DOH]=QA [KWI]=KW [BAH]=BH [MCT]=OM [RUH]=SA [JED]=SA [DMM]=SA [TLV]=IL [HFA]=IL
  [AMM]=JO [BEY]=LB [BGW]=IQ [EBL]=IQ [BSR]=IQ [IKA]=IR [THR]=IR [DAM]=SY [SAH]=YE [JNB]=ZA
  [CPT]=ZA [DUR]=ZA [LOS]=NG [ABV]=NG [KAN]=NG [ACC]=GH [NBO]=KE [MBA]=KE [DAR]=TZ [KGL]=RW
  [EBB]=UG [ADD]=ET [JIB]=DJ [MGQ]=SO [CAI]=EG [ALY]=EG [CMN]=MA [RBA]=MA [TNG]=MA [TUN]=TN
  [ALG]=DZ [TIP]=LY [KRT]=SD [DKR]=SN [ABJ]=CI [DLA]=CM [NSI]=CM [LFW]=TG [COO]=BJ [OUA]=BF
  [BKO]=ML [NIM]=NE [LAD]=AO [MPM]=MZ [HRE]=ZW [LUN]=ZM [GBE]=BW [WDH]=NA [BLZ]=MW [MRU]=MU
  [TNR]=MG [RUN]=RE [SEZ]=SC [FIH]=CD [BZV]=CG [LBV]=GA [SYD]=AU [MEL]=AU [BNE]=AU [PER]=AU
  [ADL]=AU [CBR]=AU [HBA]=AU [DRW]=AU [OOL]=AU [AKL]=NZ [CHC]=NZ [WLG]=NZ [NAN]=FJ [POM]=PG
  [NOU]=NC [PPT]=PF [GUM]=GU [APW]=WS [VLI]=VU
)

get_iata_location() {
  local iata_code="${1^^}" family="${2:-4}"
  [[ "$iata_code" =~ ^[A-Z]{3}$ ]] || return 1
  if [[ -n ${IATA_COUNTRIES[$iata_code]:-} ]]; then printf "%s" "${IATA_COUNTRIES[$iata_code]}"; return; fi
  local url="https://www.air-port-codes.com/api/v1/single"
  local payload="iata=$iata_code"
  local apc_auth="96dc04b3fb"
  local referer="https://www.air-port-codes.com/"
  local response

  response=$(make_request POST "$url" \
    --header "APC-Auth: $apc_auth" \
    --header "Referer: $referer" \
    --data "$payload" \
    --ip-version "$family")

  valid_country "$(process_json "$response" ".airport.country.iso" 2>/dev/null)"
}



spinner_start() {
  local progress_label="${1:-}" current_service line cols i=0 progress_ip
  local LC_ALL=C.UTF-8
  local -a frames=('.' '..' '…')
  [[ -t 2 && -n ${TERM:-} && ${TERM:-} != dumb ]] || return 0
  spinner_running=true
  # The title stays above the animated line instead of being repainted each frame.
  cols=$(tput cols 2>/dev/null </dev/tty) || cols=80
  [[ $cols =~ ^[0-9]+$ ]] && ((cols > 2)) || cols=80
  dashboard_header "$cols" >&2
  printf '\033[?25l' >&2
  (
    while :; do
      current_service=""
      if [[ -f "$SPINNER_SERVICE_FILE" ]]; then
        current_service=$(cat "$SPINNER_SERVICE_FILE" 2>/dev/null)
      fi
      current_service=${current_service//$'\n'/ }
      current_service=${current_service//$'\r'/ }
      cols=$(tput cols 2>/dev/null </dev/tty) || cols=80
      [[ $cols =~ ^[0-9]+$ ]] && ((cols > 2)) || cols=80
      if [[ -n ${SPINNER_LABEL_FILE:-} && -f $SPINNER_LABEL_FILE ]]; then
        progress_label=$(cat "$SPINNER_LABEL_FILE" 2>/dev/null)
      fi
      progress_ip=""
      if [[ -n ${SPINNER_IP_FILE:-} && -f $SPINNER_IP_FILE ]]; then
        progress_ip=$(cat "$SPINNER_IP_FILE" 2>/dev/null)
      fi
      line=" ${progress_label:-Checking}${progress_ip:+ · $progress_ip}  →  ${current_service:-Detecting external IP}${frames[i]}"
      printf '\r\033[2K%s' "$(color HEADER "${line:0:cols-1}")" >&2
      i=$(( (i+1) % ${#frames[@]} ))
      sleep 0.32
    done
  ) &
  spinner_pid=$!
}

spinner_stop() {
  spinner_running=false
  if [[ -n "$spinner_pid" ]]; then
    kill "$spinner_pid" 2>/dev/null
    wait "$spinner_pid" 2>/dev/null
    spinner_pid=""
    printf '\r\033[2K\033[?25h' >&2
  fi
  if [[ -n ${SPINNER_IP_FILE:-} ]]; then
    rm -f "$SPINNER_IP_FILE"
  fi
  if [[ -n ${SPINNER_LABEL_FILE:-} ]]; then
    rm -f "$SPINNER_LABEL_FILE"
  fi
  if [[ -f "$SPINNER_SERVICE_FILE" ]]; then
    rm -f "$SPINNER_SERVICE_FILE"
    unset SPINNER_SERVICE_FILE
  fi
}

# Keep network errors away from the interactive spinner.
request_curl() {
  local -a bind=(); local bypass="*"
  [[ -z "$INTERFACE_NAME" ]] || bind+=(--interface "$INTERFACE_NAME")
  if [[ -n "$PROXY_ADDR" ]]; then bind+=(--proxy "socks5h://$PROXY_ADDR"); bypass=""; fi
  if [[ "$VERBOSE" == true ]]; then
    command curl -q --noproxy "$bypass" "${bind[@]}" "$@" --show-error 2> >(while IFS= read -r line; do printf '%s\n' "$(mask_text "$line")" >&2; done)
  else
    command curl -q --noproxy "$bypass" "${bind[@]}" "$@" --no-show-error 2>/dev/null
  fi
}

timed_curl() {
  local duration="$1"
  shift
  local -a bind=(); local bypass="*"
  [[ -z "$INTERFACE_NAME" ]] || bind+=(--interface "$INTERFACE_NAME")
  if [[ -n "$PROXY_ADDR" ]]; then bind+=(--proxy "socks5h://$PROXY_ADDR"); bypass=""; fi
  if [[ "$VERBOSE" == true ]]; then
    timeout "$duration" curl -q --noproxy "$bypass" "${bind[@]}" "$@" --show-error 2> >(while IFS= read -r line; do printf '%s\n' "$(mask_text "$line")" >&2; done)
  else
    timeout "$duration" curl -q --noproxy "$bypass" "${bind[@]}" "$@" --no-show-error 2>/dev/null
  fi
}

make_request() {
  local method="$1"
  local url="$2"
  shift 2
  local ip_version user_agent json data response_with_code response http_code h
  local -a headers=()
  local curl_args=(
    --silent --compressed
    --retry-connrefused --retry-all-errors
    --retry "$CURL_RETRIES"
    --connect-timeout "$CURL_TIMEOUT"
    --max-time "$CURL_TIMEOUT"
    --request "$method"
    -w '\n%{http_code}'
  )

  while (($#)); do
    case "$1" in
      --ip-version)
        ip_version="$2"
        shift 2
        ;;
      --user-agent)
        user_agent="$2"
        shift 2
        ;;
      --header)
        headers+=("$2")
        shift 2
        ;;
      --json)
        json="$2"
        shift 2
        ;;
      --data)
        data="$2"
        shift 2
        ;;
    esac
  done

  if [[ "$ip_version" == "4" ]]; then
    curl_args+=(-4)
  else
    curl_args+=(-6)
  fi

  for h in "${headers[@]}"; do
    curl_args+=(-H "$h")
  done

  if [[ -n "$user_agent" ]]; then
    curl_args+=(-A "$user_agent")
  fi

  if [[ -n "$json" ]]; then
    curl_args+=(--data "$json")
    curl_args+=(-H 'Content-Type: application/json')
  fi

  if [[ -n "$data" ]]; then
    curl_args+=(--data "$data")
    curl_args+=(-H 'Content-Type: application/x-www-form-urlencoded')
  fi

  curl_args+=("$url")

  response_with_code=$(timed_curl "$CURL_TIMEOUT"s "${curl_args[@]}" $SELECTED_DOH_URL)
  local exit_status=$?

  if [[ $exit_status -ne 0 ]]; then
    echo ""
    return 0
  fi

  http_code=$(tail -n1 <<<"$response_with_code")
  response=$(sed '$d' <<<"$response_with_code")

  if [[ "$http_code" != 2?? ]]; then
    echo ""
    return 0
  fi

  echo "$response"
}

service_build_request() {
  local service="$1" ip="$2" ip_version="$3"
  local cfg="${PRIMARY_SERVICES[$service]}"
  local display_name domain url_template url headers_str response_format

  IFS='|' read -r display_name domain url_template response_format <<<"$cfg"

  if [[ -z "$display_name" ]]; then
    display_name="$service"
  fi

  url="https://$domain${url_template//\{ip\}/$ip}"

  if [[ -n "${SERVICE_HEADERS[$service]}" ]]; then
    headers_str="${SERVICE_HEADERS[$service]}"
  fi

  printf "%s\n%s\n%s\n%s" "$display_name" "$url" "${response_format:-json}" "$headers_str"
}

probe_service() {
  local service="$1"
  local ip_version="$2"
  local ip="$3"
  local display_name url response_format headers_line response h
  local -a built=() request_params=() hs=()

  mapfile -t built < <(service_build_request "$service" "$ip" "$ip_version")
  display_name="${built[0]}"
  url="${built[1]}"
  response_format="${built[2]}"
  headers_line="${built[3]}"

  if [[ -n "$headers_line" ]]; then
    IFS='||' read -ra hs <<<"$headers_line"
    for h in "${hs[@]}"; do
      if [[ -n "$h" ]]; then
        request_params+=(--header "$h")
      fi
    done
  fi

  # Never change an IPv6 column to IPv4 transport.

  response=$(make_request GET "$url" "${request_params[@]}" --ip-version "$ip_version")

  local result
  result=$(process_response "$service" "$response" "$display_name" "$response_format")
  if [[ "$service" == IPINFO_IO && "$result" == N/A ]]; then
    response=$(make_request GET "https://ipinfo.io/$ip/json" --ip-version "$ip_version")
    result=$(valid_country "$(jq -r '.country // empty' <<<"$response" 2>/dev/null)") || result=N/A
  fi
  printf '%s' "$result"
}

process_response() {
  local service="$1"
  local response="$2"
  local display_name="$3"
  local response_format="${4:-json}"
  local jq_filter

  if [[ -z "$response" || "$response" == *"<html"* ]]; then
    echo "N/A"
    return
  fi

  if [[ "$response_format" == "plain" ]]; then
    echo "$response" | tr -d '\r\n '
    return
  fi

  if ! is_valid_json "$response"; then
    log "$LOG_ERROR" "Invalid JSON response from $display_name"
    printf N/A; return
  fi

  case "$service" in
    MAXMIND)
      jq_filter='.country.iso_code'
      ;;
    RIPE)
      jq_filter='.country'
      ;;
    IPINFO_IO)
      jq_filter='.data.country // .country'
      ;;
    IPREGISTRY)
      jq_filter='.location.country.code'
      ;;
    IPAPI_CO)
      jq_filter='.country'
      ;;
    COUNTRY_IS)
      jq_filter='.country'
      ;;
    GEOAPIFY_COM)
      jq_filter='.country.iso_code'
      ;;
    GEOJS_IO)
      jq_filter='.[0].country'
      ;;
    IPAPI_IS)
      jq_filter='.location.country_code // .cc'
      ;;
    IPBASE_COM)
      jq_filter='.data.location.country.alpha2'
      ;;
    IPQUERY_IO)
      jq_filter='.location.country_code'
      ;;
    IPWHO_IS)
      jq_filter='.country_code'
      ;;
    IPAPI_COM)
      jq_filter='.countryCode'
      ;;
    *)
      echo "$response"
      ;;
  esac

  valid_country "$(process_json "$response" "$jq_filter" 2>/dev/null)" || printf N/A
}

# Classify only confirmed DNS NODATA, never DNS errors or timeouts.
no_ipv6_dns() {
  local host reply
  command -v dig >/dev/null 2>&1 || return 1
  for host in "$@"; do
    reply=$(dig +time=2 +tries=1 +noall +comments +answer +authority AAAA "$host" 2>/dev/null) || return 1
    grep -q 'status: NOERROR,' <<< "$reply" || return 1
    grep -Eq '[[:space:]]AAAA[[:space:]]' <<< "$reply" && return 1
    grep -Eq '[[:space:]]SOA[[:space:]]' <<< "$reply" || return 1
  done
  return 0
}

classify_ipv6_failure() {
  local service="$1" result="$2" domain config
  local -a hosts=()
  case "$result" in ''|null|N/A) ;; *) printf '%s' "$result"; return;; esac
  case "$service" in
    AI_CHATGPT_APP) hosts=(ios.chat.openai.com android.chat.openai.com);;
    REDDIT|REDDIT_GUEST_ACCESS) hosts=(www.reddit.com);;
    DEEZER) hosts=(www.deezer.com);;
    TIKTOK|TIKTOK_WEB) hosts=(www.tiktok.com);;
    NETFLIX_LICENSED|NETFLIX_ORIGINALS) hosts=(www.netflix.com);;
    OOKLA_SPEEDTEST) hosts=(www.speedtest.net);;
    STEAM) hosts=(store.steampowered.com);;
    EPIC) hosts=(www.epicgames.com);;
    RIOT) hosts=(playvalorant.com www.riotgames.com);;
    UBISOFT) hosts=(store.ubisoft.com);;
    DISCORD) hosts=(discord.com);;
    TWITCH) hosts=(gql.twitch.tv);;
    *)
      config=${PRIMARY_SERVICES[$service]:-}
      if [[ -n "$config" && -z ${PRIMARY_SERVICES_CUSTOM_HANDLERS[$service]:-} ]]; then
        IFS='|' read -r _ domain _ <<< "$config"
        hosts=("$domain")
      fi;;
  esac
  if [[ -z "$PROXY_ADDR" && ${#hosts[@]} -gt 0 ]] && no_ipv6_dns "${hosts[@]}"; then
    printf 'N/S'
  else
    printf '%s' "$result"
  fi
}

process_service() {
  local service="$1"
  local custom="${2:-false}"
  local service_config="${PRIMARY_SERVICES[$service]}"
  local display_name domain url_template response_format ipv4_result ipv6_result handler_func

  IFS='|' read -r display_name domain url_template response_format <<<"$service_config"

  if [[ -z "$display_name" ]]; then
    display_name="$service"
  fi

  if [[ -n "$SPINNER_SERVICE_FILE" ]]; then
    [[ -z "$SPINNER_SERVICE_FILE" ]] || echo "$display_name" >"$SPINNER_SERVICE_FILE"
  fi

  if [[ "$custom" == true ]]; then
    process_custom_service "$service"
    return
  fi

  if [[ -n "${PRIMARY_SERVICES_CUSTOM_HANDLERS[$service]}" ]]; then
    handler_func="${PRIMARY_SERVICES_CUSTOM_HANDLERS[$service]}"

    log "$LOG_INFO" "Checking $display_name via IPv4 (custom handler)"

    if [[ "$IPV6_ONLY" != true ]]; then ipv4_result=$("$handler_func" 4); else ipv4_result=""; fi

    if [[ "$IPV6_ONLY" == true ]] || { [[ "$IPV6_SUPPORTED" -eq 0 && -n "$EXTERNAL_IPV6" ]] && [[ "$IPV4_ONLY" != true ]]; }; then
      log "$LOG_INFO" "Checking $display_name via IPv6 (custom handler)"
      ipv6_result=$("$handler_func" 6)
    else
      ipv6_result=""
    fi

    add_result "primary" "$display_name" "$ipv4_result" "$ipv6_result"
    return
  fi

  if [[ "$IPV6_ONLY" != true ]]; then
    if [[ -n "$EXTERNAL_IPV4" ]]; then
      log "$LOG_INFO" "Checking $display_name via IPv4"
      ipv4_result=$(probe_service "$service" 4 "$EXTERNAL_IPV4")
    fi
  fi

  if [[ "$IPV4_ONLY" != true ]]; then
    if [[ "$IPV6_SUPPORTED" -eq 0 && -n "$EXTERNAL_IPV6" ]]; then
      log "$LOG_INFO" "Checking $display_name via IPv6"
      ipv6_result=$(probe_service "$service" 6 "$EXTERNAL_IPV6")
      ipv6_result=$(classify_ipv6_failure "$service" "$ipv6_result")
    fi
  fi
  
  ipv4_clean=${ipv4_result#null}
  ipv6_clean=${ipv6_result#null}

  add_result "primary" "$display_name" "$ipv4_clean" "$ipv6_clean"

  #add_result "primary" "$display_name" "$ipv4_result" "$ipv6_result"
}

process_custom_service() {
  local service="$1"
  local ipv4_result ipv6_result
  local display_name="${CUSTOM_SERVICES[$service]:-$service}"
  local handler_func="${CUSTOM_SERVICES_HANDLERS[$service]}"

  if [[ -z "$display_name" ]]; then
    display_name="$service"
  fi

  [[ -z "$SPINNER_SERVICE_FILE" ]] || echo "$display_name" >"$SPINNER_SERVICE_FILE"

  if [[ -z "$handler_func" ]]; then
    log "$LOG_WARN" "Unknown custom service: $service"
    return
  fi

  if [[ "$IPV6_ONLY" != true ]]; then
    log "$LOG_INFO" "Checking $display_name via IPv4"
    ipv4_result=$("$handler_func" 4)
  else
    ipv4_result=""
  fi

  if [[ "$IPV4_ONLY" != true ]] && [[ "$IPV6_SUPPORTED" -eq 0 && -n "$EXTERNAL_IPV6" ]]; then
    log "$LOG_INFO" "Checking $display_name via IPv6"
    ipv6_result=$("$handler_func" 6)
    ipv6_result=$(classify_ipv6_failure "$service" "$ipv6_result")
  else
    ipv6_result=""
  fi

  add_result "custom" "$display_name" "$ipv4_result" "$ipv6_result"
}

run_service_group_serial() {
  local group="$1"
  local services_string="${2:-${SERVICE_GROUPS[$group]}}"
  local is_custom=false
  local is_cdn=false
  local services_array service_name handler_func display_name result

  read -ra services_array <<<"$services_string"

  log "$LOG_INFO" "Running $group group services"

  for service_name in "${services_array[@]}"; do
    if printf "%s\n" "${EXCLUDED_SERVICES[@]}" | grep -Fxq "$service_name"; then
      log "$LOG_INFO" "Skipping service: $service_name"
      continue
    fi

    if [[ "$group" == "custom" || "$group" == "gaming" ]]; then
      is_custom=true
    else
      is_custom=false
    fi

    if [[ "$group" == "cdn" ]]; then
      is_cdn=true
    else
      is_cdn=false
    fi

    if [[ "$is_custom" == true ]]; then
      process_service "$service_name" true
    elif [[ "$is_cdn" == true ]]; then
      handler_func="${CUSTOM_SERVICES_HANDLERS[$service_name]}"
      display_name="${CDN_SERVICES[$service_name]}"

      if [[ -n "$handler_func" ]]; then
		  [[ -z "$SPINNER_SERVICE_FILE" ]] || echo "$display_name" >"$SPINNER_SERVICE_FILE"

		  ipv4_result=""
		  ipv6_result=""

		  if [[ "$IPV6_ONLY" != true ]]; then
			ipv4_result=$("$handler_func" 4)
		  fi

		  if [[ "$IPV4_ONLY" != true ]] && [[ "$IPV6_SUPPORTED" -eq 0 && -n "$EXTERNAL_IPV6" ]]; then
			ipv6_result=$("$handler_func" 6)
		  fi

		  add_result "cdn" "$display_name" "$ipv4_result" "$ipv6_result"
		fi

    else
      process_service "$service_name"
    fi
  done
}

run_service_group() {
  local group="$1" dir i j n
  local -a services pids
  read -ra services <<<"${SERVICE_GROUPS[$group]}"
  dir=$(mktemp -d) || return 1
  n=${#services[@]}
  local GOOGLE_FALLBACK_V4="" GOOGLE_FALLBACK_V6="" google_index=-1 service_result
  if [[ "$group" == custom && " ${services[*]} " == *" YOUTUBE "* ]]; then
    for i in "${!services[@]}"; do
      [[ "${services[i]}" == GOOGLE ]] || continue
      google_index=$i
      (
        ARR_PRIMARY=(); ARR_CUSTOM=(); ARR_CDN=()
        run_service_group_serial "$group" GOOGLE
        declare -p ARR_PRIMARY ARR_CUSTOM ARR_CDN > "$dir/$i"
      )
      local -a ARR_C=()
      eval "$(sed -n 's/^declare -a ARR_CUSTOM=/ARR_C=/p' "$dir/$i")"
      service_result=${ARR_C[0]:-}
      service_result=${service_result#*|||}
      GOOGLE_FALLBACK_V4=${service_result%%|||*}
      GOOGLE_FALLBACK_V6=${service_result#*|||}
      break
    done
  fi
  for ((i=0;i<n;i+=THREADS)); do
    pids=()
    for ((j=i;j<n && j<i+THREADS;j++)); do
      ((j != google_index)) || continue
      (
        ARR_PRIMARY=(); ARR_CUSTOM=(); ARR_CDN=()
        run_service_group_serial "$group" "${services[j]}"
        declare -p ARR_PRIMARY ARR_CUSTOM ARR_CDN > "$dir/$j"
      ) &
      pids+=("$!")
    done
    for j in "${pids[@]}"; do wait "$j"; done
  done
  for ((i=0;i<n;i++)); do
    [[ -s "$dir/$i" ]] || continue
    local -a ARR_P=() ARR_C=() ARR_D=()
    # Read only declarations produced by our own subprocesses.
    eval "$(sed -e 's/^declare -a ARR_PRIMARY=/ARR_P=/' -e 's/^declare -a ARR_CUSTOM=/ARR_C=/' -e 's/^declare -a ARR_CDN=/ARR_D=/' "$dir/$i")"
    ARR_PRIMARY+=("${ARR_P[@]}"); ARR_CUSTOM+=("${ARR_C[@]}"); ARR_CDN+=("${ARR_D[@]}")
  done
  rm -rf "$dir"
}

run_all_services() {
  local service_name

  for func in $(declare -F | awk '{print $3}' | grep '^lookup_'); do
    service_name=${func#lookup_}
    service_name_uppercase=${service_name^^}

    if printf "%s\n" "${EXCLUDED_SERVICES[@]}" | grep -Fxq "$service_name_uppercase"; then
      log "$LOG_INFO" "Skipping service: $service_name_uppercase"
      continue
    fi

    if [[ -n "${CUSTOM_SERVICES[$service_name_uppercase]}" ]]; then
      process_service "$service_name_uppercase" true
      continue
    fi

    "$func"
  done
}

finalize_json() {
  local t_primary t_custom t_cdn
  local IFS=$'\n'

  if ((${#ARR_PRIMARY[@]} > 0)); then
    t_primary=$(printf '%s\n' "${ARR_PRIMARY[@]//|||/$'\t'}")
  fi

  if ((${#ARR_CUSTOM[@]} > 0)); then
    t_custom=$(printf '%s\n' "${ARR_CUSTOM[@]//|||/$'\t'}")
  fi

  if ((${#ARR_CDN[@]} > 0)); then
    t_cdn=$(printf '%s\n' "${ARR_CDN[@]//|||/$'\t'}")
  fi

  RESULT_JSON=$(
    jq -n \
      --rawfile p <(printf "%s" "$t_primary") \
      --rawfile c <(printf "%s" "$t_custom") \
      --rawfile d <(printf "%s" "$t_cdn") \
      --arg ipv4 "$EXTERNAL_IPV4" \
      --arg ipv6 "$EXTERNAL_IPV6" \
      --argjson games "$(printf '%s\n' "${CUSTOM_SERVICES[STEAM]}" "${CUSTOM_SERVICES[BLIZZARD]}" "${CUSTOM_SERVICES[EPIC]}" "${CUSTOM_SERVICES[RIOT]}" "${CUSTOM_SERVICES[EA]}" "${CUSTOM_SERVICES[UBISOFT]}" "${CUSTOM_SERVICES[XBOX]}" "${CUSTOM_SERVICES[PLAYSTATION]}" "${CUSTOM_SERVICES[DISCORD]}" "${CUSTOM_SERVICES[TWITCH]}" | jq -R . | jq -s .)" \
      --arg version "1" '
        def lines_to_array($raw):
          if ($raw | length) == 0 then [] else
          ($raw | split("\n"))
          | map(select(length > 0))
          | map(
              (split("\t")) as $f
              | {
                  service: $f[0],
                  ipv4: ( ($f[1] // "") | if length>0 then . else null end ),
                  ipv6: ( ($f[2] // "") | if length>0 then . else null end )
                }
            )
          end;

        {
          version: ($version|tonumber),
          ipv4: ($ipv4 | select(length > 0) // null),
          ipv6: ($ipv6 | select(length > 0) // null),
          results: {
            primary: lines_to_array($p),
            custom:  (lines_to_array($c) | map(select(.service as $s | ($games | index($s)) == null))),
            gaming:  (lines_to_array($c) | map(select(.service as $s | ($games | index($s)) != null))),
            cdn:     lines_to_array($d)
          }
        }
      '
  )
}

add_result() {
  local group="$1"
  local service="$2"
  local ipv4="$3"
  local ipv6="$4"

  ipv4=${ipv4//$'\n'/}
  ipv4=${ipv4//$'\t'/ }
  ipv6=${ipv6//$'\n'/}
  ipv6=${ipv6//$'\t'/ }

  case "$group" in
    primary) ARR_PRIMARY+=("$service|||$ipv4|||$ipv6") ;;
    custom) ARR_CUSTOM+=("$service|||$ipv4|||$ipv6") ;;
    cdn) ARR_CDN+=("$service|||$ipv4|||$ipv6") ;;
  esac
}

print_table_group() {
    local group="$1"
    local group_title="$2"
    local na="N/A"
    local show_ipv4=0
    local show_ipv6=0
    local separator=$'\t'
    local col_width=32

    [[ "$IPV6_ONLY" != true && -n "$EXTERNAL_IPV4" ]] && show_ipv4=1
    [[ "$IPV4_ONLY" != true && -n "$EXTERNAL_IPV6" ]] && show_ipv6=1
	
	if [[ "$group_title" != "GeoIP Services" ]]; then
		#printf "%s\n\n" "$(color HEADER "$group_title")"
		printf "%-${col_width}s" "$(color TABLE_HEADER 'Service')"
	fi

    if [[ "$group_title" != "GeoIP Services" ]]; then
        [[ $show_ipv4 -eq 1 ]] && printf "%s%s" "$separator" "$(color TABLE_HEADER 'IPv4')"
        [[ $show_ipv6 -eq 1 ]] && printf "%s%s" "$separator" "$(color TABLE_HEADER 'IPv6')"
    fi
    printf "\n"

    jq -r --arg group "$group" '
        (.results // {}) as $r
        | ($r[$group] // [])
        | .[]
        | [ .service, (.ipv4 // "N/A"), (.ipv6 // "N/A") ]
        | @tsv
    ' <<<"$RESULT_JSON" | while IFS=$'\t' read -r s v4 v6; do

        printf "%-${col_width}s" "$(color SERVICE "$s")"

		if [[ $show_ipv4 -eq 1 ]]; then
			[[ "$v4" == "null" || -z "$v4" ]] && v4="$na"
			printf "%s%s" "$separator" "$(format_value "$v4" "$na")"
		fi

		if [[ $show_ipv6 -eq 1 ]]; then
			[[ "$v6" == "null" || -z "$v6" ]] && v6="$na"
			printf "%s%s" "$separator" "$(format_value "$v6" "$na")"
		fi

        printf "\n"
    done
}


print_header() {
  local ipv4 ipv6

  ipv4=$(process_json "$RESULT_JSON" ".ipv4")
  ipv6=$(process_json "$RESULT_JSON" ".ipv6")


  if [[ -n "$EXTERNAL_IPV4" ]]; then
    printf "%s: %s\n" "$(color HEADER 'IPv4')" "$(bold "$(mask_text "$ipv4")")"
  fi

  if [[ -n "$EXTERNAL_IPV6" ]]; then
    printf "%s: %s\n" "$(color HEADER 'IPv6')" "$(bold "$(mask_text "$ipv6")")"
  fi

  printf "%s: %s\n\n" "$(color HEADER 'ASN')" "$(bold "AS$asn $asn_name")"
}

print_legend() {
  local separator="|||"
  echo
  printf "%s\n\n" "$(color HEADER 'Legend')"

  local stats
  stats=$(jq -r '
    def clean:
      tostring
      | gsub("\u001b\\[[0-9;]*m"; "")
      | select(test("^[A-Z]{2}$") and . != "EU");

    def counts(stream):
      [stream | select(. != null) | clean] as $arr
      | reduce ($arr[]) as $c ({}; .[$c] += 1)
      | {total: ($arr | length), counts: .};

    {
      ipv4: counts(
        (.results.primary[].ipv4?, .results.custom[].ipv4?, (.results.gaming[] | select(.service != "Ubisoft") | .ipv4?))
      ),
      ipv6: counts(
        (.results.primary[].ipv6?, .results.custom[].ipv6?, (.results.gaming[] | select(.service != "Ubisoft") | .ipv6?))
      )
    }
  ' <<<"$RESULT_JSON")

  local codes
  codes=$(jq -r '
    [
      (.ipv4.counts | keys[]?),
      (.ipv6.counts | keys[]?)
    ] | unique[]
  ' <<<"$stats")

  local show_ipv4=true show_ipv6=true
  if [[ "${IPV4_ONLY,,}" == "true" && "${IPV6_ONLY,,}" != "true" ]]; then
    show_ipv6=false
  fi
  if [[ "${IPV6_ONLY,,}" == "true" && "${IPV4_ONLY,,}" != "true" ]]; then
    show_ipv4=false
  fi
  
  if [[ -n "$EXTERNAL_IPV6" ]]; then
    show_ipv6=true
  else
    show_ipv6=false
  fi

  {
    local header_parts=()
    header_parts+=("$(color TABLE_HEADER 'Code')")
    header_parts+=("$(color TABLE_HEADER 'Country')")
    $show_ipv4 && header_parts+=("$(color TABLE_HEADER 'IPv4')")
    $show_ipv6 && header_parts+=("$(color TABLE_HEADER 'IPv6')")

    local header="${header_parts[0]}"
    for ((i=1; i<${#header_parts[@]}; i++)); do
      header+="$separator${header_parts[i]}"
    done
    echo "$header"

    while read -r code; do
      [[ -z "$code" ]] && continue
      local country ipv4_num ipv6_num ipv4_str ipv6_str
      country="${COUNTRY_NAMES[$code]:-Unknown}"

      ipv4_num=$(jq -r --arg c "$code" '
        if (.ipv4.total == 0) then 0
        else ((.ipv4.counts[$c] // 0) / .ipv4.total * 100 | round)
        end
      ' <<<"$stats")

      ipv6_num=$(jq -r --arg c "$code" '
        if (.ipv6.total == 0) then 0
        else ((.ipv6.counts[$c] // 0) / .ipv6.total * 100 | round)
        end
      ' <<<"$stats")

      ipv4_str=""
      ipv6_str=""
      [[ "$ipv4_num" -ne 0 ]] && ipv4_str="${ipv4_num}%"
      [[ "$ipv6_num" -ne 0 ]] && ipv6_str="${ipv6_num}%"

      printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$ipv4_num" "$ipv6_num" "$(color SERVICE "$code")" "$(format_value "$country" "$country")" "$ipv4_str" "$ipv6_str"
    done <<< "$codes" \
      | sort -t$'\t' -k1,1nr -k2,2nr \
      | awk -F $'\t' -v OFS="$separator" \
        "$(
          if $show_ipv4 && $show_ipv6; then
            echo '{print $3,$4,$5,$6}'
          elif $show_ipv4; then
            echo '{print $3,$4,$5}'
          elif $show_ipv6; then
            echo '{print $3,$4,$6}'
          else
            echo '{print $3,$4,$5,$6}'
          fi
        )"

  } | column -t -s "$separator"
}

print_results() {
  finalize_json

  if [[ "$JSON_OUTPUT" == true ]]; then
    echo "$RESULT_JSON" | mask_json
    return
  fi

  print_header

  case "$GROUPS_TO_SHOW" in
    primary)
      print_table_group "primary" "GeoIP Services"
      ;;
    gaming)
      print_table_group "gaming" "Game Services"
      ;;
    custom)
      print_table_group "custom" "Popular Services"
      ;;
    cdn)
      print_table_group "cdn" "CDN services"
      ;;
    *)
      print_table_group "custom" "Popular Services"
      print_table_group "gaming" "Game Services"
      print_table_group "primary" "GeoIP Services"
	  print_legend
	  #printf "\n\n-----CDN-----\n"
      #print_table_group "cdn" "CDN services"
      ;;
  esac
  

}

lookup_maxmind() {
  process_service "MAXMIND"
}

lookup_ripe() {
  process_service "RIPE"
}

lookup_ipinfo_io() {
  process_service "IPINFO_IO"
}

lookup_ipregistry() {
  process_service "IPREGISTRY"
}

lookup_ipapi_co() {
  process_service "IPAPI_CO"
}

lookup_cloudflare() {
  local response
  response=$(cached_probe_get cloudflare "$1" https://www.cloudflare.com/cdn-cgi/trace)
  valid_country "$(sed -nE 's/^loc=([A-Z]{2})\r?$/\1/p' <<<"$response" | head -n1)" || printf N/A
}

lookup_iplocation_com() {
  local ip_version="$1"
  local response ip

  if [[ "$ip_version" == 4 ]]; then ip="$EXTERNAL_IPV4"; else ip="$EXTERNAL_IPV6"; fi

  response=$(make_request POST "https://iplocation.com" --ip-version "$ip_version" --user-agent "$USER_AGENT" --data "ip=$ip")
  process_json "$response" ".country_code"
}

lookup_2ip() {
  local ip_version="$1"
  local response ip

  response=$(make_request GET "https://api.2ip.io" --ip-version "$ip_version" --data "ip=$ip")
  process_json "$response" ".code"
}

valid_country() {
  local country="${1^^}"
  [[ "$country" =~ ^[A-Z]{2}$ && "$country" != WW && "$country" != EU && -n ${COUNTRY_NAMES[$country]:-} ]] || return 1
  printf '%s' "$country"
}

get_country_code() {
  local country="$1" family="${2:-4}" cc
  country="${country,,}"
  case "$country" in
    united\ states\ of\ america|usa) printf US; return;;
    uk|great\ britain) printf GB; return;;
    czech\ republic) printf CZ; return;;
    turkey|türkiye) printf TR; return;;
    russian\ federation) printf RU; return;;
    south\ korea|republic\ of\ korea) printf KR; return;;
    north\ korea) printf KP; return;;
    vietnam|viet\ nam) printf VN; return;;
    iran|iran,*|iran\ \(islamic\ republic\ of\)) printf IR; return;;
  esac
  for cc in "${!COUNTRY_NAMES[@]}"; do
    if [[ "${COUNTRY_NAMES[$cc],,}" == "$country" ]]; then valid_country "$cc"; return; fi
  done
  return 1
}

lookup_google() {
  local ip_version="$1"
  local sed_filter='s/.*"[a-z]\{2\}_\([A-Z]\{2\}\)".*/\1/p'
  local sed_fallback_filter='s/.*"[a-z]\{2\}-\([A-Z]\{2\}\)".*/\1/p'
  local response result

  response=$(make_request GET "https://www.google.com" \
    --user-agent "$USER_AGENT" \
    --ip-version "$ip_version")

  result=$(sed -n "$sed_filter" <<<"$response" | head -n1)
  result=$(valid_country "$result") || result=""

  if [[ -z "$result" ]]; then
    result=$(sed -n "$sed_fallback_filter" <<<"$response" | tail -n 1)
    result=$(valid_country "$result") || result=""
  fi
  
  if [[ -z "$result" ]]; then
    local curl_ip_flag country
	if [[ "$ip_version" == "4" ]]; then
		curl_ip_flag="-4"
	elif [[ "$ip_version" == "6" ]]; then
		curl_ip_flag="-6"
	else
		curl_ip_flag="-4"
	fi
	
	curl_args=()
	
	if [[ -n "$PROXY_ADDR" ]]; then
	  curl_args+=(--proxy "socks5h://$PROXY_ADDR")
	fi

	if [[ -n "$INTERFACE_NAME" ]]; then
	  curl_args+=(--interface "$INTERFACE_NAME")
	fi
	
    country=$(timed_curl "$CURL_TIMEOUT" $SELECTED_DOH_URL $curl_ip_flag -sL "${curl_args[@]}" 'https://play.google.com/'   -H 'accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7'   -H 'accept-language: en-US;q=0.9'   -H 'priority: u=0, i'   -H 'sec-ch-ua: "Chromium";v="131", "Not_A Brand";v="24", "Google Chrome";v="131"'   -H 'sec-ch-ua-mobile: ?0'   -H 'sec-ch-ua-platform: "Windows"'   -H 'sec-fetch-dest: document'   -H 'sec-fetch-mode: navigate'   -H 'sec-fetch-site: none'   -H 'sec-fetch-user: ?1'   -H 'upgrade-insecure-requests: 1' -H 'user-agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36' | grep -oP '<div class="yVZQTb">\K[^<(]+')

	country=$(echo "$country" | xargs)  # убираем пробелы
	if [[ -n "$country" ]]; then
		result=$(get_country_code "$country" "$ip_version")
	fi  
  fi

  echo "$result"
}

lookup_twitch() {
  local ip_version="$1"
  local response

  response=$(make_request POST "https://gql.twitch.tv/gql" \
    --header 'Client-Id: kimne78kx3ncx6brgo4mv6wki5h1ko' \
    --json '[{"operationName":"VerifyEmail_CurrentUser","variables":{},"extensions":{"persistedQuery":{"version":1,"sha256Hash":"f9e7dcdf7e99c314c82d8f7f725fab5f99d1df3d7359b53c9ae122deec590198"}}}]' \
    --ip-version "$ip_version")
  process_json "$response" ".[0].data.requestInfo.countryCode"
}

# Cloudflare challenge is distinct from a generic HTTP denial. The header
# is definitive; body markers are a fallback for older curl versions.
ai_cf_challenge() {
  local status="$1" body="$2" mitigated="${3:-}"
  local lower=${body,,}
  [[ ${mitigated,,} =~ ^[[:space:]]*challenge[[:space:]]*$ ]] && return 0
  [[ $status =~ ^(403|429|503)$ && $lower =~ (cf_chl_opt|_cf_chl|just\ a\ moment|cf-browser-verification|enable\ javascript\ and\ cookies\ to\ continue) ]]
}

# Browser-profile transport is optional and never installs dependencies.
# Preserve the exact curl family, binding, proxy and DNS arguments.
ai_browser_request() {
  local arg skip=0 bypass='*' response
  local -a browser_args=()
  for arg in "$@"; do
    if ((skip)); then skip=0; continue; fi
    case "$arg" in
      -A|--user-agent) skip=1;; # Let the browser profile supply its own UA.
      *) browser_args+=("$arg");;
    esac
  done
  [[ -z "$PROXY_ADDR" ]] || bypass=''
  if command -v curl-impersonate >/dev/null 2>&1; then
    if response=$(command curl-impersonate -q --impersonate chrome152 --noproxy "$bypass" "${browser_args[@]}" 2>/dev/null); then
      printf '%s' "$response"; return 0
    fi
  fi
  # The host network namespace is required for source-IP/policy routing.
  # Never pull an image, mount host files or request privileged mode.
  command -v docker >/dev/null 2>&1 || return 1
  timeout "$((10#$CURL_TIMEOUT + 25))s" docker run --rm --pull=never --network host \
    --entrypoint curl-impersonate lexiforest/curl-impersonate:v2.4.2 \
    -q --impersonate chrome152 --noproxy "$bypass" "${browser_args[@]}" 2>/dev/null
}

# These results describe the endpoint, not model/account/billing permissions.
ai_result_simple() {
  case "$1" in
    Yes|'HTTP OK'|Auth) printf Yes;;
    No|Region|ISP) printf No;;
    *) printf N/A;;
  esac
}

# Recognise a structured authentication error, not arbitrary 401 HTML.
ai_auth_response() {
  local status="$1" body="$2"
  [[ $status == 401 || $status == 400 || $status == 403 || $status == 2?? ]] || return 1
  jq -e 'type == "object" and (has("error") or has("message") or has("detail") or has("code") or has("base_resp") or has("error_description"))' >/dev/null 2>&1 <<< "$body" || return 1
  grep -Eiq 'api[ _-]?key|authentication|unauthori[sz]ed|unauthenticated|authorization|authorisation|credential|access token|invalid token|missing token|not authenticated|unregistered callers|invalid auth|x-api-key|no auth|invalid_api_key' <<< "$body"
}

# Classify an actual response before mapping to the compact status symbols.
ai_http_classify_response() {
  local response="$1" mode="$2" status body mitigated=''
  if [[ ${response##*$'\n'} == CF-Mitigated:* ]]; then
    mitigated=${response##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
    response=${response%$'\n'*}
  fi
  status=${response##*$'\n'}; body=${response%$'\n'*}
  if ai_cf_challenge "$status" "$body" "$mitigated"; then
    printf Challenge; return
  fi
  if { [[ $status == 403 || $status == 400 || $status == 451 ]] ||
       { [[ "$mode" == api && $status == 2?? ]] && jq -e 'type == "object" and (has("error") or has("message") or has("base_resp"))' >/dev/null 2>&1 <<< "$body"; }; } &&
     grep -Eiq 'unsupported_country(_region_territory)?|country_not_supported|region_not_supported|unsupported (country|region)|not available in your (country|region)|user location is not supported|country, region, or territory not supported' <<< "$body"; then
    printf Region; return
  fi
  if [[ "$mode" == api ]]; then
    # Gemini returns this identical structured denial from multiple regions
    # without credentials. It demonstrates transport access, but not permission
    # to use the API. Do not retry it as though it were a browser challenge.
    if [[ "$status" == 403 ]] &&
       jq -e '.error.status == "PERMISSION_DENIED" and any(.error.details[]?;
         .["@type"] == "type.googleapis.com/google.rpc.ErrorInfo" and
         .reason == "ACCESS_DENIED" and .domain == "googleapis.com" and
         .metadata.service == "generativelanguage.googleapis.com")' >/dev/null 2>&1 <<< "$body"; then
      printf AccessUnknown; return
    fi
    if ai_auth_response "$status" "$body"; then printf Auth; return; fi
    if [[ $status == 2?? ]]; then
      if jq -e 'if type == "array" then true elif type == "object" then ((.data | type) == "array" or (.models | type) == "array") and (.error == null) else false end' >/dev/null 2>&1 <<< "$body"; then
        printf 'HTTP OK'
      else printf N/A; fi
      return
    fi
  elif [[ $status == 2?? ]]; then
    # A challenge page can occasionally carry a successful transport code.
    if grep -Eiq '<title>[[:space:]]*Just a moment|cf_chl_opt|cf-browser-verification' <<< "$body"; then
      printf Challenge
    else printf 'HTTP OK'; fi
    return
  fi
  case "$status" in
    3??) printf Redirect;;
    403|451) printf Denied;;
    429) printf Limited;;
    *) printf N/A;;
  esac
}

# All AI web/API probes are keyless. Only retry inconclusive results once.
ai_http_probe() {
  local family="$1" url="$2" mode="$3" response result
  local -a args=(--silent --compressed --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" "-$family" -A "$USER_AGENT" -w '\n%{http_code}\nCF-Mitigated:%header{cf-mitigated}')
  [[ -z "$PROXY_ADDR" ]] || args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -z "$INTERFACE_NAME" ]] || args+=(--interface "$INTERFACE_NAME")
  [[ $url != https://api.anthropic.com/* ]] || args+=(-H 'anthropic-version: 2023-06-01')
  if response=$(request_curl "${args[@]}" "$url" $SELECTED_DOH_URL); then
    result=$(ai_http_classify_response "$response" "$mode")
  else result=N/A; fi
  case "$result" in
    'HTTP OK'|Auth|Region|AccessUnknown) ;;
    *) if response=$(ai_browser_request "${args[@]}" "$url" $SELECTED_DOH_URL); then
         result=$(ai_http_classify_response "$response" "$mode")
       fi;;
  esac
  ai_result_simple "$result"
}
# MIT License
# 
# Copyright (c) 2026 Remnawave
# 
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
# 
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
# 
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
# Adapted from GeoCheck internal/access/checks.go (MIT).
geo_ai_classify() {
  local kind="$1" status="$2" final="$3" body="$4" mitigated="${5:-}" lower region host path
  lower=${body,,}
  if ai_cf_challenge "$status" "$body" "$mitigated"; then printf Challenge; return; fi
  case "$kind" in
    chatgpt_web)
      if [[ $lower == *unsupported_country* ]]; then printf Region; elif [[ $status == 2?? ]]; then printf Yes; else printf N/A; fi;;
    chatgpt_app)
      # A mobile server-status response is more informative than the host root.
      # Do not interpret a generic 200/403, web redirect or Cloudflare page as success.
      if [[ $lower == *'disallowed isp'* || $lower == *disallowed_isp* ]]; then
        printf ISP
      elif [[ $lower == *unsupported_country* || $lower == *unsupported_region* || $lower == *country_not_supported* || $lower == *'not available in your country or region'* ]]; then
        printf Region
      elif [[ $lower == *'been blocked'* ]]; then
        printf No
      elif [[ $status == 2?? && $final =~ ^https://(ios|android)\.chat\.openai\.com/ ]] &&
           jq -e 'type == "object" and .status == "normal" and (.error == null)' >/dev/null 2>&1 <<< "$body"; then
        printf Yes
      else
        case "$status" in
          401) printf Auth;;
          403|451) printf Denied;;
          429) printf Limited;;
          3??) printf Redirect;;
          *) printf N/A;;
        esac
      fi;;
    claude)
      if [[ $final =~ ^https://claude\.ai/app-unavailable-in-region([/?#]|$) ||
            $lower == *'app unavailable in region'* ||
            $lower == *"unfortunately, claude isn't available here."* ||
            $lower == *'unfortunately, claude isn&apos;t available here.'* ||
            $lower == *'unfortunately, claude isn&#39;t available here.'* ]]; then
        printf Region
      elif [[ $status == 2?? && $final =~ ^https://claude\.ai([/?#]|$) ]]; then
        printf Yes
      else printf N/A; fi;;
    gemini)
      # Match the country field observed in the actual Gemini app response.
      # Conflicting or absent codes are inconclusive, never an arbitrary first match.
      local -a regions=()
      if [[ $status != 200 || ! $final =~ ^https://gemini\.google\.com/app([/?#]|$) ]]; then
        printf N/A; return
      fi
      mapfile -t regions < <(grep -aoE ',2,1,200,"[A-Z]{3}"' <<< "$body" |
        sed -E 's/.*"([A-Z]{3})"$/\1/' | sort -u)
      if ((${#regions[@]} == 0)); then
        mapfile -t regions < <(grep -aoE ',[0-9]+,[0-9]+,200,"[A-Z]{3}"' <<< "$body" |
          sed -E 's/.*"([A-Z]{3})"$/\1/' | sort -u)
      fi
      if ((${#regions[@]} != 1)); then printf N/A; return; fi
      region=${regions[0]}
      [[ " ABW AFG AGO AIA ALA ALB AND ARE ARG ARM ASM ATA ATF ATG AUS AUT AZE BDI BEL BEN BES BFA BGD BGR BHR BHS BIH BLM BLR BLZ BMU BOL BRA BRB BRN BTN BVT BWA CAF CAN CCK CHE CHL CHN CIV CMR COD COG COK COL COM CPV CRI CUB CUW CXR CYM CYP CZE DEU DJI DMA DNK DOM DZA ECU EGY ERI ESH ESP EST ETH FIN FJI FLK FRA FRO FSM GAB GBR GEO GGY GHA GIB GIN GLP GMB GNB GNQ GRC GRD GRL GTM GUF GUM GUY HKG HMD HND HRV HTI HUN IDN IMN IND IOT IRL IRN IRQ ISL ISR ITA JAM JEY JOR JPN KAZ KEN KGZ KHM KIR KNA KOR KWT LAO LBN LBR LBY LCA LIE LKA LSO LTU LUX LVA MAC MAF MAR MCO MDA MDG MDV MEX MHL MKD MLI MLT MMR MNE MNG MNP MOZ MRT MSR MTQ MUS MWI MYS MYT NAM NCL NER NFK NGA NIC NIU NLD NOR NPL NRU NZL OMN PAK PAN PCN PER PHL PLW PNG POL PRI PRK PRT PRY PSE PYF QAT REU ROU RUS RWA SAU SDN SEN SGP SGS SHN SJM SLB SLE SLV SMR SOM SPM SRB SSD STP SUR SVK SVN SWE SWZ SXM SYC SYR TCA TCD TGO THA TJK TKL TKM TLS TON TTO TUN TUR TUV TWN TZA UGA UKR UMI URY USA UZB VAT VCT VEN VGB VIR VNM VUT WLF WSM YEM ZAF ZMB ZWE " == *" $region "* ]] || { printf N/A; return; }
      log "$LOG_INFO" "Gemini web country: $region"
      case "$region" in RUS|BLR|CHN|PRK|IRN|CUB|SYR) printf Region;; *) printf Yes;; esac;;
    notebooklm)
      host=${final#https://}; host=${host%%/*}; host=${host%%\?*}; path=${final#https://$host}; path=${path%%\?*}
      if [[ $final == https://* && ( $host == notebook.google || $host == notebook.google.com || $host == notebooklm.google.com ) &&
            $final =~ [\?\&]location=unsupported([\&\#]|$) ]]; then
        printf Region; return
      fi
      # The current app redirects to notebook.google.com, which may serve
      # its landing page directly without a Google Accounts redirect.
      if [[ $status == 2?? && $final == https://* ]] &&
         { [[ $host == notebook.google.com || $host == notebooklm.google.com ]] ||
           [[ $host == accounts.google.com && ( $path == */signin* || $path == */ServiceLogin* || $path == */login* ) ]]; }; then
        printf Yes
      else printf N/A; fi;;
  esac
}
geo_ai_probe() {
  local family="$1" kind="$2" platform="${3:-ios}" url response result
  local -a args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https' --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" "-$family" -A 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Safari/537.36' -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  case "$kind" in
    chatgpt_web) url=https://api.openai.com/compliance/cookie_requirements;;
    chatgpt_app)
      case "$platform" in ios|android) ;; *) printf N/A; return;; esac
      url="https://$platform.chat.openai.com/public-api/mobile/server_status/v1"
      args+=(-H 'Accept: application/json');;
    gemini) url=https://gemini.google.com/app;;
    notebooklm) url=https://notebooklm.google.com/;;
    claude) url=https://claude.ai/; args+=(-H 'Sec-Fetch-Dest: document' -H 'Sec-Fetch-Mode: navigate' -H 'Sec-Fetch-Site: none' -H 'Sec-Fetch-User: ?1' -H 'Upgrade-Insecure-Requests: 1');;
  esac
  # The observed Google app redirects/country field are browser-sensitive.
  # Prefer the same browser-profile request used in the live test.
  if [[ "$kind" == gemini || "$kind" == notebooklm ]]; then
    local browser_timeout="$CURL_TIMEOUT"
    ((10#$browser_timeout >= 15)) || browser_timeout=15
    local -a browser_args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https'
      --connect-timeout "$browser_timeout" --max-time "$browser_timeout" "-$family"
      -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
    [[ -z "$PROXY_ADDR" ]] || browser_args+=(--proxy "socks5h://$PROXY_ADDR")
    [[ -z "$INTERFACE_NAME" ]] || browser_args+=(--interface "$INTERFACE_NAME")
    if response=$(ai_browser_request "${browser_args[@]}" "$url" $SELECTED_DOH_URL); then
      result=$(geo_ai_classify_response "$kind" "$response")
      case "$result" in Yes|Region|No) printf '%s' "$result"; return;; esac
    fi
  fi
  case "$kind" in gemini|notebooklm|claude) args+=(-H 'Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8' -H 'Accept-Language: en-US,en;q=0.9');; esac
  [[ -z "$PROXY_ADDR" ]] || args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -z "$INTERFACE_NAME" ]] || args+=(--interface "$INTERFACE_NAME")
  if response=$(request_curl "${args[@]}" "$url" $SELECTED_DOH_URL); then
    result=$(geo_ai_classify_response "$kind" "$response")
  else result=N/A; fi
  # App availability still uses its mobile endpoint and JSON status.
  if [[ "$kind" != chatgpt_app && "$kind" != gemini && "$kind" != notebooklm ]]; then
    case "$result" in
      Yes|Region|No) ;;
      *) if response=$(ai_browser_request "${args[@]}" "$url" $SELECTED_DOH_URL); then
           result=$(geo_ai_classify_response "$kind" "$response")
         fi;;
    esac
  fi
  printf '%s' "$result"
}
geo_ai_classify_response() {
  local kind="$1" response="$2" status final body mitigated=''
  if [[ ${response##*$'\n'} == CF-Mitigated:* ]]; then
    mitigated=${response##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
    response=${response%$'\n'*}
  fi
  final=${response##*$'\n'}; response=${response%$'\n'*}; status=${response##*$'\n'}; body=${response%$'\n'*}
  geo_ai_classify "$kind" "$status" "$final" "$body" "$mitigated"
}
lookup_ai_chatgpt_web() { ai_result_simple "$(geo_ai_probe "$1" chatgpt_web)"; }
lookup_ai_chatgpt_app() {
  local family="$1" primary backup
  primary=$(geo_ai_probe "$family" chatgpt_app ios)
  case "$primary" in
    Yes|ISP|Region|No) ai_result_simple "$primary"; return;;
  esac
  # Android's mobile endpoint is only a fallback for inconclusive iOS results.
  backup=$(geo_ai_probe "$family" chatgpt_app android)
  # An ambiguous HTTP deny is not proof of an app/geographic prohibition.
  case "$backup" in
    Yes|ISP|Region|No) ai_result_simple "$backup";;
    *) printf N/A;;
  esac
}
lookup_ai_gemini_web() { ai_result_simple "$(geo_ai_probe "$1" gemini)"; }
lookup_ai_notebooklm() { ai_result_simple "$(geo_ai_probe "$1" notebooklm)"; }
# Claude's public entry point can explicitly accept a visitor and redirect
# to /login even though its login page then challenges automated clients.
# Check the first response separately; never treat a challenge itself as Yes.
claude_web_entry_classify() {
  local response="$1" mitigated='' redirect status body
  if [[ ${response##*$'\n'} == CF-Mitigated:* ]]; then
    mitigated=${response##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
    response=${response%$'\n'*}
  fi
  redirect=${response##*$'\n'}; redirect=${redirect#Redirect:}
  response=${response%$'\n'*}
  status=${response##*$'\n'}; body=${response%$'\n'*}
  if ai_cf_challenge "$status" "$body" "$mitigated"; then printf Challenge; return; fi
  if [[ $status == 3?? ]]; then
    case "$redirect" in
      https://claude.ai/app-unavailable-in-region|https://claude.ai/app-unavailable-in-region[/?#]*)
        printf Region; return;;
      https://claude.ai/login|https://claude.ai/login[/?#]*)
        printf Yes; return;;
    esac
    printf N/A; return
  fi
  geo_ai_classify claude "$status" 'https://claude.ai/' "$body" "$mitigated"
}
claude_web_entry_probe() {
  local family="$1" response browser_timeout="$CURL_TIMEOUT"
  ((10#$browser_timeout >= 15)) || browser_timeout=15
  local -a args=(--silent --compressed --connect-timeout "$browser_timeout" --max-time "$browser_timeout" "-$family"
    -w '\n%{http_code}\nRedirect:%{redirect_url}\nCF-Mitigated:%header{cf-mitigated}')
  [[ -z "$PROXY_ADDR" ]] || args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -z "$INTERFACE_NAME" ]] || args+=(--interface "$INTERFACE_NAME")
  # No --location: a legitimate login redirect must be assessed before its
  # secondary anti-bot challenge. This is entry-point reachability only.
  if response=$(ai_browser_request "${args[@]}" https://claude.ai/ $SELECTED_DOH_URL) ||
     response=$(request_curl "${args[@]}" https://claude.ai/ $SELECTED_DOH_URL); then
    claude_web_entry_classify "$response"
  else printf N/A; fi
}
lookup_ai_claude_web() {
  local result
  result=$(claude_web_entry_probe "$1")
  case "$result" in
    Yes|Region|No) ai_result_simple "$result";;
    *) ai_result_simple "$(geo_ai_probe "$1" claude)";;
  esac
}

lookup_ai_openai_api() { ai_http_probe "$1" "https://api.openai.com/v1/models" api; }
lookup_ai_gemini_api() { ai_http_probe "$1" "https://generativelanguage.googleapis.com/v1beta/models" api; }
lookup_ai_claude_api() { ai_http_probe "$1" "https://api.anthropic.com/v1/models" api; }
lookup_ai_grok_web() { ai_http_probe "$1" "https://grok.com/" web; }
lookup_ai_grok_api() { ai_http_probe "$1" "https://api.x.ai/v1/models" api; }
lookup_ai_deepseek_web() { ai_http_probe "$1" "https://chat.deepseek.com/" web; }
lookup_ai_deepseek_api() { ai_http_probe "$1" "https://api.deepseek.com/models" api; }
lookup_ai_qwen_api() { ai_http_probe "$1" "https://dashscope-intl.aliyuncs.com/api/v1/models" api; }
lookup_ai_kimi_api() { ai_http_probe "$1" "https://api.moonshot.ai/v1/models" api; }
lookup_ai_glm_api() { ai_http_probe "$1" "https://api.z.ai/api/paas/v4/models" api; }
lookup_ai_minimax_api() { ai_http_probe "$1" "https://api.minimax.io/v1/models" api; }
lookup_ai_mistral_api() { ai_http_probe "$1" "https://api.mistral.ai/v1/models" api; }
lookup_ai_perplexity_web() { ai_http_probe "$1" "https://www.perplexity.ai/" web; }

lookup_chatgpt() {
  local ip_version="$1"
  local response

  response=$(make_request POST "https://ab.chatgpt.com/v1/initialize" --ip-version "$ip_version" \
    --header "Statsig-Api-Key: client-zUdXdSTygXJdzoE0sWTkP8GKTVsUMF2IRM7ShVO2JAG")
  process_json "$response" ".derived_fields.country"
}

fast_response() {
  cached_probe_get fast "$1" 'https://api.fast.com/netflix/speedtest/v2?https=true&token=YXNkZmFzZGxmbnNkYWZoYXNkZmhrYWxm&urlCount=1'
}
lookup_netflix() {
  local data
  data=$(fast_response "$1")
  valid_country "$(jq -r '.client.location.country // empty' <<<"$data" 2>/dev/null)" || printf N/A
}

# The selected public title page tests are not a playback or subscription test.
netflix_title_classify() {
  local id="$1" status="$2" final="$3" body="$4" lower="${4,,}"
  [[ "$final" =~ ^https://(www\.)?netflix\.com/([a-zA-Z]{2}(-[a-zA-Z]{2})?/)?title/$id([/?#]|$) ]] || { printf N/A; return; }
  case "$status" in
    404) printf No;;
    2??)
      if [[ "$lower" == *'not available in your country'* || "$lower" == *'not available in your region'* ]]; then printf No
      elif [[ "$lower" == *'page not found'* || "$lower" == *'something went wrong'* || "$lower" == *'access denied'* ]]; then printf N/A
      elif [[ "$lower" == *'application/ld+json'* || "$lower" == *'title-info'* || "$lower" == *'data-uia="title-info'* || "$lower" == *'videoid'* ]] && [[ "$body" == *"$id"* ]]; then printf Yes
      else printf N/A; fi;;
    *) printf N/A;;
  esac
}
lookup_netflix_licensed() { site_probe "$1" netflix:70143836 https://www.netflix.com/title/70143836; }
lookup_netflix_originals() { site_probe "$1" netflix:80197526 https://www.netflix.com/title/80197526; }

lookup_spotify() {
  local ip_version="$1"
  local response

  response=$(make_request GET "https://accounts.spotify.com/status" --ip-version "$ip_version")

  sed -n 's/.*"geoLocationCountryCode":"\([^"]*\)".*/\1/p' <<<"$response"
}

lookup_deezer() {
  local ip_version="$1"
  local response

  response=$(make_request GET "https://www.deezer.com/en/offers" --ip-version "$ip_version")

  echo "$response" | sed -n "s/.*'country': '\(.*\)'.*/\1/p"
}


# Country lookup uses the public chat widget endpoint, following the
# GeoCheck v0.3.0 finding (MIT), independently of the guest-feed probe.
reddit_country_classify() {
  local response="$1" mitigated="" final status body lower
  local -a countries=()
  if [[ ${response##*$'\n'} == CF-Mitigated:* ]]; then
    mitigated=${response##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
    response=${response%$'\n'*}
  fi
  final=${response##*$'\n'}; response=${response%$'\n'*}
  status=${response##*$'\n'}; body=${response%$'\n'*}
  lower=${body,,}
  if ai_cf_challenge "$status" "$body" "$mitigated"; then printf N/A; return; fi
  if [[ ! $final =~ ^https://www\.reddit\.com/svc/shreddit/reddit-chat([/?#]|$) ]]; then
    printf N/A; return
  fi
  if [[ "$status" == 451 ]] ||
     [[ "$status" == 403 && $lower == *'blocked by network security'* ]]; then
    printf No; return
  fi
  if [[ "$status" != 2?? || $lower == *'blocked by network security'* ||
        $lower == *'cf_chl_opt'* || $lower == *'requestsubmit('* ]]; then
    printf N/A; return
  fi
  mapfile -t countries < <(grep -aioE 'country="[a-z]{2}"' <<< "$body" |
    sed -E 's/.*"([a-zA-Z]{2})"/\1/' | tr '[:lower:]' '[:upper:]' | sort -u)
  if ((${#countries[@]} == 1)); then valid_country "${countries[0]}" || printf N/A; else printf N/A; fi
}

lookup_reddit() {
  local family="$1" response result=N/A browser_timeout="$CURL_TIMEOUT"
  local url="https://www.reddit.com/svc/shreddit/reddit-chat"
  ((10#$browser_timeout >= 15)) || browser_timeout=15
  local -a args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https'
    --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" "-$family" -A "$USER_AGENT"
    -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  local -a browser_args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https'
    --connect-timeout "$browser_timeout" --max-time "$browser_timeout" "-$family"
    -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  [[ -z "$PROXY_ADDR" ]] || browser_args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -z "$INTERFACE_NAME" ]] || browser_args+=(--interface "$INTERFACE_NAME")
  # Prefer the same browser profile and bound source used in the live test.
  if response=$(ai_browser_request "${browser_args[@]}" "$url" $SELECTED_DOH_URL); then
    result=$(reddit_country_classify "$response")
    if [[ "$result" =~ ^[A-Z]{2}$ || "$result" == No ]]; then
      printf '%s' "$result"; return
    fi
  fi
  if response=$(request_curl "${args[@]}" "$url" $SELECTED_DOH_URL); then
    result=$(reddit_country_classify "$response")
  fi
  if [[ "$result" == N/A && "$family" == 6 && -z "$PROXY_ADDR" ]] &&
     no_ipv6_dns www.reddit.com; then
    result=N/S
  fi
  printf '%s' "$result"
}

reddit_web_classify() {
  local response="$1" mitigated="" final status body lower
  if [[ ${response##*$'\n'} == CF-Mitigated:* ]]; then
    mitigated=${response##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
    response=${response%$'\n'*}
  fi
  final=${response##*$'\n'}; response=${response%$'\n'*}
  status=${response##*$'\n'}; body=${response%$'\n'*}
  lower=${body,,}
  if ai_cf_challenge "$status" "$body" "$mitigated"; then printf N/A; return; fi
  if [[ ! $final =~ ^https://(www\.|old\.|new\.)?reddit\.com([/?#]|$) ]]; then
    printf N/A; return
  fi
  if [[ "$status" == 451 ]]; then printf No; return; fi
  if [[ "$status" == 403 ]] &&
     [[ $lower == *'blocked by network security'* || $lower == *'request has been blocked'* ||
        $lower == *'you have been blocked'* ]]; then
    printf No; return
  fi
  # Reddit's JS interstitial can respond 200 with a normal Reddit title.
  # Detect it independently of Cloudflare and never treat it as a feed.
  if [[ $lower == *'requestsubmit('* &&
        ( $lower == *'nameditem("solution")'* || $lower == *"nameditem('solution')"* ||
          $lower == *'name="solution"'* || $lower == *"name='solution'"* ) ]]; then
    printf N/A; return
  fi
  # A forced login is evidence against guest access to this particular page.
  if [[ "$status" == 2?? ]] &&
     [[ $final =~ ^https://(www\.|old\.|new\.)?reddit\.com/(login|register|account/login|auth)([/?#]|$) ]]; then
    printf No; return
  fi
  # A bare title or app shell is insufficient. Require actual post/feed markup.
  # Consent redirects and challenge/error pages are inconclusive.
  if [[ "$status" == 2?? ]] &&
     [[ ! $final =~ ^https://(www\.|old\.|new\.)?reddit\.com/consent([/?#]|$) ]] &&
     [[ $lower != *'cf_chl_opt'* && $lower != *'just a moment'* ]] &&
     { [[ $lower =~ '<shreddit-post'([[:space:]]|'>') ]] ||
       [[ $lower == *'id="sitetable"'* && $lower == *'data-fullname="t3_'* ]]; }; then
    printf Yes
  else
    printf N/A
  fi
}

reddit_web_probe() {
  local family="$1" response result=N/A browser_result browser_timeout="$CURL_TIMEOUT"
  ((10#$browser_timeout >= 15)) || browser_timeout=15
  local -a args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https'
    --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" "-$family" -A "$USER_AGENT"
    -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  local -a browser_args=(--silent --compressed --location --max-redirs 10 --proto-redir '=https'
    --connect-timeout "$browser_timeout" --max-time "$browser_timeout" "-$family"
    -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  [[ -z "$PROXY_ADDR" ]] || browser_args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -z "$INTERFACE_NAME" ]] || browser_args+=(--interface "$INTERFACE_NAME")
  if response=$(request_curl "${args[@]}" https://www.reddit.com/r/linux/ $SELECTED_DOH_URL); then
    result=$(reddit_web_classify "$response")
  fi
  if [[ "$result" != Yes ]]; then
    if response=$(ai_browser_request "${browser_args[@]}" https://www.reddit.com/r/linux/ $SELECTED_DOH_URL); then
      browser_result=$(reddit_web_classify "$response")
      # A browser challenge is inconclusive, not proof of region blocking.
      result=$browser_result
    fi
  fi
  printf '%s' "$result"
}

lookup_reddit_guest_access() {
  local result
  result=$(reddit_web_probe "$1")
  case "$result" in
    Yes) print_value_or_colored "$result" SERVICE;;
    No) print_value_or_colored "$result" HEART;;
    *) printf '%s' "$result";;
  esac
}

lookup_youtube() {
  local family="$1" result fallback response
  local -a regions=()
  response=$(make_request GET https://www.youtube.com --ip-version "$family" --user-agent "$USER_AGENT")
  mapfile -t regions < <(grep -aoE '"countryCode"[[:space:]]*:[[:space:]]*"[A-Z]{2}"' <<<"$response" | grep -oE '[A-Z]{2}"$' | tr -d '"' | sort -u)
  if ((${#regions[@]}==1)) && result=$(valid_country "${regions[0]}"); then printf '%s' "$result"; return; fi
  # The GeoCheck fallback is useful, but not independent YouTube evidence.
  if [[ "$family" == 4 ]]; then fallback=${GOOGLE_FALLBACK_V4:-}; else fallback=${GOOGLE_FALLBACK_V6:-}; fi
  if result=$(valid_country "$fallback"); then printf '%s*' "$result"; else printf N/A; fi
}


# Preserve final URL, HTTP status and anti-bot signals. A 200 alone is insufficient.
site_classify() {
  local kind="$1" packet="$2" mitigated="" final status body lower
  [[ ${packet##*$'\n'} == CF-Mitigated:* ]] || { printf N/A; return; }
  mitigated=${packet##*$'\n'}; mitigated=${mitigated#CF-Mitigated:}
  packet=${packet%$'\n'*}; final=${packet##*$'\n'}; packet=${packet%$'\n'*}
  status=${packet##*$'\n'}; body=${packet%$'\n'*}; lower=${body,,}
  if ai_cf_challenge "$status" "$body" "$mitigated" ||
     [[ "$lower" == *'cf_chl_opt'* || "$lower" == *'<title>just a moment'* ]]; then printf N/A; return; fi
  case "$kind" in
    google_captcha)
      [[ "$final" =~ ^https://(www\.)?google\.[a-z.]+/ ]] || { printf N/A; return; }
      if [[ "$status" == 429 || "$final" == */sorry/* || "$lower" == *'unusual traffic from'* || "$lower" == *'unaddressed abuse'* || "$lower" == *'our systems have detected'* ]]; then printf Yes
      elif [[ "$status" == 2?? && "$final" == */search* && -n "$body" ]] && [[ "$lower" == *'id="search"'* || "$lower" == *'id="rso"'* || "$lower" == *'id="main"'* || "$lower" == *'google search'* ]]; then printf No
      else printf N/A; fi;;
    premium)
      [[ "$final" =~ ^https://(www\.)?youtube\.com/premium([/?#]|$) ]] || { printf N/A; return; }
      if [[ "$lower" == *'youtube premium is not available in your country'* ]]; then printf No
      elif [[ "$status" == 2?? && "$lower" == *'ad-free'* ]]; then printf Yes
      else printf N/A; fi;;
    music)
      [[ "$final" =~ ^https://music\.youtube\.com/ ]] || { printf N/A; return; }
      if [[ "$lower" == *'youtube music is not available in your area'* || "$lower" == *'youtube music is not available in your country'* ]]; then printf No
      elif [[ "$status" == 2?? ]] && [[ "$lower" == *'<ytmusic-app'* || "$lower" == *'ytmusic_app'* || "$lower" == *'musicbrowseresponse'* || "$lower" == *'musicimmersiveheaderrenderer'* || "$lower" == *'music.youtube.com/youtubei/'* ]]; then printf Yes
      else printf N/A; fi;;
    tiktok)
      [[ "$final" =~ ^https://(www\.)?tiktok\.com([/?#]|$) ]] || { printf N/A; return; }
      if [[ "$lower" == *'service is currently unavailable in your region'* || "$lower" == *'tiktok is not available in your country'* || "$lower" == *'tiktok is unavailable in your country'* || "$lower" == *'not available in your region'* ]]; then printf No
      elif [[ "$status" == 2?? && "$final" != */login* && "$final" != */captcha* && "$lower" != *'verify to continue'* && "$lower" != *'captcha-verify'* ]] &&
           [[ "$lower" == *'__universal_data_for_rehydration__'* || "$lower" == *'sigi_state'* || "$lower" == *'__next_data__'* ]]; then printf Yes
      else printf N/A; fi;;
    netflix:*) netflix_title_classify "${kind#netflix:}" "$status" "$final" "$body";;
    *) printf N/A;;
  esac
}
site_probe() {
  local family="$1" kind="$2" url="$3" packet result=N/A browser_timeout="$CURL_TIMEOUT"
  ((10#$browser_timeout >= 15)) || browser_timeout=15
  local -a args=(--silent --compressed --location --max-redirs 8 --proto-redir '=https'
    --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" "-$family" -A "$USER_AGENT"
    -H 'Accept-Language: en-US,en;q=0.9' -w '\n%{http_code}\n%{url_effective}\nCF-Mitigated:%header{cf-mitigated}')
  case "$kind" in
    premium|music) args+=(-H 'Cookie: SOCS=CAISNQgDEitib3FfaWRlbnRpdHlmcm9udGVuZHVpc2VydmVyXzIwMjUwNzMwLjA1X3AwGgJlbiACGgYIgPC_xAY');;
  esac
  if packet=$(request_curl "${args[@]}" "$url" $SELECTED_DOH_URL); then
    result=$(site_classify "$kind" "$packet")
  fi
  if [[ "$result" == N/A ]]; then
    [[ -z "$INTERFACE_NAME" ]] || args+=(--interface "$INTERFACE_NAME")
    [[ -z "$PROXY_ADDR" ]] || args+=(--proxy "socks5h://$PROXY_ADDR")
    if packet=$(ai_browser_request "${args[@]}" --connect-timeout "$browser_timeout" --max-time "$browser_timeout" "$url" $SELECTED_DOH_URL); then
      result=$(site_classify "$kind" "$packet")
    fi
  fi
  printf '%s' "$result"
}
lookup_youtube_premium() { site_probe "$1" premium https://www.youtube.com/premium; }

lookup_youtube_music() { site_probe "$1" music https://music.youtube.com/; }

lookup_google_search_captcha() { site_probe "$1" google_captcha "https://www.google.com/search?q=cats"; }

lookup_bing() {
  local family="$1" packet body status final region
  local -a args=(-s --compressed -L --max-redirs 8 --proto-redir '=https' "-$family" -A "$USER_AGENT"
    --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" -w '\n%{http_code}\n%{url_effective}')
  if packet=$(request_curl "${args[@]}" https://www.bing.com/search?q=cats $SELECTED_DOH_URL); then
    final=${packet##*$'\n'}; packet=${packet%$'\n'*}; status=${packet##*$'\n'}; body=${packet%$'\n'*}
    if [[ "$status" == 2?? && "$final" =~ ^https://cn\.bing\.com/ ]]; then printf CN; return; fi
    if [[ "$status" == 2?? && "$final" =~ ^https://(www\.)?bing\.com/ ]]; then
      region=$(grep -oP 'Region\s*:\s*"\K[A-Z]{2}(?=")' <<<"$body" | head -n1)
      if valid_country "$region"; then return; fi
    fi
  fi
  if packet=$(request_curl "${args[@]}" https://login.live.com/ $SELECTED_DOH_URL); then
    final=${packet##*$'\n'}; packet=${packet%$'\n'*}; status=${packet##*$'\n'}; body=${packet%$'\n'*}
    if [[ "$status" == 2?? && "$final" =~ ^https://login\.live\.com/ ]]; then
      region=$(grep -oP '"sRequestCountry"\s*:\s*"\K[A-Z]{2}(?=")' <<<"$body" | head -n1)
      if valid_country "$region"; then return; fi
    fi
  fi
  printf N/A
}

spotify_signup_classify() {
  local status launched
  status=$(jq -er 'if type=="object" then .status // empty | tostring else empty end' <<<"$1" 2>/dev/null) || status=""
  launched=$(jq -er 'if type=="object" then .is_country_launched | select(type=="boolean" or type=="string") | tostring else empty end' <<<"$1" 2>/dev/null) || launched=""
  if [[ "$status" == 120 || "$status" == 320 || "$launched" == false ]]; then printf No
  elif [[ "$launched" == true ]]; then printf Yes
  else printf N/A; fi
}
lookup_spotify_signup() {
  local response family="$1" status result
  response=$(request_curl -s --compressed "-$family" --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" -A "$USER_AGENT" -H "X-Client-Id: $SPOTIFY_CLIENT_ID" -w '\n%{http_code}' "https://spclient.wg.spotify.com/signup/public/v1/account/?validate=1&key=$SPOTIFY_API_KEY" $SELECTED_DOH_URL) || { printf N/A; return; }
  status=${response##*$'\n'}; response=${response%$'\n'*}
  result=$(spotify_signup_classify "$response")
  if [[ "$status" == 2?? || ( "$result" == No && ( "$status" == 400 || "$status" == 403 ) ) ]]; then printf '%s' "$result"; else printf N/A; fi
}

lookup_amazon_prime() {
  local response family="$1" region
  response=$(request_curl -sL --compressed --max-redirs 8 --proto-redir '=https' "-$family" --max-time "$CURL_TIMEOUT" -A "$USER_AGENT" https://www.primevideo.com/ $SELECTED_DOH_URL) || response=""
  region=$(grep -oP '"currentTerritory"\s*:\s*"\K[A-Z]{2}(?=")' <<<"$response" | head -n1)
  valid_country "$region" || printf N/A
}

lookup_apple() {
  local ip_version="$1"
  make_request GET "https://gspe1-ssl.ls.apple.com/pep/gcc" --ip-version "$ip_version"
}

# Reachability is not geolocation. Never infer a country from a locale URL.
service_reachability() {
  local version="$1" url="$2" code
  local -a args=(-s -L --max-redirs 8 --proto-redir '=https' -o /dev/null -w '%{http_code}' --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" -"$version" -A "$USER_AGENT")
  [[ -n "$INTERFACE_NAME" ]] && args+=(--interface "$INTERFACE_NAME")
  [[ -n "$PROXY_ADDR" ]] && args+=(--proxy "socks5h://$PROXY_ADDR")
  if ! code=$(request_curl "${args[@]}" $SELECTED_DOH_URL "$url"); then
    log "$LOG_INFO" "$url: request failed (HTTP ${code:-000})"
    echo 'N/A'
    return
  fi
  log "$LOG_INFO" "$url: HTTP $code (IPv$version)"
  case "$code" in
    2??) echo 'Yes';;
    401|403|451) echo 'No';;
    *) echo 'N/A';;
  esac
}
lookup_epic() {
  local version="$1" response country
  response=$(make_request GET 'https://www.epicgames.com/id/api/location' --ip-version "$version" --user-agent "$USER_AGENT")
  country=$(jq -er '.country | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' <<<"$response" 2>/dev/null) || country=""
  if [[ -n "$country" ]]; then printf '%s\n' "$country"; else service_reachability "$version" https://store.epicgames.com/; fi
}
lookup_riot() {
  local headers locale
  headers=$(service_geo_headers "$1" https://playvalorant.com/) || headers=""
  locale=$(printf '%s\n' "$headers" | tr -d '\r' | sed -nE 's@^location:[[:space:]]*(https://playvalorant\.com)?/([a-z]{2}-[a-z]{2})(/.*)?$@\2@Ip' | head -n1)
  if [[ -n "$locale" ]]; then
    printf '%s\n' "${locale^^}"
  else
    service_reachability "$1" https://www.riotgames.com/
  fi
}
# Inspect the initial response, without following locale redirects.
service_geo_headers() {
  local version="$1" url="$2"
  local -a args=(-sS -D - -o /dev/null --connect-timeout "$CURL_TIMEOUT" --max-time "$CURL_TIMEOUT" -"$version" -A "$USER_AGENT")
  [[ -n "$INTERFACE_NAME" ]] && args+=(--interface "$INTERFACE_NAME")
  [[ -n "$PROXY_ADDR" ]] && args+=(--proxy "socks5h://$PROXY_ADDR")
  if [[ "$VERBOSE" == true ]]; then
    request_curl "${args[@]}" $SELECTED_DOH_URL "$url"
  else
    request_curl "${args[@]}" $SELECTED_DOH_URL "$url" 2>/dev/null
  fi
}
lookup_ea() {
  local headers country
  headers=$(service_geo_headers "$1" https://www.ea.com/) || headers=""
  country=$(printf '%s\n' "$headers" | sed -nE 's/^set-cookie:[[:space:]]*EDGESCAPE_COUNTRY=([a-z]{2});.*/\1/Ip' | head -n1)
  country=${country^^}
  if [[ -n "$country" && -n ${COUNTRY_NAMES[$country]:-} ]]; then echo "$country"; else service_reachability "$1" https://www.ea.com/; fi
}
lookup_ubisoft() {
  local headers region response country
  response=$(make_request GET 'https://store.ubisoft.com/cdn-cgi/trace' --ip-version "$1" --user-agent "$USER_AGENT") || response=""
  country=$(printf '%s\n' "$response" | tr -d '\r' | sed -nE 's/^loc=([A-Z]{2})$/\1/p' | head -n1)
  if [[ -n "$country" && "$country" != EU && -n ${COUNTRY_NAMES[$country]:-} ]]; then
    printf '%s\n' "$country"
    return
  fi
  headers=$(service_geo_headers "$1" https://store.ubisoft.com/) || headers=""
  region=$(printf '%s\n' "$headers" | tr -d '\r' | sed -nE 's@^location:[[:space:]]*(https://store\.ubisoft\.com)?/([a-z]{2}(-[a-z]{2})?)(/.*)?$@\2@Ip' | head -n1)
  if [[ -n "$region" ]]; then
    printf '%s\n' "${region^^}"
  else
    service_reachability "$1" https://store.ubisoft.com/
  fi
}
lookup_xbox() {
  local headers country
  headers=$(service_geo_headers "$1" https://www.xbox.com/) || headers=""
  country=$(printf '%s\n' "$headers" | tr -d '\r' | sed -nE 's@^location:[[:space:]]*(https://www\.xbox\.com)?/[a-z]{2}-([a-z]{2})/.*@\2@Ip' | head -n1)
  country=${country^^}
  if [[ -n "$country" && -n ${COUNTRY_NAMES[$country]:-} ]]; then echo "$country"; else service_reachability "$1" https://www.xbox.com/; fi
}
lookup_discord() {
  local version="$1" response country
  response=$(make_request GET 'https://discord.com/api/v9/auth/location-metadata' --ip-version "$version" --user-agent "$USER_AGENT")
  country=$(jq -er '.country_code | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' <<<"$response" 2>/dev/null) || country=""
  if [[ -n "$country" ]]; then printf '%s\n' "$country"; else service_reachability "$version" https://discord.com/api/v10/gateway; fi
}

lookup_blizzard() {
  local ip_version="$1"
  local response country

  response=$(make_request GET "https://geo.battle.net/" --ip-version "$ip_version")
  country=$(jq -er '.country | strings | select(test("^[A-Z]{2}$"))' <<<"$response" 2>/dev/null) || country=""

  printf '%s\n' "${country:-N/A}"
}

lookup_steam() {
  local ip_version="$1"
  local curl_ip_flag
  if [[ "$ip_version" == "6" ]]; then
    curl_ip_flag="-6"
  else
    curl_ip_flag="-4"
  fi

  local curl_args=()
  [[ -n "$PROXY_ADDR" ]] && curl_args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -n "$INTERFACE_NAME" ]] && curl_args+=(--interface "$INTERFACE_NAME")

  local tmpresult
  tmpresult=$(timed_curl "$CURL_TIMEOUT" $SELECTED_DOH_URL -sI "https://store.steampowered.com" $curl_ip_flag "${curl_args[@]}" \
    --user-agent "$USER_AGENT")

  echo "$tmpresult" | grep -oP 'steamCountry=\K[^%;]*'
}


lookup_tiktok() {
  local ip_version="$1"
  local response

  response=$(make_request GET "https://www.tiktok.com/api/v1/web-cookie-privacy/config?appId=1988" --ip-version "$ip_version")
  process_json "$response" ".body.appProps.region"
}

lookup_tiktok_web() { site_probe "$1" tiktok https://www.tiktok.com/; }
lookup_cloudflare_cdn() {
  local data iata
  data=$(cached_probe_get cloudflare "$1" https://www.cloudflare.com/cdn-cgi/trace)
  iata=$(sed -nE 's/^colo=([A-Z]{3})\r?$/\1/p' <<<"$data" | head -n1)
  get_iata_location "$iata" "$1" || printf N/A
}
lookup_youtube_cdn() {
  local family="$1" response iata
  response=$(make_request GET https://redirector.googlevideo.com/report_mapping?di=no --ip-version "$family")
  # e.g. client-address => fra... / prefix-fra...
  iata=$(awk '$2=="=>" {print $3}' <<<"$response" | tr '[:lower:]' '[:upper:]' | sed -nE 's/^[^-]*-//; s/^([A-Z]{3}).*/\1/p' | head -n1)
  get_iata_location "$iata" "$family" || printf N/A
}

lookup_netflix_cdn() {
  local data
  data=$(fast_response "$1")
  valid_country "$(jq -r '.targets[0].location.country // empty' <<<"$data" 2>/dev/null)" || printf N/A
}

lookup_ookla_speedtest() {
  local ip_version="$1"
  local response

  response=$(make_request GET "https://www.speedtest.net/api/js/config-sdk" --ip-version "$ip_version")
  process_json "$response" ".location.countryCode"
}

lookup_jetbrains() {
  local ip_version="$1"
  local response

  response=$(make_request GET "https://data.services.jetbrains.com/geo" --ip-version "$ip_version")
  process_json "$response" ".code"
}

lookup_playstation() {
  local ip_version="$1"
  local curl_ip_flag
  if [[ "$ip_version" == "6" ]]; then
    curl_ip_flag="-6"
  else
    curl_ip_flag="-4"
  fi

  local curl_args=()
  [[ -n "$PROXY_ADDR" ]] && curl_args+=(--proxy "socks5h://$PROXY_ADDR")
  [[ -n "$INTERFACE_NAME" ]] && curl_args+=(--interface "$INTERFACE_NAME")

  local tmpresult
  tmpresult=$(timed_curl "$CURL_TIMEOUT" $SELECTED_DOH_URL -sI "https://www.playstation.com" $curl_ip_flag "${curl_args[@]}" \
    --user-agent "$USER_AGENT")

  echo "$tmpresult" | grep -i 'Set-Cookie: country=' | head -n1 | sed 's/.*country=\([A-Z]*\).*/\1/'
}

check_doh() {
    local test_domain="${1:-www.google.com}"

    local resolvers=(
        "Cloudflare|https://1.1.1.1/dns-query|https://1.1.1.1/dns-query"
        "Quad9|https://9.9.9.9/dns-query|https://9.9.9.9/dns-query"
        "OpenDNS|https://208.67.222.222/dns-query|https://208.67.222.222/dns-query"
        "AdGuard|https://94.140.14.140/dns-query|https://94.140.14.140/dns-query"
    )

    local curl_opts=(-s --max-time 5 --connect-timeout 2 -o /dev/null)

    local entry name doh_url test_url

    for entry in "${resolvers[@]}"; do
        IFS="|" read -r name doh_url test_url <<<"$entry"

        if request_curl "${curl_opts[@]}" --doh-url "$doh_url" "https://$test_domain/" 2>/dev/null; then
            SELECTED_DOH_URL="--doh-url ${doh_url}"
            return 0
        fi
    done

    SELECTED_DOH_URL=""
    return 1
}

clear_interactive_screen() {
  if [[ $JSON_OUTPUT != true && $VERBOSE != true && -t 1 && -t 2 && -n ${TERM:-} && ${TERM:-} != dumb ]]; then
    printf '\033[2J\033[H'
  fi
}

main() {
  parse_arguments "$@"
  clear_interactive_screen

  if [[ -n "$SOURCE_IP" ]]; then
    [[ "$IPV6_ONLY" != true && -z "$PROXY_ADDR" && -z "$INTERFACE_NAME" ]] || error_exit "--source conflicts with IPv6, proxy or interface"
    INTERFACE_NAME="$SOURCE_IP"
    IPV4_ONLY=true
  fi
  install_dependencies
  PROBE_CACHE_DIR=$(mktemp -d) || PROBE_CACHE_DIR=""
  check_doh
  
  check_ip_support 4
  IPV4_SUPPORTED=$?

  check_ip_support 6
  IPV6_SUPPORTED=$?

  get_external_ip
  if [[ -n "$SOURCE_IP" && -z "$EXTERNAL_IPV4" ]]; then
    printf "No external IPv4 for source %s\n" "$(mask_text "$SOURCE_IP")" >&2
    return 1
  fi
  get_asn


  if [[ "$JSON_OUTPUT" != true && "$VERBOSE" != true ]]; then
    trap 'spinner_stop; exit' INT TERM
    spinner_start
  fi

  case "$GROUPS_TO_SHOW" in
    custom|gaming)
      run_service_group "$GROUPS_TO_SHOW"
      ;;
    primary)
      run_service_group "primary"
      ;;
    cdn)
      run_service_group "cdn"
      ;;
    *)
	  run_service_group "custom"
      run_service_group "gaming"
      run_service_group "primary"
      run_service_group "cdn"
      ;;
  esac

  if [[ "$JSON_OUTPUT" != true && "$VERBOSE" != true ]]; then
    spinner_stop
    trap - INT TERM
  fi

  clear_interactive_screen
  print_results

}

# Exclude private and special-use IPv4 ranges from automatic discovery.
public_ipv4() {
  local a b c d
  IFS=. read -r a b c d <<< "$1"
  [[ $a =~ ^[0-9]+$ && $b =~ ^[0-9]+$ && $c =~ ^[0-9]+$ && $d =~ ^[0-9]+$ ]] || return 1
  (( 10#$a <= 255 && 10#$b <= 255 && 10#$c <= 255 && 10#$d <= 255 )) || return 1
  a=$((10#$a)); b=$((10#$b)); c=$((10#$c)); d=$((10#$d))
  (( a > 0 && a < 224 && a != 10 && a != 127 &&
     !(a == 100 && b >= 64 && b <= 127) &&
     !(a == 169 && b == 254) && !(a == 172 && b >= 16 && b <= 31) &&
     !(a == 192 && (b == 168 || (b == 0 && (c == 0 || c == 2)) || (b == 88 && c == 99))) &&
     !(a == 198 && (b == 18 || b == 19 || (b == 51 && c == 100))) &&
     !(a == 203 && b == 0 && c == 113) ))
}

is_tunnel_iface() {
    case "${1,,}" in
        warp|warp-*|cloudflarewarp|wgcf|vps-psiphon|psiphon*|wg[0-9]*|tun[0-9]*|tap[0-9]*|tailscale*|docker*|br-*|veth*|lo) return 0 ;;
        *) return 1 ;;
    esac
}
native_interfaces() {
    local family="$1" iface
    while IFS= read -r iface; do
        [[ -n "$iface" ]] && ! is_tunnel_iface "$iface" && printf '%s\n' "$iface"
    done < <(ip -o "-$family" route show table main default 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="dev" && !seen[$(i+1)]++) print $(i+1)}')
    return 0
}
iface_addresses() {
    ip -o "-$1" addr show dev "$2" scope global 2>/dev/null |
        awk '$0 !~ / tentative | dadfailed | deprecated / {split($4,a,"/"); if(!seen[a[1]]++) print a[1]}'
}
find_tunnel_iface() {
    local kind="$1" iface
    while IFS= read -r iface; do
        case "$kind:${iface,,}" in
            psiphon:vps-psiphon|psiphon:psiphon*|warp:warp|warp:warp-*|warp:cloudflarewarp|warp:wgcf)
                printf '%s\n' "$iface"; return 0 ;;
        esac
    done < <(ip -o link show 2>/dev/null | awk -F ': ' '{print $2}' | cut -d@ -f1)
    return 1
}

# Read-only local discovery, shared by the dashboard preview and actual checks.
find_native_ipv6() {
  local iface native6
  while IFS= read -r iface; do
    native6=$(iface_addresses 6 "$iface" | awk 'tolower($0) ~ /^[23][0-9a-f]*:/ {print; exit}')
    if [[ -n "$native6" ]]; then printf '%s\n' "$native6"; return 0; fi
  done < <({ native_interfaces 6; native_interfaces 4; } | awk '!seen[$0]++')
  return 0
}

find_psiphon_proxy_addr() {
  local proxy_addr
  proxy_addr=$(ss -H -lntp 2>/dev/null | awk '/"psiphon"/ && $4 ~ /:1080$/ {print $4; exit}')
  [[ "$proxy_addr" != 0.0.0.0:1080 ]] || proxy_addr=127.0.0.1:1080
  if [[ -z "$proxy_addr" ]] && command -v docker >/dev/null 2>&1 &&
     [[ $(timeout 2s docker inspect -f '{{.State.Running}}' vps-psiphon 2>/dev/null) == true ]]; then
    proxy_addr=172.17.0.1:1080
  fi
  printf '%s' "$proxy_addr"
}

collect_column() (
  local label="$1" addr="$2" family="$3" mode="${4:-bind}"
  local PROBE_CACHE_DIR
  PROBE_CACHE_DIR=$(mktemp -d) || PROBE_CACHE_DIR=""
  trap '[[ -z "${PROBE_CACHE_DIR:-}" ]] || rm -rf -- "$PROBE_CACHE_DIR"' EXIT
  JSON_OUTPUT=true
  unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
  ARR_PRIMARY=(); ARR_CUSTOM=(); ARR_CDN=()
  EXTERNAL_IPV4=""; EXTERNAL_IPV6=""; PROXY_ADDR=""
  INTERFACE_NAME="$addr"
  # System DNS is used for bound columns; no IPv4 DoH hop on an IPv6-only path.
  SELECTED_DOH_URL=""
  if [[ "$mode" == proxy ]]; then INTERFACE_NAME=""; PROXY_ADDR="$addr"; fi
  IPV4_ONLY=false; IPV6_ONLY=false
  IPV4_SUPPORTED=1; IPV6_SUPPORTED=1
  if [[ $family == 4 ]]; then IPV4_ONLY=true; IPV4_SUPPORTED=0; else IPV6_ONLY=true; IPV6_SUPPORTED=0; fi
  # Empty binding means the native family is unavailable. Do not query via default route.
  if [[ -n "$addr" ]]; then get_external_ip; fi
  if [[ -n ${SPINNER_IP_FILE:-} ]]; then
    printf "%s" "${EXTERNAL_IPV4:-$EXTERNAL_IPV6}" > "$SPINNER_IP_FILE"
  fi
  if [[ -n "$EXTERNAL_IPV4$EXTERNAL_IPV6" ]]; then
    get_asn
    case "$GROUPS_TO_SHOW" in
      custom|gaming|primary|cdn) run_service_group "$GROUPS_TO_SHOW" ;;
      *) run_service_group custom; run_service_group gaming; run_service_group primary; run_service_group cdn ;;
    esac
  fi
  finalize_json
  jq -c --arg label "$label" --arg source "$addr" --arg asn "${asn:-}" --arg org "${asn_name:-}" '. + {label:$label,source:$source,asn:$asn,organization:$org}' <<< "$RESULT_JSON"
)

# Dashboard rendering: no network requests or additional dependencies.
dashboard_repeat() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }
dashboard_header() {
  local cols="$1" width brand=" MIDAS IPRegion" version="v$SCRIPT_VERSION" rule_width
  width=$(dashboard_header_width "$cols")
  rule_width=$((width-${#brand}-${#version}-2))
  if ((rule_width<1)); then
    printf '%s %s\n' "$(color '1;38;5;80' "$brand")" "$(color NULL "$version")"
  else
    printf '%s %s %s\n' "$(color '1;38;5;80' "$brand")" "$(color '38;5;103' "$(dashboard_repeat '─' "$rule_width")")" "$(color NULL "$version")"
  fi
}
# Fixed header width independent of connection count and provider names.
dashboard_header_width() {
  local cols="$1" width="$HEADER_WIDTH"
  [[ "$cols" =~ ^[0-9]+$ ]] && ((cols>2)) || cols=80
  ((width<cols)) || width=$((cols-1))
  printf '%s\n' "$width"
}

dashboard_cell() {
  local v="$1" w="$2" c="$3" pad
  # All data cells use ASCII except the explicitly one-cell status glyphs.
  case "$v" in '—'|'✓'|'×') pad=$((w-1));; *) pad=$((w-${#v}));; esac
  ((pad<0)) && pad=0
  color "$c" "$v"; printf '%*s' "$pad" ''
}
dashboard_panel() {
  local title="$1" width="$2"; shift 2
  local line plain pad
  printf '%s%s%s%s\n' "$(color '38;5;103' '╭─ ')" "$(color '1;38;5;80' "$title")" "$(color '38;5;103' " $(dashboard_repeat '─' "$((width-${#title}-5))")")" "$(color '38;5;103' '╮')"
  for line in "$@"; do
    plain=$(sed -E $'s/\033\\[[0-9;]*m//g' <<< "$line")
    pad=$((width-4-${#plain})); ((pad<0)) && pad=0
    printf '%s %s%*s %s\n' "$(color '38;5;103' '│')" "$line" "$pad" '' "$(color '38;5;103' '│')"
  done
  color '38;5;103' "╰$(dashboard_repeat '─' "$((width-2))")╯"; printf '\n'
}
# Join only real panels. Each column keeps its own natural height.
dashboard_stack() {
  local panel first=true
  for panel in "$@"; do
    [[ -n "$panel" ]] || continue
    if [[ "$first" == true ]]; then first=false; else printf '\n'; fi
    printf '%s' "$panel"
  done
}
dashboard_columns() {
  local -a left right
  local i n x y blank border_blank
  local align_bottom="${3:-false}"
  if [[ -z "$1" || -z "$2" ]]; then printf '%s\n' "${1:-$2}"; return; fi
  mapfile -t left <<< "$1"
  mapfile -t right <<< "$2"
  printf -v blank '%*s' "$dash_width" ''
  border_blank="$(color '38;5;103' '│')$(printf '%*s' "$((dash_width-2))" '')$(color '38;5;103' '│')"
  n=${#left[@]}; ((${#right[@]}>n)) && n=${#right[@]}
  for ((i=0;i<n;i++)); do
    if [[ "$align_bottom" == true ]]; then
      # Keep every earlier panel at its natural height. Add only the minimum
      # required padding inside the shorter final Status Codes / Legend panel.
      if ((i==n-1)); then x=${left[${#left[@]}-1]}; y=${right[${#right[@]}-1]}
      else
        if ((i<${#left[@]}-1)); then x=${left[i]}; else x=$border_blank; fi
        if ((i<${#right[@]}-1)); then y=${right[i]}; else y=$border_blank; fi
      fi
      printf '%s  %s\n' "$x" "$y"
    else
      if ((i<${#left[@]})); then x=${left[i]}; else x=$blank; fi
      if ((i<${#right[@]})); then
        y=${right[i]}
        printf '%s  %s\n' "$x" "$y"
      else
        printf '%s\n' "$x"
      fi
    fi
  done
}

dashboard_center() {
  local v="$1" w="$2" c="$3" l r
  l=$(((w-${#v})/2)); r=$((w-${#v}-l))
  ((l<0)) && l=0; ((r<0)) && r=0
  printf '%*s' "$l" ''; color "$c" "$v"; printf '%*s' "$r" ''
}
print_combined() {
  local data="$1" dash_cols dash_width name_width=24 cell_width=7 i j v c s group title row line label ip org asn
  local -A panels=() seen_status=()
  local -a labels rows titles=("Popular Services" "AI Services" "Availability" "Game Services" "GeoIP Services" "CDN / Nodes" "Legend")
  local -a keys=(popular ai availability gaming primary cdn legend)
  local summary model header='' start=${DASH_START:-0}
  # Use a UTF-8 locale for character-width calculations even under LC_ALL=C.
  local LC_ALL=C.UTF-8
  dash_cols=$(tput cols 2>/dev/null) || dash_cols=${COLUMNS:-80}
  [[ $dash_cols =~ ^[0-9]+$ ]] || dash_cols=80
  mapfile -t labels < <(jq -r '.[].label' <<< "$data")
  summary=$(jq -c '[.[] | [.results | (.primary[]?, .custom[]?, .gaming[]?) | select(.service != "Ubisoft") | (.ipv4 // .ipv6 // "") | select(test("^[A-Z]{2}$") and . != "EU")] | group_by(.) | map({code:.[0],n:length}) | sort_by(-.n,.code)]' <<< "$data")
  model=$(jq -c --argjson summary "$summary" '
    def ai: . as $s | (["ChatGPT (Web)", "ChatGPT (App)", "OpenAI API", "Gemini (Web)", "Gemini API", "NotebookLM", "Claude (Web)", "Claude API", "Grok (Web)", "Grok API", "DeepSeek (Web)", "DeepSeek API", "Qwen API", "Kimi API", "GLM API", "MiniMax API", "Mistral API", "Perplexity (Web)"] | index($s)) != null;
    def avail: . == "Google Search Captcha" or . == "YouTube Premium" or . == "YouTube Music" or . == "Spotify Signup" or . == "Reddit (Guest Access)" or . == "Netflix (Licensed)" or . == "Netflix (Originals)" or . == "TikTok (Web)";
    . as $cols | def rows($g): ([.[] | .results[$g][]?.service] | reduce .[] as $x ([]; if index($x) == null then .+[$x] else . end)) | map(. as $s | [$s, ($cols[] | ([.results[$g][]? | select(.service==$s) | (.ipv4 // .ipv6 // "N/A")][0] // "N/A") | if .=="" or .=="null" then "N/A" else . end)]);
    {popular:(rows("custom")|map(select(.[0]|(avail or ai)|not))),ai:(rows("custom")|map(select(.[0]|ai))),availability:(rows("custom")|map(select(.[0]|avail))),gaming:rows("gaming"),primary:rows("primary"),cdn:rows("cdn"),legend:([$summary[][] | .code]|unique|map(. as $cc | [$cc, ($summary[] | (map(.n)|add // 0) as $total | (map(select(.code==$cc).n)|add // 0) as $n | if $total==0 then "N/A" elif $n==0 then "—" else ((100*$n/$total|round|tostring)+"%") end)]))}' <<< "$data") || return 1
  # Preserve full service names and all returned values, expanding cells when needed.
  while IFS= read -r v; do ((${#v}>name_width)) && name_width=${#v}; done < <(jq -r '.[][] | .[0]' <<< "$model")
  while IFS= read -r v; do ((${#v}+1>cell_width)) && cell_width=$((${#v}+1)); done < <(jq -r '.[][] | .[1:][] | select(. != "Challenge" and . != "HTTP OK" and . != "Redirect" and . != "Limited" and . != "Denied" and . != "Region")' <<< "$model")
  dash_width=$((4+name_width+2+cell_width*${#labels[@]}))
  if ((dash_width<42)); then name_width=$((name_width+42-dash_width)); dash_width=42; fi
  local -a identity=()
  local location provider_width=24 ip_width=25
  [[ $SHOW_IP == true ]] && ip_width=39
  while IFS= read -r org; do ((${#org}>provider_width)) && provider_width=${#org}; done < <(jq -r '.[].organization // ""' <<< "$data")
  identity+=("$(dashboard_cell Conn 12 NULL)$(dashboard_cell IP "$ip_width" NULL)$(dashboard_cell ASN 12 NULL)$(dashboard_cell Provider "$((provider_width+2))" NULL)$(color NULL Location)")
  while IFS= read -r row; do
    label=$(jq -r '.label' <<< "$row"); ip=$(jq -r '.ipv4 // .ipv6 // "N/A"' <<< "$row"); org=$(jq -r '.organization // ""' <<< "$row"); asn=$(jq -r '.asn // ""' <<< "$row")
    [[ $asn == null ]] && asn=''; [[ $org == null ]] && org=''
    location=$(jq -r '.results.primary[]? | select(.service=="cloudflare.com") | (.ipv4 // .ipv6 // empty)' <<< "$row")
    [[ $location =~ ^[A-Z]{2}$ ]] || location=N/A
    identity+=("$(dashboard_cell "$label" 12 97)$(dashboard_cell "$(mask_text "$ip")" "$ip_width" 97)$(dashboard_cell "${asn:+AS${asn#AS}}" 12 97)$(dashboard_cell "${org:-N/A}" "$((provider_width+2))" 97)$(color 97 "$location")")
  done < <(jq -c '.[]' <<< "$data")
  local top_width=$dash_width plain
  ((dash_cols>=dash_width*2+2)) && top_width=$((dash_width*2+2))
  for line in "${identity[@]}"; do plain=$(sed -E $'s/\033\\[[0-9;]*m//g' <<< "$line"); ((${#plain}+4>top_width)) && top_width=$((${#plain}+4)); done
  # The top panels must not be narrower than the fixed header when space permits.
  local header_width
  header_width=$(dashboard_header_width "$dash_cols")
  ((top_width>header_width)) || top_width=$((header_width+1))
  dashboard_header "$dash_cols"
  dashboard_panel Connections "$top_width" "${identity[@]}"; printf '\n'
  for ((j=0;j<${#keys[@]};j++)); do
    group=${keys[j]}; title=${titles[j]}
    [[ $group == legend && $GROUPS_TO_SHOW != all ]] && continue
    [[ $(jq -r --arg g "$group" '.[$g]|length' <<< "$model") == 0 ]] && continue
    rows=(); header=$(dashboard_cell "$([[ $group == legend ]] && echo CC || echo Service)" "$((name_width+2))" NULL)
    for label in "${labels[@]}"; do
      case "$label" in "Psiphon v4") label=PSI4;; "Psiphon v6") label=PSI6;; "WARP v4") label=WARP4;; "WARP v6") label=WARP6;; IPv4) label=v4;; 'IPv4 #'*) label="v4#${label##*#}";; IPv6) label=v6;; Psiphon) label=PSI;; esac
      header+=$(dashboard_center "$label" "$cell_width" NULL)
    done
    rows+=("$header")
    while IFS= read -r row; do
      s=$(jq -r '.[0]' <<< "$row"); line=$(dashboard_cell "$s" "$((name_width+2))" 97)
      for i in "${!labels[@]}"; do
        v=$(jq -r --argjson i "$((i+1))" '.[$i]' <<< "$row"); c=TABLE_VALUE
        case "$v" in Auth|"HTTP OK") c='38;5;114';; Region|Denied|ISP) c='38;5;204';; Redirect|Limited|Challenge) c='38;5;221';; N/A|N/S|—) c=NULL;; [A-Z][A-Z]\*) c='38;5;221';; Yes) v=✓; c='38;5;114'; [[ $s == 'Google Search Captcha' ]] && c=ERROR;; No) v=×; c='38;5;204'; [[ $s == 'Google Search Captcha' ]] && { v=✓; c='38;5;114'; };; *%) c='38;5;221'; [[ ${v%\%} -ge 50 ]] && c='38;5;114';; [A-Z][A-Z]) c='38;5;221'; [[ $v == "$(jq -r --argjson i "$i" '.[$i][0].code // ""' <<< "$summary")" ]] && c='38;5;114';; esac
        # Captcha Yes means a captcha was detected, not availability.
        [[ $s == 'Google Search Captcha' && $v == ✓ && $c == ERROR ]] && v=×
        case "$v" in "HTTP OK") v=HTTP;; Challenge) v=CF;; Redirect) v=Redir;; Limited) v=Limit;; Denied) v=Block;; Region) v=Geo;; esac
        # Record only final, visibly rendered service status tokens.
        # This also handles the reversed Google Captcha Yes/No semantics.
        if [[ "$group" != legend ]]; then
          case "$v" in [A-Z][A-Z]\*) seen_status["*"]=1;; ✓|×|N/S|N/A)
            seen_status["$v"]=1 ;;
          esac
        fi
        line+=$(dashboard_center "$v" "$cell_width" "$c")
      done
      rows+=("$line")
    done < <(jq -c --arg g "$group" '.[$g][]' <<< "$model")
    panels[$group]=$(dashboard_panel "$title" "$dash_width" "${rows[@]}")
  done
  # Compact, two-column status legend containing only displayed statuses.
  # Use shorter descriptions only when the dashboard width requires it.
  local statuses status_col status_desc_width status_code status_desc
  local -a status_codes=('✓' '×' N/S N/A '*')
  local -a status_colors=('38;5;114' '38;5;204' NULL NULL '38;5;221')
  local -a status_full=('Reachable / clear' 'Unavailable / captcha' 'No IPv6 DNS' 'Unknown' 'Google fallback')
  local -a status_short=('Reachable' 'Unavailable' 'No IPv6 DNS' 'Unknown' 'Google geo')
  local -a status_rows=() status_indices=()
  local status_index status_side status_pos status_half
  for status_index in "${!status_codes[@]}"; do
    [[ -z ${seen_status[${status_codes[status_index]}]:-} ]] || status_indices+=("$status_index")
  done
  status_half=$(( (${#status_indices[@]} + 1) / 2 ))
  status_col=$(( (dash_width-6)/2 ))
  status_desc_width=$((status_col-6))
  for ((i=0;i<status_half;i++)); do
    line=''
    for status_side in 0 1; do
      status_pos=$((i+status_side*status_half))
      ((status_pos<${#status_indices[@]})) || continue
      status_index=${status_indices[status_pos]}
      status_code="${status_codes[status_index]}"
      status_desc="${status_full[status_index]}"
      ((${#status_desc}<=status_desc_width)) || status_desc="${status_short[status_index]}"
      ((status_side==0)) || line+='  '
      line+="$(dashboard_cell "$status_code" 6 "${status_colors[status_index]}")"
      line+="$(dashboard_cell "$status_desc" "$status_desc_width" TABLE_VALUE)"
    done
    status_rows+=("$line")
  done
  statuses=""
  (( ${#status_rows[@]} == 0 )) || statuses=$(dashboard_panel 'Status Codes' "$dash_width" "${status_rows[@]}")
  if [[ $GROUPS_TO_SHOW == all ]]; then
    if ((dash_cols >= dash_width*2+2)); then
      local left_column right_column
      left_column=$(dashboard_stack "${panels[popular]:-}" "${panels[availability]:-}" "${panels[gaming]:-}" "${panels[cdn]:-}" "$statuses")
      right_column=$(dashboard_stack "${panels[ai]:-}" "${panels[primary]:-}" "${panels[legend]:-}")
      local align_bottom=false
      [[ -z "$statuses" || -z ${panels[legend]:-} ]] || align_bottom=true
      dashboard_columns "$left_column" "$right_column" "$align_bottom"
    else
      # Preserve the previous reading order in a one-column terminal.
      for group in popular availability ai gaming cdn primary; do
        [[ -z ${panels[$group]:-} ]] || printf '%s\n' "${panels[$group]}"
      done
      [[ -z "$statuses" ]] || printf '%s\n' "$statuses"
      [[ -z ${panels[legend]:-} ]] || printf '%s\n' "${panels[legend]}"
    fi
  else
    for group in "${keys[@]}"; do [[ -z ${panels[$group]:-} ]] || printf '%s\n' "${panels[$group]}"; done
    [[ -z "$statuses" ]] || printf '%s\n' "$statuses"
  fi
  dashboard_panel Summary "$top_width" "$(color NULL "Duration: $((SECONDS-start))s  |  Checked: $(date '+%d.%m.%Y %H:%M:%S')")"
}

collect_with_progress() (
  local label="$1" addr="$2" family="$3" mode="${4:-bind}"
  if [[ -n ${SPINNER_LABEL_FILE:-} ]]; then
    printf '%s' 'Detecting external IP' > "$SPINNER_SERVICE_FILE"
    : > "$SPINNER_IP_FILE"
    printf '%s' "$label" > "$SPINNER_LABEL_FILE"
    if [[ $label == IPv4* ]]; then
      printf '%s' "$addr" > "$SPINNER_IP_FILE"
    fi
  fi
  collect_column "$label" "$addr" "$family" "$mode"
)

entrypoint() {
  DASH_START=$SECONDS
  local arg addr label result data n=0
  local -a addresses=() outputs=()
  local -A seen_addresses=()
  for arg in "$@"; do
    case "$arg" in --source|--single|-i|--interface|-p|--proxy|-h|--help) main "$@"; return $?;; esac
  done
  parse_arguments "$@"
  clear_interactive_screen
  install_dependencies
  local iface family name proxy_addr native6
  # Public secondary IPv4s from the actual native uplink(s), never a tunnel.
  if [[ "$IPV6_ONLY" != true ]]; then
    while IFS= read -r iface; do
      while IFS= read -r addr; do
        if public_ipv4 "$addr" && [[ -z ${seen_addresses[$addr]:-} ]]; then
          addresses+=("$addr"); seen_addresses[$addr]=1
        fi
      done < <(iface_addresses 4 "$iface")
    done < <(native_interfaces 4)
    if (( ${#addresses[@]} == 0 )); then
      iface=$(native_interfaces 4 | head -n1)
      if [[ -n "$iface" ]]; then addr=$(iface_addresses 4 "$iface" | head -n1); else addr=""; fi
      addresses+=("$addr")
    fi
  fi
  if [[ $JSON_OUTPUT != true && $VERBOSE != true && -t 2 && -n ${TERM:-} && ${TERM:-} != dumb ]]; then
    SPINNER_LABEL_FILE="${SPINNER_SERVICE_FILE}.label"
    SPINNER_IP_FILE="${SPINNER_SERVICE_FILE}.ip"
    printf '%s' IPv4 > "$SPINNER_LABEL_FILE"
    printf '%s' 'Detecting external IP' > "$SPINNER_SERVICE_FILE"
    : > "$SPINNER_IP_FILE"
    trap 'spinner_stop' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    spinner_start ""
  fi
  for addr in "${addresses[@]}"; do
    ((n+=1)); label=IPv4; ((n==1)) || label="IPv4 #$n"
    result=$(collect_with_progress "$label" "$addr" 4) || return 1
    outputs+=("$result")
  done
  if [[ "$IPV4_ONLY" != true ]]; then
    native6=$(find_native_ipv6)
    if [[ -n "$native6" ]]; then
      result=$(collect_with_progress IPv6 "$native6" 6) || return 1
      [[ $(jq -r '.ipv6 // empty' <<< "$result") == "" ]] || outputs+=("$result")
    fi
  fi
  for name in WARP Psiphon; do
    iface=$(find_tunnel_iface "${name,,}") || iface=""
    if [[ -n "$iface" ]]; then
      for family in 4 6; do
        [[ "$family" != 4 || "$IPV6_ONLY" != true ]] || continue
        [[ "$family" != 6 || "$IPV4_ONLY" != true ]] || continue
        addr=$(iface_addresses "$family" "$iface" | head -n1)
        [[ -n "$addr" ]] || continue
        [[ "$name" != WARP ]] || addr="$iface"
        result=$(collect_with_progress "$name v$family" "$addr" "$family") || return 1
        # Do not keep an empty IPv6 column for a tunnel without public IPv6.
        if [[ "$family" == 6 && $(jq -r '.ipv6 // empty' <<< "$result") == "" ]]; then continue; fi
        outputs+=("$result")
      done
    elif [[ "$name" == Psiphon && "$IPV6_ONLY" != true ]]; then
      # Legacy SOCKS5, only when no packet tunnel exists.
      proxy_addr=$(find_psiphon_proxy_addr)
      if [[ -n "$proxy_addr" ]]; then
        result=$(collect_with_progress "Psiphon v4" "$proxy_addr" 4 proxy) || return 1
        outputs+=("$result")
      fi
    fi
  done
  if (( ${#outputs[@]} == 0 )); then
    if [[ -n ${SPINNER_LABEL_FILE:-} ]]; then spinner_stop; fi
    if [[ "$JSON_OUTPUT" == true ]]; then printf '{"sources":[]}\n'; else printf 'No available IP connections.\n'; fi
    return 0
  fi
  data=$(printf '%s\n' "${outputs[@]}" | jq -s '.') || return 1
  if [[ -n ${SPINNER_LABEL_FILE:-} ]]; then spinner_stop; fi
  if [[ $JSON_OUTPUT == true ]]; then jq '{sources:.}' <<< "$data" | mask_json; else clear_interactive_screen; print_combined "$data"; fi
}
trap '[[ -z "${PROBE_CACHE_DIR:-}" ]] || rm -rf -- "$PROBE_CACHE_DIR"; [[ -z "$SPINNER_SERVICE_FILE" ]] || rm -f "$SPINNER_SERVICE_FILE"' EXIT
entrypoint "$@"
