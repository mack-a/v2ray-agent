#!/usr/bin/env bash
# -------------------------------------------------------------
# Detection area
#------------------------------------------------ ----------
# Check system
export LANG=en_US.UTF-8

echoContent() {
    case $1 in
    # red
    "red")
        # shellcheck disable=SC2154
        ${echoType} "\033[31m${printN}$2 \033[0m"
        ;;
        # sky blue
    "skyBlue")
        ${echoType} "\033[1;36m${printN}$2 \033[0m"
        ;;
        # green
    "green")
        ${echoType} "\033[32m${printN}$2 \033[0m"
        ;;
        # White
    "brightPurple")
        ${echoType} "\033[95m${printN}$2 \033[0m"
        ;;
    "brightGreen")
        ${echoType} "\033[92m${printN}$2 \033[0m"
        ;;
    "gold")
        ${echoType} "\033[93m${printN}$2 \033[0m"
        ;;
    "blue")
        ${echoType} "\033[94m${printN}$2 \033[0m"
        ;;
    "gray")
        ${echoType} "\033[90m${printN}$2 \033[0m"
        ;;
    "white")
        ${echoType} "\033[37m${printN}$2 \033[0m"
        ;;
    "magenta")
        ${echoType} "\033[31m${printN}$2 \033[0m"
        ;;
        #yellow
    "yellow")
        ${echoType} "\033[33m${printN}$2 \033[0m"
        ;;
    esac
}
# Check SELinux status
checkCentosSELinux() {
    if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" == "Enforcing" ]; then
        echoContent yellow "# Notes"
        echoContent yellow "It is detected that SELinux is turned on. Please turn it off manually. The tutorial is as follows"
        echoContent yellow "https://www.v2ray-agent.com/archives/1684115970026#centos-%E5%85%B3%E9%97%ADselinux"
        exit 0
    fi
}
checkSystem() {
    if [[ -n $(find /etc -name "redhat-release") ]] || grep </proc/version -q -i "centos"; then
        mkdir -p /etc/yum.repos.d

        if [[ -f "/etc/centos-release" ]]; then
            centosVersion=$(rpm -q centos-release | awk -F "[-]" '{print $3}' | awk -F "[.]" '{print $1}')

            if [[ -z "${centosVersion}" ]] && grep </etc/centos-release -q -i "release 8"; then
                centosVersion=8
            fi
        fi

        release="centos"
        installType='yum -y install'
        removeType='yum -y remove'
        #        upgrade="yum update -y --skip-broken"
        checkCentosSELinux
    elif { [[ -f "/etc/issue" ]] && grep -qi "Alpine" /etc/issue; } || { [[ -f "/proc/version" ]] && grep -qi "Alpine" /proc/version; }; then
        release="alpine"
        installType='apk add'
        upgrade="apk update"
        removeType='apk del'
        nginxConfigPath=/etc/nginx/http.d/
    elif { [[ -f "/etc/issue" ]] && grep -qi "debian" /etc/issue; } || { [[ -f "/proc/version" ]] && grep -qi "debian" /proc/version; } || { [[ -f "/etc/os-release" ]] && grep -qE '^ID="?debian"?$' /etc/os-release; }; then
        release="debian"
        installType='apt -y install'
        upgrade="apt update"
        updateReleaseInfoChange='apt-get --allow-releaseinfo-change update'
        removeType='apt -y autoremove'

    elif { [[ -f "/etc/issue" ]] && grep -qi "ubuntu" /etc/issue; } || { [[ -f "/proc/version" ]] && grep -qi "ubuntu" /proc/version; }; then
        release="ubuntu"
        installType='apt -y install'
        upgrade="apt update"
        updateReleaseInfoChange='apt-get --allow-releaseinfo-change update'
        removeType='apt -y autoremove'
        if grep </etc/issue -q -i "16."; then
            release=
        fi
    fi

    if [[ -z ${release} ]]; then
        echoContent red "\nThis script does not support this system, please feedback the following log to the developer\n"
        echoContent yellow "$(cat /etc/issue)"
        echoContent yellow "$(cat /proc/version)"
        exit 0
    fi
}

# Check CPU provider
checkCPUVendor() {
    if [[ -n $(which uname) ]]; then
        if [[ "$(uname)" == "Linux" ]]; then
            case "$(uname -m)" in
            'amd64' | 'x86_64')
                xrayCoreCPUVendor="Xray-linux-64"
                #                v2rayCoreCPUVendor="v2ray-linux-64"
                warpRegCoreCPUVendor="main-linux-amd64"
                singBoxCoreCPUVendor="-linux-amd64"
                ;;
            'armv8' | 'aarch64')
                cpuVendor="arm"
                xrayCoreCPUVendor="Xray-linux-arm64-v8a"
                #                v2rayCoreCPUVendor="v2ray-linux-arm64-v8a"
                warpRegCoreCPUVendor="main-linux-arm64"
                singBoxCoreCPUVendor="-linux-arm64"
                ;;
            *)
                echo "This CPU architecture is not supported --->"
                exit 1
                ;;
            esac
        fi
    else
        echoContent red "This CPU architecture cannot be recognized, the default is amd64, x86_64--->"
        xrayCoreCPUVendor="Xray-linux-64"
        #        v2rayCoreCPUVendor="v2ray-linux-64"
    fi
}

#Initialize global variables
initVar() {
    installType='yum -y install'
    removeType='yum -y remove'
    upgrade="yum -y update"
    echoType='echo -e'
    #    sudoCMD=""

    #CPU version supported by the core
    xrayCoreCPUVendor=""
    warpRegCoreCPUVendor=""
    cpuVendor=""

    # domain name
    domain=
    # Total installation progress
    totalProgress=1

    #1.xray-core installation
    #2.v2ray-core installation
    #3.v2ray-core[xtls] installation
    coreInstallType=

    # coreInstallPath=
    # coreInstallPath=

    # v2ctl Path
    ctlPath=
    #1.Install all
    #2.Personalized installation
    # v2rayAgentInstallType=

    # Current personalized installation method 01234
    currentInstallProtocolType=

    # The order of the current alpn
    currentAlpn=

    # Prefix type
    frontingType=

    # Selected personalized installation method
    selectCustomInstallType=

    # Path to v2ray-core, xray-core configuration files
    configPath=

    # xray-core reality state
    realityStatus=

    # sing-box配置文件路径
    singBoxConfigPath=

    # sing-box端口

    singBoxVLESSVisionPort=
    singBoxVLESSRealityVisionPort=
    singBoxVLESSRealityGRPCPort=
    singBoxHysteria2Port=
    singBoxTrojanPort=
    singBoxTuicPort=
    singBoxNaivePort=
    singBoxVMessWSPort=
    singBoxVLESSWSPort=
    singBoxVMessHTTPUpgradePort=

    # nginx订阅端口
    subscribePort=

    subscribeType=

    # sing-box reality serverName publicKey
    singBoxVLESSRealityGRPCServerName=
    singBoxVLESSRealityVisionServerName=
    singBoxVLESSRealityPublicKey=

    # xray-core reality serverName publicKey
    xrayVLESSRealityServerName=
    xrayVLESSRealityPort=
    xrayVLESSRealityVisionPort=
    xrayVLESSRealityXHTTPServerName=
    xrayVLESSRealityXHTTPort=
    xrayVLESSXHTTPTLSPort=
    xrayVLESSXHTTPTLSServerName=
    xHTTPTLSPort=
    #    xrayVLESSRealityPublicKey=

    # interfaceName=
    # Port hopping

    hysteria2PortHoppingStart=
    hysteria2PortHoppingEnd=
    hysteria2PortHopping=

    #    tuicPortHoppingStart=
    #    tuicPortHoppingEnd=
    #    tuicPortHopping=

    #    tuicConfigPath=
    #    tuicConfigPath=
    tuicAlgorithm=
    tuicPort=

    # Path to configuration file
    currentPath=

    #Configuration file host
    currentHost=

    #The core type selected during installation
    selectCoreType=

    #    v2rayCoreVersion=
    #    v2rayCoreVersion=

    # Random path
    customPath=

    # centos version
    centosVersion=

    # UUID
    currentUUID=

    #clients
    currentClients=

    # previousClients
    #    previousClients=

    localIP=

    # Scheduled task execution task name RenewTLS-update certificate UpdateGeo-update geo file
    cronName=$1

    #Number of attempts after tls installation failure
    installTLSCount=

    #BTPanel status
    # 	BTPanelStatus=
    # Pagoda domain name
    btDomain=
    # nginx configuration file path
    nginxConfigPath=/etc/nginx/conf.d/
    nginxStaticPath=/usr/share/nginx/html/

    # Is it a preview version?
    prereleaseStatus=false

    # ssl type
    sslType=
    # SSL CF API Token
    cfAPIToken=

    #sslmail
    sslEmail=

    # Automatically renew when this many days or fewer remain before expiry
    sslRenewalThresholdDays=7

    #    dnsSSLStatus=
    # dns tls domain

    # dns tls domain
    dnsTLSDomain=
    ipType=

    # 该域名是否通过dns安装通配符证书
    #    installDNSACMEStatus=

    # Custom port
    customPort=

    #hysteriaport
    hysteriaPort=

    #    hysteriaProtocol=
    #    hysteriaLag=

    # hysteria延迟
    #    hysteriaLag=

    # Reality
    hysteria2ClientDownloadSpeed=

    # hysteria上行速度
    hysteria2ClientUploadSpeed=

    #Reality
    realityPrivateKey=
    realityServerName=
    realityDestDomain=

    #Port status
    # isPortOpen=
    # Wildcard domain name status
    # wildcardDomainStatus=
    # Port checked by nginx
    #nginxIPort=

    # wget show progress
    wgetShowProgressStatus=

    # warp
    reservedWarpReg=
    publicKeyWarpReg=
    addressWarpReg=
    secretKeyWarpReg=

    # 上次安装配置状态
    lastInstallationConfig=

}

# Canonicalize Xray protocol selections while preserving legacy fronting.
normalizeXrayInstallSelection() {
    local input=${1:-}
    input=${input// /}
    local token
    local normalized=
    local has_zero=false
    local has_legacy=false
    IFS=',' read -ra selection <<<"${input}"
    for token in "${selection[@]}"; do
        [[ -z "${token}" ]] && continue
        case "${token}" in
        0) has_zero=true ;;
        1 | 2 | 3 | 4 | 5) has_legacy=true ;;
        6 | 7 | 12 | 14) ;;
        esac
        normalized+="${token},"
    done
    if [[ "${has_legacy}" == true && "${has_zero}" == false ]]; then
        normalized="0,${normalized}"
    fi
    printf ',%s\n' "${normalized}"
}

xraySelectionNeedsNginx() {
    [[ "${1:-}" =~ ,(0|1|3|4|5), ]]
}

xraySelectionNeedsCustomPort() {
    # An empty selection is the full-install sentinel used by xrayCoreInstall.
    [[ -z "${1:-}" || "${1:-}" =~ ,(0|1|2|3|4|5), ]]
}

xraySelectionNeedsCertificate() {
    [[ "${1:-}" =~ ,(0|1|2|3|4|5|6|11|13|14), ]]
}

isValidXHTTPTLSPort() {
    [[ "${1:-}" =~ ^[0-9]+$ ]] && ((10#${1} >= 10000 && 10#${1} <= 30000))
}

buildXrayXHTTPTLSConfig() {
    local port=$1 domainName=$2 customPath=$3 clientsJson=$4
    jq -n --arg domain "${domainName}" --arg path "/${customPath#\/}xHTTP" \
        --argjson clients "${clientsJson}" --argjson publicPort "${port}" '
      {inbounds:[
        {listen:"127.0.0.1",port:45988,protocol:"vless",tag:"VLESSXHTTPTLS",
         settings:{clients:$clients,decryption:"none"},
         streamSettings:{network:"xhttp",security:"tls",
           tlsSettings:{serverName:$domain,minVersion:"1.2",rejectUnknownSni:true,
             certificates:[{certificateFile:("/etc/v2ray-agent/tls/"+$domain+".crt"),keyFile:("/etc/v2ray-agent/tls/"+$domain+".key")}]},
           xhttpSettings:{host:$domain,path:$path,mode:"auto"}}},
        {listen:"0.0.0.0",port:$publicPort,protocol:"dokodemo-door",tag:"dokodemo-in-VLESSXHTTPTLS",
         settings:{address:"127.0.0.1",port:45988,network:"tcp"},streamSettings:{network:"tcp",security:"none"}}
      ]}'
}

buildVLESSXHTTPTLSURI() {
    local address=$1 port=$2 uuidValue=$3 domainName=$4 pathValue=$5 modeValue=$6 name=$7
    pathValue="/${pathValue#\/}"
    printf 'vless://%s@%s:%s?encryption=none&security=tls&type=xhttp&sni=%s&host=%s&fp=chrome&alpn=h2&path=%%2F%s&mode=%s#%s\n' \
        "${uuidValue}" "${address}" "${port}" "${domainName}" "${domainName}" "${pathValue#/}" "${modeValue}" "${name}"
}

buildMihomoXHTTPTLSNode() {
    local address=$1 port=$2 uuidValue=$3 domainName=$4 pathValue=$5 modeValue=$6 name=$7
    pathValue="/${pathValue#\/}"
    cat <<EOF
  - name: "${name}"
    type: vless
    server: ${address}
    port: ${port}
    uuid: ${uuidValue}
    udp: true
    tls: true
    network: xhttp
    packet-encoding: xudp
    client-fingerprint: chrome
    alpn: [h2]
    servername: ${domainName}
    xhttp-opts:
      path: ${pathValue}
      host: ${domainName}
      mode: ${modeValue}
EOF
}

uniqueCDNAddresses() {
    local csv=${1:-}
    local entry trimmed
    local seen=$'\n'
    IFS=',' read -ra entries <<<"${csv}"
    for entry in "${entries[@]}"; do
        trimmed=$(echo "${entry}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        [[ -z "${trimmed}" ]] && continue
        [[ "${seen}" == *$'\n'"${trimmed}"$'\n'* ]] && continue
        seen="${seen}${trimmed}"$'\n'
        printf '%s\n' "${trimmed}"
    done
}

listXHTTPTLSEndpoints() {
    local originAddress=$1 originPort=$2 cdnCsv=${3:-}
    printf '%s\t%s\tauto\n' "${originAddress}" "${originPort}"
    while IFS= read -r address; do
        [[ -n "${address}" ]] && printf '%s\t443\tpacket-up\n' "${address}"
    done < <(uniqueCDNAddresses "${cdnCsv}")
}

buildXHTTPTLSNodeName() {
    local accountName=$1 endpointIndex=${2:-0} usedNames=${3:-}
    local candidate base suffix=1
    if [[ "${endpointIndex}" == 0 ]]; then
        candidate=${accountName}
    else
        candidate="${accountName}_cdn${endpointIndex}"
    fi
    base=${candidate}
    while [[ "${usedNames}" == *$'\n'"${candidate}"$'\n'* ]]; do
        candidate="${base}_${suffix}"
        suffix=$((suffix + 1))
    done
    printf '%s\n' "${candidate}"
}

# Restore every file if a multi-protocol user deletion fails.
restoreXrayUserConfigs() {
    local backupDir=$1 file index=0 status=0
    shift
    for file in "$@"; do
        cp -p "${backupDir}/${index}.backup" "${file}" || status=1
        index=$((index + 1))
    done
    return "${status}"
}

# Stage all changes before writing files and reloading the cores.
deleteXrayUserByUUID() {
    local uuidValue=$1 backupDir file tmpFile index=0 failed=false
    local -a files=()
    [[ -n "${uuidValue}" && -n "${configPath}" ]] || return 1
    backupDir=$(mktemp -d "${TMPDIR:-/tmp}/v2ray-agent-delete.XXXXXX") || return 1
    for file in "${configPath}"*_inbounds.json; do
        [[ -f "${file}" ]] && files+=("${file}")
    done
    if [[ -n "${singBoxConfigPath}" ]]; then
        for file in "${singBoxConfigPath}06_hysteria2_inbounds.json" "${singBoxConfigPath}09_tuic_inbounds.json"; do
            [[ -f "${file}" ]] && files+=("${file}")
        done
    fi
    for file in "${files[@]}"; do
        if ! cp -p "${file}" "${backupDir}/${index}.backup" ||
            ! jq -e --arg uuid "${uuidValue}" '
              .inbounds |= map(
                if (.settings.clients? | type) == "array" then
                  .settings.clients |= map(select((.id? != $uuid) and (.password? != $uuid)))
                elif (.settings.users? | type) == "array" then
                  .settings.users |= map(select(.auth? != $uuid))
                elif .type == "hysteria2" and (.users? | type) == "array" then
                  .users |= map(select(.password? != $uuid))
                elif .type == "tuic" and (.users? | type) == "array" then
                  .users |= map(select(.uuid? != $uuid))
                else . end)' "${file}" >"${backupDir}/${index}.json"; then
            rm -rf "${backupDir}"
            return 1
        fi
        index=$((index + 1))
    done
    for file in "${files[@]}"; do
        local userCore=xray
        [[ "$file" != "${singBoxConfigPath}"* || -z "${singBoxConfigPath}" ]] || userCore=sing-box
        socks5OutboundCheckUserRemoval "$userCore" "$file" uuid "$uuidValue" || { rm -rf "$backupDir"; return 1; }
    done
    index=0
    for file in "${files[@]}"; do
        if ! cmp -s "${backupDir}/${index}.backup" "${backupDir}/${index}.json"; then
            tmpFile=$(mktemp "${file}.delete.XXXXXX") || { failed=true; break; }
            if ! cp -p "${file}" "${tmpFile}" ||
                ! cat "${backupDir}/${index}.json" >"${tmpFile}" ||
                ! mv -f "${tmpFile}" "${file}"; then
                rm -f "${tmpFile}"
                failed=true
                break
            fi
        fi
        index=$((index + 1))
    done
    if [[ "${failed}" == false ]] && ! "${ctlPath}" run -test -confdir "${configPath}"; then
        failed=true
    fi
    if [[ "${failed}" == false && -n "${singBoxConfigPath}" ]]; then
        local singBoxCtl="${singBoxConfigPath%/conf/config/}/sing-box"
        if ! "${singBoxCtl}" merge "${backupDir}/sing-box.json" -C "${singBoxConfigPath}" -D "${singBoxConfigPath%config/}" ||
            ! "${singBoxCtl}" check -c "${backupDir}/sing-box.json" -D "${singBoxConfigPath%config/}"; then
            failed=true
        fi
    fi
    if [[ "${failed}" == true ]]; then
        if restoreXrayUserConfigs "${backupDir}" "${files[@]}"; then
            rm -rf "${backupDir}"
        else
            echoContent red " ---> Restore failed; backups: ${backupDir}"
        fi
        return 1
    fi
    if ! reloadCore transaction; then
        if restoreXrayUserConfigs "${backupDir}" "${files[@]}" && reloadCore transaction; then
            rm -rf "${backupDir}"
        else
            echoContent red " ---> Service recovery failed; backups: ${backupDir}"
        fi
        return 1
    fi
    rm -rf "${backupDir}"
}

getXrayAccountReferenceConfig() {
    local candidate
    for candidate in \
        "${configPath}${frontingType:-}.json" \
        "${configPath}${frontingTypeReality:-}.json" \
        "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" \
        "${configPath}12_VLESS_XHTTP_inbounds.json" \
        "${configPath}06_hysteria2_inbounds.json"; do
        if [[ -f "${candidate}" ]] && jq -e '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users) | type == "array"' "${candidate}" >/dev/null 2>&1; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

# 读取tls证书详情
readAcmeTLS() {
    local readAcmeDomain=
    installedDNSAPIStatus=
    if [[ -n "${currentHost}" ]]; then
        readAcmeDomain="${currentHost}"
    fi

    if [[ -n "${domain}" ]]; then
        readAcmeDomain="${domain}"
    fi

    dnsTLSDomain=$(echo "${readAcmeDomain}" | awk -F "." '{$1="";print $0}' | sed 's/^[[:space:]]*//' | sed 's/ /./g')
    if [[ -s "$HOME/.acme.sh/${readAcmeDomain}_ecc/${readAcmeDomain}.key" && -s "$HOME/.acme.sh/${readAcmeDomain}_ecc/${readAcmeDomain}.cer" ]]; then
        return 0
    fi
    if compgen -G "$HOME/.acme.sh/*${dnsTLSDomain}_ecc/*${dnsTLSDomain}.key" >/dev/null 2>&1 && compgen -G "$HOME/.acme.sh/*${dnsTLSDomain}_ecc/*${dnsTLSDomain}.cer" >/dev/null 2>&1; then
        installedDNSAPIStatus=true
    fi
}

# Read the default custom port
readCustomPort() {
    if [[ -n "${configPath}" && -n "${frontingType}" && -z "${realityStatus}" && "${coreInstallType}" == "1" ]] &&
        [[ -f "${configPath}${frontingType}.json" ]]; then
        local port=
        port=$(jq -r .inbounds[0].port "${configPath}${frontingType}.json")
        if [[ "${port}" != "443" ]]; then
            customPort=${port}
        fi
    fi
}

# 读取nginx订阅端口
readNginxSubscribe() {
    subscribePort=
    subscribeType=https
    subscribeDomain=
    local subscribeConfig="${nginxConfigPath}subscribe.conf"
    [[ -f "${subscribeConfig}" ]] || return 0
    grep -q "sing-box" "${subscribeConfig}" || return 0
    subscribePort=$(awk 'BEGIN { RS=";" } { gsub(/#[^\n]*/, ""); for (i=1; i<NF; i++) if ($i == "listen") {
        port=$(i+1); sub(/^.*:/, "", port); if (port ~ /^[0-9]+$/) { print port; exit }
    }}' "${subscribeConfig}")
    subscribeDomain=$(awk 'BEGIN { RS=";" } { for (i=1; i<NF; i++) if ($i == "server_name") { print $(i+1); exit }}' "${subscribeConfig}")
    if [[ -n "${currentHost}" && -n "${subscribeDomain}" && "${subscribeDomain}" != "${currentHost}" ]]; then
        subscribePort=
        subscribeType=
    elif ! grep -Eq '(^|[;[:space:]])listen[^;]*[[:space:]]ssl([;[:space:]]|$)' "${subscribeConfig}"; then
        subscribeType=http
    fi
}

# Detect installation method
readInstallType() {
    coreInstallType=
    configPath=
    singBoxConfigPath=

    #1.Detect the installation directory
    if [[ -d "/etc/v2ray-agent" ]]; then
        if [[ -f "/etc/v2ray-agent/xray/xray" ]]; then
                # xray-core
            if [[ -d "/etc/v2ray-agent/xray/conf" ]] && [[ -f "/etc/v2ray-agent/xray/conf/02_VLESS_TCP_inbounds.json" || -f "/etc/v2ray-agent/xray/conf/02_trojan_TCP_inbounds.json" || -f "/etc/v2ray-agent/xray/conf/06_hysteria2_inbounds.json" || -f "/etc/v2ray-agent/xray/conf/07_VLESS_vision_reality_inbounds.json" || -f "/etc/v2ray-agent/xray/conf/12_VLESS_XHTTP_inbounds.json" || -f "/etc/v2ray-agent/xray/conf/14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
                #xray-core
                configPath=/etc/v2ray-agent/xray/conf/
                ctlPath=/etc/v2ray-agent/xray/xray
                coreInstallType=1

                if [[ -f "${configPath}07_VLESS_vision_reality_inbounds.json" ]]; then
                    realityStatus=7
                fi
                if [[ -f "${configPath}12_VLESS_XHTTP_inbounds.json" ]]; then
                    realityStatus=12
                fi
                if [[ -f "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
                    realityStatus=14
                fi
                if [[ -f "/etc/v2ray-agent/sing-box/sing-box" ]] && [[ -f "/etc/v2ray-agent/sing-box/conf/config/06_hysteria2_inbounds.json" || -f "/etc/v2ray-agent/sing-box/conf/config/09_tuic_inbounds.json" || -f "/etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json" ]]; then
                    singBoxConfigPath=/etc/v2ray-agent/sing-box/conf/config/
                fi
            fi
        fi
        if [[ -z "${coreInstallType}" && -x "/etc/v2ray-agent/sing-box/sing-box" && -f "/etc/v2ray-agent/sing-box/conf/config.json" ]] &&
            jq -e '[.inbounds[]?]|length>0' /etc/v2ray-agent/sing-box/conf/config.json >/dev/null 2>&1; then
            # 检测sing-box
            ctlPath=/etc/v2ray-agent/sing-box/sing-box
            coreInstallType=2
            configPath=/etc/v2ray-agent/sing-box/conf/config/
            singBoxConfigPath=/etc/v2ray-agent/sing-box/conf/config/
        fi
    fi
}

#Read protocol type
readInstallProtocolType() {
    currentInstallProtocolType=
    frontingType=

    xrayVLESSRealityPort=
    xrayVLESSRealityVisionPort=
    xrayVLESSRealityServerName=
    xrayHysteria2Port=

    xrayVLESSRealityXHTTPort=
    xrayVLESSRealityXHTTPServerName=
    xrayVLESSXHTTPTLSServerName=

    #    currentRealityXHTTPPrivateKey=
    currentRealityXHTTPPublicKey=

    currentRealityPrivateKey=
    currentRealityPublicKey=

    currentRealityMldsa65Seed=
    currentRealityMldsa65Verify=

    singBoxVLESSVisionPort=
    singBoxHysteria2Port=
    singBoxTrojanPort=

    frontingTypeReality=
    singBoxVLESSRealityVisionPort=
    singBoxVLESSRealityVisionServerName=
    singBoxVLESSRealityGRPCPort=
    singBoxVLESSRealityGRPCServerName=
    singBoxAnyTLSPort=
    singBoxTuicPort=
    singBoxNaivePort=
    singBoxVMessWSPort=
    singBoxSocks5Port=

    [[ -n "${configPath}" && -d "${configPath}" ]] || return 0

    while read -r row; do
        if echo "${row}" | grep -q VLESS_TCP_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}0,"
            frontingType=02_VLESS_TCP_inbounds
            if [[ "${coreInstallType}" == "2" ]]; then
                singBoxVLESSVisionPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q VLESS_WS_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}1,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=03_VLESS_WS_inbounds
                singBoxVLESSWSPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q VLESS_XHTTP_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}12,"
            xrayVLESSRealityXHTTPort=$(jq -r .inbounds[0].port "${row}.json")

            xrayVLESSRealityXHTTPServerName=$(jq -r .inbounds[0].streamSettings.realitySettings.serverNames[0] "${row}.json")

            currentRealityXHTTPPublicKey=$(jq -r .inbounds[0].streamSettings.realitySettings.publicKey "${row}.json")
            currentRealityMldsa65Seed=$(jq -r '.inbounds[0].streamSettings.realitySettings.mldsa65Seed // empty' "${row}.json")
            currentRealityMldsa65Verify=$(jq -r '.inbounds[0].streamSettings.realitySettings.mldsa65Verify // empty' "${row}.json")
            #            currentRealityXHTTPPrivateKey=$(jq -r .inbounds[0].streamSettings.realitySettings.privateKey "${row}.json")

            #            if [[ "${coreInstallType}" == "2" ]]; then
            #                frontingType=03_VLESS_WS_inbounds
            #                singBoxVLESSWSPort=$(jq .inbounds[0].listen_port "${row}.json")
            #            fi
        fi

        if echo "${row}" | grep -q 14_VLESS_XHTTP_TLS_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}14,"
            xrayVLESSXHTTPTLSPort=$(jq -r '.inbounds[1].port' "${row}.json")
            xrayVLESSXHTTPTLSServerName=$(jq -r '.inbounds[0].streamSettings.tlsSettings.serverName' "${row}.json")
            [[ -z "${xrayVLESSXHTTPTLSServerName}" || "${xrayVLESSXHTTPTLSServerName}" == null ]] && xrayVLESSXHTTPTLSServerName=$(jq -r '.inbounds[0].streamSettings.xhttpSettings.host' "${row}.json")
        fi

        if echo "${row}" | grep -q trojan_gRPC_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}2,"
        fi
        if echo "${row}" | grep -q VMess_WS_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}3,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=05_VMess_WS_inbounds
                singBoxVMessWSPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q trojan_TCP_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}4,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=04_trojan_TCP_inbounds
                singBoxTrojanPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q VLESS_gRPC_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}5,"
        fi
        if echo "${row}" | grep -q hysteria2_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}6,"
            if [[ "${coreInstallType}" == "1" ]]; then
                xrayHysteria2Port=$(jq -r '.inbounds[0].port' "${row}.json")
            elif [[ "${coreInstallType}" == "2" ]]; then
                frontingType=06_hysteria2_inbounds
                singBoxHysteria2Port=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q VLESS_vision_reality_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}7,"
            if [[ "${coreInstallType}" == "1" ]]; then
                xrayVLESSRealityServerName=$(jq -r .inbounds[1].streamSettings.realitySettings.serverNames[0] "${row}.json")
                realityServerName=${xrayVLESSRealityServerName}
                xrayVLESSRealityPort=$(jq -r .inbounds[0].port "${row}.json")

                realityDomainPort=$(jq -r .inbounds[1].streamSettings.realitySettings.target "${row}.json" | awk -F '[:]' '{print $2}')

                currentRealityPublicKey=$(jq -r .inbounds[1].streamSettings.realitySettings.publicKey "${row}.json")
                currentRealityPrivateKey=$(jq -r .inbounds[1].streamSettings.realitySettings.privateKey "${row}.json")

                currentRealityMldsa65Seed=$(jq -r '.inbounds[1].streamSettings.realitySettings.mldsa65Seed // empty' "${row}.json")
                currentRealityMldsa65Verify=$(jq -r '.inbounds[1].streamSettings.realitySettings.mldsa65Verify // empty' "${row}.json")

                frontingTypeReality=07_VLESS_vision_reality_inbounds

            elif [[ "${coreInstallType}" == "2" ]]; then
                frontingTypeReality=07_VLESS_vision_reality_inbounds
                singBoxVLESSRealityVisionPort=$(jq -r .inbounds[0].listen_port "${row}.json")
                singBoxVLESSRealityVisionServerName=$(jq -r .inbounds[0].tls.server_name "${row}.json")
                realityDomainPort=$(jq -r .inbounds[0].tls.reality.handshake.server_port "${row}.json")

                realityServerName=${singBoxVLESSRealityVisionServerName}
                if [[ -f "${configPath}reality_key" ]]; then
                    singBoxVLESSRealityPublicKey=$(grep "publicKey" <"${configPath}reality_key" | awk -F "[:]" '{print $2}')

                    currentRealityPrivateKey=$(jq -r .inbounds[0].tls.reality.private_key "${row}.json")
                    currentRealityPublicKey=$(grep "publicKey" <"${configPath}reality_key" | awk -F "[:]" '{print $2}')
                fi
            fi
        fi
        if echo "${row}" | grep -q VLESS_vision_gRPC_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}8,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingTypeReality=08_VLESS_vision_gRPC_inbounds
                singBoxVLESSRealityGRPCPort=$(jq -r .inbounds[0].listen_port "${row}.json")
                singBoxVLESSRealityGRPCServerName=$(jq -r .inbounds[0].tls.server_name "${row}.json")
                if [[ -f "${configPath}reality_key" ]]; then
                    singBoxVLESSRealityPublicKey=$(grep "publicKey" <"${configPath}reality_key" | awk -F "[:]" '{print $2}')
                fi
            fi
        fi
        if echo "${row}" | grep -q tuic_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}9,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=09_tuic_inbounds
                singBoxTuicPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q naive_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}10,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=10_naive_inbounds
                singBoxNaivePort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q anytls_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}13,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=13_anytls_inbounds
                singBoxAnyTLSPort=$(jq .inbounds[0].listen_port "${row}.json")
            fi
        fi
        if echo "${row}" | grep -q VMess_HTTPUpgrade_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}11,"
            if [[ "${coreInstallType}" == "2" ]]; then
                frontingType=11_VMess_HTTPUpgrade_inbounds
                singBoxVMessHTTPUpgradePort=$(grep 'listen' "${nginxConfigPath}sing_box_VMess_HTTPUpgrade.conf" 2>/dev/null | awk '{print $2}')
            fi
        fi
        if echo "${row}" | grep -q socks5_inbounds; then
            currentInstallProtocolType="${currentInstallProtocolType}20,"
            singBoxSocks5Port=$(jq .inbounds[0].listen_port "${row}.json")
        fi

    done < <(find "${configPath}" -name "*inbounds.json" | sort | awk -F "[.]" '{print $1}')

    if [[ "${coreInstallType}" == "1" && -n "${singBoxConfigPath}" ]]; then
        if [[ -f "${singBoxConfigPath}06_hysteria2_inbounds.json" ]]; then
            currentInstallProtocolType="${currentInstallProtocolType}6,"
            singBoxHysteria2Port=$(jq .inbounds[0].listen_port "${singBoxConfigPath}06_hysteria2_inbounds.json")
        fi
        if [[ -f "${singBoxConfigPath}09_tuic_inbounds.json" ]]; then
            currentInstallProtocolType="${currentInstallProtocolType}9,"
            singBoxTuicPort=$(jq .inbounds[0].listen_port "${singBoxConfigPath}09_tuic_inbounds.json")
        fi
    fi
    if [[ "${coreInstallType}" == "1" && -f "${singBoxConfigPath}20_socks5_inbounds.json" ]]; then
        currentInstallProtocolType="${currentInstallProtocolType}20,"
        singBoxSocks5Port=$(jq -r '.inbounds[0].listen_port' "${singBoxConfigPath}20_socks5_inbounds.json")
    fi
    if [[ -n "${currentInstallProtocolType}" && "${currentInstallProtocolType:0:1}" != "," ]]; then
        currentInstallProtocolType=",${currentInstallProtocolType}"
    fi
}

# Check whether pagoda is installed
checkBTPanel() {
    if [[ -n $(pgrep -f "BT-Panel") ]]; then
        # Read domain name
        if [[ -d '/www/server/panel/vhost/cert/' && -n $(find /www/server/panel/vhost/cert/*/fullchain.pem) ]]; then
            if [[ -z "${currentHost}" ]]; then
                echoContent skyBlue "\nRead pagoda configuration\n"

                find /www/server/panel/vhost/cert/*/fullchain.pem | awk -F "[/]" '{print $7}' | awk '{print NR""":"$0}'

                read -r -p "Please enter the number to select:" selectBTDomain
            else
                selectBTDomain=$(find /www/server/panel/vhost/cert/*/fullchain.pem | awk -F "[/]" '{print $7}' | awk '{print NR""":"$0}' | grep "${currentHost}" | cut -d ":" -f 1)
            fi

            if [[ -n "${selectBTDomain}" ]]; then
                btDomain=$(find /www/server/panel/vhost/cert/*/fullchain.pem | awk -F "[/]" '{print $7}' | awk '{print NR""":"$0}' | grep -e "^${selectBTDomain}:" | cut -d ":" -f 2)

                if [[ -z "${btDomain}" ]]; then
                    echoContent red " ---> Wrong selection, please select again"
                    checkBTPanel
                else
                    domain=${btDomain}
                    if [[ ! -f "/etc/v2ray-agent/tls/${btDomain}.crt" && ! -f "/etc/v2ray-agent/tls/${btDomain}.key" ]]; then
                        ln -s "/www/server/panel/vhost/cert/${btDomain}/fullchain.pem" "/etc/v2ray-agent/tls/${btDomain}.crt"
                        ln -s "/www/server/panel/vhost/cert/${btDomain}/privkey.pem" "/etc/v2ray-agent/tls/${btDomain}.key"
                    fi

                    nginxStaticPath="/www/wwwroot/${btDomain}/html/"

                    mkdir -p "/www/wwwroot/${btDomain}/html/"

                    if [[ -f "/www/wwwroot/${btDomain}/.user.ini" ]]; then
                        chattr -i "/www/wwwroot/${btDomain}/.user.ini"
                    fi
                    nginxConfigPath="/www/server/panel/vhost/nginx/"
                fi
            else
                echoContent red " ---> Wrong selection, please select again"
                checkBTPanel
            fi
        fi
    fi
}
check1Panel() {
    if [[ -n $(pgrep -f "1panel") ]]; then
        # 读取域名
        if [[ -d '/opt/1panel/apps/openresty/openresty/www/sites/' && -n $(find /opt/1panel/apps/openresty/openresty/www/sites/*/ssl/fullchain.pem) ]]; then
            if [[ -z "${currentHost}" ]]; then
                echoContent skyBlue "\n Read 1Panel configuration \n"

                find /opt/1panel/apps/openresty/openresty/www/sites/*/ssl/fullchain.pem | awk -F "[/]" '{print $9}' | awk '{print NR""":"$0}'

                read -r -p "Please enter the number to select:" selectBTDomain
            else
                selectBTDomain=$(find /opt/1panel/apps/openresty/openresty/www/sites/*/ssl/fullchain.pem | awk -F "[/]" '{print $9}' | awk '{print NR""":"$0}' | grep "${currentHost}" | cut -d ":" -f 1)
            fi

            if [[ -n "${selectBTDomain}" ]]; then
                btDomain=$(find /opt/1panel/apps/openresty/openresty/www/sites/*/ssl/fullchain.pem | awk -F "[/]" '{print $9}' | awk '{print NR""":"$0}' | grep "${selectBTDomain}:" | cut -d ":" -f 2)

                if [[ -z "${btDomain}" ]]; then
                    echoContent red " ---> Wrong selection, please select again"
                    check1Panel
                else
                    domain=${btDomain}
                    if [[ ! -f "/etc/v2ray-agent/tls/${btDomain}.crt" && ! -f "/etc/v2ray-agent/tls/${btDomain}.key" ]]; then
                        ln -s "/opt/1panel/apps/openresty/openresty/www/sites/${btDomain}/ssl/fullchain.pem" "/etc/v2ray-agent/tls/${btDomain}.crt"
                        ln -s "/opt/1panel/apps/openresty/openresty/www/sites/${btDomain}/ssl/privkey.pem" "/etc/v2ray-agent/tls/${btDomain}.key"
                    fi

                    nginxStaticPath="/opt/1panel/apps/openresty/openresty/www/sites/${btDomain}/index/"
                fi
            else
                echoContent red " ---> Wrong selection, please select again"
                check1Panel
            fi
        fi
    fi
}

# Check firewall
allowPort() {
    local type=$2
    if [[ -z "${type}" ]]; then
        type=tcp
    fi
    # 如果防火墙启动状态则添加相应的开放端口
    if command -v dpkg >/dev/null 2>&1 && dpkg -l | grep -q "^[[:space:]]*ii[[:space:]]\+ufw"; then
        if ufw status | grep -q "Status: active"; then
            if ! ufw status | grep -q "$1/${type}"; then
                sudo ufw allow "$1/${type}"
                checkUFWAllowPort "$1"
            fi
        fi
    elif systemctl status firewalld 2>/dev/null | grep -q "active (running)"; then
        local updateFirewalldStatus=
        if ! firewall-cmd --list-ports --permanent | grep -qw "$1/${type}"; then
            updateFirewalldStatus=true
            local firewallPort=$1
            if echo "${firewallPort}" | grep -q ":"; then
                firewallPort=$(echo "${firewallPort}" | awk -F ":" '{print $1"-"$2}')
            fi
            firewall-cmd --zone=public --add-port="${firewallPort}/${type}" --permanent
            checkFirewalldAllowPort "${firewallPort}"
        fi

        if echo "${updateFirewalldStatus}" | grep -q "true"; then
            firewall-cmd --reload
        fi
    elif rc-update show 2>/dev/null | grep -q ufw; then
        if ufw status | grep -q "Status: active"; then
            if ! ufw status | grep -q "$1/${type}"; then
                sudo ufw allow "$1/${type}"
                checkUFWAllowPort "$1"
            fi
        fi
    elif command -v dpkg >/dev/null 2>&1 && dpkg -l | grep -q "^[[:space:]]*ii[[:space:]]\+netfilter-persistent" && systemctl status netfilter-persistent 2>/dev/null | grep -q "active (exited)"; then
        local updateFirewalldStatus=
        if ! iptables -L | grep -q "$1/${type}(mack-a)"; then
            updateFirewalldStatus=true
            iptables -I INPUT -p "${type}" --dport "$1" -m comment --comment "allow $1/${type}(mack-a)" -j ACCEPT
        fi

        if echo "${updateFirewalldStatus}" | grep -q "true"; then
            netfilter-persistent save
        fi
    fi
}
# Get public IP
getPublicIP() {
    local type=4
    if [[ -n "$1" ]]; then
        type=$1
    fi
    if [[ -n "${currentHost}" && -z "$1" ]] && [[ "${singBoxVLESSRealityVisionServerName}" == "${currentHost}" || "${singBoxVLESSRealityGRPCServerName}" == "${currentHost}" || "${xrayVLESSRealityServerName}" == "${currentHost}" ]]; then
        echo "${currentHost}"
    else
        local currentIP=
        currentIP=$(curl -s "-${type}" http://www.cloudflare.com/cdn-cgi/trace | grep "ip" | awk -F "[=]" '{print $2}')
        if [[ -z "${currentIP}" && -z "$1" ]]; then
            currentIP=$(curl -s "-6" http://www.cloudflare.com/cdn-cgi/trace | grep "ip" | awk -F "[=]" '{print $2}')
        fi
        echo "${currentIP}"
    fi

}

# Output ufw port open status
checkUFWAllowPort() {
    if ufw status | grep -q "$1"; then
        echoContent green " ---> $1 port opened successfully"
    else
        echoContent red " ---> $1 port opening failed"
        exit 0
    fi
}

# Output firewall-cmd port open status
checkFirewalldAllowPort() {
    if firewall-cmd --list-ports --permanent | grep -q "$1"; then
        echoContent green " ---> $1 port opened successfully"
    else
        echoContent red " ---> $1 port opening failed"
        exit 0
    fi
}

# Xray client bandwidth hints stay outside the core configuration directory.
readXrayHysteria2Network() {
    local networkFile=/etc/v2ray-agent/xray/hysteria2_network.json
    hysteria2ClientUploadSpeed=50
    hysteria2ClientDownloadSpeed=100
    [[ -f "${networkFile}" ]] || return 0
    hysteria2ClientUploadSpeed=$(jq -r '.upload_mbps // 50' "${networkFile}") || return 1
    hysteria2ClientDownloadSpeed=$(jq -r '.download_mbps // 100' "${networkFile}") || return 1
    [[ "${hysteria2ClientUploadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientUploadSpeed=50
    [[ "${hysteria2ClientDownloadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientDownloadSpeed=100
}

saveXrayHysteria2Network() {
    local networkFile=/etc/v2ray-agent/xray/hysteria2_network.json
    [[ "${hysteria2ClientUploadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientUploadSpeed=50
    [[ "${hysteria2ClientDownloadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientDownloadSpeed=100
    mkdir -p "${networkFile%/*}" || return 1
    jq -n --argjson upload "${hysteria2ClientUploadSpeed}" --argjson download "${hysteria2ClientDownloadSpeed}" \
        '{upload_mbps:$upload,download_mbps:$download}' >"${networkFile}.tmp" &&
        mv -f "${networkFile}.tmp" "${networkFile}"
}

# Read bandwidth from the core that owns the Hysteria2 inbound.
readSingBoxConfig() {
    tuicPort=
    hysteriaPort=
    hysteria2ClientUploadSpeed=
    hysteria2ClientDownloadSpeed=
    if [[ -n "${singBoxConfigPath}" ]]; then

        if [[ -f "${singBoxConfigPath}09_tuic_inbounds.json" ]]; then
            tuicPort=$(jq -r '.inbounds[0].listen_port' "${singBoxConfigPath}09_tuic_inbounds.json")
            tuicAlgorithm=$(jq -r '.inbounds[0].congestion_control' "${singBoxConfigPath}09_tuic_inbounds.json")
        fi
        if [[ -f "${singBoxConfigPath}06_hysteria2_inbounds.json" ]]; then
            singBoxHysteria2Port=$(jq -r '.inbounds[0].listen_port' "${singBoxConfigPath}06_hysteria2_inbounds.json")
            if [[ "${coreInstallType}" == "2" || ! -f "${configPath}06_hysteria2_inbounds.json" ]]; then
                hysteriaPort=${singBoxHysteria2Port}
                hysteria2ClientUploadSpeed=$(jq -r '.inbounds[0].down_mbps' "${singBoxConfigPath}06_hysteria2_inbounds.json")
                hysteria2ClientDownloadSpeed=$(jq -r '.inbounds[0].up_mbps' "${singBoxConfigPath}06_hysteria2_inbounds.json")
            fi
        fi
    fi
    if [[ "${coreInstallType}" == "1" && -f "${configPath}06_hysteria2_inbounds.json" ]]; then
        hysteriaPort=$(jq -r '.inbounds[0].port' "${configPath}06_hysteria2_inbounds.json")
        readXrayHysteria2Network || return 1
    fi
    if [[ -n "${hysteriaPort}" ]]; then
        [[ "${hysteria2ClientUploadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientUploadSpeed=50
        [[ "${hysteria2ClientDownloadSpeed}" =~ ^[0-9]+([.][0-9]+)?$ ]] || hysteria2ClientDownloadSpeed=100
    fi
}

# 读取上次安装的配置
readLastInstallationConfig() {
    # TLS setup can stop either service before the new configuration is built.
    local runningCore
    reinstallRunningCores=,
    for runningCore in xray sing-box; do
        if pgrep -f "^/etc/v2ray-agent/$runningCore/$runningCore([[:space:]]|$)" >/dev/null; then
            reinstallRunningCores+="$runningCore,"
        fi
    done
    if [[ -n "${configPath}" ]]; then
        read -r -p " Previous installation configuration detected , Use ?[y/n]:" lastInstallationConfigStatus
        if [[ "${lastInstallationConfigStatus}" == "y" ]]; then
            lastInstallationConfig=true
        fi
    fi
}
# 卸载 sing-box
unInstallSingBox() {
    local type=$1
    local hoppingTarget=${singBoxHysteria2Port}
    [[ "${type}" != tuic ]] || hoppingTarget=${singBoxTuicPort}
    deletePortHoppingRules "${type}" '' '' "${hoppingTarget}" || return 1
    if [[ -n "${singBoxConfigPath}" ]]; then
        if grep -q 'tuic' </etc/v2ray-agent/sing-box/conf/config.json && [[ "${type}" == "tuic" ]]; then
            rm "${singBoxConfigPath}09_tuic_inbounds.json"
            echoContent green " ---> Delete sing-box tuic configured successfully "
        fi

        if grep -q 'hysteria2' </etc/v2ray-agent/sing-box/conf/config.json && [[ "${type}" == "hysteria2" ]]; then
            rm "${singBoxConfigPath}06_hysteria2_inbounds.json"
            echoContent green " ---> Delete sing-box hysteria2 configured successfully "
        fi
        rm "${singBoxConfigPath}config.json"
    fi

    readInstallType

    if [[ -n "${singBoxConfigPath}" ]]; then
        echoContent yellow " ---> Other configurations detected , Keep sing-box Core "
        handleSingBox stop
        handleSingBox start
    else
        handleSingBox stop
        rm /etc/systemd/system/sing-box.service
        rm -rf /etc/v2ray-agent/sing-box/*
        echoContent green " ---> sing-box uninstalled "
    fi
}

# Check the file directory and path
readConfigHostPathUUID() {
    currentPath=
    currentDefaultPort=
    currentUUID=
    currentClients=
    currentHost=
    currentPort=
    currentCDNAddress=
    singBoxVMessWSPath=
    singBoxVLESSWSPath=
    singBoxVMessHTTPUpgradePath=

    if [[ "${coreInstallType}" == "1" ]]; then

        # Install
        if [[ -n "${frontingType}" ]]; then
            currentHost=$(jq -r .inbounds[0].streamSettings.tlsSettings.certificates[0].certificateFile ${configPath}${frontingType}.json | awk -F '[t][l][s][/]' '{print $2}' | awk -F '[.][c][r][t]' '{print $1}')

            currentPort=$(jq .inbounds[0].port ${configPath}${frontingType}.json)

            currentDefaultPort=${currentPort}
            currentUUID=$(jq -r .inbounds[0].settings.clients[0].id ${configPath}${frontingType}.json)
            currentClients=$(jq -r .inbounds[0].settings.clients ${configPath}${frontingType}.json)
        fi

        # reality
        if echo ${currentInstallProtocolType} | grep -q ",7,"; then

            currentClients=$(jq -r .inbounds[1].settings.clients ${configPath}07_VLESS_vision_reality_inbounds.json)
            currentUUID=$(jq -r .inbounds[1].settings.clients[0].id ${configPath}07_VLESS_vision_reality_inbounds.json)
            xrayVLESSRealityVisionPort=$(jq -r .inbounds[0].port ${configPath}07_VLESS_vision_reality_inbounds.json)
        fi
        # reality xhttp
        if echo ${currentInstallProtocolType} | grep -q ",12,"; then

            currentClients=$(jq -r .inbounds[0].settings.clients ${configPath}12_VLESS_XHTTP_inbounds.json)
            currentUUID=$(jq -r .inbounds[0].settings.clients[0].id ${configPath}12_VLESS_XHTTP_inbounds.json)
            xrayVLESSRealityXHTTPort=$(jq -r .inbounds[0].port ${configPath}12_VLESS_XHTTP_inbounds.json)
            currentPath=$(jq -r .inbounds[0].streamSettings.xhttpSettings.path ${configPath}12_VLESS_XHTTP_inbounds.json | awk -F "[/]" '{print $2}' | awk -F "[x][H][T][T][P]" '{print $1}')
        fi
        if echo ${currentInstallProtocolType} | grep -q ",14," && [[ -f "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
            local xhttpTLSConfig="${configPath}14_VLESS_XHTTP_TLS_inbounds.json"
            currentClients=$(jq -c '.inbounds[0].settings.clients' "${xhttpTLSConfig}")
            currentUUID=$(jq -r '.inbounds[0].settings.clients[0].id // empty' "${xhttpTLSConfig}")
            currentHost=$(jq -r '.inbounds[0].streamSettings.tlsSettings.serverName // .inbounds[0].streamSettings.xhttpSettings.host // empty' "${xhttpTLSConfig}")
            currentPort=$(jq -r '.inbounds[1].port' "${xhttpTLSConfig}")
            xrayVLESSXHTTPTLSPort=${currentPort}
            currentPath=$(jq -r '.inbounds[0].streamSettings.xhttpSettings.path' "${xhttpTLSConfig}" | sed -E 's#^/##; s#xHTTP$##')
        fi
    elif [[ "${coreInstallType}" == "2" ]]; then
        if [[ -n "${frontingType}" ]]; then
            currentHost=$(jq -r .inbounds[0].tls.server_name ${configPath}${frontingType}.json)
            if echo ${currentInstallProtocolType} | grep -q ",11," && [[ "${currentHost}" == "null" ]]; then
                currentHost=$(grep 'server_name' "${nginxConfigPath}sing_box_VMess_HTTPUpgrade.conf" 2>/dev/null | awk '{print $2}')
                currentHost=${currentHost//;/}
            fi
            currentUUID=$(jq -r .inbounds[0].users[0].uuid ${configPath}${frontingType}.json)
            currentClients=$(jq -r .inbounds[0].users ${configPath}${frontingType}.json)
        elif [[ -n "${frontingTypeReality}" ]]; then
            currentUUID=$(jq -r .inbounds[0].users[0].uuid ${configPath}${frontingTypeReality}.json)
            currentClients=$(jq -r .inbounds[0].users ${configPath}${frontingTypeReality}.json)
        fi
    fi
    if [[ "${coreInstallType}" == "1" && -z "${frontingType}" && -f "${configPath}06_hysteria2_inbounds.json" ]] && echo "${currentInstallProtocolType}" | grep -q ",6,"; then
        local hysteriaConfig="${configPath}06_hysteria2_inbounds.json"
        currentHost=$(jq -r '.inbounds[0].streamSettings.tlsSettings.serverName // empty' "${hysteriaConfig}")
        if [[ -z "${currentHost}" ]]; then
            currentHost=$(jq -r '.inbounds[0].streamSettings.tlsSettings.certificates[0].certificateFile // empty' "${hysteriaConfig}" | sed -E 's#^.*/##; s#\.crt$##')
        fi
        currentPort=$(jq -r '.inbounds[0].port' "${hysteriaConfig}")
        currentDefaultPort=${currentPort}
        currentUUID=$(jq -r '.inbounds[0].settings.users[0].auth // empty' "${hysteriaConfig}")
        currentClients=$(jq -c '.inbounds[0].settings.users // []' "${hysteriaConfig}")
    fi

    #Read path
    if [[ -n "${configPath}" && -n "${frontingType}" ]]; then
        if [[ "${coreInstallType}" == "1" ]]; then
            local fallback
            fallback=$(jq -r -c '.inbounds[0].settings.fallbacks[]|select(.path)' ${configPath}${frontingType}.json | head -1)

            local path
            path=$(echo "${fallback}" | jq -r .path | awk -F "[/]" '{print $2}')

            if [[ $(echo "${fallback}" | jq -r .dest) == 31297 ]]; then
                currentPath=$(echo "${path}" | awk -F "[w][s]" '{print $1}')
            elif [[ $(echo "${fallback}" | jq -r .dest) == 31299 ]]; then
                currentPath=$(echo "${path}" | awk -F "[v][w][s]" '{print $1}')
            fi

        # Try to read alpn h2 Path
            if [[ -z "${currentPath}" ]]; then
                dest=$(jq -r -c '.inbounds[0].settings.fallbacks[]|select(.alpn)|.dest' ${configPath}${frontingType}.json | head -1)
                if [[ "${dest}" == "31302" || "${dest}" == "31304" ]]; then
                    # checkBTPanel
                    # check1Panel
                    if [[ -f "${nginxConfigPath}alone.conf" ]] && grep -q "trojangrpc {" "${nginxConfigPath}alone.conf"; then
                        currentPath=$(grep "trojangrpc {" "${nginxConfigPath}alone.conf" 2>/dev/null | awk -F "[/]" '{print $2}' | awk -F "[t][r][o][j][a][n]" '{print $1}')
                    elif [[ -f "${nginxConfigPath}alone.conf" ]] && grep -q "grpc {" "${nginxConfigPath}alone.conf"; then
                        currentPath=$(grep "grpc {" "${nginxConfigPath}alone.conf" 2>/dev/null | head -1 | awk -F "[/]" '{print $2}' | awk -F "[g][r][p][c]" '{print $1}')
                    fi
                fi
            fi
            if [[ -z "${currentPath}" && -f "${configPath}12_VLESS_XHTTP_inbounds.json" ]]; then
                currentPath=$(jq -r .inbounds[0].streamSettings.xhttpSettings.path "${configPath}12_VLESS_XHTTP_inbounds.json" | awk -F "[x][H][T][T][P]" '{print $1}' | awk -F "[/]" '{print $2}')
            fi
            if [[ -z "${currentPath}" && -f "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
                currentPath=$(jq -r '.inbounds[0].streamSettings.xhttpSettings.path' "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" | sed -E 's#^/##; s#xHTTP$##')
            fi
        elif [[ "${coreInstallType}" == "2" && -f "${singBoxConfigPath}05_VMess_WS_inbounds.json" ]]; then
            singBoxVMessWSPath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}05_VMess_WS_inbounds.json")
            currentPath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}05_VMess_WS_inbounds.json" | awk -F "[/]" '{print $2}')
        fi
        if [[ "${coreInstallType}" == "2" && -f "${singBoxConfigPath}03_VLESS_WS_inbounds.json" ]]; then
            singBoxVLESSWSPath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}03_VLESS_WS_inbounds.json")
            currentPath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}03_VLESS_WS_inbounds.json" | awk -F "[/]" '{print $2}')
            currentPath=${currentPath::-2}
        fi
        if [[ "${coreInstallType}" == "2" && -f "${singBoxConfigPath}11_VMess_HTTPUpgrade_inbounds.json" ]]; then
            singBoxVMessHTTPUpgradePath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}11_VMess_HTTPUpgrade_inbounds.json")
            currentPath=$(jq -r .inbounds[0].transport.path "${singBoxConfigPath}11_VMess_HTTPUpgrade_inbounds.json" | awk -F "[/]" '{print $2}')
        fi
    fi
    if [[ -f "/etc/v2ray-agent/cdn" ]] && [[ -n "$(head -1 /etc/v2ray-agent/cdn)" ]]; then
        currentCDNAddress=$(head -1 /etc/v2ray-agent/cdn)
    else
        currentCDNAddress="${currentHost}"
    fi
}

# Status display
showInstallStatus() {
    if [[ -n "${coreInstallType}" ]]; then
        if [[ "${coreInstallType}" == 1 ]]; then
            if [[ -n $(pgrep -f "xray/xray") ]]; then
                echoContent yellow "\nCore: Xray-core[Running]"
            else
                echoContent yellow "\nCore: Xray-core[not running]"
            fi

        elif [[ "${coreInstallType}" == 2 ]]; then
            if [[ -n $(pgrep -f "sing-box/sing-box") ]]; then
                echoContent yellow "\nCore: v2ray-core[Running]"
            else
                echoContent yellow "\nCore: v2ray-core[not running]"
            fi
        fi
        #Read protocol type
        readInstallProtocolType

        if [[ -n ${currentInstallProtocolType} ]]; then
            echoContent yellow "Installed protocol: \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",0,"; then
            echoContent yellow "VLESS+TCP[TLS_Vision] \c"
        fi

        if echo ${currentInstallProtocolType} | grep -q ",1,"; then
            echoContent yellow "VLESS+WS[TLS] \c"
        fi

        if echo ${currentInstallProtocolType} | grep -q ",2,"; then
            echoContent yellow "Trojan+gRPC[TLS] \c"
        fi

        if echo ${currentInstallProtocolType} | grep -q ",3,"; then
            echoContent yellow "VMess+WS[TLS] \c"
        fi

        if echo ${currentInstallProtocolType} | grep -q ",4,"; then
            echoContent yellow "Trojan+TCP[TLS] \c"
        fi

        if echo ${currentInstallProtocolType} | grep -q ",5,"; then
            echoContent yellow "VLESS+gRPC[TLS] \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",6,"; then
            echoContent yellow "Hysteria2 \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",7,"; then
            echoContent yellow "VLESS+Reality+Vision \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",8,"; then
            echoContent yellow "VLESS+Reality+gRPC \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",9,"; then
            echoContent yellow "Tuic \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",10,"; then
            echoContent yellow "Naive \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",11,"; then
            echoContent yellow "VMess+TLS+HTTPUpgrade \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",12,"; then
            echoContent yellow "VLESS+Reality+XHTTP \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",13,"; then
            echoContent yellow "AnyTLS \c"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",14,"; then
            echoContent yellow "VLESS+XHTTP+TLS \c"
        fi
        if [[ "${currentInstallProtocolType}" == *",20,"* ]]; then
            echoContent yellow "SOCKS5 inbound[${singBoxSocks5Port}] \c"
        fi
    fi
}

# Remove a core service without assuming that it matches coreInstallType.
removeCoreService() {
    local core=$1 unit="${1}.service" initScript="/etc/init.d/${1}" loadState
    case "${core}" in xray|sing-box) ;; *) return 2 ;; esac

    if [[ "${release}" == "alpine" ]]; then
        if [[ -f "${initScript}" ]]; then
            # Inactive services are already stopped; do not hide a real stop failure.
            if rc-service "${core}" status >/dev/null 2>&1; then
                rc-service "${core}" stop || return 1
            fi
        fi
        if [[ -e "/etc/runlevels/default/${core}" || -L "/etc/runlevels/default/${core}" ]]; then
            rc-update del "${core}" default || return 1
        fi
        rm -f "${initScript}" || return 1
    else
        if command -v systemctl >/dev/null 2>&1; then
            loadState=$(systemctl show -p LoadState --value "${unit}") || return 1
            if [[ -e "/etc/systemd/system/${unit}" || -L "/etc/systemd/system/${unit}" ||
                ( -n "${loadState}" && "${loadState}" != not-found ) ]]; then
                systemctl stop "${unit}" || return 1
                systemctl disable "${unit}" || return 1
                if systemctl is-active --quiet "${unit}"; then
                    echoContent red " ---> ${unit}: service is still active"
                    return 1
                fi
                # Package-owned units under /lib or /usr/lib are only disabled.
                rm -f "/etc/systemd/system/${unit}" || return 1
                systemctl daemon-reload || return 1
            fi
        elif [[ -e "/etc/systemd/system/${unit}" || -L "/etc/systemd/system/${unit}" ]]; then
            echoContent red " ---> ${unit}: systemctl is unavailable"
            return 1
        fi
    fi
    # A missing unit must not let cleanup delete files used by an orphan process.
    if pgrep -f "^/etc/v2ray-agent/${core}/${core}([[:space:]]|$)" >/dev/null 2>&1; then
        echoContent red " ---> ${core}: managed process is still running; cleanup stopped"
        return 1
    fi
    return 0
}

# Clean up old residue
cleanUp() {
    if [[ "$1" == "xrayDel" ]]; then
        removeCoreService xray || return 1
        rm -rf /etc/v2ray-agent/xray/*
    elif [[ "$1" == "singBoxDel" ]]; then
        removeCoreService sing-box || return 1
        rm -rf /etc/v2ray-agent/sing-box/conf/config.json >/dev/null 2>&1
        rm -rf /etc/v2ray-agent/sing-box/conf/config/* >/dev/null 2>&1
    fi
}

# Full installs only. Protocol additions keep existing routing and services.
reinstallCoreConfig() (
    local core=$1 mode=$2 step=$3 nginxMode=$4 root=/etc/v2ray-agent
    local oldCore=xray oldHandler=handleXray handler=handleSingBox cleanup=xrayDel
    local oldHyPort=${xrayHysteria2Port:-${singBoxHysteria2Port}} oldTuicPort=${singBoxTuicPort}
    local httpUpgrade="${nginxConfigPath:?}sing_box_VMess_HTTPUpgrade.conf"
    local files=("$root/socks5/routes.json" "$httpUpgrade")
    case "$core" in
    xray)
        oldCore=sing-box oldHandler=handleSingBox handler=handleXray cleanup=singBoxDel
        files+=("$root/xray/conf" "$root/xray/routing-policy.json" "$root/xray/hysteria2_network.json")
        ;;
    sing-box) files+=("$root/sing-box/conf/config" "$root/sing-box/conf/config.json") ;;
    *) return 1 ;;
    esac

    local backup index path oldRunning=false targetRunning=false
    backup=$(mktemp -d "$root/.reinstall.XXXXXX") || return 1
    for index in "${!files[@]}"; do
        path=${files[index]}
        if [[ -e "$path" || -L "$path" ]]; then
            cp -a "$path" "$backup/$index" || { rm -rf "$backup"; return 1; }
        fi
    done
    if [[ "$reinstallRunningCores" == *,"$oldCore",* ]] || pgrep -f "^$root/$oldCore/$oldCore([[:space:]]|$)" >/dev/null; then
        oldRunning=true
    fi
    if [[ "$reinstallRunningCores" == *,"$core",* ]] || pgrep -f "^$root/$core/$core([[:space:]]|$)" >/dev/null; then
        targetRunning=true
    fi

    restoreReinstallConfig() {
        trap - EXIT HUP INT TERM
        local failed=false
        "$handler" stop transaction || failed=true
        for index in "${!files[@]}"; do
            path=${files[index]}
            if [[ -e "$path" || -L "$path" ]]; then
                mv "$path" "$backup/failed-$index" || { failed=true; continue; }
            fi
            if [[ -e "$backup/$index" || -L "$backup/$index" ]]; then
                cp -a "$backup/$index" "$path" || failed=true
            fi
        done
        if [[ "$failed" == false ]]; then
            if [[ "$targetRunning" == true ]]; then "$handler" start transaction staged || failed=true; fi
            if [[ "$oldRunning" == true ]]; then "$oldHandler" start transaction staged || failed=true; fi
        fi
        if [[ "$failed" == true ]]; then
            echoContent red "$(socks5OutboundText '恢复失败，配置备份保留在' 'Recovery failed. Configuration backup saved in') $backup"
        else
            rm -rf "$backup"
        fi
        exit 1
    }
    trap restoreReinstallConfig EXIT
    trap 'exit 1' HUP INT TERM
    if [[ "$oldRunning" == true ]]; then "$oldHandler" stop transaction || return 1; fi
    "$handler" stop transaction || return 1
    if [[ "$core" == xray || ( "$mode" != all && "$selectCustomInstallType" != *,11,* ) ]]; then
        rm -f "$httpUpgrade" || return 1
    fi
    if [[ "$core" == xray ]]; then
        initXrayConfig "$mode" "$step" || return 1
        # The routing transaction already tested and published the complete confdir.
        handleXray start transaction staged || return 1
    else
        initSingBoxConfig "$mode" "$step" || return 1
        handleSingBox start transaction || return 1
    fi
    if [[ "$nginxMode" == start ]]; then handleNginx start || return 1; fi
    pgrep -f "^$root/$core/$core([[:space:]]|$)" >/dev/null || return 1

    # Only retire the previous service once the new installation is live.
    trap - EXIT HUP INT TERM
    rm -rf "$backup" || return 1
    cleanUp "$cleanup" || return 1
    if [[ ! -f "$root/$core/conf/06_hysteria2_inbounds.json" && ! -f "$root/$core/conf/config/06_hysteria2_inbounds.json" ]]; then
        deletePortHoppingRules hysteria2 '' '' "$oldHyPort" || return 1
    fi
    if [[ "$core" != sing-box || ! -f "$root/sing-box/conf/config/09_tuic_inbounds.json" ]]; then
        deletePortHoppingRules tuic '' '' "$oldTuicPort" || return 1
    fi
)
initVar "$1"
checkSystem
checkCPUVendor

readInstallType
readInstallProtocolType
readConfigHostPathUUID
readCustomPort
readSingBoxConfig
# -------------------------------------------------------------

#------------------------------------------------ ----------
mkdirTools() {
    mkdir -p /etc/v2ray-agent/tls
    mkdir -p /etc/v2ray-agent/subscribe_local/default
    mkdir -p /etc/v2ray-agent/subscribe_local/clashMeta

    mkdir -p /etc/v2ray-agent/subscribe_remote/default
    mkdir -p /etc/v2ray-agent/subscribe_remote/clashMeta

    mkdir -p /etc/v2ray-agent/subscribe/default
    mkdir -p /etc/v2ray-agent/subscribe/clashMetaProfiles
    mkdir -p /etc/v2ray-agent/subscribe/clashMeta

    mkdir -p /etc/v2ray-agent/subscribe/sing-box
    mkdir -p /etc/v2ray-agent/subscribe/sing-box_profiles
    mkdir -p /etc/v2ray-agent/subscribe_local/sing-box

    mkdir -p /etc/v2ray-agent/xray/conf
    mkdir -p /etc/v2ray-agent/xray/reality_scan
    mkdir -p /etc/v2ray-agent/xray/tmp
    mkdir -p /etc/systemd/system/
    mkdir -p /tmp/v2ray-agent-tls/

    mkdir -p /etc/v2ray-agent/warp

    mkdir -p /etc/v2ray-agent/sing-box/conf/config

    mkdir -p /usr/share/nginx/html/
}
# 检测root
checkRoot() {
    if [ "$(id -u)" -ne 0 ]; then
        #        sudoCMD="sudo"
        echo "Non-root user detected; sudo will be used to execute commands..."
    fi
}
# Install toolkit
installTools() {
    echoContent skyBlue "\nProgress$1/${totalProgress}: Installation tools"
    # installTools can run before menu() creates the rest of the directory tree.
    mkdir -p /etc/v2ray-agent
    touch /etc/v2ray-agent/install.log
    # Repair individual system problems in ubuntu
    if [[ "${release}" == "ubuntu" ]]; then
        dpkg --configure -a
    fi

    echoContent green " ---> Check and install updates [The new machine will be very slow. If there is no response for a long time, please stop it manually and then execute it again]"

    if [[ "${release}" != "centos" ]]; then
        ${upgrade} >/etc/v2ray-agent/install.log 2>&1
    fi

    if grep <"/etc/v2ray-agent/install.log" -q "changed"; then
        ${updateReleaseInfoChange} >/dev/null 2>&1
    fi

    if [[ "${release}" == "centos" ]]; then
        rm -rf /var/run/yum.pid
        ${installType} epel-release >/dev/null 2>&1
    fi

    if ! sudo --version >/dev/null 2>&1; then
        echoContent green " ---> Install sudo"
        ${installType} sudo >/dev/null 2>&1
    fi

    if ! wget --help >/dev/null 2>&1; then
        echoContent green " ---> Install wget"
        ${installType} wget >/dev/null 2>&1
    fi

    #    if ! command -v netfilter-persistent >/dev/null 2>&1; then
    #    if ! command -v netfilter-persistent >/dev/null 2>&1; then
    #        if [[ "${release}" != "centos" ]]; then
    #            echo "iptables-persistent iptables-persistent/autosave_v4 boolean true" | sudo debconf-set-selections
    #            echo "iptables-persistent iptables-persistent/autosave_v6 boolean true" | sudo debconf-set-selections
    #            ${installType} iptables-persistent >/dev/null 2>&1
    #        fi
    #    fi

    if ! curl --help >/dev/null 2>&1; then
        echoContent green " ---> Install curl"
        ${installType} curl >/dev/null 2>&1
    fi

    if ! unzip >/dev/null 2>&1; then
        echoContent green " ---> install unzip"
        ${installType} unzip >/dev/null 2>&1
    fi

    if ! socat -h >/dev/null 2>&1; then
        echoContent green " ---> Install socat"
        ${installType} socat >/dev/null 2>&1
    fi

    if ! tar --help >/dev/null 2>&1; then
        echoContent green " ---> Install tar"
        ${installType} tar >/dev/null 2>&1
    fi

    if ! crontab -l >/dev/null 2>&1; then
        echoContent green " ---> install crontabs"
        if [[ "${release}" == "ubuntu" || "${release}" == "debian" ]]; then
            ${installType} cron >/dev/null 2>&1
        else
            ${installType} crontabs >/dev/null 2>&1
        fi
    fi
    if ! jq --help >/dev/null 2>&1; then
        echoContent green " ---> Install jq"
        ${installType} jq >/dev/null 2>&1
    fi

    if ! command -v ld >/dev/null 2>&1; then
        echoContent green " ---> Install binutils"
        ${installType} binutils >/dev/null 2>&1
    fi

    if ! openssl help >/dev/null 2>&1; then
        echoContent green " ---> Install openssl"
        ${installType} openssl >/dev/null 2>&1
    fi

    if ! ping6 --help >/dev/null 2>&1; then
        echoContent green " ---> Install ping6"
        ${installType} inetutils-ping >/dev/null 2>&1
    fi

    if ! qrencode --help >/dev/null 2>&1; then
        echoContent green " ---> Install qrencode"
        ${installType} qrencode >/dev/null 2>&1
    fi

    if ! command -v lsb_release >/dev/null 2>&1; then
        if [[ "${release}" == "ubuntu" || "${release}" == "debian" ]]; then
            ${installType} lsb-release >/dev/null 2>&1
        elif [[ "${release}" == "centos" ]]; then
            ${installType} redhat-lsb-core >/dev/null 2>&1
        else
            ${installType} lsb-release >/dev/null 2>&1
        fi
    fi

    if ! lsof -h >/dev/null 2>&1; then
        echoContent green " ---> Install lsof"
        ${installType} lsof >/dev/null 2>&1
    fi

    if ! dig -h >/dev/null 2>&1; then
        echoContent green " ---> Install dig"
        if echo "${installType}" | grep -qw "apt"; then
            ${installType} dnsutils >/dev/null 2>&1
        elif echo "${installType}" | grep -qw "yum"; then
            ${installType} bind-utils >/dev/null 2>&1
        elif echo "${installType}" | grep -qw "apk"; then
            ${installType} bind-tools >/dev/null 2>&1
        fi
    fi

    # 检测nginx版本，并提供是否卸载的选项
    if echo "${selectCustomInstallType}" | grep -qwE ",7,|,8,|,7,8,|,12,|,7,12,"; then
        echoContent green " ---> Detected services that do not depend on Nginx, skip installation"
    else
        if ! command -v nginx >/dev/null 2>&1; then
            echoContent green " ---> Install nginx"
            installNginxTools || return 1
        else
            local nginxMajor nginxMinor
            nginxVersion=$(nginx -v 2>&1) || nginxVersion=
            read -r nginxMajor nginxMinor < <(printf '%s\n' "${nginxVersion}" | sed -nE 's@^.*nginx/([0-9]+)\.([0-9]+).*@\1 \2@p')
            if ! [[ "${nginxMajor}" =~ ^[0-9]+$ && "${nginxMinor}" =~ ^[0-9]+$ ]]; then
                echoContent yellow " ---> Unable to read Nginx version reliably; skipping version-based reinstallation"
            elif (( nginxMajor < 1 || (nginxMajor == 1 && nginxMinor < 14) )); then
                read -r -p "Read that the current Nginx version does not support gRPC, which will cause the installation to fail. Do you want to uninstall Nginx and reinstall it? [y/n]:" unInstallNginxStatus
                if [[ "${unInstallNginxStatus}" == "y" ]]; then
                    ${removeType} nginx >/dev/null 2>&1
                    echoContent yellow " ---> nginx uninstall completed"
                    echoContent green " ---> Install nginx"
                    installNginxTools >/dev/null 2>&1 || return 1
                else
                    exit 0
                fi
            fi
        fi
    fi

    #    if ! command -v semanage >/dev/null 2>&1 && [[ "${release}" == "centos" ]]; then
    #        if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" == "Enforcing" ]; then
    #            if [[ "${centosVersion}" == "7" ]]; then
    #                policyCoreUtils="policycoreutils-python"
    #            elif [[ "${centosVersion}" == "8" || "${centosVersion}" == "9" || "${centosVersion}" == "10" ]]; then
    #                policyCoreUtils="policycoreutils-python-utils"
    #            fi
    #
    #            if [[ -n "${policyCoreUtils}" ]]; then
    #                ${installType} bash-completion >/dev/null 2>&1
    #                ${installType} ${policyCoreUtils} >/dev/null 2>&1
    #            fi
    #            if [[ -n $(which semanage) ]]; then
    #                semanage port -a -t http_port_t -p tcp 31300
    #            fi
    #        fi
    #    fi

    # Detect nginx version and provide the option of uninstalling it

    if [[ "${selectCustomInstallType}" == "7" ]]; then
        echoContent green " ---> Detected services that do not depend on certificates, skip installation"
    else
        if [[ ! -d "$HOME/.acme.sh" ]] || [[ -d "$HOME/.acme.sh" && -z $(find "$HOME/.acme.sh/acme.sh") ]]; then
            echoContent green " ---> Install acme.sh"
            curl -s https://get.acme.sh | sh >/etc/v2ray-agent/tls/acme.log 2>&1

            if [[ ! -d "$HOME/.acme.sh" ]] || [[ -z $(find "$HOME/.acme.sh/acme.sh") ]]; then
                echoContent red "acme installation failed--->"
                tail -n 100 /etc/v2ray-agent/tls/acme.log
                echoContent yellow "Error troubleshooting:"
                echoContent red "1.Failed to obtain Github files. Please wait for Github to recover and try again. The recovery progress can be viewed [https://www.githubstatus.com/]"
                echoContent red "2.There is a bug in the acme.sh script, please check [https://github.com/acmesh-official/acme.sh] issues"
                echoContent red "3.For pure IPv6 machines, please set up NAT64.You can execute the following command. If it still does not work after adding the following command, please try to change to another NAT64"
                echoContent skyBlue "  sed -i \"1i\\\nameserver 2a00:1098:2b::1\\\nnameserver 2a00:1098:2c::1\\\nnameserver 2a01:4f8:c2c:123f::1\\\nnameserver 2a01:4f9:c010:3f02::1\" /etc/resolv.conf"
                exit 0
            fi
        fi
    fi

}
# 开机启动
bootStartup() {
    local serviceName=$1
    if [[ "${release}" == "alpine" ]]; then
        rc-update add "${serviceName}" default
    else
        systemctl daemon-reload
        systemctl enable "${serviceName}"
    fi
}
# Install Nginx
installNginxTools() {

    if [[ "${release}" == "debian" ]]; then
        sudo apt install gnupg2 ca-certificates lsb-release -y >/dev/null 2>&1
        echo "deb http://nginx.org/packages/mainline/debian $(lsb_release -cs) nginx" | sudo tee /etc/apt/sources.list.d/nginx.list >/dev/null 2>&1
        echo -e "Package: *\nPin: origin nginx.org\nPin: release o=nginx\nPin-Priority: 900\n" | sudo tee /etc/apt/preferences.d/99nginx >/dev/null 2>&1
        curl -o /tmp/nginx_signing.key https://nginx.org/keys/nginx_signing.key >/dev/null 2>&1
        # gpg --dry-run --quiet --import --import-options import-show /tmp/nginx_signing.key
        sudo mv /tmp/nginx_signing.key /etc/apt/trusted.gpg.d/nginx_signing.asc
        sudo apt update >/dev/null 2>&1

    elif [[ "${release}" == "ubuntu" ]]; then
        sudo apt install gnupg2 ca-certificates lsb-release -y >/dev/null 2>&1
        echo "deb http://nginx.org/packages/mainline/ubuntu $(lsb_release -cs) nginx" | sudo tee /etc/apt/sources.list.d/nginx.list >/dev/null 2>&1
        echo -e "Package: *\nPin: origin nginx.org\nPin: release o=nginx\nPin-Priority: 900\n" | sudo tee /etc/apt/preferences.d/99nginx >/dev/null 2>&1
        curl -o /tmp/nginx_signing.key https://nginx.org/keys/nginx_signing.key >/dev/null 2>&1
        # gpg --dry-run --quiet --import --import-options import-show /tmp/nginx_signing.key
        sudo mv /tmp/nginx_signing.key /etc/apt/trusted.gpg.d/nginx_signing.asc
        sudo apt update >/dev/null 2>&1

    elif [[ "${release}" == "centos" ]]; then
        ${installType} yum-utils >/dev/null 2>&1
        cat <<EOF >/etc/yum.repos.d/nginx.repo
[nginx-stable]
name=nginx stable repo
baseurl=http://nginx.org/packages/centos/\$releasever/\$basearch/
gpgcheck=1
enabled=1
gpgkey=https://nginx.org/keys/nginx_signing.key
module_hotfixes=true

[nginx-mainline]
name=nginx mainline repo
baseurl=http://nginx.org/packages/mainline/centos/\$releasever/\$basearch/
gpgcheck=1
enabled=0
gpgkey=https://nginx.org/keys/nginx_signing.key
module_hotfixes=true
EOF
        sudo yum-config-manager --enable nginx-mainline >/dev/null 2>&1
    elif [[ "${release}" == "alpine" ]]; then
        rm "${nginxConfigPath}default.conf"
    fi
    if ! ${installType} nginx >/dev/null 2>&1; then
        echoContent red " ---> Nginx installation failed"
        return 1
    fi
    bootStartup nginx || return 1
}

# Install warp
installWarp() {
    if [[ "${cpuVendor}" == "arm" ]]; then
        echoContent red " ---> The official WARP client does not support ARM architecture"
        exit 0
    fi

    ${installType} gnupg2 -y >/dev/null 2>&1
    if [[ "${release}" == "debian" ]]; then
        curl -s https://pkg.cloudflareclient.com/pubkey.gpg | sudo apt-key add - >/dev/null 2>&1
        echo "deb http://pkg.cloudflareclient.com/ $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/cloudflare-client.list >/dev/null 2>&1
        sudo apt update >/dev/null 2>&1

    elif [[ "${release}" == "ubuntu" ]]; then
        curl -s https://pkg.cloudflareclient.com/pubkey.gpg | sudo apt-key add - >/dev/null 2>&1
        echo "deb http://pkg.cloudflareclient.com/ focal main" | sudo tee /etc/apt/sources.list.d/cloudflare-client.list >/dev/null 2>&1
        sudo apt update >/dev/null 2>&1

    elif [[ "${release}" == "centos" ]]; then
        ${installType} yum-utils >/dev/null 2>&1
        sudo rpm -ivh "http://pkg.cloudflareclient.com/cloudflare-release-el${centosVersion}.rpm" >/dev/null 2>&1
    fi

    echoContent green " ---> Install WARP"
    ${installType} cloudflare-warp >/dev/null 2>&1
    if [[ -z $(which warp-cli) ]]; then
        echoContent red " ---> Failed to install WARP"
        exit 0
    fi
    systemctl enable warp-svc
    warp-cli --accept-tos register
    warp-cli --accept-tos set-mode proxy
    warp-cli --accept-tos set-proxy-port 31303
    warp-cli --accept-tos connect
    warp-cli --accept-tos enable-always-on

    local warpStatus=
    warpStatus=$(curl -s --socks5 127.0.0.1:31303 https://www.cloudflare.com/cdn-cgi/trace | grep "warp" | cut -d "=" -f 2)

    if [[ "${warpStatus}" == "on" ]]; then
        echoContent green " ---> WARP started successfully"
    fi
}

# Check the IP of the domain name through dns
checkDNSIP() {
    local domain=$1
    local dnsIP=
    ipType=4
    dnsIP=$(dig @1.1.1.1 +time=2 +short "${domain}" | grep -E "^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$")
    if [[ -z "${dnsIP}" ]]; then
        dnsIP=$(dig @8.8.8.8 +time=2 +short "${domain}" | grep -E "^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$")
    fi
    if echo "${dnsIP}" | grep -q "timed out" || [[ -z "${dnsIP}" ]]; then
        echo
        echoContent red " ---> Unable to obtain domain name IPv4 address through DNS"
        echoContent green " ---> Try to check the domain name IPv6 address"
        dnsIP=$(dig @2606:4700:4700::1111 +time=2 aaaa +short "${domain}")
        ipType=6
        if echo "${dnsIP}" | grep -q "network unreachable" || [[ -z "${dnsIP}" ]]; then
            echoContent red " ---> Unable to obtain domain name IPv6 address through DNS, exit installation"
            exit 0
        fi
    fi
    local publicIP=

    publicIP=$(getPublicIP "${ipType}")
    if [[ "${publicIP}" != "${dnsIP}" ]]; then
        echoContent red " ---> The domain name resolution IP is inconsistent with the current server IP\n"
        echoContent yellow " ---> Please check whether the domain name resolution is valid and correct"
        echoContent green " ---> Current VPS IP: ${publicIP}"
        echoContent green " ---> DNS resolution IP: ${dnsIP}"
        exit 0
    else
        echoContent green " ---> Domain name IP verification passed"
    fi
}
# Check the actual open status of the port
checkPortOpen() {
    handleSingBox stop >/dev/null 2>&1
    handleXray stop >/dev/null 2>&1

    local port=$1
    local domain=$2
    local checkPortOpenResult=
    allowPort "${port}"

    if [[ -z "${btDomain}" ]]; then

        if ! handleNginx stop; then
            echoContent red " ---> Failed to stop Nginx, aborting port check"
            return 1
        fi
    #Initialize nginx configuration
        touch ${nginxConfigPath}checkPortOpen.conf
        local listenIPv6PortConfig=

        if [[ -n $(curl -s -6 -m 4 http://www.cloudflare.com/cdn-cgi/trace | grep "ip" | cut -d "=" -f 2) ]]; then
            listenIPv6PortConfig="listen [::]:${port};"
        fi
        cat <<EOF >${nginxConfigPath}checkPortOpen.conf
server {
    listen ${port};
    ${listenIPv6PortConfig}
    server_name ${domain};
    location /checkPort {
        return 200 'fjkvymb6len';
    }
    location /ip {
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header REMOTE-HOST \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        default_type text/plain;
        return 200 \$proxy_add_x_forwarded_for;
    }
}
EOF
        if ! handleNginx start; then
            rm -f "${nginxConfigPath}checkPortOpen.conf"
            echoContent red " ---> Nginx failed to start, cannot check port; check service logs and port usage"
            return 1
        fi
        # 检查域名+端口的开放
        checkPortOpenResult=$(curl -s -m 10 "http://${domain}:${port}/checkPort")
        localIP=$(curl -s -m 10 "http://${domain}:${port}/ip")
        rm -f "${nginxConfigPath}checkPortOpen.conf"
        if ! handleNginx stop; then
            echoContent red " ---> Failed to stop the port-check service, aborting port check"
            return 1
        fi
        if [[ "${checkPortOpenResult}" == "fjkvymb6len" ]]; then
            echoContent green " ---> Detected that ${port} port is open"
        else
            echoContent green " ---> No open ${port} port detected, exit installation"
            if echo "${checkPortOpenResult}" | grep -q "cloudflare"; then
                echoContent yellow " ---> Please close the cloud and wait three minutes to try again"
            else
                if [[ -z "${checkPortOpenResult}" ]]; then
                    echoContent red " ---> Please check if there is a web firewall, such as Oracle and other cloud service providers"
                    echoContent red " ---> Check whether you have installed nginx and there are configuration conflicts. You can try DD pure system and try again"
                else
                    echoContent red " ---> Error log: ${checkPortOpenResult}, please submit feedback on this error log through issues"
                fi
            fi
            exit 0
        fi
        checkIP "${localIP}"
    fi
}

# Initialize Nginx application certificate configuration
initTLSNginxConfig() {
    if ! handleNginx stop; then
        echoContent red " ---> Failed to stop Nginx; cannot initialize TLS configuration"
        return 1
    fi
    echoContent skyBlue "\nProgress $1/${totalProgress}: Initializing Nginx application certificate configuration"
    if [[ -n "${currentHost}" && -z "${lastInstallationConfig}" ]]; then
        echo
        read -r -p "Read the last installation record. Do you want to use the domain name from the last installation? [y/n]:" historyDomainStatus
        if [[ "${historyDomainStatus}" == "y" ]]; then
            domain=${currentHost}
            echoContent yellow "\n ---> Domain name: ${domain}"
        else
            echo
            echoContent yellow "Please enter the domain name to be configured: www.v2ray-agent.com --->"
            read -r -p "domain name:" domain
        fi
    elif [[ -n "${currentHost}" && -n "${lastInstallationConfig}" ]]; then
        domain=${currentHost}
    else
        echo
        echoContent yellow "Please enter the domain name to be configured: www.v2ray-agent.com --->"
        read -r -p "domain name:" domain
    fi

    if [[ -z ${domain} ]]; then
        echoContent red "Domain name cannot be empty--->"
        initTLSNginxConfig 3 || return 1
    else
        dnsTLSDomain=$(echo "${domain}" | awk -F "." '{$1="";print $0}' | sed 's/^[[:space:]]*//' | sed 's/ /./g')
        if [[ "${selectCoreType}" == "1" ]] && xraySelectionNeedsCustomPort "${selectCustomInstallType}"; then
            customPortFunction || return 1
        fi
        # 修改配置
        if ! handleNginx stop; then
            echoContent red " ---> Failed to stop Nginx; cannot continue initializing TLS configuration"
            return 1
        fi
    fi
}

# Delete nginx default configuration
removeNginxDefaultConf() {
    if [[ -f ${nginxConfigPath}default.conf ]]; then
        if [[ "$(grep -c "server_name" <${nginxConfigPath}default.conf)" == "1" ]] && [[ "$(grep -c "server_name  localhost;" <${nginxConfigPath}default.conf)" == "1" ]]; then
            echoContent green " ---> Delete Nginx default configuration"
            rm -rf ${nginxConfigPath}default.conf >/dev/null 2>&1
        fi
    fi
}
# Modify nginx redirection configuration
updateRedirectNginxConf() {
    local redirectDomain=
    redirectDomain=${domain}:${port}

    local nginxH2Conf=
    nginxH2Conf="listen 127.0.0.1:31302 http2 so_keepalive=on proxy_protocol;"
    nginxVersion=$(nginx -v 2>&1)

    if echo "${nginxVersion}" | grep -q "1.25" && [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $3}') -gt 0 ]] || [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $2}') -gt 25 ]]; then
        nginxH2Conf="listen 127.0.0.1:31302 so_keepalive=on proxy_protocol;http2 on;"
    fi

    cat <<EOF >${nginxConfigPath}alone.conf
    server {
    		listen 127.0.0.1:31300;
    		server_name _;
    		return 403;
    }
EOF

    if echo "${selectCustomInstallType}" | grep -qE ",2,|,5," || [[ -z "${selectCustomInstallType}" ]]; then

        cat <<EOF >>${nginxConfigPath}alone.conf
server {
	${nginxH2Conf}
	server_name ${domain};
	root ${nginxStaticPath};

    set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;

	client_header_timeout 1071906480m;
    keepalive_timeout 1071906480m;

    location /${currentPath}grpc {
    	if (\$content_type !~ "application/grpc") {
    		return 404;
    	}
 		client_max_body_size 0;
		grpc_set_header X-Real-IP \$proxy_add_x_forwarded_for;
		client_body_timeout 1071906480m;
		grpc_read_timeout 1071906480m;
		grpc_pass grpc://127.0.0.1:31301;
	}

	location /${currentPath}trojangrpc {
		if (\$content_type !~ "application/grpc") {
            		return 404;
		}
 		client_max_body_size 0;
		grpc_set_header X-Real-IP \$proxy_add_x_forwarded_for;
		client_body_timeout 1071906480m;
		grpc_read_timeout 1071906480m;
		grpc_pass grpc://127.0.0.1:31304;
	}
	location / {
    }
}
EOF
    elif echo "${selectCustomInstallType}" | grep -q ",5," || [[ -z "${selectCustomInstallType}" ]]; then
        cat <<EOF >>${nginxConfigPath}alone.conf
server {
	${nginxH2Conf}

	set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;

	server_name ${domain};
	root ${nginxStaticPath};

	location /${currentPath}grpc {
		client_max_body_size 0;
		keepalive_requests 4294967296;
		client_body_timeout 1071906480m;
 		send_timeout 1071906480m;
 		lingering_close always;
 		grpc_read_timeout 1071906480m;
 		grpc_send_timeout 1071906480m;
		grpc_pass grpc://127.0.0.1:31301;
	}
	location / {
    }
}
EOF

    elif echo "${selectCustomInstallType}" | grep -q ",2," || [[ -z "${selectCustomInstallType}" ]]; then
        cat <<EOF >>${nginxConfigPath}alone.conf
server {
	${nginxH2Conf}

	set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;

    server_name ${domain};
	root ${nginxStaticPath};

	location /${currentPath}trojangrpc {
		client_max_body_size 0;
		# keepalive_time 1071906480m;
		keepalive_requests 4294967296;
		client_body_timeout 1071906480m;
 		send_timeout 1071906480m;
 		lingering_close always;
 		grpc_read_timeout 1071906480m;
 		grpc_send_timeout 1071906480m;
		grpc_pass grpc://127.0.0.1:31301;
	}
	location / {
    }
}
EOF
    else

        cat <<EOF >>${nginxConfigPath}alone.conf
server {
	${nginxH2Conf}

	set_real_ip_from 127.0.0.1;
    real_ip_header proxy_protocol;

	server_name ${domain};
	root ${nginxStaticPath};

	location / {
	}
}
EOF
    fi

    cat <<EOF >>${nginxConfigPath}alone.conf
server {
	listen 127.0.0.1:31300 proxy_protocol;
	server_name ${domain};

	set_real_ip_from 127.0.0.1;
	real_ip_header proxy_protocol;

	root ${nginxStaticPath};
	location / {
	}
}
EOF
    handleNginx stop
}
# singbox Nginx config
singBoxNginxConfig() {
    local type=$1
    local port=$2

    local nginxH2Conf=
    nginxH2Conf="listen ${port} http2 so_keepalive=on ssl;"
    nginxVersion=$(nginx -v 2>&1)

    local singBoxNginxSSL=
    singBoxNginxSSL="ssl_certificate /etc/v2ray-agent/tls/${domain}.crt;ssl_certificate_key /etc/v2ray-agent/tls/${domain}.key;"

    if echo "${nginxVersion}" | grep -q "1.25" && [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $3}') -gt 0 ]] || [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $2}') -gt 25 ]]; then
        nginxH2Conf="listen ${port} so_keepalive=on ssl;http2 on;"
    fi

    if echo "${selectCustomInstallType}" | grep -q ",11," || [[ "$1" == "all" ]]; then
        cat <<EOF >>${nginxConfigPath}sing_box_VMess_HTTPUpgrade.conf
server {
	${nginxH2Conf}

	server_name ${domain};
	root ${nginxStaticPath};
    ${singBoxNginxSSL}

    ssl_protocols              TLSv1.2 TLSv1.3;
    ssl_ciphers                TLS13_AES_128_GCM_SHA256:TLS13_AES_256_GCM_SHA384:TLS13_CHACHA20_POLY1305_SHA256:ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305;
    ssl_prefer_server_ciphers  on;

    resolver                   1.1.1.1 valid=60s;
    resolver_timeout           2s;
    client_max_body_size 100m;

    location /${currentPath} {
        if (\$http_upgrade != "websocket") {
            return 444;
        }

        proxy_pass                          http://127.0.0.1:31306;
        proxy_http_version                  1.1;
        proxy_set_header Upgrade            \$http_upgrade;
        proxy_set_header Connection         "upgrade";
        proxy_set_header X-Real-IP          \$remote_addr;
        proxy_set_header X-Forwarded-For    \$proxy_add_x_forwarded_for;
        proxy_set_header Host               \$host;
        proxy_redirect                      off;
	}
}
EOF
    fi
}

# check ip
checkIP() {
    echoContent skyBlue "\n ---> Check the domain name ip"
    local localIP=$1

    if [[ -z ${localIP} ]] || ! echo "${localIP}" | sed '1{s/[^(]*(//;s/).*//;q}' | grep -q '\.' && ! echo "${localIP}" | sed '1{s/[^(]*(//;s/).*//;q}' | grep -q ':'; then
        echoContent red "\n ---> The ip of the current domain name was not detected"
        echoContent skyBlue " ---> Please perform the following checks in order"
        echoContent yellow " --->1.Check whether the domain name is written correctly"
        echoContent yellow " --->2.Check whether the domain name dns resolution is correct"
        echoContent yellow " --->3.If the parsing is correct, please wait for the dns to take effect, which is expected to take effect within three minutes"
        echoContent yellow " --->4.If you report Nginx startup problems, please start nginx manually to check the errors. If you cannot handle it yourself, please submit issues"
        echo
        echoContent skyBlue " ---> If the above settings are correct, please reinstall a pure system and try again"

        if [[ -n ${localIP} ]]; then
            echoContent yellow " ---> Detection of abnormal return value, it is recommended to manually uninstall nginx and re-execute the script"
            echoContent red " ---> Exception result: ${localIP}"
        fi
        exit 0
    else
        if echo "${localIP}" | awk -F "[,]" '{print $2}' | grep -q "." || echo "${localIP}" | awk -F "[,]" '{print $2}' | grep -q ":"; then
            echoContent red "\n ---> Multiple IPs were detected, please confirm whether to turn off cloudflare"
            echoContent yellow " ---> Wait three minutes after closing the cloud and try again"
            echoContent yellow " ---> The detected IP is as follows: [${localIP}]"
            exit 0
        fi
        echoContent green " ---> Check that the current domain name IP is correct"
    fi
}
# Custom email
customSSLEmail() {
    if echo "$1" | grep -q "validate email"; then
        read -r -p "Whether to re-enter the email address [y/n]:" sslEmailStatus
        if [[ "${sslEmailStatus}" == "y" ]]; then
            sed '/ACCOUNT_EMAIL/d' /root/.acme.sh/account.conf >/root/.acme.sh/account.conf_tmp && mv /root/.acme.sh/account.conf_tmp /root/.acme.sh/account.conf
        else
            exit 0
        fi
    fi

    if [[ -d "/root/.acme.sh" && -f "/root/.acme.sh/account.conf" ]]; then
        if ! grep -q "ACCOUNT_EMAIL" <"/root/.acme.sh/account.conf" && ! echo "${sslType}" | grep -q "letsencrypt"; then
            read -r -p "Please enter your email address:" sslEmail
            if echo "${sslEmail}" | grep -q "@"; then
                echo "ACCOUNT_EMAIL='${sslEmail}'" >>/root/.acme.sh/account.conf
                echoContent green " ---> Added successfully"
            else
                echoContent yellow "Please re-enter the correct email format [Example: username@example.com]"
                customSSLEmail
            fi
        fi
    fi

}
# DNS API申请证书
switchDNSAPI() {
    read -r -p " Use DNS API request a certificate [ supports NAT]?[y/n]:" dnsAPIStatus
    if [[ "${dnsAPIStatus}" == "y" ]]; then
        echoContent red "\n=============================================================="
        echoContent yellow "1.cloudflare[ Default ]"
        echoContent yellow "2.aliyun"
        echoContent red "=============================================================="
        read -r -p " Select [ Enter ] Use default :" selectDNSAPIType
        case ${selectDNSAPIType} in
        1)
            dnsAPIType="cloudflare"
            ;;
        2)
            dnsAPIType="aliyun"
            ;;
        *)
            dnsAPIType="cloudflare"
            ;;
        esac
        initDNSAPIConfig "${dnsAPIType}"
    fi
}
# 初始化dns配置
initDNSAPIConfig() {
    if [[ "$1" == "cloudflare" ]]; then
        echoContent yellow "\n CF_Token configuration guide : https://www.v2ray-agent.com/archives/1701160377972\n"
        read -r -p " Enter API Token:" cfAPIToken
        if [[ -z "${cfAPIToken}" ]]; then
            echoContent red " ---> Input is empty , Enter again "
            initDNSAPIConfig "$1"
        else
            echo
            if ! echo "${dnsTLSDomain}" | grep -q "\." || [[ -z $(echo "${dnsTLSDomain}" | awk -F "[.]" '{print $1}') ]]; then
                echoContent green " ---> Wildcard certificates are not supported for this domain , Use this format [xx.xx.xx]"
                exit 0
            fi
            read -r -p " Use *.${dnsTLSDomain} using API request a wildcard certificate ?[y/n]:" dnsAPIStatus
        fi
    elif [[ "$1" == "aliyun" ]]; then
        read -r -p " Enter Ali Key:" aliKey
        read -r -p " Enter Ali Secret:" aliSecret
        if [[ -z "${aliKey}" || -z "${aliSecret}" ]]; then
            echoContent red " ---> Input is empty , Enter again "
            initDNSAPIConfig "$1"
        else
            echo
            if ! echo "${dnsTLSDomain}" | grep -q "\." || [[ -z $(echo "${dnsTLSDomain}" | awk -F "[.]" '{print $1}') ]]; then
                echoContent green " ---> Wildcard certificates are not supported for this domain , Use this format [xx.xx.xx]"
                exit 0
            fi
            read -r -p " Use *.${dnsTLSDomain} using API request a wildcard certificate ?[y/n]:" dnsAPIStatus
        fi
    fi
}
#Select ssl installation type
switchSSLType() {
    if [[ -z "${sslType}" ]]; then
        echoContent red "\n=============================================================="
        echoContent yellow "1.letsencrypt[default]"
        echoContent yellow "2.zerossl"
        echoContent yellow "3.buypass[Does not support DNS application]"
        echoContent red "=============================================================="
        read -r -p "Please select [Enter] to use the default:" selectSSLType
        case ${selectSSLType} in
        1)
            sslType="letsencrypt"
            ;;
        2)
            sslType="zerossl"
            ;;
        3)
            sslType="buypass"
            ;;
        *)
            sslType="letsencrypt"
            ;;
        esac
        if [[ -n "${dnsAPIType}" && "${sslType}" == "buypass" ]]; then
            echoContent red " ---> buypass does not support API request a certificate "
            exit 0
        fi
        echo "${sslType}" >/etc/v2ray-agent/tls/ssl_type
    fi
}

#Select acme installation certificate method
selectAcmeInstallSSL() {
    acmeInstallSSL

    readAcmeTLS
}

# Install SSL certificate
acmeInstallSSL() {
    local dnsAPIDomain="${tlsDomain}"
    local -a dnsAPIExtraDomain=(-d "${dnsTLSDomain}")
    local -a sslOptions=()
    [[ "${ipType}" != 6 ]] || sslOptions+=(--listen-v6)
    if [[ "${dnsAPIStatus}" == "y" ]]; then
        dnsAPIDomain="*.${dnsTLSDomain}"
    else
        # 用户选择不使用通配符时，只为自己输入的子域申请证书，
        # 避免脚本追加根域 -d ${dnsTLSDomain} 导致根域不属于自己（例如 dpdns.org 等公共后缀）时签发失败
        dnsAPIExtraDomain=()
    fi

    if [[ "${dnsAPIType}" == "cloudflare" ]]; then
        echoContent green " ---> DNS API Generating a certificate "
        sudo CF_Token="${cfAPIToken}" "$HOME/.acme.sh/acme.sh" --issue -d "${dnsAPIDomain}" "${dnsAPIExtraDomain[@]}" --dns dns_cf -k ec-384 --server "${sslType}" "${sslOptions[@]}" 2>&1 | tee -a /etc/v2ray-agent/tls/acme.log >/dev/null
    elif [[ "${dnsAPIType}" == "aliyun" ]]; then
        echoContent green " ---> DNS API Generating a certificate "
        sudo Ali_Key="${aliKey}" Ali_Secret="${aliSecret}" "$HOME/.acme.sh/acme.sh" --issue -d "${dnsAPIDomain}" "${dnsAPIExtraDomain[@]}" --dns dns_ali -k ec-384 --server "${sslType}" "${sslOptions[@]}" 2>&1 | tee -a /etc/v2ray-agent/tls/acme.log >/dev/null
    else
        echoContent green " ---> Generating certificate"
        sudo "$HOME/.acme.sh/acme.sh" --issue -d "${tlsDomain}" --standalone -k ec-384 --server "${sslType}" "${sslOptions[@]}" 2>&1 | tee -a /etc/v2ray-agent/tls/acme.log >/dev/null
    fi
}
# Custom port
customPortFunction() {
    local historyCustomPortStatus=
    if [[ -n "${customPort}" || -n "${currentPort}" ]]; then
        echo
        if [[ -z "${lastInstallationConfig}" ]]; then
            read -r -p "Read the port from the last installation. Do you want to use the port from the last installation? [y/n]:" historyCustomPortStatus
            if [[ "${historyCustomPortStatus}" == "y" ]]; then
                port=${currentPort}
                echoContent yellow "\n ---> Port: ${port}"
            fi
        elif [[ -n "${lastInstallationConfig}" ]]; then
            port=${currentPort}
        fi
    fi
    if [[ -z "${currentPort}" ]] || [[ "${historyCustomPortStatus}" != "y" ]]; then
        echo
        if [[ -n "${btDomain}" ]]; then
            echoContent yellow "Please enter the port [cannot be the same as the BT Panel port, press Enter to be random]"
            read -r -p "port:" port
            if [[ -z "${port}" ]]; then
                port=$((RANDOM % 20001 + 10000))
            fi
        else
            echo
            echoContent yellow "Please enter the port [default: 443], you can customize the port [press Enter to use the default]"
            read -r -p "port:" port
            if [[ -z "${port}" ]]; then
                port=443
            fi
            if [[ "${port}" == "${xrayVLESSRealityPort}" ]]; then
                handleXray stop
            fi
        fi

        if [[ -n "${port}" ]]; then
            if ((port >= 1 && port <= 65535)); then
                allowPort "${port}"
                echoContent yellow "\n ---> Port: ${port}"
                if [[ -z "${btDomain}" ]]; then
                    checkDNSIP "${domain}"
                    removeNginxDefaultConf
                    checkPortOpen "${port}" "${domain}" || return 1
                fi
            else
                echoContent red " ---> Port input error"
                exit 0
            fi
        else
            echoContent red " ---> Port cannot be empty"
            exit 0
        fi
    fi
}

# Check whether the port is occupied
checkPort() {
    if [[ -n "$1" ]] && lsof -i "tcp:$1" | grep -q LISTEN; then
        echoContent red "\n ---> $1 port is occupied, please close it manually and install\n"
        lsof -i "tcp:$1" | grep LISTEN
        [[ "${2:-}" == "transaction" ]] && return 1
        exit 0
    fi
}

# Install TLS
installTLS() {
    echoContent skyBlue "\nProgress$1/${totalProgress}: Apply for TLS certificate\n"
    readAcmeTLS
    local tlsDomain=${domain}

    # 安装tls
    if [[ -f "/etc/v2ray-agent/tls/${tlsDomain}.crt" && -f "/etc/v2ray-agent/tls/${tlsDomain}.key" && -n $(cat "/etc/v2ray-agent/tls/${tlsDomain}.crt") ]] || [[ -d "$HOME/.acme.sh/${tlsDomain}_ecc" && -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.key" && -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.cer" ]] || [[ "${installedDNSAPIStatus}" == "true" ]]; then
        echoContent green " ---> Certificate detected"
        renewalTLS

        if [[ -z $(find /etc/v2ray-agent/tls/ -name "${tlsDomain}.crt") ]] || [[ -z $(find /etc/v2ray-agent/tls/ -name "${tlsDomain}.key") ]] || [[ -z $(cat "/etc/v2ray-agent/tls/${tlsDomain}.crt") ]]; then
            if [[ "${installedDNSAPIStatus}" == "true" ]]; then
                sudo "$HOME/.acme.sh/acme.sh" --installcert -d "*.${dnsTLSDomain}" --fullchainpath "/etc/v2ray-agent/tls/${tlsDomain}.crt" --keypath "/etc/v2ray-agent/tls/${tlsDomain}.key" --ecc >/dev/null
            else
                sudo "$HOME/.acme.sh/acme.sh" --installcert -d "${tlsDomain}" --fullchainpath "/etc/v2ray-agent/tls/${tlsDomain}.crt" --keypath "/etc/v2ray-agent/tls/${tlsDomain}.key" --ecc >/dev/null
            fi

        else
            if [[ -d "$HOME/.acme.sh/${tlsDomain}_ecc" && -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.key" && -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.cer" ]] || [[ "${installedDNSAPIStatus}" == "true" ]]; then
                if [[ -z "${lastInstallationConfig}" ]]; then
                    echoContent yellow " ---> If the certificate has not expired or is customized, please select [n]\n"
                    read -r -p "Reinstall? [y/n]:" reInstallStatus
                    if [[ "${reInstallStatus}" == "y" ]]; then
                        rm -rf /etc/v2ray-agent/tls/*
                        installTLS "$1"
                    fi
                fi
            fi
        fi

    elif [[ -d "$HOME/.acme.sh" ]] && [[ ! -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.cer" || ! -f "$HOME/.acme.sh/${tlsDomain}_ecc/${tlsDomain}.key" ]]; then
        switchDNSAPI
        if [[ -z "${dnsAPIType}" ]]; then
            echoContent yellow "\n ---> Do not use API request a certificate "
            echoContent green " ---> Install TLS certificate, need to rely on port 80"
            allowPort 80
        fi

        switchSSLType
        customSSLEmail
        selectAcmeInstallSSL

        if [[ "${installedDNSAPIStatus}" == "true" ]]; then
            sudo "$HOME/.acme.sh/acme.sh" --installcert -d "*.${dnsTLSDomain}" --fullchainpath "/etc/v2ray-agent/tls/${tlsDomain}.crt" --keypath "/etc/v2ray-agent/tls/${tlsDomain}.key" --ecc >/dev/null
        else
            sudo "$HOME/.acme.sh/acme.sh" --installcert -d "${tlsDomain}" --fullchainpath "/etc/v2ray-agent/tls/${tlsDomain}.crt" --keypath "/etc/v2ray-agent/tls/${tlsDomain}.key" --ecc >/dev/null
        fi

        if [[ ! -f "/etc/v2ray-agent/tls/${tlsDomain}.crt" || ! -f "/etc/v2ray-agent/tls/${tlsDomain}.key" ]] || [[ -z $(cat "/etc/v2ray-agent/tls/${tlsDomain}.key") || -z $(cat "/etc/v2ray-agent/tls/${tlsDomain}.crt") ]]; then
            tail -n 10 /etc/v2ray-agent/tls/acme.log
            if [[ ${installTLSCount} == "1" ]]; then
                echoContent red " ---> TLS installation failed, please check the acme log"
                exit 0
            fi

            installTLSCount=1
            echo

            if tail -n 10 /etc/v2ray-agent/tls/acme.log | grep -q "Could not validate email address as valid"; then
                echoContent red " ---> The email cannot pass SSL vendor verification, please re-enter"
                echo
                customSSLEmail "validate email"
                installTLS "$1"
            else
                installTLS "$1"
            fi
        fi

        echoContent green " ---> TLS generated successfully"
    else
        echoContent yellow " ---> acme.sh is not installed"
        exit 0
    fi
}

#Initialize random string
initRandomPath() {
    local chars="abcdefghijklmnopqrtuxyz"
    local initCustomPath=
    for i in {1..4}; do
        echo "${i}" >/dev/null
        initCustomPath+="${chars:RANDOM%${#chars}:1}"
    done
    customPath=${initCustomPath}
}

# Custom/random path
randomPathFunction() {
    if [[ -n $1 ]]; then
        echoContent skyBlue "\nProgress$1/${totalProgress}: Generate random path"
    else
        echoContent skyBlue " Generate a random path "
    fi

    if [[ -n "${currentPath}" && -z "${lastInstallationConfig}" ]]; then
        echo
        read -r -p "Read the last installation record. Do you want to use the path from the last installation? [y/n]:" historyPathStatus
        echo
    elif [[ -n "${currentPath}" && -n "${lastInstallationConfig}" ]]; then
        historyPathStatus="y"
    fi

    if [[ "${historyPathStatus}" == "y" ]]; then
        customPath=${currentPath}
        echoContent green " ---> Used successfully\n"
    else
        echoContent yellow "Please enter a custom path [eg: alone], no slash required, [Enter] random path"
        read -r -p 'path:' customPath
        if [[ -z "${customPath}" ]]; then
            initRandomPath
            currentPath=${customPath}
        else
            if [[ "${customPath: -2}" == "ws" ]]; then
                echo
                echoContent red " ---> The custom path cannot end with ws, otherwise the splitting path cannot be distinguished"
                randomPathFunction "$1"
            else
                currentPath=${customPath}
            fi
        fi
    fi
    echoContent yellow "\n path:${currentPath}"
    echoContent skyBlue "\n----------------------------"
}
# 随机数
randomNum() {
    if [[ "${release}" == "alpine" ]]; then
        local ranNum=
        ranNum="$(shuf -i "$1"-"$2" -n 1)"
        echo "${ranNum}"
    else
        echo $((RANDOM % $2 + $1))
    fi
}
# Nginx disguise blog
nginxBlog() {
    if [[ -n "$1" ]]; then
        echoContent skyBlue "\nProgress$1/${totalProgress}: Add fake site"
    else
        echoContent yellow "\n Add a cover website "
    fi

    if [[ -d "${nginxStaticPath}" && -f "${nginxStaticPath}/check" ]]; then
        echo
        if [[ -z "${lastInstallationConfig}" ]]; then
            read -r -p "Detected installation of fake site, do you need to reinstall [y/n]:" nginxBlogInstallStatus
        else
            nginxBlogInstallStatus="n"
        fi

        if [[ "${nginxBlogInstallStatus}" == "y" ]]; then
            rm -rf "${nginxStaticPath}*"
            #  randomNum=$((RANDOM % 6 + 1))
            randomNum=$(randomNum 1 9)
            if [[ "${release}" == "alpine" ]]; then
                wget -q -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${randomNum}.zip"
            else
                wget -q "${wgetShowProgressStatus}" -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${randomNum}.zip"
            fi

            unzip -o "${nginxStaticPath}html${randomNum}.zip" -d "${nginxStaticPath}" >/dev/null
            rm -f "${nginxStaticPath}html${randomNum}.zip*"
            echoContent green " ---> Added fake site successfully"
        fi
    else
        randomNum=$(randomNum 1 9)
        #        randomNum=$((RANDOM % 6 + 1))
        rm -rf "${nginxStaticPath}*"

        if [[ "${release}" == "alpine" ]]; then
            wget -q -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${randomNum}.zip"
        else
            wget -q "${wgetShowProgressStatus}" -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${randomNum}.zip"
        fi

        unzip -o "${nginxStaticPath}html${randomNum}.zip" -d "${nginxStaticPath}" >/dev/null
        rm -f "${nginxStaticPath}html${randomNum}.zip*"
        echoContent green " ---> Added fake site successfully"
    fi

}

# Modify http_port_t port
updateSELinuxHTTPPortT() {

    $(find /usr/bin /usr/sbin | grep -w journalctl) -xe >/etc/v2ray-agent/nginx_error.log 2>&1

    if find /usr/bin /usr/sbin | grep -q -w semanage && find /usr/bin /usr/sbin | grep -q -w getenforce && grep -E "31300|31302" </etc/v2ray-agent/nginx_error.log | grep -q "Permission denied"; then
        echoContent red " ---> Check if the SELinux port is open"
        if ! $(find /usr/bin /usr/sbin | grep -w semanage) port -l | grep http_port | grep -q 31300; then
            $(find /usr/bin /usr/sbin | grep -w semanage) port -a -t http_port_t -p tcp 31300
            echoContent green " ---> http_port_t 31300 port opened successfully"
        fi

        if ! $(find /usr/bin /usr/sbin | grep -w semanage) port -l | grep http_port | grep -q 31302; then
            $(find /usr/bin /usr/sbin | grep -w semanage) port -a -t http_port_t -p tcp 31302
            echoContent green " ---> http_port_t 31302 port opened successfully"
        fi
        return 0

    else
        return 1
    fi
}

# Check whether the Nginx service is running
isNginxRunning() {
    if [[ "${release}" == "alpine" ]]; then
        rc-service nginx status >/dev/null 2>&1
    else
        systemctl is-active --quiet nginx
    fi
}

#Operation Nginx
handleNginx() {
    local -a nginxStart nginxStop nginxStatus
    if [[ "${release}" == "alpine" ]]; then
        nginxStart=(rc-service nginx start)
        nginxStop=(rc-service nginx stop)
        nginxStatus=(rc-service nginx status)
    else
        nginxStart=(systemctl start nginx)
        nginxStop=(systemctl stop nginx)
        nginxStatus=(systemctl is-active --quiet nginx)
    fi

    if [[ "$1" == "start" ]]; then
        if echo "${selectCustomInstallType}" | grep -qwE ",7,|,8,|,7,8,"; then
            return 0
        fi
        if "${nginxStatus[@]}" >/dev/null 2>&1; then
            return 0
        fi

        local startResult=0
        "${nginxStart[@]}" 2>/etc/v2ray-agent/nginx_error.log || startResult=$?
        if [[ "${startResult}" -ne 0 ]] || ! "${nginxStatus[@]}" >/dev/null 2>&1; then
            if [[ "${release}" != "alpine" ]] && updateSELinuxHTTPPortT; then
                startResult=0
                "${nginxStart[@]}" 2>/etc/v2ray-agent/nginx_error.log || startResult=$?
            fi
            if [[ "${startResult}" -ne 0 ]] || ! "${nginxStatus[@]}" >/dev/null 2>&1; then
                echoContent red " ---> Nginx failed to start, check service logs and port usage"
                cat /etc/v2ray-agent/nginx_error.log
                nginx -t || true
                return 1
            fi
        fi
        echoContent green " ---> Nginx started successfully"
    elif [[ "$1" == "stop" ]]; then
        if ! "${nginxStatus[@]}" >/dev/null 2>&1; then
            return 0
        fi
        if ! "${nginxStop[@]}"; then
            echoContent red " ---> Nginx failed to stop, check the host service status"
            return 1
        fi
        if "${nginxStatus[@]}" >/dev/null 2>&1; then
            echoContent red " ---> Nginx is still running, check the host service status"
            return 1
        fi
        echoContent green " ---> Nginx closed successfully"
    else
        return 2
    fi
}

# Scheduled task to update tls certificate
installCronTLS() {
    if [[ -z "${btDomain}" ]]; then
        echoContent skyBlue "\nProgress$1/${totalProgress}: Add scheduled maintenance certificate"
        crontab -l >/etc/v2ray-agent/backup_crontab.cron
        local historyCrontab
        historyCrontab=$(sed '/v2ray-agent/d;/acme.sh/d' /etc/v2ray-agent/backup_crontab.cron)
        echo "${historyCrontab}" >/etc/v2ray-agent/backup_crontab.cron
        echo "30 1 * * * /bin/bash /etc/v2ray-agent/install.sh RenewTLS >> /etc/v2ray-agent/crontab_tls.log 2>&1" >>/etc/v2ray-agent/backup_crontab.cron
        crontab /etc/v2ray-agent/backup_crontab.cron
        echoContent green "\n ---> Add scheduled maintenance certificate successfully"
    fi
}
# Scheduled tasks update geo files
installCronUpdateGeo() {
    if [[ "${coreInstallType}" == "1" ]]; then
        if crontab -l | grep -q "UpdateGeo"; then
            echoContent red "\n ---> The automatic update scheduled task has been added, please do not add it repeatedly"
            exit 0
        fi
        echoContent skyBlue "\nProgress 1/1: Add regularly updated geo files"
        crontab -l >/etc/v2ray-agent/backup_crontab.cron
        echo "35 1 * * * /bin/bash /etc/v2ray-agent/install.sh UpdateGeo >> /etc/v2ray-agent/crontab_tls.log 2>&1" >>/etc/v2ray-agent/backup_crontab.cron
        crontab /etc/v2ray-agent/backup_crontab.cron
        echoContent green "\n ---> Adding scheduled update geo file successfully"
    fi
}

# Update certificate
renewalTLS() {
    if [[ "${currentInstallProtocolType}" == ",20," ]]; then
        echoContent yellow " ---> Only SOCKS5 inbound is installed; use the SOCKS5 inbound menu"
        return 1
    fi

    if [[ -n $1 ]]; then
        echoContent skyBlue "\nProgress$1/1: Update certificate"
    fi
    local domain=${currentHost}
    if [[ -z "${currentHost}" && -n "${tlsDomain}" ]]; then
        domain=${tlsDomain}
    fi
    readAcmeTLS

    local acmeCertPath=
    local acmeInstallDomain="${domain}"
    if [[ -s "$HOME/.acme.sh/${domain}_ecc/${domain}.cer" && -s "$HOME/.acme.sh/${domain}_ecc/${domain}.key" ]]; then
        acmeCertPath="$HOME/.acme.sh/${domain}_ecc/${domain}.cer"
    elif [[ "${installedDNSAPIStatus}" == "true" ]]; then
        acmeCertPath=$(compgen -G "$HOME/.acme.sh/*${dnsTLSDomain}_ecc/*${dnsTLSDomain}.cer" | head -n 1)
        acmeInstallDomain="*.${dnsTLSDomain}"
    fi

    if [[ -z "${acmeCertPath}" || ! -s "${acmeCertPath}" ]]; then
        if [[ -s "/etc/v2ray-agent/tls/${domain}.crt" && -s "/etc/v2ray-agent/tls/${domain}.key" ]]; then
            echoContent yellow " ---> A custom certificate was detected, cannot execute renew operation."
        else
            echoContent red " ---> Not installed"
        fi
        return 0
    fi

    local certPath="/etc/v2ray-agent/tls/${domain}.crt"
    if [[ ! -s "${certPath}" ]]; then
        certPath=${acmeCertPath}
    fi

    local notAfter
    if ! notAfter=$(openssl x509 -in "${certPath}" -noout -enddate 2>/dev/null); then
        echoContent red " ---> Unable to read the certificate expiration time"
        return 1
    fi
    notAfter=${notAfter#notAfter=}
    if [[ -z "${notAfter}" ]]; then
        echoContent red " ---> Unable to parse the certificate expiration time"
        return 1
    fi

    local expiryTime
    if ! expiryTime=$(date +%s -d "${notAfter}" 2>/dev/null); then
        echoContent red " ---> Unable to parse the certificate expiration time"
        return 1
    fi
    local currentTime
    currentTime=$(date +%s)
    local remainingSeconds=$((expiryTime - currentTime))
    local remainingDays
    local tlsStatus
    if (( remainingSeconds <= 0 )); then
        remainingDays=0
        tlsStatus="Expired"
    else
        remainingDays=$(( (remainingSeconds + 86399) / 86400 ))
        tlsStatus=${remainingDays}
    fi

    echoContent skyBlue " ---> Certificate check date:$(date "+%F %H:%M:%S")"
    echoContent skyBlue " ---> Certificate expiration time:$(date -d @"${expiryTime}" +"%F %H:%M:%S")"
    echoContent skyBlue " ---> Certificate days remaining:${tlsStatus}"

    if (( remainingSeconds > sslRenewalThresholdDays * 86400 )); then
        echoContent green " ---> The certificate is valid"
        return 0
    fi

    echoContent yellow " ---> Certificate is within the ${sslRenewalThresholdDays}-day renewal window, starting renewal"
    handleNginx stop || return 1

    if [[ "${coreInstallType}" == "1" ]]; then
        handleXray stop
    elif [[ "${coreInstallType}" == "2" ]]; then
        handleSingBox stop
    fi

    local renewalSuccess=false
    if sudo "$HOME/.acme.sh/acme.sh" --cron --home "$HOME/.acme.sh" &&
        sudo "$HOME/.acme.sh/acme.sh" --installcert -d "${acmeInstallDomain}" --fullchainpath "/etc/v2ray-agent/tls/${domain}.crt" --keypath "/etc/v2ray-agent/tls/${domain}.key" --ecc; then
        local newExpiry
        local newNotAfter
        if newNotAfter=$(openssl x509 -in "/etc/v2ray-agent/tls/${domain}.crt" -noout -enddate 2>/dev/null); then
            newNotAfter=${newNotAfter#notAfter=}
            if newExpiry=$(date +%s -d "${newNotAfter}" 2>/dev/null) && (( newExpiry > currentTime && newExpiry > expiryTime )); then
                renewalSuccess=true
                echoContent green " ---> Certificate renewal succeeded, new expiration time:$(date -d @"${newExpiry}" +"%F %H:%M:%S")"
            fi
        fi
    fi

    if [[ "${renewalSuccess}" != "true" ]]; then
        echoContent red " ---> Certificate renewal failed; the next scheduled task will retry"
        if [[ "${coreInstallType}" == "1" ]]; then
            handleXray start
        elif [[ "${coreInstallType}" == "2" ]]; then
            handleSingBox start
        fi
        handleNginx start || return 1
        return 1
    fi

    reloadCore
    handleNginx start || return 1
    return 0
}

# 安装 sing-box
installCoreRelease() (
    local core=$1 version=$2 coreDir archive binary tmpDir
    local -a wgetArgs=(-q)
    [[ "${version}" =~ ^v[0-9][A-Za-z0-9._-]*$ ]] || {
        echoContent red " ---> Unable to read a valid core version; keeping the installed binary"
        return 1
    }
    coreDir="/etc/v2ray-agent/${core}"
    mkdir -p "${coreDir}" || return 1
    tmpDir=$(mktemp -d "${coreDir}/.release.XXXXXX") || return 1
    trap 'rm -rf "${tmpDir}"' EXIT
    if [[ "${release}" != alpine && -n "${wgetShowProgressStatus}" ]]; then
        wgetArgs+=("${wgetShowProgressStatus}")
    fi
    if [[ "${core}" == sing-box ]]; then
        archive="sing-box-${version#v}${singBoxCoreCPUVendor}"
        wget "${wgetArgs[@]}" -O "${tmpDir}/archive.tar.gz" \
            "https://github.com/SagerNet/sing-box/releases/download/${version}/${archive}.tar.gz" &&
            tar -xzf "${tmpDir}/archive.tar.gz" -C "${tmpDir}" || return 1
        binary="${tmpDir}/${archive}/sing-box"
        [[ -s "${binary}" ]] && chmod 755 "${binary}" && "${binary}" version >/dev/null 2>&1 || return 1
    elif [[ "${core}" == xray ]]; then
        wget "${wgetArgs[@]}" -O "${tmpDir}/archive.zip" \
            "https://github.com/XTLS/Xray-core/releases/download/${version}/${xrayCoreCPUVendor}.zip" &&
            unzip -oq "${tmpDir}/archive.zip" -d "${tmpDir}" || return 1
        binary="${tmpDir}/xray"
        [[ -s "${binary}" ]] && chmod 755 "${binary}" && "${binary}" --version >/dev/null 2>&1 || return 1
    else
        return 1
    fi
    mv -f "${binary}" "${coreDir}/${core}"
)

installSingBox() {
    readInstallType
    echoContent skyBlue "\n Progress $1/${totalProgress} : Install sing-box"

    if [[ ! -f "/etc/v2ray-agent/sing-box/sing-box" ]]; then

        if [[ "${prereleaseStatus}" == "true" ]]; then
            version=$(curl -s "https://api.github.com/repos/SagerNet/sing-box/releases?per_page=20" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            version=$(curl -s https://api.github.com/repos/SagerNet/sing-box/releases/latest | jq -r .tag_name)
        fi

        echoContent green " ---> Latest version :${version}"

        installCoreRelease sing-box "${version}" || return 1
    else
        echoContent green " ---> Current version :v$(/etc/v2ray-agent/sing-box/sing-box version | grep "sing-box version" | awk '{print $3}')"

        if [[ "${prereleaseStatus}" == "true" ]]; then
            version=$(curl -s "https://api.github.com/repos/SagerNet/sing-box/releases?per_page=20" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            version=$(curl -s https://api.github.com/repos/SagerNet/sing-box/releases/latest | jq -r .tag_name)
        fi

        echoContent green " ---> Latest version :${version}"

        if [[ -z "${lastInstallationConfig}" ]]; then
            read -r -p " Update 、 Upgrade ?[y/n]:" reInstallSingBoxStatus
            if [[ "${reInstallSingBoxStatus}" == "y" ]]; then
                installCoreRelease sing-box "${version}" || return 1
            fi
        fi
    fi

}

# Check wget showProgress
checkWgetShowProgress() {
    if [[ "${release}" != "alpine" ]]; then
        if find /usr/bin /usr/sbin | grep -q "/wget" && wget --help | grep -q show-progress; then
            wgetShowProgressStatus="--show-progress"
        fi
    fi
}
# Install xray
installXray() {
    readInstallType
    local prereleaseStatus=false
    if [[ "$2" == "true" ]]; then
        prereleaseStatus=true
    fi

    echoContent skyBlue "\nProgress$1/${totalProgress}: Install Xray"

    if [[ ! -f "/etc/v2ray-agent/xray/xray" ]]; then
        if [[ "${prereleaseStatus}" == "true" ]]; then
            version=$(curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=5" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            version=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r .tag_name)
        fi
        echoContent green " ---> Xray-core version:${version}"
        installCoreRelease xray "${version}" || return 1
        updateGeoSite false /etc/v2ray-agent/xray/ || return 1
    elif [[ "${3:-}" == force ]]; then
        if [[ "${prereleaseStatus}" == "true" ]]; then
            version=$(curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=5" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            version=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r .tag_name)
        fi

        echoContent green " ---> Xray-core version:${version}"
        installCoreRelease xray "${version}" || return 1
        updateGeoSite false /etc/v2ray-agent/xray/ || return 1
    else
        if [[ -z "${lastInstallationConfig}" ]]; then
            echoContent green " ---> Xray-core version:$(/etc/v2ray-agent/xray/xray --version | awk '{print $2}' | head -1)"
            read -r -p "Would you like to update or upgrade? [y/n]:" reInstallXrayStatus
            if [[ "${reInstallXrayStatus}" == "y" ]]; then
                installXray "$1" "$2" force || return 1
            fi
        fi
    fi
}

# xray version management
xrayVersionManageMenu() {
    echoContent skyBlue "\nProgress$1/${totalProgress}: Xray version management"
    if [[ "${coreInstallType}" != "1" ]]; then
        echoContent red " ---> The installation directory is not detected, please execute the script to install the content"
        exit 0
    fi
    echoContent red "\n=============================================================="
    echoContent yellow "1.Upgrade Xray-core"
    echoContent yellow "2.Upgrade Xray-core preview version"
    echoContent yellow "3.Fallback Xray-core"
    echoContent yellow "4.Close Xray-core"
    echoContent yellow "5.Open Xray-core"
    echoContent yellow "6.Restart Xray-core"
    echoContent yellow "7.Update geosite, geoip"
    echoContent yellow "8.Set up automatic update of geo files [updated every morning]"
    echoContent yellow "9. View logs "
    echoContent red "=============================================================="
    read -r -p "Please select:" selectXrayType
    if [[ "${selectXrayType}" == "1" ]]; then
        prereleaseStatus=false
        updateXray
    elif [[ "${selectXrayType}" == "2" ]]; then
        prereleaseStatus=true
        updateXray
    elif [[ "${selectXrayType}" == "3" ]]; then
        echoContent yellow "\n1.Only the last five versions can be rolled back"
        echoContent yellow "2.There is no guarantee that it will be able to be used normally after the rollback"
        echoContent yellow "3.If the rolled-back version does not support the current config, it will be unable to connect, so operate with caution"
        echoContent skyBlue "------------------------Version-------------------------------"
        curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=50" | jq -r '.[] | select(.prerelease == false and .draft == false) | .tag_name' | head -5 | awk '{print ""NR""":"$0}'
        echoContent skyBlue "--------------------------------------------------------------"
        read -r -p "Please enter the version you want to roll back:" selectXrayVersionType
        version=$(curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=50" | jq -r '.[] | select(.prerelease == false and .draft == false) | .tag_name' | head -5 | awk '{print ""NR""":"$0}' | grep "${selectXrayVersionType}:" | awk -F "[:]" '{print $2}')
        if [[ -n "${version}" ]]; then
            updateXray "${version}"
        else
            echoContent red "\n ---> Incorrect input, please re-enter"
            xrayVersionManageMenu 1
        fi
    elif [[ "${selectXrayType}" == "4" ]]; then
        handleXray stop
    elif [[ "${selectXrayType}" == "5" ]]; then
        handleXray start
    elif [[ "${selectXrayType}" == "6" ]]; then
        reloadCore
    elif [[ "${selectXrayType}" == "7" ]]; then
        updateGeoSite
    elif [[ "${selectXrayType}" == "8" ]]; then
        installCronUpdateGeo
    elif [[ "${selectXrayType}" == "9" ]]; then
        checkLog 1
    fi
}

# Update geosite
updateGeoSite() {
    echoContent yellow "\nSource https://github.com/Loyalsoldier/v2ray-rules-dat"

    local version
    version=$(curl -s https://api.github.com/repos/Loyalsoldier/v2ray-rules-dat/releases?per_page=1 | jq -r '.[]|.tag_name')
    echoContent skyBlue "------------------------Version-------------------------------"
    echo "version:${version}"
    local geoDir="${2:-${configPath}../}"
    local downloadStatus=0
    local geoTempDir
    geoTempDir=$(mktemp -d "${TMPDIR:-/tmp}/v2ray-agent-geo.XXXXXX") || return 1
    if [[ "${release}" == "alpine" ]]; then
        wget -c -q -P "${geoTempDir}" "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/download/${version}/geosite.dat" &&
            wget -c -q -P "${geoTempDir}" "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/download/${version}/geoip.dat" || downloadStatus=1
    else
        wget -c -q "${wgetShowProgressStatus}" -P "${geoTempDir}" "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/download/${version}/geosite.dat" &&
            wget -c -q "${wgetShowProgressStatus}" -P "${geoTempDir}" "https://github.com/Loyalsoldier/v2ray-rules-dat/releases/download/${version}/geoip.dat" || downloadStatus=1
    fi
    if [[ "${downloadStatus}" != 0 || ! -s "${geoTempDir}/geosite.dat" || ! -s "${geoTempDir}/geoip.dat" ]]; then
        rm -rf "${geoTempDir}"
        echoContent red " ---> GeoSite/GeoIP download failed; keeping current files"
        return 1
    fi
    if ! mv -f "${geoTempDir}/geosite.dat" "${geoDir}geosite.dat" ||
        ! mv -f "${geoTempDir}/geoip.dat" "${geoDir}geoip.dat"; then
        rm -rf "${geoTempDir}"
        return 1
    fi
    rm -rf "${geoTempDir}"
    if [[ "${1:-}" != false ]]; then
        reloadCore || return 1
    fi
    echoContent green " ---> Update completed"

}

# Update Xray
updateXray() {
    readInstallType

    if [[ -z "${coreInstallType}" || "${coreInstallType}" != "1" ]]; then

        if [[ "${prereleaseStatus}" == "true" ]]; then
            version=$(curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=5" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            version=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r .tag_name)
        fi

        if [[ -n "$1" ]]; then
            version=$1
        fi

        echoContent green " ---> Xray-core version:${version}"

        installCoreRelease xray "${version}" || return 1
        handleXray stop transaction || return 1
        handleXray start transaction || return 1
    else
        echoContent green " ---> Current Xray-core version: $(/etc/v2ray-agent/xray/xray --version | awk '{print $2}' | head -1)"

        if [[ "${prereleaseStatus}" == "true" ]]; then
            remoteVersion=$(curl -s "https://api.github.com/repos/XTLS/Xray-core/releases?per_page=5" | jq -r ".[]|select (.prerelease==${prereleaseStatus})|.tag_name" | head -1)
        else
            remoteVersion=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r .tag_name)
        fi

        if [[ "${prereleaseStatus}" == "true" ]]; then
            echoContent green " ---> Latest Pre-release version :${remoteVersion}"
        else
            echoContent green " ---> Latest version :${remoteVersion}"
        fi

        if [[ -n "$1" ]]; then
            version=$1
        else
            version=${remoteVersion}
        fi

        if [[ -n "$1" ]]; then
            read -r -p "The rollback version is ${version}, do you want to continue? [y/n]:" rollbackXrayStatus
            if [[ "${rollbackXrayStatus}" == "y" ]]; then
                echoContent green " ---> Current Xray-core version: $(/etc/v2ray-agent/xray/xray --version | awk '{print $2}' | head -1)"

                installCoreRelease xray "${version}" || return 1
                handleXray stop transaction || return 1
                handleXray start transaction || return 1
            else
                echoContent green " ---> Abandon the rollback version"
            fi
        elif [[ "${version}" == "v$(/etc/v2ray-agent/xray/xray --version | awk '{print $2}' | head -1)" ]]; then
            if [[ "${prereleaseStatus}" == "true" ]]; then
                read -r -p "The current version is the same as the latest pre-release version. Do you want to reinstall? [y/n]:" reInstallXrayStatus
            else
                read -r -p "The current version is the same as the latest version. Do you want to reinstall? [y/n]:" reInstallXrayStatus
            fi
            if [[ "${reInstallXrayStatus}" == "y" ]]; then
                installCoreRelease xray "${version}" || return 1
                handleXray stop transaction || return 1
                handleXray start transaction || return 1
            else
                echoContent green " ---> Give up and reinstall"
            fi
        else
            if [[ "${prereleaseStatus}" == "true" ]]; then
                read -r -p "The latest pre-release version is: ${version}, do you want to update? [y/n]:" installXrayStatus
            else
                read -r -p "The latest version is: ${version}, is it updated? [y/n]:" installXrayStatus
            fi
            if [[ "${installXrayStatus}" == "y" ]]; then
                installCoreRelease xray "${version}" || return 1
                handleXray stop transaction || return 1
                handleXray start transaction || return 1
            else
                echoContent green " ---> Abort update"
            fi

        fi
    fi
}

# Verify that the entire service is available
checkGFWStatue() {
    readInstallType
    echoContent skyBlue "\nProgress$1/${totalProgress}: Verify service startup status"
    if [[ "${coreInstallType}" == "1" ]] && [[ -n $(pgrep -f "xray/xray") ]]; then
        echoContent green " ---> Service started successfully"
    elif [[ "${coreInstallType}" == "2" ]] && [[ -n $(pgrep -f "sing-box/sing-box") ]]; then
        echoContent green " ---> Service started successfully"
    else
        echoContent red " ---> Service startup failed, please check if there are logs printed in the terminal"
        exit 0
    fi
}

# 安装alpine开机启动
installAlpineStartup() {
    local serviceName=$1
    if [[ "${serviceName}" == "sing-box" ]]; then
        cat <<EOF >"/etc/init.d/${serviceName}"
#!/sbin/openrc-run

description="sing-box service"
command="/etc/v2ray-agent/sing-box/sing-box"
command_args="run -c /etc/v2ray-agent/sing-box/conf/config.json"
command_background=true
pidfile="/var/run/sing-box.pid"
EOF
    elif [[ "${serviceName}" == "xray" ]]; then
        cat <<EOF >"/etc/init.d/${serviceName}"
#!/sbin/openrc-run

description="xray service"
command="/etc/v2ray-agent/xray/xray"
command_args="run -confdir /etc/v2ray-agent/xray/conf"
command_background=true
pidfile="/var/run/xray.pid"
start_pre() {
    test ! -f /etc/v2ray-agent/xray/.routing-pending/publishing
}
EOF
    fi

    chmod +x "/etc/init.d/${serviceName}"
}

# sing-box开机自启
installSingBoxService() {
    echoContent skyBlue "\n Progress $1/${totalProgress} : configuration sing-box startup service "
    local execStart='/etc/v2ray-agent/sing-box/sing-box run -c /etc/v2ray-agent/sing-box/conf/config.json'

    if [[ -n $(find /bin /usr/bin -name "systemctl") && "${release}" != "alpine" ]]; then
        rm -rf /etc/systemd/system/sing-box.service
        touch /etc/systemd/system/sing-box.service
        cat <<EOF >/etc/systemd/system/sing-box.service
[Unit]
Description=Sing-Box Service
Documentation=https://sing-box.sagernet.org
After=network.target nss-lookup.target

[Service]
User=root
WorkingDirectory=/root
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW CAP_SYS_PTRACE CAP_DAC_READ_SEARCH
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW CAP_SYS_PTRACE CAP_DAC_READ_SEARCH
ExecStart=${execStart}
ExecReload=/bin/kill -HUP \$MAINPID
Restart=on-failure
RestartSec=10
LimitNPROC=infinity
LimitNOFILE=infinity

[Install]
WantedBy=multi-user.target
EOF
        [[ $? == 0 ]] || return 1
        if [[ "$2" == defer ]]; then systemctl daemon-reload || return 1
        else bootStartup "sing-box.service"; fi
    elif [[ "${release}" == "alpine" ]]; then
        installAlpineStartup "sing-box" || return 1
        if [[ "$2" != defer ]]; then bootStartup "sing-box"; fi
    else
        return 1
    fi

    if [[ "$2" == defer ]]; then
        echoContent skyBlue ' ---> sing-box service registered; awaiting startup verification'
    else
        echoContent green " ---> configuration sing-box startup service configured "
    fi
}

# Xray starts automatically after booting
installXrayService() {
    echoContent skyBlue "\nProgress$1/${totalProgress}: Configure Xray to start automatically at boot"
    execStart='/etc/v2ray-agent/xray/xray run -confdir /etc/v2ray-agent/xray/conf'
    if [[ -n $(find /bin /usr/bin -name "systemctl") ]]; then
        rm -rf /etc/systemd/system/xray.service
        touch /etc/systemd/system/xray.service
        cat <<EOF >/etc/systemd/system/xray.service
[Unit]
Description=Xray Service
Documentation=https://github.com/xtls
After=network.target nss-lookup.target
[Service]
User=root
ExecStartPre=/bin/sh -c 'test ! -f /etc/v2ray-agent/xray/.routing-pending/publishing'
ExecStart=${execStart}
Restart=on-failure
RestartPreventExitStatus=23
LimitNPROC=infinity
LimitNOFILE=infinity
[Install]
WantedBy=multi-user.target
EOF
        bootStartup "xray.service"
        echoContent green " ---> Configure Xray to start automatically at boot"
    elif [[ "${release}" == "alpine" ]]; then
        installAlpineStartup "xray"
        bootStartup "xray"
    fi
}

# Operation Hysteria
handleHysteria() {
    # shellcheck disable=SC2010
    if find /bin /usr/bin | grep -q systemctl && ls /etc/systemd/system/ | grep -q hysteria.service; then
        if [[ -z $(pgrep -f "hysteria/hysteria") ]] && [[ "$1" == "start" ]]; then
            systemctl start hysteria.service
        elif [[ -n $(pgrep -f "hysteria/hysteria") ]] && [[ "$1" == "stop" ]]; then
            systemctl stop hysteria.service
        fi
    fi
    sleep 0.8

    if [[ "$1" == "start" ]]; then
        if [[ -n $(pgrep -f "hysteria/hysteria") ]]; then
            echoContent green " ---> Hysteria started successfully"
        else
            echoContent red "Hysteria startup failed"
            echoContent red "Please manually execute [/etc/v2ray-agent/hysteria/hysteria --log-level debug -c /etc/v2ray-agent/hysteria/conf/config.json server] to view the error log"
            exit 0
        fi
    elif [[ "$1" == "stop" ]]; then
        if [[ -z $(pgrep -f "hysteria/hysteria") ]]; then
            echoContent green " ---> Hysteria closed successfully"
        else
            echoContent red "Hysteria shutdown failed"
            echoContent red "Please execute manually [ps -ef|grep -v grep|grep hysteria|awk '{print \$2}'|xargs kill -9]"
            exit 0
        fi
    fi
}

# 操作sing-box
handleSingBox() {
    if [[ -f "/etc/systemd/system/sing-box.service" ]]; then
        if [[ -z $(pgrep -f "sing-box") ]] && [[ "$1" == "start" ]]; then
            if [[ "${3:-}" == staged ]]; then
                singBoxMergeConfig preserve || return 1
            else
                singBoxMergeConfig || return 1
            fi
            systemctl start sing-box.service
        elif [[ -n $(pgrep -f "sing-box") ]] && [[ "$1" == "stop" ]]; then
            systemctl stop sing-box.service
        fi
    elif [[ -f "/etc/init.d/sing-box" ]]; then
        if [[ -z $(pgrep -f "sing-box") ]] && [[ "$1" == "start" ]]; then
            if [[ "${3:-}" == staged ]]; then
                singBoxMergeConfig preserve || return 1
            else
                singBoxMergeConfig || return 1
            fi
            rc-service sing-box start
        elif [[ -n $(pgrep -f "sing-box") ]] && [[ "$1" == "stop" ]]; then
            rc-service sing-box stop
        fi
    fi
    sleep 1

    if [[ "$1" == "start" ]]; then
        if [[ -n $(pgrep -f "sing-box") ]]; then
            echoContent green " ---> sing-box started successfully "
        else
            echoContent red "sing-box failed to start "
            echoContent yellow " Run manually: [ /etc/v2ray-agent/sing-box/sing-box merge config.json -C /etc/v2ray-agent/sing-box/conf/config/ -D /etc/v2ray-agent/sing-box/conf/ ], Check the error logs "
            echo
            echoContent yellow " If the command above reports no errors , Run manually: [ /etc/v2ray-agent/sing-box/sing-box run -c /etc/v2ray-agent/sing-box/conf/config.json ], Check the error logs "
            [[ "${2:-}" == "transaction" ]] && return 1
            exit 0
        fi
    elif [[ "$1" == "stop" ]]; then
        if [[ -z $(pgrep -f "sing-box") ]]; then
            echoContent green " ---> sing-box stopped successfully "
        else
            echoContent red " ---> sing-box failed to stop "
            echoContent red " Run manually: [ps -ef|grep -v grep|grep sing-box|awk '{print \$2}'|xargs kill -9]"
            [[ "${2:-}" == "transaction" ]] && return 1
            exit 0
        fi
    fi
}

# Manipulate xray
handleXray() {
    # SOCKS5 transactions already validated and published Xray fragments.
    if [[ "$1" == start && "${3:-}" != staged ]]; then
        socks5OutboundRefreshXray || return 1
    fi
    if [[ -n $(find /bin /usr/bin -name "systemctl") ]] && [[ -n $(find /etc/systemd/system/ -name "xray.service") ]]; then
        if [[ -z $(pgrep -f "xray/xray") ]] && [[ "$1" == "start" ]]; then
            systemctl start xray.service
        elif [[ -n $(pgrep -f "xray/xray") ]] && [[ "$1" == "stop" ]]; then
            systemctl stop xray.service
        fi
    elif [[ -f "/etc/init.d/xray" ]]; then
        if [[ -z $(pgrep -f "xray/xray") ]] && [[ "$1" == "start" ]]; then
            rc-service xray start
        elif [[ -n $(pgrep -f "xray/xray") ]] && [[ "$1" == "stop" ]]; then
            rc-service xray stop
        fi
    fi

    sleep 0.8

    if [[ "$1" == "start" ]]; then
        if [[ -n $(pgrep -f "xray/xray") ]]; then
            echoContent green " ---> Xray started successfully"
        else
            echoContent red "Xray startup failed"
            echoContent red "Please manually execute the following command [/etc/v2ray-agent/xray/xray -confdir /etc/v2ray-agent/xray/conf] and feedback the error log"
            [[ "${2:-}" == "transaction" ]] && return 1
            exit 0
        fi
    elif [[ "$1" == "stop" ]]; then
        if [[ -z $(pgrep -f "xray/xray") ]]; then
            echoContent green " ---> Xray closed successfully"
        else
            echoContent red "xray failed to close"
            echoContent red "Please execute manually [ps -ef|grep -v grep|grep xray|awk '{print \$2}'|xargs kill -9]"
            [[ "${2:-}" == "transaction" ]] && return 1
            exit 0
        fi
    fi
}

# Read user data and initialize
initXrayClients() {
    local type=",${1:-},"
    local newUUID=${2:-}
    local newEmail=${3:-}
    if [[ -n "${newUUID}" ]]; then
        local newUser=
        newUser="{\"id\":\"${newUUID}\",\"flow\":\"xtls-rprx-vision\",\"email\":\"${newEmail}-VLESS_TCP/TLS_Vision\"}"
        currentClients=$(echo "${currentClients}" | jq -r ". +=[${newUser}]")
    fi
    local users=
    users=[]
    while read -r user; do
        uuid=$(echo "${user}" | jq -r .id//.uuid//.auth)
        email=$(echo "${user}" | jq -r .email//.name | awk -F "[-]" '{print $1}')
        currentUser=
        if echo "${type}" | grep -q "0"; then
            currentUser="{\"id\":\"${uuid}\",\"flow\":\"xtls-rprx-vision\",\"email\":\"${email}-VLESS_TCP/TLS_Vision\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # VLESS WS
        if echo "${type}" | grep -q ",1,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-VLESS_WS\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VLESS XHTTP
        if echo "${type}" | grep -q ",12,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-VLESS_Reality_XHTTP\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VLESS XHTTP TLS (Xray only)
        if echo "${type}" | grep -q ",14,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-VLESS_XHTTP_TLS\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # trojan grpc
        if echo "${type}" | grep -q ",2,"; then
            currentUser="{\"password\":\"${uuid}\",\"email\":\"${email}-Trojan_gRPC\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VMess WS
        if echo "${type}" | grep -q ",3,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-VMess_WS\",\"alterId\": 0}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # trojan tcp
        if echo "${type}" | grep -q ",4,"; then
            currentUser="{\"password\":\"${uuid}\",\"email\":\"${email}-trojan_tcp\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # vless grpc
        if echo "${type}" | grep -q ",5,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-vless_grpc\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # hysteria
        if echo "${type}" | grep -q ",6,"; then
            if [[ "${coreInstallType}" == "1" ]]; then
                currentUser="{\"auth\":\"${uuid}\",\"email\":\"${email}-xray_hysteria2\"}"
            else
                currentUser="{\"password\":\"${uuid}\",\"name\":\"${email}-singbox_hysteria2\"}"
            fi

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # vless reality vision
        if echo "${type}" | grep -q ",7,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-vless_reality_vision\",\"flow\":\"xtls-rprx-vision\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # vless reality grpc
        if echo "${type}" | grep -q ",8,"; then
            currentUser="{\"id\":\"${uuid}\",\"email\":\"${email}-vless_reality_grpc\",\"flow\":\"\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # tuic
        if echo "${type}" | grep -q ",9,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"password\":\"${uuid}\",\"name\":\"${email}-singbox_tuic\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

    done < <(echo "${currentClients}" | jq -c '.[]')
    echo "${users}"
}
# 读取singbox用户数据并初始化
initSingBoxClients() {
    local type=",${1:-},"
    local newUUID=${2:-}
    local newName=${3:-}

    if [[ -n "${newUUID}" ]]; then
        local newUser=
        newUser="{\"uuid\":\"${newUUID}\",\"flow\":\"xtls-rprx-vision\",\"name\":\"${newName}-VLESS_TCP/TLS_Vision\"}"
        currentClients=$(echo "${currentClients}" | jq -r ". +=[${newUser}]")
    fi
    local users=
    users=[]
    while read -r user; do
        uuid=$(echo "${user}" | jq -r .uuid//.id//.password)
        name=$(echo "${user}" | jq -r .name//.email//.username | awk -F "[-]" '{print $1}')
        currentUser=
        # VLESS Vision
        if echo "${type}" | grep -q ",0,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"flow\":\"xtls-rprx-vision\",\"name\":\"${name}-VLESS_TCP/TLS_Vision\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VLESS WS
        if echo "${type}" | grep -q ",1,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"name\":\"${name}-VLESS_WS\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VMess ws
        if echo "${type}" | grep -q ",3,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"name\":\"${name}-VMess_WS\",\"alterId\": 0}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # trojan
        if echo "${type}" | grep -q ",4,"; then
            currentUser="{\"password\":\"${uuid}\",\"name\":\"${name}-Trojan_TCP\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # VLESS Reality Vision
        if echo "${type}" | grep -q ",7,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"flow\":\"xtls-rprx-vision\",\"name\":\"${name}-VLESS_Reality_Vision\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VLESS Reality gRPC
        if echo "${type}" | grep -q ",8,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"name\":\"${name}-VLESS_Reality_gPRC\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # hysteria2
        if echo "${type}" | grep -q ",6,"; then
            currentUser="{\"password\":\"${uuid}\",\"name\":\"${name}-singbox_hysteria2\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # tuic
        if echo "${type}" | grep -q ",9,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"password\":\"${uuid}\",\"name\":\"${name}-singbox_tuic\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        # naive
        if echo "${type}" | grep -q ",10,"; then
            currentUser="{\"password\":\"${uuid}\",\"username\":\"${name}-singbox_naive\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # VMess HTTPUpgrade
        if echo "${type}" | grep -q ",11,"; then
            currentUser="{\"uuid\":\"${uuid}\",\"name\":\"${name}-VMess_HTTPUpgrade\",\"alterId\": 0}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi
        # anytls
        if echo "${type}" | grep -q ",13,"; then
            currentUser="{\"password\":\"${uuid}\",\"name\":\"${name}-anytls\"}"
            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

        if echo "${type}" | grep -q ",20,"; then
            currentUser="{\"username\":\"${uuid}\",\"password\":\"${uuid}\"}"

            users=$(echo "${users}" | jq -r ". +=[${currentUser}]")
        fi

    done < <(echo "${currentClients}" | jq -c '.[]')
    echo "${users}"
}

#Initialize hysteria port
initHysteriaPort() {
    readSingBoxConfig
    if [[ -n "${hysteriaPort}" ]]; then
        read -r -p "Read the port from the last installation. Do you want to use the port from the last installation? [y/n]:" historyHysteriaPortStatus
        if [[ "${historyHysteriaPortStatus}" == "y" ]]; then
            echoContent yellow "\n ---> Port: ${hysteriaPort}"
        else
            hysteriaPort=
        fi
    fi

    if [[ -z "${hysteriaPort}" ]]; then
        echoContent yellow "Please enter the Hysteria port [enter random 10000-30000], cannot be repeated with other services"
        read -r -p "Port:" hysteriaPort
        if [[ -z "${hysteriaPort}" ]]; then
            hysteriaPort=$((RANDOM % 20001 + 10000))
        fi
    fi
    if [[ -z ${hysteriaPort} ]]; then
        echoContent red " ---> Port cannot be empty"
        initHysteriaPort "$2"
    elif ((hysteriaPort < 1 || hysteriaPort > 65535)); then
        echoContent red " ---> The port is illegal"
        initHysteriaPort "$2"
    fi
    allowPort "${hysteriaPort}"
    allowPort "${hysteriaPort}" "udp"
}

# 初始化hysteria网络信息
initHysteria2Network() {

    echoContent yellow " Enter the peak local download speed (default: 100 Mbps, enter 0 to omit the download speed from subscriptions)"
    read -r -p " Download speed :" hysteria2ClientDownloadSpeed
    if [[ -z "${hysteria2ClientDownloadSpeed}" ]]; then
        hysteria2ClientDownloadSpeed=100
        echoContent green "\n ---> Download speed : ${hysteria2ClientDownloadSpeed}\n"
    fi

    echoContent yellow " Enter the peak local upload speed (default: 50 Mbps, enter 0 to omit the upload speed from subscriptions)"
    read -r -p " Upload speed :" hysteria2ClientUploadSpeed
    if [[ -z "${hysteria2ClientUploadSpeed}" ]]; then
        hysteria2ClientUploadSpeed=50
        echoContent green "\n ---> Upload speed : ${hysteria2ClientUploadSpeed}\n"
    fi
}

# Port hopping rules are owned per protocol; never flush another firewall's rules.
validPortHoppingConfig() {
    [[ "$1" == hysteria2 || "$1" == tuic ]] || return 1
    local number
    for number in "$2" "$3" "$4" "${5:-60}"; do
        [[ "${number}" =~ ^[0-9]{1,5}$ ]] || return 1
    done
    ((10#$2 >= 1 && 10#$2 <= 10#$3 && 10#$3 <= 65535 && 10#$4 >= 1 && 10#$4 <= 65535 && 10#${5:-60} >= 5 && 10#${5:-60} <= 86400))
}

portHoppingBackend() {
    if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
        echo firewalld
    elif command -v nft >/dev/null 2>&1 && nft list tables >/dev/null 2>&1; then
        echo nftables
    elif command -v iptables >/dev/null 2>&1 && iptables -w -t nat -S PREROUTING >/dev/null 2>&1; then
        echo iptables
    else
        return 1
    fi
}

# Also read rules created by older installers, whose metadata was not saved.
loadPortHoppingConfig() {
    local type=$1 targetPort=$2 tool saved ports
    hoppingBackend='' hoppingStart='' hoppingEnd='' hoppingTarget='' hoppingZone='' hoppingFamilies=''
    hoppingInterval=60
    [[ "${type}" == hysteria2 || "${type}" == tuic ]] || return 1
    local state="/etc/v2ray-agent/port-hopping/${type}.json"
    if [[ -f "${state}" ]]; then
        saved=$(jq -er '[.backend, .start, .end, .target, .interval, .families, .zone] | map(tostring) | join("|")' "${state}") || return 1
        IFS='|' read -r hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone <<<"${saved}"
        [[ "${hoppingBackend}" == nftables || "${hoppingBackend}" == iptables || "${hoppingBackend}" == firewalld || "${hoppingBackend}" == legacy-iptables || "${hoppingBackend}" == legacy-firewalld ]] || return 1
        [[ "${hoppingFamilies}" == 4 || "${hoppingFamilies}" == 4,6 ]] || return 1
        [[ "${hoppingZone}" =~ ^[a-zA-Z0-9_-]*$ ]] || return 1
        validPortHoppingConfig "${type}" "${hoppingStart}" "${hoppingEnd}" "${hoppingTarget}" "${hoppingInterval}"
        return $?
    fi
    for tool in iptables-save ip6tables-save; do
        command -v "${tool}" >/dev/null 2>&1 || continue
        saved=$("${tool}" -t nat 2>/dev/null) || continue
        ports=$(echo "${saved}" | awk -v tag="mack-a_${type}_portHopping" '
            $1 == "-A" && $2 == "PREROUTING" {
                matchTag=0; range=""; target=""
                for (i=3; i<=NF; i++) {
                    if ($i == "--comment" && $(i+1) == tag) matchTag=1
                    if ($i == "--comment" && $(i+1) == "\"" tag "\"") matchTag=1
                    if ($i == "--dport") range=$(i+1)
                    if ($i == "--to-destination" || $i == "--to-ports") target=$(i+1)
                }
                if (matchTag) {gsub(/:/, " ", range); sub(/^:/, "", target); print range, target; exit}
            }')
        if [[ -n "${ports}" ]]; then
            read -r hoppingStart hoppingEnd hoppingTarget <<<"${ports}"
            hoppingBackend=legacy-iptables
            validPortHoppingConfig "${type}" "${hoppingStart}" "${hoppingEnd}" "${hoppingTarget}" && return 0
        fi
    done
    if [[ -n "${targetPort}" ]] && command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
        hoppingZone=$(firewall-cmd --get-default-zone) || return 1
        saved=$(firewall-cmd --zone="${hoppingZone}" --list-forward-ports) || return 1
        ports=$(echo "${saved}" | tr ' ' '\n' | awk -F '[:=]' -v target="${targetPort}" '
            $1 == "port" && $3 == "proto" && $4 == "udp" && $5 == "toport" && $6 == target && $7 == "toaddr" && $8 == "" && $2 ~ /^[0-9]+$/ && $2 >= 30000 && $2 <= 40000 {print $2}' | sort -n)
        if [[ -n "${ports}" ]]; then
            hoppingStart=$(echo "${ports}" | head -1)
            hoppingEnd=$(echo "${ports}" | tail -1)
            hoppingTarget=${targetPort}
            hoppingBackend=legacy-firewalld
            validPortHoppingConfig "${type}" "${hoppingStart}" "${hoppingEnd}" "${hoppingTarget}" && return 0
        fi
    fi
    hoppingStart='' hoppingEnd=''
    return 1
}

readPortHopping() {
    local type=$1 targetPort=$2
    local hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone
    if ! loadPortHoppingConfig "${type}" "${targetPort}"; then
        hoppingStart='' hoppingEnd=''
    fi
    # A reinstalled inbound may use a different port. Do not export a stale range.
    if [[ "${hoppingTarget}" != "${targetPort}" ]]; then
        hoppingStart='' hoppingEnd=''
    fi
    if [[ "${type}" == hysteria2 ]]; then
        hysteria2PortHoppingStart=${hoppingStart}
        hysteria2PortHoppingEnd=${hoppingEnd}
        hysteria2PortHopping=
        hysteria2HopInterval=${hoppingInterval:-60}
        [[ -z "${hoppingStart}" ]] || hysteria2PortHopping="${hoppingStart}-${hoppingEnd}"
    fi
}

installPortHoppingService() {
    cat > /etc/v2ray-agent/port-hopping/restore.sh <<'RESTORE' || return 1
#!/bin/sh
set -e
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
for file in /etc/v2ray-agent/port-hopping/*.nft; do
    [ -f "$file" ] || continue
    table=$(sed -n 's/^table inet \([a-zA-Z0-9_]*\) {$/\1/p' "$file")
    [ -n "$table" ] || exit 1
    nft list table inet "$table" >/dev/null 2>&1 || nft -f "$file"
done
for file in /etc/v2ray-agent/port-hopping/*.iptables; do
    [ ! -f "$file" ] || /bin/sh "$file" add
done
RESTORE
    chmod 700 /etc/v2ray-agent/port-hopping/restore.sh || return 1
    if [[ "${release}" == alpine ]]; then
        cat > /etc/init.d/v2ray-agent-port-hopping <<'OPENRC' || return 1
#!/sbin/openrc-run
description="Restore v2ray-agent port hopping"
depend() {
    need net
    after nftables iptables
    before sing-box
}
start() {
    /bin/sh /etc/v2ray-agent/port-hopping/restore.sh
}
OPENRC
        chmod 700 /etc/init.d/v2ray-agent-port-hopping && rc-update add v2ray-agent-port-hopping default
    else
        cat > /etc/systemd/system/v2ray-agent-port-hopping.service <<'SYSTEMD' || return 1
[Unit]
Description=Restore v2ray-agent port hopping
After=network-pre.target nftables.service netfilter-persistent.service ufw.service
Before=sing-box.service
[Service]
Type=oneshot
ExecStart=/bin/sh /etc/v2ray-agent/port-hopping/restore.sh
RemainAfterExit=yes
[Install]
WantedBy=multi-user.target
SYSTEMD
        systemctl daemon-reload && systemctl enable v2ray-agent-port-hopping.service
    fi
}

cleanupPortHoppingService() {
    if compgen -G '/etc/v2ray-agent/port-hopping/*.nft' >/dev/null || compgen -G '/etc/v2ray-agent/port-hopping/*.iptables' >/dev/null; then
        return 0
    fi
    if [[ -f /etc/init.d/v2ray-agent-port-hopping ]]; then
        rc-update del v2ray-agent-port-hopping default || return 1
        rm -f /etc/init.d/v2ray-agent-port-hopping
    fi
    if [[ -f /etc/systemd/system/v2ray-agent-port-hopping.service ]]; then
        systemctl disable --now v2ray-agent-port-hopping.service || return 1
        rm -f /etc/systemd/system/v2ray-agent-port-hopping.service
        systemctl daemon-reload || return 1
    fi
    rm -f /etc/v2ray-agent/port-hopping/restore.sh
}

firewalldPortHoppingRule() {
    printf 'rule family="ipv%s" forward-port port="%s-%s" protocol="udp" to-port="%s"' "$1" "$2" "$3" "$4"
}

# Query before changing a rule: an absent rule is OK, a query error is not.
changeFirewalldPortHopping() {
    local action=$1 zone=$2 start=$3 end=$4 targetPort=$5 family mode rule status
    for family in 4 6; do
        rule=$(firewalldPortHoppingRule "${family}" "${start}" "${end}" "${targetPort}")
        for mode in runtime permanent; do
            local options=(--zone="${zone}")
            [[ "${mode}" != permanent ]] || options+=(--permanent)
            firewall-cmd "${options[@]}" --query-rich-rule="${rule}" >/dev/null 2>&1
            status=$?
            ((status == 0 || status == 1)) || return 1
            if [[ "${action}" == check ]]; then
                ((status == 1)) || return 1
            elif [[ "${action}" == add && "${status}" == 1 ]]; then
                firewall-cmd "${options[@]}" --add-rich-rule="${rule}" >/dev/null || return 1
            elif [[ "${action}" == delete && "${status}" == 0 ]]; then
                firewall-cmd "${options[@]}" --remove-rich-rule="${rule}" >/dev/null || return 1
            fi
        done
    done
}

createPortHoppingRules() {
    local type=$1 start=$2 end=$3 targetPort=$4 interval=${5:-60}
    validPortHoppingConfig "${type}" "${start}" "${end}" "${targetPort}" "${interval}" || return 1
    start=$((10#${start})); end=$((10#${end})); targetPort=$((10#${targetPort})); interval=$((10#${interval}))
    local hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone
    [[ ! -e "/etc/v2ray-agent/port-hopping/${type}.json" ]] || return 1
    if loadPortHoppingConfig "${type}" "${targetPort}"; then
        return 1
    fi
    local otherType=tuic otherTarget=${singBoxTuicPort} otherRange
    if [[ "${type}" == tuic ]]; then
        otherType=hysteria2
        otherTarget=${xrayHysteria2Port:-${singBoxHysteria2Port}}
    fi
    otherRange=$(loadPortHoppingConfig "${otherType}" "${otherTarget}" && echo "${hoppingStart} ${hoppingEnd}")
    if [[ -n "${otherRange}" ]]; then
        local otherStart otherEnd
        read -r otherStart otherEnd <<<"${otherRange}"
        ((end < otherStart || start > otherEnd)) || return 1
    fi
    local backend zone='' families=4 dir=/etc/v2ray-agent/port-hopping file extension status=0
    backend=$(portHoppingBackend) || return 1
    mkdir -p "${dir}" && chmod 700 "${dir}" || return 1
    file="${dir}/${type}"
    case "${backend}" in
    nftables)
        # Refuse to overwrite an existing table without its ownership metadata.
        if nft list table inet "v2ray_agent_${type}" >/dev/null 2>&1; then
            return 1
        fi
        extension=nft
        if ! cat > "${file}.nft.tmp" <<NFT
table inet v2ray_agent_${type} {
    chain prerouting {
        type nat hook prerouting priority dstnat; policy accept;
        fib daddr type local udp dport ${start}-${end} counter redirect to :${targetPort} comment "mack-a_${type}_portHopping"
    }
}
NFT
        then
            rm -f "${file}.nft.tmp"
            return 1
        fi
        if ! nft -c -f "${file}.nft.tmp"; then
            rm -f "${file}.nft.tmp"
            return 1
        fi
        ;;
    iptables)
        if [[ -n $(cat /proc/net/if_inet6 2>/dev/null) ]]; then
            command -v ip6tables >/dev/null 2>&1 && ip6tables -w -t nat -S PREROUTING >/dev/null 2>&1 || return 1
            families=4,6
        fi
        extension=iptables
        if ! cat > "${file}.iptables.tmp" <<IPTABLES
#!/bin/sh
set -e
HOPPING_ACTION=\${1:-add}
for tool in iptables $([[ "${families}" != 4,6 ]] || echo ip6tables); do
    if "\$tool" -w -t nat -C PREROUTING -p udp --dport ${start}:${end} -m addrtype --dst-type LOCAL -m comment --comment mack-a_${type}_portHopping -j REDIRECT --to-ports ${targetPort} 2>/dev/null; then
        [ "\$HOPPING_ACTION" != delete ] || "\$tool" -w -t nat -D PREROUTING -p udp --dport ${start}:${end} -m addrtype --dst-type LOCAL -m comment --comment mack-a_${type}_portHopping -j REDIRECT --to-ports ${targetPort}
    else
        status=\$?
        [ "\$status" -eq 1 ] || exit "\$status"
        [ "\$HOPPING_ACTION" = delete ] || "\$tool" -w -t nat -A PREROUTING -p udp --dport ${start}:${end} -m addrtype --dst-type LOCAL -m comment --comment mack-a_${type}_portHopping -j REDIRECT --to-ports ${targetPort}
    fi
done
IPTABLES
        then
            rm -f "${file}.iptables.tmp"
            return 1
        fi
        ;;
    firewalld)
        zone=$(firewall-cmd --get-default-zone) || return 1
        [[ "${zone}" =~ ^[a-zA-Z0-9_-]+$ ]] || return 1
        changeFirewalldPortHopping check "${zone}" "${start}" "${end}" "${targetPort}" || return 1
        ;;
    esac
    # Publish ownership before changing the firewall, so failed rollback is retryable.
    if ! jq -n --arg backend "${backend}" --arg zone "${zone}" --arg families "${families}" \
        --argjson start "${start}" --argjson endPort "${end}" --argjson target "${targetPort}" --argjson interval "${interval}" \
        '{backend:$backend,start:$start,end:$endPort,target:$target,interval:$interval,zone:$zone,families:$families}' > "${file}.json.tmp" ||
        ! mv "${file}.json.tmp" "${file}.json"; then
        rm -f "${file}.json.tmp" "${file}.nft.tmp" "${file}.iptables.tmp"
        return 1
    fi
    if [[ "${backend}" == firewalld ]]; then
        changeFirewalldPortHopping add "${zone}" "${start}" "${end}" "${targetPort}" || status=1
    else
        mv "${file}.${extension}.tmp" "${file}.${extension}" || status=1
        if [[ "${status}" == 0 ]]; then
            if [[ "${backend}" == nftables ]]; then
                nft -f "${file}.nft" || status=1
            else
                /bin/sh "${file}.iptables" add || status=1
            fi
        fi
        if [[ "${status}" == 0 ]]; then
            installPortHoppingService || status=1
        fi
    fi
    if ((status != 0)); then
        deletePortHoppingRules "${type}" '' '' "${targetPort}" || return 1
        rm -f "${file}.nft.tmp" "${file}.iptables.tmp"
        return 1
    fi
}

# Delete legacy iptables rules from highest index down, preserving unrelated rules.
deleteLegacyPortHopping() {
    local type=$1 targetPort=$2 backend=$3 start=$4 end=$5 tool rules lines line
    for tool in iptables ip6tables; do
        [[ "${backend}" == legacy-iptables ]] || break
        command -v "${tool}" >/dev/null 2>&1 || continue
        rules=$("${tool}" -w -t nat -L PREROUTING -n --line-numbers 2>/dev/null) || return 1
        lines=$(echo "${rules}" | awk -v tag="mack-a_${type}_portHopping" '{for(i=2;i<=NF;i++) if($i==tag) {print $1;break}}' | sort -rn)
        while read -r line; do
            [[ -n "${line}" ]] || continue
            "${tool}" -w -t nat -D PREROUTING "${line}" || return 1
        done <<<"${lines}"
    done
    if [[ "${backend}" == legacy-iptables ]] && command -v netfilter-persistent >/dev/null 2>&1; then
        netfilter-persistent save || return 1
    fi
    if [[ "${backend}" == legacy-firewalld ]]; then
        local zone mode spec saved
        zone=$(firewall-cmd --get-default-zone) || return 1
        for mode in runtime permanent; do
            local options=(--zone="${zone}")
            [[ "${mode}" != permanent ]] || options+=(--permanent)
            saved=$(firewall-cmd "${options[@]}" --list-forward-ports) || return 1
            for spec in ${saved}; do
                if [[ "${spec}" =~ ^port=([0-9]+):proto=udp:toport=([0-9]+):toaddr=$ ]] && [[ "${BASH_REMATCH[2]}" == "${targetPort}" ]] && ((BASH_REMATCH[1] >= start && BASH_REMATCH[1] <= end)); then
                    firewall-cmd "${options[@]}" --remove-forward-port="${spec}" >/dev/null || return 1
                fi
            done
        done
    fi
}

deletePortHoppingRules() {
    local type=$1 targetPort=$4
    local hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone
    local file="/etc/v2ray-agent/port-hopping/${type}"
    [[ "${type}" == hysteria2 || "${type}" == tuic ]] || return 1
    if [[ -f "${file}.json" ]]; then
        loadPortHoppingConfig "${type}" "${targetPort}" || return 1
        case "${hoppingBackend}" in
        nftables)
            local tables
            tables=$(nft list tables) || return 1
            if echo "${tables}" | grep -qx "table inet v2ray_agent_${type}"; then
                nft delete table inet "v2ray_agent_${type}" || return 1
            fi
            ;;
        iptables)
            [[ -f "${file}.iptables" ]] && /bin/sh "${file}.iptables" delete || return 1
            # netfilter-persistent may have saved these rules after another action.
            if command -v netfilter-persistent >/dev/null 2>&1; then
                netfilter-persistent save || return 1
            fi
            ;;
        firewalld)
            changeFirewalldPortHopping delete "${hoppingZone}" "${hoppingStart}" "${hoppingEnd}" "${hoppingTarget}" || return 1
            ;;
        legacy-iptables|legacy-firewalld)
            deleteLegacyPortHopping "${type}" "${hoppingTarget}" "${hoppingBackend}" "${hoppingStart}" "${hoppingEnd}" || return 1
            ;;
        esac
        rm -f "${file}.json" "${file}.nft" "${file}.iptables" || return 1
    else
        if loadPortHoppingConfig "${type}" "${targetPort}"; then
            # Save a deletion checkpoint: runtime removal may succeed while saving
            # persistent rules fails. The next attempt must still finish cleanup.
            mkdir -p /etc/v2ray-agent/port-hopping && chmod 700 /etc/v2ray-agent/port-hopping || return 1
            jq -n --arg backend "${hoppingBackend}" --arg zone "${hoppingZone}" \
                --argjson start "${hoppingStart}" --argjson endPort "${hoppingEnd}" --argjson target "${hoppingTarget}" \
                '{backend:$backend,start:$start,end:$endPort,target:$target,interval:60,zone:$zone,families:"4"}' > "${file}.json.tmp" &&
                mv "${file}.json.tmp" "${file}.json" || return 1
            deletePortHoppingRules "${type}" '' '' "${targetPort}"
            return $?
        fi
    fi
    cleanupPortHoppingService
}

removeAllPortHopping() {
    deletePortHoppingRules hysteria2 '' '' "${xrayHysteria2Port:-${singBoxHysteria2Port}}" &&
        deletePortHoppingRules tuic '' '' "${singBoxTuicPort}"
}

buildSingBoxHysteria2Node() {
    local port=$1 email=$2 password=$3
    local listenPort=${hysteriaPort}
    jq -n --arg port "${port}" --arg tag "${email}" --arg password "${password}" --arg host "${currentHost}" \
        --argjson listenPort "${listenPort}" --argjson up "${hysteria2ClientUploadSpeed}" \
        --argjson down "${hysteria2ClientDownloadSpeed}" --arg interval "${hysteria2HopInterval:-60}s" \
        '{tag:$tag,type:"hysteria2",server:$host} +
        (if $up == 0 then {} else {up_mbps:$up} end) +
        (if $down == 0 then {} else {down_mbps:$down} end) +
        {password:$password,tls:{enabled:true,server_name:$host,alpn:["h3"]}} +
        (if $port | contains("-") then {server_ports:[($port | sub("-"; ":"))],hop_interval:$interval} else {server_port:$listenPort} end)'
}

# 端口跳跃
addPortHopping() {
    local type=$1 targetPort=$2 range interval=60
    local hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone
    if [[ -e "/etc/v2ray-agent/port-hopping/${type}.json" ]] || loadPortHoppingConfig "${type}" "${targetPort}"; then
        echoContent red " ---> Port hopping already exists; delete it before adding a new range"
        return 1
    fi
    echoContent yellow "Enter a port range, e.g. 30000-31000 (within 30000-40000)"
    read -r -p "Range:" range
    if [[ ! "${range}" =~ ^[0-9]{5}-[0-9]{5}$ ]]; then
        echoContent red " ---> Invalid range"
        return 1
    fi
    local start=${range%-*} end=${range#*-}
    if ! validPortHoppingConfig "${type}" "${start}" "${end}" "${targetPort}" || ((10#${start} < 30000 || 10#${end} > 40000)); then
        echoContent red " ---> Invalid range or protocol is not installed"
        return 1
    fi
    if [[ "${type}" == hysteria2 ]]; then
        read -r -p "Hop interval (seconds, default 60, minimum 5):" interval
        interval=${interval:-60}
        if ! validPortHoppingConfig "${type}" "${start}" "${end}" "${targetPort}" "${interval}"; then
            echoContent red " ---> Hop interval must be 5-86400 seconds"
            return 1
        fi
    fi
    if ! portHoppingBackend >/dev/null; then
        if [[ -n "${installType}" ]] && ! command -v nft >/dev/null 2>&1; then
            ${installType} nftables || return 1
        fi
    fi
    if ! createPortHoppingRules "${type}" "${start}" "${end}" "${targetPort}" "${interval}"; then
        echoContent red " ---> Failed to add rules; check the firewall, startup service and overlapping ranges"
        return 1
    fi
    echoContent green " ---> Port hopping enabled, range: ${start}-${end}"
    echoContent yellow " ---> Allow this UDP range in your cloud security group, then refresh the client subscription"
}

portHoppingMenu() {
    local type=$1 targetPort selectPortHoppingStatus
    case "${type}" in
    hysteria2)
        readSingBoxConfig || return 1
        targetPort=${hysteriaPort}
        ;;
    tuic) targetPort=${singBoxTuicPort} ;;
    *) return 1 ;;
    esac
    echoContent skyBlue "\nProgress 1/1 : Port hopping"
    echoContent yellow "1. Add port hopping"
    echoContent yellow "2. Delete port hopping"
    echoContent yellow "3. View port hopping"
    read -r -p "Select:" selectPortHoppingStatus
    case "${selectPortHoppingStatus}" in
    1) addPortHopping "${type}" "${targetPort}" || return 1 ;;
    2)
        deletePortHoppingRules "${type}" '' '' "${targetPort}" || {
            echoContent red " ---> Removal failed; configuration was kept for retry"
            return 1
        }
        echoContent green " ---> Deleted successfully"
        ;;
    3)
        local hoppingBackend hoppingStart hoppingEnd hoppingTarget hoppingInterval hoppingFamilies hoppingZone
        if loadPortHoppingConfig "${type}" "${targetPort}"; then
            echoContent green " ---> Current range: ${hoppingStart}-${hoppingEnd}, target port: ${hoppingTarget}, firewall: ${hoppingBackend}"
            [[ "${type}" != hysteria2 ]] || echoContent green " ---> Hop interval: ${hoppingInterval}s"
        else
            echoContent yellow " ---> Port hopping is not configured"
        fi
        return 0
        ;;
    *) return 0 ;;
    esac
    readPortHopping "${type}" "${targetPort}"
    readNginxSubscribe
    if [[ -n "${subscribePort}" ]]; then
        subscribe false
    fi
}

manageHysteriaPortHopping() {
    readInstallType
    readInstallProtocolType
    if ! echo "${currentInstallProtocolType}" | grep -q ',6,'; then
        echoContent yellow " ---> Hysteria2 inbound not found"
        return 0
    fi
    portHoppingMenu hysteria2
}

#Initialize tuic port
initTuicPort() {
    readSingBoxConfig
    if [[ -n "${tuicPort}" ]]; then
        read -r -p "Read the port from the last installation. Do you want to use the port from the last installation? [y/n]:" historyTuicPortStatus
        if [[ "${historyTuicPortStatus}" == "y" ]]; then
            echoContent yellow "\n ---> Port: ${tuicPort}"
        else
            tuicPort=
        fi
    fi

    if [[ -z "${tuicPort}" ]]; then
        echoContent yellow "Please enter the Tuic port [enter random 10000-30000], cannot be repeated with other services"
        read -r -p "Port:" tuicPort
        if [[ -z "${tuicPort}" ]]; then
            tuicPort=$((RANDOM % 20001 + 10000))
        fi
    fi
    if [[ -z ${tuicPort} ]]; then
        echoContent red " ---> Port cannot be empty"
        initTuicPort "$2"
    elif ((tuicPort < 1 || tuicPort > 65535)); then
        echoContent red " ---> The port is illegal"
        initTuicPort "$2"
    fi
    echoContent green "\n ---> Port: ${tuicPort}"
    allowPort "${tuicPort}"
    allowPort "${tuicPort}" "udp"
}

# Initialize tuic protocol
initTuicProtocol() {
    if [[ -n "${tuicAlgorithm}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p " Previous algorithm detected , Use ?[y/n]:" historyTuicAlgorithm
        if [[ "${historyTuicAlgorithm}" != "y" ]]; then
            tuicAlgorithm=
        else
            echoContent yellow "\n ---> Algorithm: ${tuicAlgorithm}\n"
        fi
    elif [[ -n "${tuicAlgorithm}" && -n "${lastInstallationConfig}" ]]; then
        echoContent yellow "\n ---> Algorithm: ${tuicAlgorithm}\n"
    fi

    if [[ -z "${tuicAlgorithm}" ]]; then

        echoContent skyBlue "\nPlease select the algorithm type"
        echoContent red "=============================================================="
        echoContent yellow "1.bbr(default)"
        echoContent yellow "2.cubic"
        echoContent yellow "3.new_reno"
        echoContent red "=============================================================="
        read -r -p "Please select:" selectTuicAlgorithm
        case ${selectTuicAlgorithm} in
        1)
            tuicAlgorithm="bbr"
            ;;
        2)
            tuicAlgorithm="cubic"
            ;;
        3)
            tuicAlgorithm="new_reno"
            ;;
        *)
            tuicAlgorithm="bbr"
            ;;
        esac
        echoContent yellow "\n ---> Algorithm: ${tuicAlgorithm}\n"
    fi
}

#initTuicConfig() {
#
#    initTuicPort
#    initTuicProtocol
#    cat <<EOF >/etc/v2ray-agent/tuic/conf/config.json
#{
#    "server": "[::]:${tuicPort}",
#    "users": $(initXrayClients 9),
#    "certificate": "/etc/v2ray-agent/tls/${currentHost}.crt",
#    "private_key": "/etc/v2ray-agent/tls/${currentHost}.key",
#    "congestion_control":"${tuicAlgorithm}",
#    "alpn": ["h3"],
#    "log_level": "warn"
#}
#EOF
#}
#EOF
#}

# 添加sing-box路由规则
addSingBoxRouteRule() {
    local outboundTag=$1
    # 域名列表
    local domainList=$2
    # 路由文件名称
    local routingName=$3
    # 读取上次安装内容
    if [[ -f "${singBoxConfigPath}${routingName}.json" ]]; then
        read -r -p " Previous configuration detected , Keep it ?[y/n]:" historyRouteStatus
        if [[ "${historyRouteStatus}" == "y" ]]; then
            domainList="${domainList},$(jq -rc .route.rules[0].rule_set[] "${singBoxConfigPath}${routingName}.json" | awk -F "[_]" '{print $1}' | paste -sd ',')"
            domainList="${domainList},$(jq -rc .route.rules[0].domain_regex[] "${singBoxConfigPath}${routingName}.json" | awk -F "[*]" '{print $2}' | paste -sd ',' | sed 's/\\//g')"
        fi

    fi
    local rules=
    rules=$(initSingBoxRules "${domainList}" "${routingName}")
    # domain精确匹配规则
    local domainRules=
    domainRules=$(echo "${rules}" | jq .domainRules)

    # ruleSet规则集
    local ruleSet=
    ruleSet=$(echo "${rules}" | jq .ruleSet)

    # ruleSet规则tag
    local ruleSetTag=[]
    if [[ "$(echo "${ruleSet}" | jq '.|length')" != "0" ]]; then
        ruleSetTag=$(echo "${ruleSet}" | jq '.|map(.tag)')
    fi
    if [[ -n "${singBoxConfigPath}" ]]; then
        cat <<EOF >"${singBoxConfigPath}${routingName}.json"
{
  "route": {
    "rules": [
      {
        "rule_set":${ruleSetTag},
        "domain_regex":${domainRules},
        "outbound": "${outboundTag}"
      }
    ],
    "rule_set":${ruleSet}
  }
}
EOF
        jq 'if .route.rule_set == [] then del(.route.rule_set) else . end' "${singBoxConfigPath}${routingName}.json" >"${singBoxConfigPath}${routingName}_tmp.json" && mv "${singBoxConfigPath}${routingName}_tmp.json" "${singBoxConfigPath}${routingName}.json"
    fi

}

# 移除sing-box route rule
removeSingBoxRouteRule() {
    local outboundTag=$1
    local delRules
    if [[ -f "${singBoxConfigPath}${outboundTag}_route.json" ]]; then
        delRules=$(jq -r 'del(.route.rules[]|select(.outbound=="'"${outboundTag}"'"))' "${singBoxConfigPath}${outboundTag}_route.json")
        echo "${delRules}" >"${singBoxConfigPath}${outboundTag}_route.json"
    fi
}

# 添加sing-box出站
addSingBoxOutbound() {
    local tag=$1
    local type="ipv4"
    local detour=$2
    if echo "${tag}" | grep -q "IPv6"; then
        type=ipv6
    fi
    if [[ -n "${detour}" ]]; then
        cat <<EOF >"${singBoxConfigPath}${tag}.json"
{
     "outbounds": [
        {
             "type": "direct",
             "tag": "${tag}",
             "detour": "${detour}",
             "domain_resolver": {
                 "server": "local",
                 "strategy": "${type}_only"
             }
        }
    ]
}
EOF
    elif echo "${tag}" | grep -q "direct"; then

        cat <<EOF >"${singBoxConfigPath}${tag}.json"
{
     "outbounds": [
        {
             "type": "direct",
             "tag": "${tag}"
        }
    ]
}
EOF
    elif echo "${tag}" | grep -q "block"; then

        cat <<EOF >"${singBoxConfigPath}${tag}.json"
{
     "outbounds": [
        {
             "type": "block",
             "tag": "${tag}"
        }
    ]
}
EOF
    else
        cat <<EOF >"${singBoxConfigPath}${tag}.json"
{
     "outbounds": [
        {
             "type": "direct",
             "tag": "${tag}",
             "domain_resolver": {
                 "server": "local",
                 "strategy": "${type}_only"
             }
        }
    ]
}
EOF
    fi
}

# 添加Xray-core 出站
addXrayOutbound() {
    local tag=$1 dir=${2:-/etc/v2ray-agent/xray/conf}
    local domainStrategy=

    if echo "${tag}" | grep -q "IPv4"; then
        domainStrategy="ForceIPv4"
    elif echo "${tag}" | grep -q "IPv6"; then
        domainStrategy="ForceIPv6"
    fi

    if [[ -n "${domainStrategy}" && "${tag}" != wireguard_out_* ]]; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
    "outbounds":[
        {
            "protocol":"freedom",
            "settings":{
                "domainStrategy":"${domainStrategy}"
            },
            "tag":"${tag}"
        }
    ]
}
EOF
    fi
    # direct
    if echo "${tag}" | grep -q "direct"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
    "outbounds":[
        {
            "protocol":"freedom",
            "settings": {
                "domainStrategy":"UseIP"
            },
            "tag":"${tag}"
        }
    ]
}
EOF
    fi
    # blackhole
    if echo "${tag}" | grep -q "blackhole"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
    "outbounds":[
        {
            "protocol":"blackhole",
            "tag":"${tag}"
        }
    ]
}
EOF
    fi
    # socks5 outbound
    if echo "${tag}" | grep -q "socks5"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
  "outbounds": [
    {
      "protocol": "socks",
      "tag": "${tag}",
      "settings": {
        "servers": [
          {
            "address": "${socks5RoutingOutboundIP}",
            "port": ${socks5RoutingOutboundPort},
            "users": [
              {
                "user": "${socks5RoutingOutboundUserName}",
                "pass": "${socks5RoutingOutboundPassword}"
              }
            ]
          }
        ]
      }
    }
  ]
}
EOF
    fi
    if echo "${tag}" | grep -q "wireguard_out_IPv4"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
  "outbounds": [
    {
      "protocol": "wireguard",
      "settings": {
        "secretKey": "${secretKeyWarpReg}",
        "address": [
          "${address}"
        ],
        "peers": [
          {
            "publicKey": "${publicKeyWarpReg}",
            "allowedIPs": [
              "0.0.0.0/0",
              "::/0"
            ],
            "endpoint": "162.159.192.1:2408"
          }
        ],
        "reserved": ${reservedWarpReg},
        "mtu": 1280
      },
      "tag": "${tag}"
    }
  ]
}
EOF
    fi
    if echo "${tag}" | grep -q "wireguard_out_IPv6"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
  "outbounds": [
    {
      "protocol": "wireguard",
      "settings": {
        "secretKey": "${secretKeyWarpReg}",
        "address": [
          "${address}"
        ],
        "peers": [
          {
            "publicKey": "${publicKeyWarpReg}",
            "allowedIPs": [
              "0.0.0.0/0",
              "::/0"
            ],
            "endpoint": "162.159.192.1:2408"
          }
        ],
        "reserved": ${reservedWarpReg},
        "mtu": 1280
      },
      "tag": "${tag}"
    }
  ]
}
EOF
    fi
    if echo "${tag}" | grep -q "vmess-out"; then
        cat <<EOF >"${dir}/${tag}.json" || return 1
{
  "outbounds": [
    {
      "tag": "${tag}",
      "protocol": "vmess",
      "streamSettings": {
        "network": "ws",
        "security": "tls",
        "tlsSettings": {},
        "wsSettings": {
          "path": "${setVMessWSTLSPath}"
        }
      },
      "mux": {
        "enabled": true,
        "concurrency": 8
      },
      "settings": {
        "vnext": [
          {
            "address": "${setVMessWSTLSAddress}",
            "port": "${setVMessWSTLSPort}",
            "users": [
              {
                "id": "${setVMessWSTLSUUID}",
                "security": "auto",
                "alterId": 0
              }
            ]
          }
        ]
      }
    }
  ]
}
EOF
    fi
}

# 删除 Xray-core出站
removeXrayOutbound() {
    local tag=$1
    local policy=/etc/v2ray-agent/xray/routing-policy.json
    if [[ -f "$policy" ]] && jq -e --arg tag "$tag" '
      .mode=="global" and .global_outbound_tag==$tag' "$policy" >/dev/null; then
        xrayRoutingApply rules false || return 1
    fi
    if [[ -f "$policy" ]] && jq -e --arg tag "$tag" '
      .rule_default_outbound_tag==$tag' "$policy" >/dev/null; then
        xrayRoutingError "$tag: outbound is still selected by routing policy"
        return 1
    fi
    if [[ -f "/etc/v2ray-agent/xray/conf/${tag}.json" ]]; then
        rm "/etc/v2ray-agent/xray/conf/${tag}.json" >/dev/null 2>&1
    fi
}
# 移除sing-box配置
removeSingBoxConfig() {

    local tag=$1
    if [[ -f "${singBoxConfigPath}${tag}.json" ]]; then
        rm "${singBoxConfigPath}${tag}.json"
    fi
}

# 初始化wireguard出站信息
addSingBoxWireGuardEndpoints() {
    local type=$1

    cat <<EOF >"${singBoxConfigPath}wireguard_endpoints_${type}.json"
{
     "endpoints": [
        {
            "type": "wireguard",
            "tag": "wireguard_endpoints_${type}",
            "address": [
                "${address}"
            ],
            "private_key": "${secretKeyWarpReg}",
            "peers": [
                {
                  "address": "162.159.192.1",
                  "port": 2408,
                  "public_key": "${publicKeyWarpReg}",
                  "reserved":${reservedWarpReg},
                  "allowed_ips": ["0.0.0.0/0","::/0"]
                }
            ]
        }
    ]
}
EOF
}

# 初始化 sing-box Hysteria2 配置
initSingBoxHysteria2Config() {
    echoContent skyBlue "\n Progress $1/${totalProgress} : Initialize Hysteria2 configuration "

    initHysteriaPort
    initHysteria2Network

    cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/hysteria2.json
{
    "inbounds": [
        {
            "type": "hysteria2",
            "listen": "::",
            "listen_port": ${hysteriaPort},
            "users": $(initXrayClients 6),
            "up_mbps":${hysteria2ClientDownloadSpeed},
            "down_mbps":${hysteria2ClientUploadSpeed},
            "tls": {
                "enabled": true,
                "server_name":"${currentHost}",
                "alpn": [
                    "h3"
                ],
                "certificate_path": "/etc/v2ray-agent/tls/${currentHost}.crt",
                "key_path": "/etc/v2ray-agent/tls/${currentHost}.key"
            }
        }
    ]
}
EOF
}

# sing-box Tuic安装
singBoxTuicInstall() {
    if ! echo "${currentInstallProtocolType}" | grep -qE ",0,|,1,|,2,|,3,|,4,|,5,|,6,|,9,|,10,|,13,|,14,"; then
        echoContent red "\n ---> A certificate is required , To install Tuic, First install a protocol with TLS label "
        exit 0
    fi

    totalProgress=5
    installSingBox 1 || return 1
    selectCustomInstallType=",9,"
    initSingBoxConfig custom 2 true || return 1
    installSingBoxService 3 || return 1
    reloadCore
    showAccounts 4
}

# sing-box hy2安装
singBoxHysteria2Install() {
    if ! echo "${currentInstallProtocolType}" | grep -qE ",0,|,1,|,2,|,3,|,4,|,5,|,6,|,9,|,10,|,13,|,14,"; then
        echoContent red "\n ---> A certificate is required , To install Hysteria2, First install a protocol with TLS label "
        exit 0
    fi

    totalProgress=5
    installSingBox 1 || return 1
    selectCustomInstallType=",6,"
    initSingBoxConfig custom 2 true || return 1
    installSingBoxService 3 || return 1
    reloadCore
    showAccounts 4
}

# Initialize sing-box local DNS resolver
initSingBoxLocalDNSConfig() {
    local singBoxConfigDir="/etc/v2ray-agent/sing-box/conf/config"
    local singBoxDNSConfigPath="${singBoxConfigDir}/dns.json"

    mkdir -p "${singBoxConfigDir}" || return 1
    local file
    # Resolver tags are shared across all fragments, including standalone SOCKS5.
    for file in "${singBoxConfigDir}/"*.json; do
        [[ -f "${file}" ]] || continue
        if jq -e 'any(.dns.servers[]?; .tag == "local")' "${file}" >/dev/null 2>&1; then
            return 0
        fi
    done
    if [[ -f "${singBoxDNSConfigPath}" ]] && jq empty "${singBoxDNSConfigPath}" >/dev/null 2>&1; then
        jq '
          . = (if type == "object" then . else {} end)
          | .dns = (if (.dns | type) == "object" then .dns else {} end)
          | .dns.servers = (if ((.dns.servers | type) == "array" and all(.dns.servers[]?; type == "object")) then .dns.servers else [] end)
          | if any(.dns.servers[]?; .tag == "local") then .
            elif any(.dns.servers[]?; .type == "local" and ((.tag // "") == "")) then
              .dns.servers |= map(if .type == "local" and ((.tag // "") == "") then .tag = "local" else . end)
            else
              .dns.servers += [{"tag": "local", "type": "local"}]
            end
        ' "${singBoxDNSConfigPath}" >"${singBoxDNSConfigPath}.tmp" && mv "${singBoxDNSConfigPath}.tmp" "${singBoxDNSConfigPath}"
    else
        cat <<EOF >"${singBoxDNSConfigPath}"
{
    "dns": {
        "servers": [
            {
                "tag": "local",
                "type": "local"
            }
        ]
    }
}
EOF
    fi
}

# Migrate outbound fragments generated by earlier script versions
initSingBoxHTTPClientConfig() {
    local singBoxConfigDir="/etc/v2ray-agent/sing-box/conf/config"
    local file clientExists=false

    initSingBoxLocalDNSConfig || return 1
    # Reuse external client definitions; this managed fragment still sets the default.
    for file in "${singBoxConfigDir}/"*.json; do
        [[ -f "${file}" && "${file}" != "${singBoxConfigDir}/00_http_clients.json" ]] || continue
        if jq -e 'any(.http_clients[]?; .tag == "rule_set_http")' "${file}" >/dev/null 2>&1; then
            clientExists=true
            break
        fi
    done
    jq -n --argjson exists "${clientExists}" '
      {route:{default_http_client:"rule_set_http"}} +
      (if $exists then {} else {http_clients:[{tag:"rule_set_http"}]} end)' \
        >"${singBoxConfigDir}/00_http_clients.json.tmp" &&
        mv -f "${singBoxConfigDir}/00_http_clients.json.tmp" "${singBoxConfigDir}/00_http_clients.json"
}

# 合并config
singBoxMergeConfig() (
    local configDir=/etc/v2ray-agent/sing-box/conf
    local tmpDir
    if [[ "$1" != preserve ]]; then initSingBoxHTTPClientConfig || return 1; fi
    tmpDir=$(mktemp -d "${configDir}/.merge.XXXXXX") || return 1
    trap 'rm -rf "${tmpDir}"' EXIT
    /etc/v2ray-agent/sing-box/sing-box merge "${tmpDir}/config.json" \
        -C "${configDir}/config/" -D "${configDir}/" >/dev/null 2>&1 &&
        socks5OutboundPrepareSingBoxMerged "${tmpDir}/config.json" "${tmpDir}" &&
        /etc/v2ray-agent/sing-box/sing-box check -c "${tmpDir}/config.json" -D "${configDir}/" >/dev/null 2>&1 &&
        chmod 600 "${tmpDir}/config.json" && mv -f "${tmpDir}/config.json" "${configDir}/config.json"
    local result=$?
    # Rollback can call this function from an EXIT trap; clean up explicitly there too.
    rm -rf "${tmpDir}"
    return "${result}"
)

#initXrayFrontingConfig() {
#    if [[ -z "${configPath}" ]]; then
#        menu
#        exit 0
#    fi
#    if [[ "${coreInstallType}" != "1" ]]; then
#    fi
#    local xtlsType=
#    if echo ${currentInstallProtocolType} | grep -q trojan; then
#        xtlsType=VLESS
#    else
#        xtlsType=Trojan
#    fi
#
#    echoContent red "\n=============================================================="
#
#    echoContent red "=============================================================="
#    if [[ "${selectType}" == "1" ]]; then
#
#        if [[ "${xtlsType}" == "Trojan" ]]; then
#
#            local VLESSConfig
#            VLESSConfig=$(cat ${configPath}${frontingType}.json)
#            VLESSConfig=${VLESSConfig//"id"/"password"}
#            VLESSConfig=${VLESSConfig//VLESSTCP/TrojanTCPXTLS}
#            VLESSConfig=${VLESSConfig//VLESS/Trojan}
#            VLESSConfig=${VLESSConfig//"vless"/"trojan"}
#            VLESSConfig=${VLESSConfig//"id"/"password"}
#
#            echo "${VLESSConfig}" | jq . >${configPath}02_trojan_TCP_inbounds.json
#            rm ${configPath}${frontingType}.json
#        elif [[ "${xtlsType}" == "VLESS" ]]; then
#
#            local VLESSConfig
#            VLESSConfig=$(cat ${configPath}02_trojan_TCP_inbounds.json)
#            VLESSConfig=${VLESSConfig//"password"/"id"}
#            VLESSConfig=${VLESSConfig//TrojanTCPXTLS/VLESSTCP}
#            VLESSConfig=${VLESSConfig//Trojan/VLESS}
#            VLESSConfig=${VLESSConfig//"trojan"/"vless"}
#            VLESSConfig=${VLESSConfig//"password"/"id"}
#
#            echo "${VLESSConfig}" | jq . >${configPath}02_VLESS_TCP_inbounds.json
#            rm ${configPath}02_trojan_TCP_inbounds.json
#        fi
#        reloadCore
#    fi
#
#    exit 0
#}
#            VLESSConfig=${VLESSConfig//"trojan"/"vless"}
#            VLESSConfig=${VLESSConfig//"password"/"id"}
#
#            echo "${VLESSConfig}" | jq . >${configPath}02_VLESS_TCP_inbounds.json
#            rm ${configPath}02_trojan_TCP_inbounds.json
#        fi
#        reloadCore
#    fi
#
#    exit 0
#}

# 初始化sing-box端口
initSingBoxPort() {
    local port=$1
    if [[ -n "${port}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p " Previous port detected , Use ?[y/n]:" historyPort
        if [[ "${historyPort}" != "y" ]]; then
            port=
        else
            echo "${port}"
        fi
    elif [[ -n "${port}" && -n "${lastInstallationConfig}" ]]; then
        echo "${port}"
    fi
    if [[ -z "${port}" ]]; then
        read -r -p ' Enter a custom port [ Must be valid ], Ports must be unique , [ Enter ] Random port :' port
        if [[ -z "${port}" ]]; then
            port=$((RANDOM % 50001 + 10000))
        fi
        if ((port >= 1 && port <= 65535)); then
            allowPort "${port}"
            allowPort "${port}" "udp"
            echo "${port}"
        else
            echoContent red " ---> Port input error"
            exit 0
        fi
    fi
}

#Initialize Xray configuration file
initXrayConfig() {
    coreInstallType=1
    configPath=/etc/v2ray-agent/xray/conf/
    mkdir -p "${configPath}"
    echo "port:${port}"
    echoContent skyBlue "\nProgress$2/${totalProgress}: Initializing Xray configuration"
    echo
    local uuid=
    local addClientsStatus=
    if [[ -n "${currentUUID}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p "Read the last user configuration. Do you want to use the last installed configuration? [y/n]:" historyUUIDStatus
        if [[ "${historyUUIDStatus}" == "y" ]]; then
            addClientsStatus=true
            echoContent green "\n ---> Used successfully"
        fi
    elif [[ -n "${currentUUID}" && -n "${lastInstallationConfig}" ]]; then
        addClientsStatus=true
    fi

    if [[ -z "${addClientsStatus}" ]]; then
        echoContent yellow "Please enter custom UUID [need to be legal], [Enter] random UUID"
        read -r -p 'UUID:' customUUID

        if [[ -n ${customUUID} ]]; then
            uuid=${customUUID}
        else
            uuid=$(/etc/v2ray-agent/xray/xray uuid)
        fi

        echoContent yellow "\n Enter a custom username [ Must be valid ], [ Enter ] Random username "
        read -r -p ' Username :' customEmail
        if [[ -z ${customEmail} ]]; then
            customEmail="$(echo "${uuid}" | cut -d "-" -f 1)-VLESS_TCP/TLS_Vision"
        fi
    fi

    if [[ -z "${addClientsStatus}" && -z "${uuid}" ]]; then
        addClientsStatus=
        echoContent red "\n ---> uuid reading error, randomly generated"
        uuid=$(/etc/v2ray-agent/xray/xray uuid)
    fi

    if [[ -n "${uuid}" ]]; then
        currentClients='[{"id":"'${uuid}'","add":"'${add}'","flow":"xtls-rprx-vision","email":"'${customEmail}'"}]'
        echoContent green "\n ${customEmail}:${uuid}"
        echo
    fi

    # log
    if [[ ! -f "/etc/v2ray-agent/xray/conf/00_log.json" ]]; then

        cat <<EOF >/etc/v2ray-agent/xray/conf/00_log.json
{
  "log": {
    "error": "/etc/v2ray-agent/xray/error.log",
    "loglevel": "warning",
    "dnsLog": false
  }
}
EOF
    fi

    if [[ ! -f "/etc/v2ray-agent/xray/conf/12_policy.json" ]]; then

        cat <<EOF >/etc/v2ray-agent/xray/conf/12_policy.json
{
  "policy": {
      "levels": {
          "0": {
              "handshake": $((1 + RANDOM % 4)),
              "connIdle": $((250 + RANDOM % 51))
          }
      }
  }
}
EOF
    fi

    [[ -f "${configPath}z_direct_outbound.json" ]] || addXrayOutbound "z_direct_outbound"
    # dns
    if [[ -n "${3:-}" && ! -f "${configPath}11_dns.json" ]]; then
        printf '%s\n' '{"dns":{"servers":["localhost"]}}' >"${configPath}11_dns.json" || return 1
    fi
    # routing
    # VLESS_TCP_TLS_Vision
    # VLESS_TCP_TLS_Vision
    local fallbacksList='{"dest":31300,"xver":1},{"alpn":"h2","dest":31302,"xver":1}'

    # trojan
    if echo "${selectCustomInstallType}" | grep -q ",4," || [[ "$1" == "all" ]]; then
        fallbacksList='{"dest":31296,"xver":1},{"alpn":"h2","dest":31302,"xver":1}'
        cat <<EOF >/etc/v2ray-agent/xray/conf/04_trojan_TCP_inbounds.json
{
"inbounds":[
	{
	  "port": 31296,
	  "listen": "127.0.0.1",
	  "protocol": "trojan",
	  "tag":"trojanTCP",
	  "settings": {
		"clients": $(initXrayClients 4),
		"fallbacks":[
			{
			    "dest":"31300",
			    "xver":1
			}
		]
	  },
	  "streamSettings": {
		"network": "tcp",
		"security": "none",
		"tcpSettings": {
			"acceptProxyProtocol": true
		}
	  }
	}
	]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/04_trojan_TCP_inbounds.json >/dev/null 2>&1
    fi

    # VLESS_WS_TLS
    if echo "${selectCustomInstallType}" | grep -q ",1," || [[ "$1" == "all" ]]; then
        fallbacksList=${fallbacksList}',{"path":"/'${customPath}'ws","dest":31297,"xver":1}'
        cat <<EOF >/etc/v2ray-agent/xray/conf/03_VLESS_WS_inbounds.json
{
"inbounds":[
    {
	  "port": 31297,
	  "listen": "127.0.0.1",
	  "protocol": "vless",
	  "tag":"VLESSWS",
	  "settings": {
		"clients": $(initXrayClients 1),
		"decryption": "none"
	  },
	  "streamSettings": {
		"network": "ws",
		"security": "none",
		"wsSettings": {
		  "acceptProxyProtocol": true,
		  "path": "/${customPath}ws"
		}
	  }
	}
]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/03_VLESS_WS_inbounds.json >/dev/null 2>&1
    fi
    # VLESS_Reality_XHTTP_TLS
    if echo "${selectCustomInstallType}" | grep -q ",12," || [[ "$1" == "all" ]]; then
        initXrayXHTTPort
        initRealityClientServersName
        initRealityKey
        initRealityMldsa65
        cat <<EOF >/etc/v2ray-agent/xray/conf/12_VLESS_XHTTP_inbounds.json
{
"inbounds":[
    {
	  "port": ${xHTTPort},
	  "listen": "0.0.0.0",
	  "protocol": "vless",
	  "tag":"VLESSRealityXHTTP",
	  "settings": {
		"clients": $(initXrayClients 12),
		"decryption": "none"
	  },
	  "streamSettings": {
		"network": "xhttp",
		"security": "reality",
		"realitySettings": {
            "show": false,
            "target": "${realityServerName}:${realityDomainPort}",
            "xver": 0,
            "serverNames": [
                "${realityServerName}"
            ],
            "privateKey": "${realityPrivateKey}",
            "publicKey": "${realityPublicKey}",
            "mldsa65Seed": "${realityMldsa65Seed}",
            "mldsa65Verify": "${realityMldsa65Verify}",
            "minClientVer": "1.8.2",
            "maxTimeDiff": 70000,
            "shortIds": [
                "",
                "6ba85179e30d4fc2"
            ]
        },
        "xhttpSettings": {
            "host": "${realityServerName}",
            "path": "/${customPath}xHTTP",
            "mode": "auto"
        }
	  }
	}
]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/12_VLESS_XHTTP_inbounds.json >/dev/null 2>&1
    fi
    # VLESS XHTTP TLS (Xray only, without Nginx)
    if echo "${selectCustomInstallType}" | grep -q ",14," || [[ "$1" == "all" ]]; then
        initXrayXHTTPTLSPort

        buildXrayXHTTPTLSConfig "${xHTTPTLSPort}" "${domain}" "${customPath}" "$(initXrayClients 14)" | jq . >"${configPath}14_VLESS_XHTTP_TLS_inbounds.json"
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/14_VLESS_XHTTP_TLS_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",6,"; then
        initHysteriaPort
        initHysteria2Network
        saveXrayHysteria2Network || return 1
        cat <<EOF >/etc/v2ray-agent/xray/conf/06_hysteria2_inbounds.json
{
  "inbounds": [{
    "listen": "::",
    "port": ${hysteriaPort},
    "protocol": "hysteria",
    "tag": "hysteria",
    "settings": {
      "version": 2,
      "users": $(initXrayClients 6)
    },
    "streamSettings": {
      "network": "hysteria",
      "security": "tls",
      "tlsSettings": {
        "serverName": "${domain:-${currentHost}}",
        "certificates": [{"certificateFile": "/etc/v2ray-agent/tls/${domain:-${currentHost}}.crt", "keyFile": "/etc/v2ray-agent/tls/${domain:-${currentHost}}.key"}]
      },
      "hysteriaSettings": {
        "version": 2,
        "masquerade": {
          "type": "file",
          "dir": "${nginxStaticPath}"
        }
      }
    }
  }]
}
EOF
    elif [[ -z "$3" ]]; then
        rm -f /etc/v2ray-agent/xray/conf/06_hysteria2_inbounds.json
        rm -f /etc/v2ray-agent/xray/hysteria2_network.json
    fi

    if echo "${selectCustomInstallType}" | grep -q ",3," || [[ "$1" == "all" ]]; then
        fallbacksList=${fallbacksList}',{"path":"/'${customPath}'vws","dest":31299,"xver":1}'
        cat <<EOF >/etc/v2ray-agent/xray/conf/05_VMess_WS_inbounds.json
{
    "inbounds":[
        {
          "listen": "127.0.0.1",
          "port": 31299,
          "protocol": "vmess",
          "tag":"VMessWS",
          "settings": {
            "clients": $(initXrayClients 3)
          },
          "streamSettings": {
            "network": "ws",
            "security": "none",
            "wsSettings": {
              "acceptProxyProtocol": true,
              "path": "/${customPath}vws"
            }
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/05_VMess_WS_inbounds.json >/dev/null 2>&1
    fi
    # VLESS_gRPC
    #    if echo "${selectCustomInstallType}" | grep -q ",5," || [[ "$1" == "all" ]]; then
    #        cat <<EOF >/etc/v2ray-agent/xray/conf/06_VLESS_gRPC_inbounds.json
    #{
    #    "inbounds":[
    #        {
    #            "port": 31301,
    #            "listen": "127.0.0.1",
    #            "protocol": "vless",
    #            "tag":"VLESSGRPC",
    #            "settings": {
    #                "clients": $(initXrayClients 5),
    #                "decryption": "none"
    #            },
    #            "streamSettings": {
    #                "network": "grpc",
    #                "grpcSettings": {
    #                    "serviceName": "${customPath}grpc"
    #                }
    #            }
    #        }
    #    ]
    #}
    #EOF
    #    elif [[ -z "$3" ]]; then
    #        rm /etc/v2ray-agent/xray/conf/06_VLESS_gRPC_inbounds.json >/dev/null 2>&1
    #    fi

    # VLESS Vision
    if echo "${selectCustomInstallType}" | grep -q ",0," || [[ "$1" == "all" ]]; then

        cat <<EOF >/etc/v2ray-agent/xray/conf/02_VLESS_TCP_inbounds.json
{
    "inbounds":[
        {
          "port": ${port},
          "protocol": "vless",
          "tag":"VLESSTCP",
          "settings": {
            "clients":$(initXrayClients 0),
            "decryption": "none",
            "fallbacks": [
                ${fallbacksList}
            ]
          },
          "add": "${add}",
          "streamSettings": {
            "network": "tcp",
            "security": "tls",
            "tlsSettings": {
              "rejectUnknownSni": true,
              "minVersion": "1.2",
              "certificates": [
                {
                  "certificateFile": "/etc/v2ray-agent/tls/${domain}.crt",
                  "keyFile": "/etc/v2ray-agent/tls/${domain}.key",
                  "ocspStapling": 3600
                }
              ]
            }
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/02_VLESS_TCP_inbounds.json >/dev/null 2>&1
    fi

    # VLESS_TCP/reality
    if echo "${selectCustomInstallType}" | grep -q ",7," || [[ "$1" == "all" ]]; then
        echoContent skyBlue "\n===================== Configure VLESS+Reality ==================== =\n"

        initXrayRealityPort
        initRealityClientServersName
        initRealityKey
        initRealityMldsa65
        echo 1
        cat <<EOF >/etc/v2ray-agent/xray/conf/07_VLESS_vision_reality_inbounds.json
{
  "inbounds": [
    {
      "tag": "dokodemo-in-VLESSReality",
      "port": ${realityPort},
      "protocol": "dokodemo-door",
      "settings": {
        "address": "127.0.0.1",
        "port": 45987,
        "network": "tcp"
      },
      "sniffing": {
        "enabled": true,
        "destOverride": [
          "tls"
        ],
        "routeOnly": true
      }
    },
    {
      "listen": "127.0.0.1",
      "port": 45987,
      "protocol": "vless",
      "settings": {
        "clients": $(initXrayClients 7),
        "decryption": "none",
        "fallbacks":[
        ]
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "show": false,
          "target": "${realityServerName}:${realityDomainPort}",
          "xver": 0,
          "serverNames": [
            "${realityServerName}"
          ],
          "privateKey": "${realityPrivateKey}",
          "publicKey": "${realityPublicKey}",
          "mldsa65Seed": "${realityMldsa65Seed}",
          "mldsa65Verify": "${realityMldsa65Verify}",
          "minClientVer": "1.8.2",
          "maxTimeDiff": 70000,
          "shortIds": [
            "",
            "6ba85179e30d4fc2"
          ]
        }
      },
      "sniffing": {
        "enabled": true,
        "destOverride": [
          "http",
          "tls",
          "quic"
        ],
        "routeOnly": true
      }
    }
  ]
}
EOF
        #        cat <<EOF >/etc/v2ray-agent/xray/conf/08_VLESS_vision_gRPC_inbounds.json
        #{
        #  "inbounds": [
        #    {
        #      "port": 31305,
        #      "listen": "127.0.0.1",
        #      "protocol": "vless",
        #      "tag": "VLESSRealityGRPC",
        #      "settings": {
        #        "clients": $(initXrayClients 8),
        #        "decryption": "none"
        #      },
        #      "streamSettings": {
        #            "network": "grpc",
        #            "grpcSettings": {
        #                "serviceName": "grpc",
        #                "multiMode": true
        #            },
        #            "sockopt": {
        #                "acceptProxyProtocol": true
        #            }
        #      }
        #    }
        #  ]
        #}
        #EOF

    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/xray/conf/07_VLESS_vision_reality_inbounds.json >/dev/null 2>&1
        rm /etc/v2ray-agent/xray/conf/08_VLESS_vision_gRPC_inbounds.json >/dev/null 2>&1
    fi
    echo 2
    installSniffing
    addXrayOutbound blackhole_out || return 1
    if [[ -z "${3:-}" ]]; then
        xrayRoutingApply reset false || return 1
    else
        if [[ ! -f "${configPath}09_routing.json" ]]; then
            initXrayRoutingRules "${configPath}09_routing.json" || return 1
        fi
        xrayRoutingApply keep false || return 1
    fi
}

initXrayRoutingRules() {
    cat >"$1" <<'EOF'
{
  "routing": {
    "rules": [
      {
        "type": "field",
        "domain": [
          "domain:gstatic.com",
          "domain:googleapis.com",
	  "domain:googleapis.cn"
        ],
        "outboundTag": "z_direct_outbound"
      }
    ]
  }
}
EOF
}

# 初始化TCP Brutal
initTCPBrutal() {
    echoContent skyBlue "\n Progress $2/${totalProgress} : Initialize TCP_Brutal configuration "
    read -r -p " Use TCP_Brutal?[y/n]:" tcpBrutalStatus
    if [[ "${tcpBrutalStatus}" == "y" ]]; then
        read -r -p " Enter the peak local download speed ( Default : 100, Unit : Mbps):" tcpBrutalClientDownloadSpeed
        if [[ -z "${tcpBrutalClientDownloadSpeed}" ]]; then
            tcpBrutalClientDownloadSpeed=100
        fi

        read -r -p " Enter the peak local upload speed ( Default : 50, Unit : Mbps):" tcpBrutalClientUploadSpeed
        if [[ -z "${tcpBrutalClientUploadSpeed}" ]]; then
            tcpBrutalClientUploadSpeed=50
        fi
    fi
}
# 初始化sing-box配置文件
initSingBoxConfig() {
    echoContent skyBlue "\n Progress $2/${totalProgress} : Initialize sing-box configuration "

    echo
    local uuid=
    local addClientsStatus=
    local sslDomain=
    if [[ -n "${domain}" ]]; then
        sslDomain="${domain}"
    elif [[ -n "${currentHost}" ]]; then
        sslDomain="${currentHost}"
    fi
    if [[ -n "${currentUUID}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p "Read the last user configuration. Do you want to use the last installed configuration? [y/n]:" historyUUIDStatus
        if [[ "${historyUUIDStatus}" == "y" ]]; then
            addClientsStatus=true
            echoContent green "\n ---> Used successfully"
        fi
    elif [[ -n "${currentUUID}" && -n "${lastInstallationConfig}" ]]; then
        addClientsStatus=true
    fi

    if [[ -z "${addClientsStatus}" ]]; then
        echoContent yellow "Please enter custom UUID [need to be legal], [Enter] random UUID"
        read -r -p 'UUID:' customUUID

        if [[ -n ${customUUID} ]]; then
            uuid=${customUUID}
        else
            uuid=$(/etc/v2ray-agent/sing-box/sing-box generate uuid)
        fi

        echoContent yellow "\n Enter a custom username [ Must be valid ], [ Enter ] Random username "
        read -r -p ' Username :' customEmail
        if [[ -z ${customEmail} ]]; then
            customEmail="$(echo "${uuid}" | cut -d "-" -f 1)-VLESS_TCP/TLS_Vision"
        fi
    fi

    if [[ -z "${addClientsStatus}" && -z "${uuid}" ]]; then
        addClientsStatus=
        echoContent red "\n ---> uuid reading error, randomly generated"
        uuid=$(/etc/v2ray-agent/sing-box/sing-box generate uuid)
    fi

    if [[ -n "${uuid}" ]]; then
        currentClients='[{"uuid":"'${uuid}'","flow":"xtls-rprx-vision","name":"'${customEmail}'"}]'
        echoContent yellow "\n ${customEmail}:${uuid}"
    fi

    # VLESS Vision
    if echo "${selectCustomInstallType}" | grep -q ",0," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n===================== configuration VLESS+Vision =====================\n"
        echoContent skyBlue "\n Configure VLESS+Vision protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVLESSVisionPort}")
        echoContent green "\n ---> VLESS_Vision Port : ${result[-1]}"

        checkDNSIP "${domain}"
        removeNginxDefaultConf
        handleSingBox stop

        checkPortOpen "${result[-1]}" "${domain}" || return 1
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/02_VLESS_TCP_inbounds.json
{
    "inbounds":[
        {
          "type": "vless",
          "listen":"::",
          "listen_port":${result[-1]},
          "tag":"VLESSTCP",
          "users":$(initSingBoxClients 0),
          "tls":{
            "server_name": "${sslDomain}",
            "enabled": true,
            "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
            "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/02_VLESS_TCP_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",1," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n===================== configuration VLESS+WS =====================\n"
        echoContent skyBlue "\n Configure VLESS+WS protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVLESSWSPort}")
        echoContent green "\n ---> VLESS_WS Port : ${result[-1]}"

        checkDNSIP "${domain}"
        removeNginxDefaultConf
        handleSingBox stop
        randomPathFunction
        checkPortOpen "${result[-1]}" "${domain}" || return 1
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/03_VLESS_WS_inbounds.json
{
    "inbounds":[
        {
          "type": "vless",
          "listen":"::",
          "listen_port":${result[-1]},
          "tag":"VLESSWS",
          "users":$(initSingBoxClients 1),
          "tls":{
            "server_name": "${sslDomain}",
            "enabled": true,
            "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
            "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
          },
          "transport": {
            "type": "ws",
            "path": "/${currentPath}ws",
            "max_early_data": 2048,
            "early_data_header_name": "Sec-WebSocket-Protocol"
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/03_VLESS_WS_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",3," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n===================== configuration VMess+ws =====================\n"
        echoContent skyBlue "\n Configure VMess+ws protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVMessWSPort}")
        echoContent green "\n ---> VMess_ws Port : ${result[-1]}"

        checkDNSIP "${domain}"
        removeNginxDefaultConf
        handleSingBox stop
        randomPathFunction
        checkPortOpen "${result[-1]}" "${domain}" || return 1
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/05_VMess_WS_inbounds.json
{
    "inbounds":[
        {
          "type": "vmess",
          "listen":"::",
          "listen_port":${result[-1]},
          "tag":"VMessWS",
          "users":$(initSingBoxClients 3),
          "tls":{
            "server_name": "${sslDomain}",
            "enabled": true,
            "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
            "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
          },
          "transport": {
            "type": "ws",
            "path": "/${currentPath}",
            "max_early_data": 2048,
            "early_data_header_name": "Sec-WebSocket-Protocol"
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/05_VMess_WS_inbounds.json >/dev/null 2>&1
    fi

    # VLESS_Reality_Vision
    if echo "${selectCustomInstallType}" | grep -q ",7," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n================= configuration VLESS+Reality+Vision =================\n"
        initRealityClientServersName
        initRealityKey
        echoContent skyBlue "\n Configure VLESS+Reality+Vision protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVLESSRealityVisionPort}")
        echoContent green "\n ---> VLESS_Reality_Vision Port : ${result[-1]}"
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/07_VLESS_vision_reality_inbounds.json
{
  "inbounds": [
    {
      "type": "vless",
      "listen":"::",
      "listen_port":${result[-1]},
      "tag": "VLESSReality",
      "users":$(initSingBoxClients 7),
      "tls": {
        "enabled": true,
        "server_name": "${realityServerName}",
        "reality": {
            "enabled": true,
            "handshake":{
                "server": "${realityServerName}",
                "server_port":${realityDomainPort}
            },
            "private_key": "${realityPrivateKey}",
            "short_id": [
                "",
                "6ba85179e30d4fc2"
            ]
        }
      }
    }
  ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/07_VLESS_vision_reality_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",8," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n================== configuration VLESS+Reality+gRPC ==================\n"
        initRealityClientServersName
        initRealityKey
        echoContent skyBlue "\n Configure VLESS+Reality+gRPC protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVLESSRealityGRPCPort}")
        echoContent green "\n ---> VLESS_Reality_gPRC Port : ${result[-1]}"
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/08_VLESS_vision_gRPC_inbounds.json
{
  "inbounds": [
    {
      "type": "vless",
      "listen":"::",
      "listen_port":${result[-1]},
      "users":$(initSingBoxClients 8),
      "tag": "VLESSRealityGRPC",
      "tls": {
        "enabled": true,
        "server_name": "${realityServerName}",
        "reality": {
            "enabled": true,
            "handshake":{
                "server":"${realityServerName}",
                "server_port":${realityDomainPort}
            },
            "private_key": "${realityPrivateKey}",
            "short_id": [
                "",
                "6ba85179e30d4fc2"
            ]
        }
      },
      "transport": {
          "type": "grpc",
          "service_name": "grpc"
      }
    }
  ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/08_VLESS_vision_gRPC_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",6," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n================== configuration Hysteria2 ==================\n"
        echoContent skyBlue "\n Configure Hysteria2 protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxHysteria2Port}")
        echoContent green "\n ---> Hysteria2 Port : ${result[-1]}"
        initHysteria2Network
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/06_hysteria2_inbounds.json
{
    "inbounds": [
        {
            "type": "hysteria2",
            "tag": "hysteria2",
            "listen": "::",
            "listen_port": ${result[-1]},
            "users": $(initSingBoxClients 6),
            "up_mbps":${hysteria2ClientDownloadSpeed},
            "down_mbps":${hysteria2ClientUploadSpeed},
            "tls": {
                "enabled": true,
                "server_name":"${sslDomain}",
                "alpn": [
                    "h3"
                ],
                "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
                "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
            }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/06_hysteria2_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",4," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n================== configuration Trojan ==================\n"
        echoContent skyBlue "\n Configure Trojan protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxTrojanPort}")
        echoContent green "\n ---> Trojan Port : ${result[-1]}"
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/04_trojan_TCP_inbounds.json
{
    "inbounds": [
        {
            "type": "trojan",
            "listen": "::",
            "listen_port": ${result[-1]},
            "users": $(initSingBoxClients 4),
            "tls": {
                "enabled": true,
                "server_name":"${sslDomain}",
                "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
                "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
            }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/04_trojan_TCP_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",9," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n==================== configuration Tuic =====================\n"
        echoContent skyBlue "\n Configure Tuic protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxTuicPort}")
        echoContent green "\n ---> Tuic Port : ${result[-1]}"
        initTuicProtocol
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/09_tuic_inbounds.json
{
     "inbounds": [
        {
            "type": "tuic",
            "listen": "::",
            "tag": "singbox-tuic-in",
            "listen_port": ${result[-1]},
            "users": $(initSingBoxClients 9),
            "congestion_control": "${tuicAlgorithm}",
            "tls": {
                "enabled": true,
                "server_name":"${sslDomain}",
                "alpn": [
                    "h3"
                ],
                "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
                "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
            }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/09_tuic_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",10," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n==================== configuration Naive =====================\n"
        echoContent skyBlue "\n Configure Naive protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxNaivePort}")
        echoContent green "\n ---> Naive Port : ${result[-1]}"
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/10_naive_inbounds.json
{
     "inbounds": [
        {
            "type": "naive",
            "listen": "::",
            "tag": "singbox-naive-in",
            "listen_port": ${result[-1]},
            "users": $(initSingBoxClients 10),
            "tls": {
                "enabled": true,
                "server_name":"${sslDomain}",
                "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
                "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
            }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/10_naive_inbounds.json >/dev/null 2>&1
    fi
    if echo "${selectCustomInstallType}" | grep -q ",11," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n===================== configuration VMess+HTTPUpgrade =====================\n"
        echoContent skyBlue "\n Configure VMess+HTTPUpgrade protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxVMessHTTPUpgradePort}")
        echoContent green "\n ---> VMess_HTTPUpgrade Port : ${result[-1]}"

        checkDNSIP "${domain}"
        removeNginxDefaultConf
        handleSingBox stop
        randomPathFunction
        rm -rf "${nginxConfigPath}sing_box_VMess_HTTPUpgrade.conf" >/dev/null 2>&1
        checkPortOpen "${result[-1]}" "${domain}" || return 1
        singBoxNginxConfig "$1" "${result[-1]}"
        bootStartup nginx
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/11_VMess_HTTPUpgrade_inbounds.json
{
    "inbounds":[
        {
          "type": "vmess",
          "listen":"127.0.0.1",
          "listen_port":31306,
          "tag":"VMessHTTPUpgrade",
          "users":$(initSingBoxClients 11),
          "transport": {
            "type": "httpupgrade",
            "path": "/${currentPath}"
          }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/11_VMess_HTTPUpgrade_inbounds.json >/dev/null 2>&1
    fi

    if echo "${selectCustomInstallType}" | grep -q ",13," || [[ "$1" == "all" ]]; then
        echoContent yellow "\n================== configuration AnyTLS ==================\n"
        echoContent skyBlue "\n Configure AnyTLS protocol port "
        echo
        mapfile -t result < <(initSingBoxPort "${singBoxAnyTLSPort}")
        echoContent green "\n ---> AnyTLS Port : ${result[-1]}"
        cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/13_anytls_inbounds.json
{
    "inbounds": [
        {
            "type": "anytls",
            "listen": "::",
            "tag":"anytls",
            "listen_port": ${result[-1]},
            "users": $(initSingBoxClients 13),
            "tls": {
                "enabled": true,
                "server_name":"${sslDomain}",
                "certificate_path": "/etc/v2ray-agent/tls/${sslDomain}.crt",
                "key_path": "/etc/v2ray-agent/tls/${sslDomain}.key"
            }
        }
    ]
}
EOF
    elif [[ -z "$3" ]]; then
        rm /etc/v2ray-agent/sing-box/conf/config/13_anytls_inbounds.json >/dev/null 2>&1
    fi

    if [[ -z "$3" ]]; then
        # A missing or broken merged config can leave readInstallType without a path.
        local singBoxConfigPath="${singBoxConfigPath:-/etc/v2ray-agent/sing-box/conf/config/}"
        # The merge step also reads the shared SOCKS5 routing manifest.
        socks5OutboundPaths
        if [[ -f "$s5State/routes.json" ]]; then
            clearSocks5Routing "$s5State" sing-box || return 1
        fi

        removeSingBoxConfig global_routing || return 1
        removeSingBoxConfig zz_socks5_routes || return 1
        removeSingBoxConfig zz_socks5_outbounds_tail || return 1
        removeSingBoxConfig hysteria2 || return 1

        # Match only the old setStrategyRouting template, including its filename.
        local strategyFile strategyTag
        for strategyFile in "${singBoxConfigPath}"strategy_*.json; do
            [[ -f "$strategyFile" ]] || continue
            strategyTag=${strategyFile##*/}
            if jq -e --arg name "$strategyTag" '
                .route.rules[0] as $r |
                . == {route:{rules:[{inbound:$r.inbound,action:"resolve",strategy:$r.strategy}]}} and
                $name == ("strategy_"+$r.strategy+"_"+$r.inbound+".json")' "$strategyFile" >/dev/null; then
                removeSingBoxConfig "${strategyTag%.json}" || return 1
            fi
        done

        removeSingBoxConfig wireguard_endpoints_IPv4_route || return 1
        removeSingBoxConfig wireguard_endpoints_IPv6_route || return 1
        removeSingBoxConfig wireguard_endpoints_IPv4 || return 1
        removeSingBoxConfig wireguard_endpoints_IPv6 || return 1
        removeSingBoxConfig wireguard_outbound || return 1
        removeSingBoxConfig wireguard_out_IPv4 || return 1
        removeSingBoxConfig wireguard_out_IPv6 || return 1
        removeSingBoxConfig IPv4_route || return 1
        removeSingBoxConfig IPv6_route || return 1
        removeSingBoxConfig IPv4_out || return 1
        removeSingBoxConfig IPv6_out || return 1

        removeSingBoxConfig cn_01_google_play_route || return 1
        removeSingBoxConfig 00_allow_domain_route || return 1
        removeSingBoxConfig cn_block_route || return 1
        removeSingBoxConfig cn_block_ip_route || return 1
        removeSingBoxConfig block_domain_route || return 1
        removeSingBoxConfig block_ip_route || return 1

        # Interrupted addSingBoxRouteRule writes are also included in the merge.
        removeSingBoxConfig 00_allow_domain_route_tmp || return 1
        removeSingBoxConfig cn_block_route_tmp || return 1
        removeSingBoxConfig block_domain_route_tmp || return 1
        removeSingBoxConfig IPv6_route_tmp || return 1
        removeSingBoxConfig wireguard_endpoints_IPv4_route_tmp || return 1
        removeSingBoxConfig wireguard_endpoints_IPv6_route_tmp || return 1

        removeSingBoxConfig cn_block_outbound || return 1
        removeSingBoxConfig block_domain_outbound || return 1
        removeSingBoxConfig block_ip_outbound || return 1
        removeSingBoxConfig block || return 1
        removeSingBoxConfig dns || return 1

        # The standalone SOCKS5 inbound still needs its access rules and direct outbound.
        if [[ ! -f "${singBoxConfigPath}20_socks5_inbounds.json" ]]; then
            removeSingBoxConfig 00_socks5_guard || return 1
            removeSingBoxConfig 00_socks5_dns || return 1
            removeSingBoxConfig 00_socks5_http || return 1
            removeSingBoxConfig 00_socks5_base || return 1
        fi
        if [[ ! -f "${singBoxConfigPath}00_socks5_guard.json" ]]; then
            removeSingBoxConfig 01_direct_outbound || return 1
        elif [[ ! -f "${singBoxConfigPath}01_direct_outbound.json" ]] &&
            jq -es 'all(.[] | .outbounds[]?; .tag != "01_direct_outbound")' "${singBoxConfigPath}"*.json >/dev/null; then
            addSingBoxOutbound 01_direct_outbound || return 1
        fi
    fi

    setSniffRouting
}
# 初始化本地订阅配置，避免重复生成账号节点
initSubscribeLocalConfig() {
    rm -rf /etc/v2ray-agent/subscribe_local/default/*
    rm -rf /etc/v2ray-agent/subscribe_local/clashMeta/*
    rm -rf /etc/v2ray-agent/subscribe_local/sing-box/*
}
# General
defaultBase64Code() {
    local type=$1
    local qrCodeBase64Default
    local port=$2
    local email=$3
    local id=$4
    local add=$5
    local path=$6
    local outputRoot=${accountSubscriptionLocalRoot:-/etc/v2ray-agent/subscribe_local}
    local user=
    user=$(echo "${email}" | awk -F "[-]" '{print $1}')
    if [[ "${type}" == "vlessXHTTPTLS" ]]; then
        local xhttpTLSURI
        xhttpTLSURI=$(buildVLESSXHTTPTLSURI "${add}" "${port}" "${id}" "${currentHost}" "${path}" "${currentXHTTPMode:-auto}" "${email}") || return 1
        echoContent yellow " ---> Generic format (VLESS+XHTTP+TLS)"
        echoContent green "    ${xhttpTLSURI}"
        echoContent yellow " ---> Formatted details (VLESS+XHTTP+TLS)"
        echoContent green " Protocol :VLESS, Address :${add}, Server name /SNI:${currentHost}, Port :${port}, User ID:${id}, Security :tls, Transport :xhttp, Path :${path}, Mode :${currentXHTTPMode:-auto}, Account :${email}\n"
        echoContent yellow " ---> QR code VLESS(VLESS+XHTTP+TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40${add}%3A${port}%3Fencryption%3Dnone%26security%3Dtls%26type%3Dxhttp%26sni%3D${currentHost}%26host%3D${currentHost}%26fp%3Dchrome%26alpn%3Dh2%26path%3D%252F${path#/}%26mode%3D${currentXHTTPMode:-auto}%23${email}"
        printf '%s\n' "${xhttpTLSURI}" >>"${outputRoot}/default/${user}" || return 1
        buildMihomoXHTTPTLSNode "${add}" "${port}" "${id}" "${currentHost}" "${path}" "${currentXHTTPMode:-auto}" "${email}" >>"${outputRoot}/clashMeta/${user}" || return 1
        return 0
    fi
    if [[ ! -f "${outputRoot}/sing-box/${user}" ]]; then
        echo [] >"${outputRoot}/sing-box/${user}" || return 1
    fi
    local singBoxSubscribeLocalConfig=
    if [[ "${type}" == "vlesstcp" ]]; then

        echoContent yellow " ---> Universal format (VLESS+TCP+TLS_Vision)"
        echoContent green "    vless://${id}@${currentHost}:${port}?encryption=none&security=tls&fp=chrome&type=tcp&host=${currentHost}&headerType=none&sni=${currentHost}&flow=xtls-rprx-vision#${email}\n"

        echoContent yellow " ---> Formatted plain text (VLESS+TCP+TLS_Vision)"
        echoContent green " Protocol :VLESS, Address :${currentHost}, Port :${port}, User ID:${id}, Security :tls, client-fingerprint: chrome, Transport :tcp, flow:xtls-rprx-vision, Account :${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@${currentHost}:${port}?encryption=none&security=tls&type=tcp&host=${currentHost}&fp=chrome&headerType=none&sni=${currentHost}&flow=xtls-rprx-vision#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: ${currentHost}
    port: ${port}
    uuid: ${id}
    network: tcp
    tls: true
    udp: true
    flow: xtls-rprx-vision
    client-fingerprint: chrome
EOF
        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vless\",\"server\":\"${currentHost}\",\"server_port\":${port},\"uuid\":\"${id}\",\"flow\":\"xtls-rprx-vision\",\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}},\"packet_encoding\":\"xudp\"}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> Formatted plain text (VLESS+TCP+TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40${currentHost}%3A${port}%3Fencryption%3Dnone%26fp%3Dchrome%26security%3Dtls%26type%3Dtcp%26${currentHost}%3D${currentHost}%26headerType%3Dnone%26sni%3D${currentHost}%26flow%3Dxtls-rprx-vision%23${email}\n"

    elif [[ "${type}" == "vmessws" ]]; then
        qrCodeBase64Default=$(echo -n "{\"port\":${port},\"ps\":\"${email}\",\"tls\":\"tls\",\"id\":\"${id}\",\"aid\":0,\"v\":2,\"host\":\"${currentHost}\",\"type\":\"none\",\"path\":\"${path}\",\"net\":\"ws\",\"add\":\"${add}\",\"method\":\"none\",\"peer\":\"${currentHost}\",\"sni\":\"${currentHost}\"}" | base64 -w 0) || return 1
        qrCodeBase64Default="${qrCodeBase64Default// /}"

        echoContent yellow " ---> Universal json(VMess+WS+TLS)"
        echoContent green "    {\"port\":${port},\"ps\":\"${email}\",\"tls\":\"tls\",\"id\":\"${id}\",\"aid\":0,\"v\":2,\"host\":\"${currentHost}\",\"type\":\"none\",\"path\":\"${path}\",\"net\":\"ws\",\"add\":\"${add}\",\"method\":\"none\",\"peer\":\"${currentHost}\",\"sni\":\"${currentHost}\"}\n"
        echoContent yellow " ---> Universal vmess (VMess+WS+TLS) link"
        echoContent green "    vmess://${qrCodeBase64Default}\n"
        echoContent yellow " ---> QR code vmess(VMess+WS+TLS)"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vmess://${qrCodeBase64Default}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vmess
    server: ${add}
    port: ${port}
    uuid: ${id}
    alterId: 0
    cipher: none
    udp: true
    tls: true
    client-fingerprint: chrome
    servername: ${currentHost}
    network: ws
    ws-opts:
      path: ${path}
      headers:
        Host: ${currentHost}
EOF
        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vmess\",\"server\":\"${add}\",\"server_port\":${port},\"uuid\":\"${id}\",\"alter_id\":0,\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}},\"packet_encoding\":\"packetaddr\",\"transport\":{\"type\":\"ws\",\"path\":\"${path}\",\"max_early_data\":2048,\"early_data_header_name\":\"Sec-WebSocket-Protocol\"}}]" "${outputRoot}/sing-box/${user}") || return 1

        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vmess://${qrCodeBase64Default}\n"

    elif [[ "${type}" == "vlessws" ]]; then

        echoContent yellow " ---> Universal format (VLESS+WS+TLS)"
        echoContent green "    vless://${id}@${add}:${port}?encryption=none&security=tls&type=ws&host=${currentHost}&sni=${currentHost}&fp=chrome&path=${path}#${email}\n"

        echoContent yellow " ---> Formatted plain text (VLESS+WS+TLS)"
        echoContent green " Protocol :VLESS, Address :${add}, Server name /SNI:${currentHost}, Port :${port}, client-fingerprint: chrome, User ID:${id}, Security :tls, Transport :ws, Path :${path}, Account :${email}\n"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@${add}:${port}?encryption=none&security=tls&type=ws&host=${currentHost}&sni=${currentHost}&fp=chrome&path=${path}#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: ${add}
    port: ${port}
    uuid: ${id}
    udp: true
    tls: true
    network: ws
    client-fingerprint: chrome
    servername: ${currentHost}
    ws-opts:
      path: ${path}
      headers:
        Host: ${currentHost}
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vless\",\"server\":\"${add}\",\"server_port\":${port},\"uuid\":\"${id}\",\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}},\"multiplex\":{\"enabled\":false,\"protocol\":\"smux\",\"max_streams\":32},\"packet_encoding\":\"xudp\",\"transport\":{\"type\":\"ws\",\"path\":\"${path}\",\"headers\":{\"Host\":\"${currentHost}\"}}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code VLESS(VLESS+WS+TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40${add}%3A${port}%3Fencryption%3Dnone%26security%3Dtls%26type%3Dws%26host%3D${currentHost}%26fp%3Dchrome%26sni%3D${currentHost}%26path%3D${path}%23${email}"

    elif [[ "${type}" == "vlessXHTTP" ]]; then

        local xhttpMldsa65Param=
        if [[ "${coreInstallType}" == "1" && -n "${currentRealityMldsa65Verify}" && "${currentRealityMldsa65Verify}" != "null" ]]; then
            xhttpMldsa65Param="&pqv=${currentRealityMldsa65Verify}"
        fi

        echoContent yellow " ---> Generic format (VLESS+reality+XHTTP)"
        echoContent green "    vless://${id}@${add}:${port}?encryption=none&security=reality${xhttpMldsa65Param}&type=xhttp&sni=${xrayVLESSRealityXHTTPServerName}&host=${xrayVLESSRealityXHTTPServerName}&fp=chrome&path=${path}&pbk=${currentRealityXHTTPPublicKey}&sid=6ba85179e30d4fc2#${email}\n"

        echoContent yellow " ---> Formatted details (VLESS+reality+XHTTP)"
        echoContent green " Protocol :VLESS reality, Address :${add}, publicKey:${currentRealityXHTTPPublicKey}, shortId: 6ba85179e30d4fc2,serverNames: ${xrayVLESSRealityXHTTPServerName}, Port :${port}, Path : ${path}, SNI:${xrayVLESSRealityXHTTPServerName}, Server name :${xrayVLESSRealityXHTTPServerName}, User ID:${id}, Transport :xhttp, Account :${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@${add}:${port}?encryption=none&security=reality${xhttpMldsa65Param}&type=xhttp&sni=${xrayVLESSRealityXHTTPServerName}&fp=chrome&path=${path}&pbk=${currentRealityXHTTPPublicKey}&sid=6ba85179e30d4fc2#${email}
EOF

        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: ${add}
    port: ${port}
    uuid: ${id}
    udp: true
    tls: true
    network: xhttp
    client-fingerprint: chrome
    alpn:
      - h2
    servername: ${xrayVLESSRealityXHTTPServerName}
    xhttp-opts:
      path: ${path}
      host: ${xrayVLESSRealityXHTTPServerName}
    reality-opts:
      public-key: ${currentRealityXHTTPPublicKey}
      short-id: 6ba85179e30d4fc2
      support-x25519mlkem768: true
EOF

        echoContent yellow " ---> QR code VLESS(VLESS+WS+TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40${add}%3A${port}%3Fencryption%3Dnone%26security%3Dreality%26type%3Dxhttp%26sni%3D${xrayVLESSRealityXHTTPServerName}%26fp%3Dchrome%26path%3D${path}%26host%3D${xrayVLESSRealityXHTTPServerName}%26pbk%3D${currentRealityXHTTPPublicKey}%26sid%3D6ba85179e30d4fc2%23${email}\n"

    elif
        [[ "${type}" == "vlessgrpc" ]]
    then

        echoContent yellow " ---> Universal format (VLESS+gRPC+TLS)"
        echoContent green "    vless://${id}@${add}:${port}?encryption=none&security=tls&type=grpc&host=${currentHost}&path=${currentPath}grpc&fp=chrome&serviceName=${currentPath}grpc&alpn=h2&sni=${currentHost}#${email}\n"

        echoContent yellow " ---> Formatted plain text (VLESS+gRPC+TLS)"
        echoContent green " Protocol :VLESS, Address :${add}, Server name /SNI:${currentHost}, Port :${port}, User ID:${id}, Security :tls, Transport :gRPC, alpn:h2, client-fingerprint: chrome,serviceName:${currentPath}grpc, Account :${email}\n"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@${add}:${port}?encryption=none&security=tls&type=grpc&host=${currentHost}&path=${currentPath}grpc&serviceName=${currentPath}grpc&fp=chrome&alpn=h2&sni=${currentHost}#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: ${add}
    port: ${port}
    uuid: ${id}
    udp: true
    tls: true
    network: grpc
    client-fingerprint: chrome
    servername: ${currentHost}
    grpc-opts:
      grpc-service-name: ${currentPath}grpc
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\": \"vless\",\"server\": \"${add}\",\"server_port\": ${port},\"uuid\": \"${id}\",\"tls\": {  \"enabled\": true,  \"server_name\": \"${currentHost}\",  \"utls\": {    \"enabled\": true,    \"fingerprint\": \"chrome\"  }},\"packet_encoding\": \"xudp\",\"transport\": {  \"type\": \"grpc\",  \"service_name\": \"${currentPath}grpc\"}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code VLESS(VLESS+gRPC+TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40${add}%3A${port}%3Fencryption%3Dnone%26security%3Dtls%26type%3Dgrpc%26host%3D${currentHost}%26serviceName%3D${currentPath}grpc%26fp%3Dchrome%26path%3D${currentPath}grpc%26sni%3D${currentHost}%26alpn%3Dh2%23${email}"

    elif [[ "${type}" == "trojan" ]]; then
        # URLEncode
        echoContent yellow " ---> Trojan(TLS)"
        echoContent green "    trojan://${id}@${currentHost}:${port}?peer=${currentHost}&fp=chrome&sni=${currentHost}&alpn=http/1.1#${currentHost}_Trojan\n"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
trojan://${id}@${currentHost}:${port}?peer=${currentHost}&fp=chrome&sni=${currentHost}&alpn=http/1.1#${email}_Trojan
EOF

        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: trojan
    server: ${currentHost}
    port: ${port}
    password: ${id}
    client-fingerprint: chrome
    udp: true
    sni: ${currentHost}
EOF
        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"trojan\",\"server\":\"${currentHost}\",\"server_port\":${port},\"password\":\"${id}\",\"tls\":{\"alpn\":[\"http/1.1\"],\"enabled\":true,\"server_name\":\"${currentHost}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code Trojan(TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=trojan%3a%2f%2f${id}%40${currentHost}%3a${port}%3fpeer%3d${currentHost}%26fp%3Dchrome%26sni%3d${currentHost}%26alpn%3Dhttp/1.1%23${email}\n"

    elif [[ "${type}" == "trojangrpc" ]]; then
        # URLEncode

        echoContent yellow " ---> Trojan gRPC(TLS)"
        echoContent green "    trojan://${id}@${add}:${port}?encryption=none&peer=${currentHost}&fp=chrome&security=tls&type=grpc&sni=${currentHost}&alpn=h2&path=${currentPath}trojangrpc&serviceName=${currentPath}trojangrpc#${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
trojan://${id}@${add}:${port}?encryption=none&peer=${currentHost}&security=tls&type=grpc&fp=chrome&sni=${currentHost}&alpn=h2&path=${currentPath}trojangrpc&serviceName=${currentPath}trojangrpc#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    server: ${add}
    port: ${port}
    type: trojan
    password: ${id}
    network: grpc
    sni: ${currentHost}
    udp: true
    grpc-opts:
      grpc-service-name: ${currentPath}trojangrpc
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"trojan\",\"server\":\"${add}\",\"server_port\":${port},\"password\":\"${id}\",\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\",\"insecure\":true,\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}},\"transport\":{\"type\":\"grpc\",\"service_name\":\"${currentPath}trojangrpc\",\"idle_timeout\":\"15s\",\"ping_timeout\":\"15s\",\"permit_without_stream\":false},\"multiplex\":{\"enabled\":false,\"protocol\":\"smux\",\"max_streams\":32}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code Trojan gRPC(TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=trojan%3a%2f%2f${id}%40${add}%3a${port}%3Fencryption%3Dnone%26fp%3Dchrome%26security%3Dtls%26peer%3d${currentHost}%26type%3Dgrpc%26sni%3d${currentHost}%26path%3D${currentPath}trojangrpc%26alpn%3Dh2%26serviceName%3D${currentPath}trojangrpc%23${email}\n"

    elif [[ "${type}" == "hysteria" ]]; then
        echoContent yellow " ---> Hysteria(TLS)"
        local clashMetaPortContent="port: ${port}"
        local multiPort=
        local multiPortEncode
        local hysteria2UriPort="${port}"
        local speedParams= speedParamsEncode= clashMetaSpeedContent=
        if [[ ! "${hysteria2ClientUploadSpeed}" =~ ^0+([.]0+)?$ ]]; then
            speedParams+="upmbps=${hysteria2ClientUploadSpeed}&"
            speedParamsEncode+="upmbps%3D${hysteria2ClientUploadSpeed}%26"
            clashMetaSpeedContent+=$'\n'"    up: \"${hysteria2ClientUploadSpeed} Mbps\""
        fi
        if [[ ! "${hysteria2ClientDownloadSpeed}" =~ ^0+([.]0+)?$ ]]; then
            speedParams+="downmbps=${hysteria2ClientDownloadSpeed}&"
            speedParamsEncode+="downmbps%3D${hysteria2ClientDownloadSpeed}%26"
            clashMetaSpeedContent+=$'\n'"    down: \"${hysteria2ClientDownloadSpeed} Mbps\""
        fi
        if echo "${port}" | grep -q "-"; then
            clashMetaPortContent="ports: \"${port}\"
    hop-interval: ${hysteria2HopInterval:-60}"
            multiPort="mport=${port}&"
            multiPortEncode="mport%3D${port}%26"
            hysteria2UriPort="${hysteriaPort:-${port%%-*}}"
        fi

        echoContent green "    hysteria2://${id}@${currentHost}:${hysteria2UriPort}?${multiPort}${speedParams}peer=${currentHost}&insecure=0&sni=${currentHost}&alpn=h3#${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
hysteria2://${id}@${currentHost}:${hysteria2UriPort}?${multiPort}${speedParams}peer=${currentHost}&insecure=0&sni=${currentHost}&alpn=h3#${email}
EOF
        echoContent yellow " ---> v2rayN(hysteria+TLS)"
        jq -n --arg server "${currentHost}:${port}" --arg password "${id}" --arg host "${currentHost}" \
            --arg port "${port}" --arg interval "${hysteria2HopInterval:-60}s" \
            '{server:$server,socks5:{listen:"127.0.0.1:7798",timeout:300},auth:$password,tls:{sni:$host}} +
            (if $port | contains("-") then {transport:{udp:{hopInterval:$interval}}} else {} end)'

        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: hysteria2
    server: ${currentHost}
    ${clashMetaPortContent}
    password: ${id}
    alpn:
        - h3
    sni: ${currentHost}${clashMetaSpeedContent}
EOF

        local hysteria2Node
        hysteria2Node=$(buildSingBoxHysteria2Node "${port}" "${email}" "${id}") || return 1
        singBoxSubscribeLocalConfig=$(jq --argjson node "${hysteria2Node}" '. += [$node]' "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code Hysteria(TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=hysteria2%3A%2F%2F${id}%40${currentHost}%3A${hysteria2UriPort}%3F${multiPortEncode}${speedParamsEncode}peer%3D${currentHost}%26insecure%3D0%26sni%3D${currentHost}%26alpn%3Dh3%23${email}\n"

    elif [[ "${type}" == "vlessReality" ]]; then
        local realityServerName=${xrayVLESSRealityServerName}
        local publicKey=${currentRealityPublicKey}
        local realityMldsa65Verify=${currentRealityMldsa65Verify}
        local realityMldsa65Param=
        if [[ "${coreInstallType}" == "1" && -n "${realityMldsa65Verify}" && "${realityMldsa65Verify}" != "null" ]]; then
            realityMldsa65Param="&pqv=${realityMldsa65Verify}"
        fi

        if [[ "${coreInstallType}" == "2" ]]; then
            realityServerName=${singBoxVLESSRealityVisionServerName}
            publicKey=${singBoxVLESSRealityPublicKey}
        fi
        echoContent yellow " ---> Universal format (VLESS+reality+uTLS+Vision)"
        echoContent green "    vless://${id}@$(getPublicIP):${port}?encryption=none&security=reality${realityMldsa65Param}&type=tcp&sni=${realityServerName}&fp=chrome&pbk=${publicKey}&sid=6ba85179e30d4fc2&flow=xtls-rprx-vision#${email}\n"

        echoContent yellow " ---> Formatted plain text (VLESS+reality+uTLS+Vision)"
        echoContent green " Protocol :VLESS reality, Address :$(getPublicIP), publicKey:${publicKey}, shortId: 6ba85179e30d4fc2${realityMldsa65Param:+, pqv=${realityMldsa65Verify}}, serverNames: ${realityServerName}, Port :${port}, User ID:${id}, Transport :tcp, Account :${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@$(getPublicIP):${port}?encryption=none&security=reality${realityMldsa65Param}&type=tcp&sni=${realityServerName}&fp=chrome&pbk=${publicKey}&sid=6ba85179e30d4fc2&flow=xtls-rprx-vision#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: $(getPublicIP)
    port: ${port}
    uuid: ${id}
    network: tcp
    tls: true
    udp: true
    flow: xtls-rprx-vision
    packet-encoding: xudp
    servername: ${realityServerName}
    reality-opts:
      public-key: ${publicKey}
      short-id: 6ba85179e30d4fc2
      support-x25519mlkem768: true
    client-fingerprint: chrome
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vless\",\"server\":\"$(getPublicIP)\",\"server_port\":${port},\"uuid\":\"${id}\",\"flow\":\"xtls-rprx-vision\",\"tls\":{\"enabled\":true,\"server_name\":\"${realityServerName}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"},\"reality\":{\"enabled\":true,\"public_key\":\"${publicKey}\",\"short_id\":\"6ba85179e30d4fc2\"}},\"packet_encoding\":\"xudp\"}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code VLESS(VLESS+reality+uTLS+Vision)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40$(getPublicIP)%3A${port}%3Fencryption%3Dnone%26security%3Dreality%26type%3Dtcp%26sni%3D${realityServerName}%26fp%3Dchrome%26pbk%3D${publicKey}%26sid%3D6ba85179e30d4fc2%26flow%3Dxtls-rprx-vision%23${email}\n"

    elif [[ "${type}" == "vlessRealityGRPC" ]]; then
        local realityServerName=${xrayVLESSRealityServerName}
        local publicKey=${currentRealityPublicKey}
        local realityMldsa65Verify=${currentRealityMldsa65Verify}
        local realityMldsa65Param=
        if [[ "${coreInstallType}" == "1" && -n "${realityMldsa65Verify}" && "${realityMldsa65Verify}" != "null" ]]; then
            realityMldsa65Param="&pqv=${realityMldsa65Verify}"
        fi

        if [[ "${coreInstallType}" == "2" ]]; then
            realityServerName=${singBoxVLESSRealityGRPCServerName}
            publicKey=${singBoxVLESSRealityPublicKey}
        fi

        echoContent yellow " ---> Universal format (VLESS+reality+uTLS+gRPC)"
        echoContent green "    vless://${id}@$(getPublicIP):${port}?encryption=none&security=reality${realityMldsa65Param}&type=grpc&sni=${realityServerName}&fp=chrome&pbk=${publicKey}&sid=6ba85179e30d4fc2&path=grpc&serviceName=grpc#${email}\n"

        echoContent yellow " ---> Formatted plain text (VLESS+reality+uTLS+gRPC)"
        echoContent green " Protocol :VLESS reality, serviceName:grpc, Address :$(getPublicIP), publicKey:${publicKey}, shortId: 6ba85179e30d4fc2${realityMldsa65Param:+, pqv=${realityMldsa65Verify}}, serverNames: ${realityServerName}, Port :${port}, User ID:${id}, Transport :gRPC, client-fingerprint: chrome, Account :${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
vless://${id}@$(getPublicIP):${port}?encryption=none&security=reality${realityMldsa65Param}&type=grpc&sni=${realityServerName}&fp=chrome&pbk=${publicKey}&sid=6ba85179e30d4fc2&path=grpc&serviceName=grpc#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vless
    server: $(getPublicIP)
    port: ${port}
    uuid: ${id}
    network: grpc
    tls: true
    udp: true
    servername: ${realityServerName}
    reality-opts:
      public-key: ${publicKey}
      short-id: 6ba85179e30d4fc2
      support-x25519mlkem768: true
    grpc-opts:
      grpc-service-name: "grpc"
    client-fingerprint: chrome
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vless\",\"server\":\"$(getPublicIP)\",\"server_port\":${port},\"uuid\":\"${id}\",\"tls\":{\"enabled\":true,\"server_name\":\"${realityServerName}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"},\"reality\":{\"enabled\":true,\"public_key\":\"${publicKey}\",\"short_id\":\"6ba85179e30d4fc2\"}},\"packet_encoding\":\"xudp\",\"transport\":{\"type\":\"grpc\",\"service_name\":\"grpc\"}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code VLESS(VLESS+reality+uTLS+gRPC)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vless%3A%2F%2F${id}%40$(getPublicIP)%3A${port}%3Fencryption%3Dnone%26security%3Dreality%26type%3Dgrpc%26sni%3D${realityServerName}%26fp%3Dchrome%26pbk%3D${publicKey}%26sid%3D6ba85179e30d4fc2%26path%3Dgrpc%26serviceName%3Dgrpc%23${email}\n"
    elif [[ "${type}" == "tuic" ]]; then
        local tuicUUID=
        tuicUUID=$(echo "${id}" | awk -F "[_]" '{print $1}')

        local tuicPassword=
        tuicPassword=$(echo "${id}" | awk -F "[_]" '{print $2}')

        if [[ -z "${email}" ]]; then
            echoContent red " ---> Failed to read configuration, please reinstall"
            return 1
        fi

        echoContent yellow " ---> Formatted plain text (Tuic+TLS)"
        echoContent green " Protocol :Tuic, Address :${currentHost}, Port : ${port}, uuid: ${tuicUUID}, password: ${tuicPassword}, congestion-controller:${tuicAlgorithm}, alpn: h3, Account :${email}\n"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
tuic://${tuicUUID}:${tuicPassword}@${currentHost}:${port}?congestion_control=${tuicAlgorithm}&alpn=h3&sni=${currentHost}&udp_relay_mode=quic&allow_insecure=0#${email}
EOF
        echoContent yellow " ---> v2rayN(Tuic+TLS)"
        echo "{\"relay\": {\"server\": \"${currentHost}:${port}\",\"uuid\": \"${tuicUUID}\",\"password\": \"${tuicPassword}\",\"ip\": \"${currentHost}\",\"congestion_control\": \"${tuicAlgorithm}\",\"alpn\": [\"h3\"]},\"local\": {\"server\": \"127.0.0.1:7798\"},\"log_level\": \"warn\"}" | jq

        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    server: ${currentHost}
    type: tuic
    port: ${port}
    uuid: ${tuicUUID}
    password: ${tuicPassword}
    alpn:
     - h3
    congestion-controller: ${tuicAlgorithm}
    disable-sni: true
    reduce-rtt: true
    sni: ${email}
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\": \"tuic\",\"server\": \"${currentHost}\",\"server_port\": ${port},\"uuid\": \"${tuicUUID}\",\"password\": \"${tuicPassword}\",\"congestion_control\": \"${tuicAlgorithm}\",\"tls\": {\"enabled\": true,\"server_name\": \"${currentHost}\",\"alpn\": [\"h3\"]}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow "\n ---> QR code Tuic"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=tuic%3A%2F%2F${tuicUUID}%3A${tuicPassword}%40${currentHost}%3A${tuicPort}%3Fcongestion_control%3D${tuicAlgorithm}%26alpn%3Dh3%26sni%3D${currentHost}%26udp_relay_mode%3Dquic%26allow_insecure%3D0%23${email}\n"
    elif [[ "${type}" == "naive" ]]; then
        echoContent yellow " ---> Naive(TLS)"

        echoContent green "    naive+https://${email}:${id}@${currentHost}:${port}?padding=true#${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
naive+https://${email}:${id}@${currentHost}:${port}?padding=true#${email}
EOF
        echoContent yellow " ---> QR code Naive(TLS)"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=naive%2Bhttps%3A%2F%2F${email}%3A${id}%40${currentHost}%3A${port}%3Fpadding%3Dtrue%23${email}\n"
    elif [[ "${type}" == "vmessHTTPUpgrade" ]]; then
        qrCodeBase64Default=$(echo -n "{\"port\":${port},\"ps\":\"${email}\",\"tls\":\"tls\",\"id\":\"${id}\",\"aid\":0,\"v\":2,\"host\":\"${currentHost}\",\"type\":\"none\",\"path\":\"${path}\",\"net\":\"httpupgrade\",\"add\":\"${add}\",\"method\":\"none\",\"peer\":\"${currentHost}\",\"sni\":\"${currentHost}\"}" | base64 -w 0) || return 1
        qrCodeBase64Default="${qrCodeBase64Default// /}"

        echoContent yellow " ---> Generic json(VMess+HTTPUpgrade+TLS)"
        echoContent green "    {\"port\":${port},\"ps\":\"${email}\",\"tls\":\"tls\",\"id\":\"${id}\",\"aid\":0,\"v\":2,\"host\":\"${currentHost}\",\"type\":\"none\",\"path\":\"${path}\",\"net\":\"httpupgrade\",\"add\":\"${add}\",\"method\":\"none\",\"peer\":\"${currentHost}\",\"sni\":\"${currentHost}\"}\n"
        echoContent yellow " ---> Generic vmess(VMess+HTTPUpgrade+TLS) link "
        echoContent green "    vmess://${qrCodeBase64Default}\n"
        echoContent yellow " ---> QR code vmess(VMess+HTTPUpgrade+TLS)"

        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
   vmess://${qrCodeBase64Default}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: vmess
    server: ${add}
    port: ${port}
    uuid: ${id}
    alterId: 0
    cipher: auto
    udp: true
    tls: true
    client-fingerprint: chrome
    servername: ${currentHost}
    network: ws
    ws-opts:
     path: ${path}
     headers:
       Host: ${currentHost}
     v2ray-http-upgrade: true
EOF
        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"vmess\",\"server\":\"${add}\",\"server_port\":${port},\"uuid\":\"${id}\",\"security\":\"auto\",\"alter_id\":0,\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\",\"utls\":{\"enabled\":true,\"fingerprint\":\"chrome\"}},\"packet_encoding\":\"packetaddr\",\"transport\":{\"type\":\"httpupgrade\",\"path\":\"${path}\"}}]" "${outputRoot}/sing-box/${user}") || return 1

        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=vmess://${qrCodeBase64Default}\n"

    elif [[ "${type}" == "anytls" ]]; then
        echoContent yellow " ---> AnyTLS"

        echoContent yellow " ---> Formatted details (AnyTLS)"
        echoContent green " Protocol :anytls, Address :${currentHost}, Port :${singBoxAnyTLSPort}, User ID:${id}, Transport :tcp, Account :${email}\n"

        echoContent green "    anytls://${id}@${currentHost}:${singBoxAnyTLSPort}?peer=${currentHost}&insecure=0&sni=${currentHost}#${email}\n"
        cat <<EOF >>"${outputRoot}/default/${user}" || return 1
anytls://${id}@${currentHost}:${singBoxAnyTLSPort}?peer=${currentHost}&insecure=0&sni=${currentHost}#${email}
EOF
        cat <<EOF >>"${outputRoot}/clashMeta/${user}" || return 1
  - name: "${email}"
    type: anytls
    port: ${singBoxAnyTLSPort}
    server: ${currentHost}
    password: ${id}
    client-fingerprint: chrome
    udp: true
    sni: ${currentHost}
    alpn:
      - h2
      - http/1.1
EOF

        singBoxSubscribeLocalConfig=$(jq -r ". += [{\"tag\":\"${email}\",\"type\":\"anytls\",\"server\":\"${currentHost}\",\"server_port\":${singBoxAnyTLSPort},\"password\":\"${id}\",\"tls\":{\"enabled\":true,\"server_name\":\"${currentHost}\"}}]" "${outputRoot}/sing-box/${user}") || return 1
        echo "${singBoxSubscribeLocalConfig}" | jq . >"${outputRoot}/sing-box/${user}" || return 1

        echoContent yellow " ---> QR code AnyTLS"
        echoContent green "    https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=anytls%3A%2F%2F${id}%40${currentHost}%3A${singBoxAnyTLSPort}%3Fpeer%3D${currentHost}%26insecure%3D0%26sni%3D${currentHost}%23${email}\n"
    fi

}

# Get Reality subscription port
getRealitySubscriptionPort() {
    local protocol=$1
    if [[ "${coreInstallType}" == "2" ]]; then
        if [[ "${protocol}" == "grpc" ]]; then
            printf '%s\n' "${singBoxVLESSRealityGRPCPort}"
        else
            printf '%s\n' "${singBoxVLESSRealityVisionPort}"
        fi
    else
        printf '%s\n' "${xrayVLESSRealityVisionPort}"
    fi
}

# 从原始账号名得到现有订阅文件使用的用户键。
accountUserKey() {
    local name=$1
    printf '%s\n' "${name%%-*}"
}

accountUserMatches() {
    local user=$1 selectedKey=$2 rawName key
    rawName=$(jq -er '.email // .name // .username // empty | strings' <<<"${user}") || return 1
    key=$(accountUserKey "${rawName}")
    [[ "${key}" == "${selectedKey}" ]]
}

# 读取 Xray 与 sing-box 用户配置，合并成与订阅文件一致的用户列表。
collectAccountUsers() {
    local dir file record name key label
    local seenFiles=$'\n'
    local users='[]'
    for dir in "${configPath}" "${singBoxConfigPath}"; do
        [[ -n "${dir}" && -d "${dir}" ]] || continue
        while IFS= read -r -d '' file; do
            case "${seenFiles}" in *$'\n'"${file}"$'\n'*) continue ;; esac
            seenFiles+="${file}"$'\n'
            jq -e 'type == "object" and (.inbounds | type == "array")' "${file}" >/dev/null 2>&1 || {
                echoContent red " ---> Invalid user configuration: ${file}"
                return 1
            }
            label=$(basename "${file}" .json)
            while IFS= read -r record; do
                name=$(jq -er '.email // .name // .username // empty | strings' <<<"${record}") || continue
                key=$(accountUserKey "${name}")
                if [[ -z "${key}" || "${key}" == . || "${key}" == .. || "${key}" == */* || "${key}" == *$'\n'* || "${key}" == *$'\r'* ]]; then
                    echoContent red " ---> Username cannot be used safely in subscription path: ${name} (${file})"
                    return 1
                fi
                users=$(jq -c --arg key "${key}" --arg name "${name}" --arg protocol "${label}" \
                    '([.[] | select(.key == $key)][0] // {key:$key,names:[],protocols:[]}) as $current |
                     map(select(.key != $key)) + [($current | .names += [$name] | .names |= unique | .protocols += [$protocol] | .protocols |= unique)]' \
                    <<<"${users}") || return 1
            done < <(jq -c '[.inbounds[]? | (.settings.clients[]?, .settings.users[]?, .users[]?)] | .[]' "${file}")
        done < <(find "${dir}" -maxdepth 1 -type f -name '*_inbounds.json' -print0 2>/dev/null)
    done
    jq -c 'sort_by(.key)' <<<"${users}"
}

selectAccountUser() {
    local users=$1 count index selected
    count=$(jq 'length' <<<"${users}") || return 1
    ((count > 0)) || { echoContent yellow " ---> No users are available"; return 2; }
    while :; do
        echoContent skyBlue "\nSelect a user to view:"
        jq -r 'to_entries[] | "\(.key + 1).\(.value.key)"' <<<"${users}"
        read -r -p "Please enter:" selected || return 2
        case "${selected}" in
        ''|*[!0-9]*) echoContent red " ---> Invalid selection, try again" ;;
        *)
            index=$((10#${selected}))
            if ((index >= 1 && index <= count)); then
                accountSelectionKey=$(jq -r --argjson index "$((index - 1))" '.[$index].key' <<<"${users}") || return 1
                return 0
            fi
            echoContent red " ---> Invalid selection, try again"
            ;;
        esac
    done
}

# account
# Read and validate a complete account configuration before entering user loops.
readAccountUsers() {
    local filter=$1 file=$2
    jq -sc 'if length == 1 and (.[0] | type == "object" and (.inbounds | type == "array"))
        then .[0] | '"${filter}"'
        else error("Invalid account configuration") end' "${file}"
}

showAccounts() {
    local accountViewKey=${2:-}
    local accountSubscriptionLocalRoot=${3:-/etc/v2ray-agent/subscribe_local}
    local user line accountUsers
    readInstallType
    readInstallProtocolType
    readConfigHostPathUUID
    readSingBoxConfig || return 1

    echo
    echoContent skyBlue "\nProgress$1/${totalProgress}: account"

    if [[ -z "${accountViewKey}" ]]; then
        initSubscribeLocalConfig
    else
        mkdir -p "${accountSubscriptionLocalRoot}/default" "${accountSubscriptionLocalRoot}/clashMeta" "${accountSubscriptionLocalRoot}/sing-box" || return 1
    fi
    # VLESS TCP
    if echo ${currentInstallProtocolType} | grep -q ",0,"; then

        echoContent skyBlue "============================= VLESS TCP TLS_Vision ==============================\n"
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}02_VLESS_TCP_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            echoContent skyBlue "\n --->Account:${email}"
            echo
            defaultBase64Code vlesstcp "${currentDefaultPort}${singBoxVLESSVisionPort}" "${email}" "$(echo "${user}" | jq -r .id//.uuid)" || return 1
        done <<<"${accountUsers}"
    fi

    # VLESS WS
    if echo ${currentInstallProtocolType} | grep -q ",1,"; then
        echoContent skyBlue "\n================================ VLESS WS TLS CDN ================================\n"

        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}03_VLESS_WS_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            local vlessWSPort=${currentDefaultPort}
            if [[ "${coreInstallType}" == "2" ]]; then
                vlessWSPort="${singBoxVLESSWSPort}"
            fi
            echo
            local vlessWSPath="${currentPath}ws"

            if [[ ${coreInstallType} == "1" ]]; then
                vlessWSPath="/${currentPath}ws"
            elif [[ "${coreInstallType}" == "2" ]]; then
                vlessWSPath="${singBoxVLESSWSPath}"
            fi

            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                if [[ -n "${line}" ]]; then
                    defaultBase64Code vlessws "${vlessWSPort}" "${email}${count}" "$(echo "${user}" | jq -r .id//.uuid)" "${line}" "${vlessWSPath}" || return 1
                    count=$((count + 1))
                    echo
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')
        done <<<"${accountUsers}"
    fi
    # trojan grpc
    if echo ${currentInstallProtocolType} | grep -q ",2,"; then
        echoContent skyBlue "\n================================ Trojan gRPC TLS [ Only CDN Recommended ] ================================\n"
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients)[]' "${configPath}04_trojan_gRPC_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email)
            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                echo
                if [[ -n "${line}" ]]; then
                    defaultBase64Code trojangrpc "${currentDefaultPort}" "${email}${count}" "$(echo "${user}" | jq -r .password)" "${line}" || return 1
                    count=$((count + 1))
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')

        done <<<"${accountUsers}"
    fi
    # VMess WS
    if echo ${currentInstallProtocolType} | grep -q ",3,"; then
        echoContent skyBlue "\n================================ VMess WS TLS [ Only CDN Recommended ] ================================\n"
        local vmessWSPath="${currentPath}vws"
        if [[ ${coreInstallType} == "1" ]]; then
            vmessWSPath="/${currentPath}vws"
        elif [[ "${coreInstallType}" == "2" ]]; then
            vmessWSPath="${singBoxVMessWSPath}"
        fi
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}05_VMess_WS_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            local vmessPort=${currentDefaultPort}
            if [[ "${coreInstallType}" == "2" ]]; then
                vmessPort="${singBoxVMessWSPort}"
            fi

            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                echo
                if [[ -n "${line}" ]]; then
                    defaultBase64Code vmessws "${vmessPort}" "${email}${count}" "$(echo "${user}" | jq -r .id//.uuid)" "${line}" "${vmessWSPath}" || return 1
                    count=$((count + 1))
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')
        done <<<"${accountUsers}"
    fi

    # trojan tcp
    if echo ${currentInstallProtocolType} | grep -q ",4,"; then
        echoContent skyBlue "\n================================== Trojan TLS [ Not recommended ] ==================================\n"
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}04_trojan_TCP_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)
            echoContent skyBlue "\n --->Account:${email}"

            defaultBase64Code trojan "${currentDefaultPort}${singBoxTrojanPort}" "${email}" "$(echo "${user}" | jq -r .password)" || return 1
        done <<<"${accountUsers}"
    fi
    # VLESS grpc
    if echo ${currentInstallProtocolType} | grep -q ",5,"; then
        echoContent skyBlue "\n=============================== VLESS gRPC TLS CDN ===============================\n"
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients)[]' "${configPath}06_VLESS_gRPC_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi

            local email=
            email=$(echo "${user}" | jq -r .email)

            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                echo
                if [[ -n "${line}" ]]; then
                    defaultBase64Code vlessgrpc "${currentDefaultPort}" "${email}${count}" "$(echo "${user}" | jq -r .id)" "${line}" || return 1
                    count=$((count + 1))
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')

        done <<<"${accountUsers}"
    fi
    # hysteria2
    if echo ${currentInstallProtocolType} | grep -q ",6," || [[ -n "${hysteriaPort}" ]]; then
        readPortHopping "hysteria2" "${hysteriaPort}"
        echoContent skyBlue "\n================================ Hysteria2 TLS ================================\n"
        local hysteriaConfigPath="${configPath}"
        if [[ "${coreInstallType}" == "2" || ! -f "${hysteriaConfigPath}06_hysteria2_inbounds.json" ]]; then
            hysteriaConfigPath="${singBoxConfigPath}"
        fi
        local hysteria2DefaultPort=
        if [[ -n "${hysteria2PortHoppingStart}" && -n "${hysteria2PortHoppingEnd}" ]]; then
            hysteria2DefaultPort="${hysteria2PortHopping}"
        else
            hysteria2DefaultPort=${hysteriaPort}
        fi

        local hysteriaUsersFilter='.inbounds[]|.settings.users[]'
        [[ "${hysteriaConfigPath}" != "${singBoxConfigPath}" ]] || hysteriaUsersFilter='.inbounds[]|.users[]'
        accountUsers=$(readAccountUsers "${hysteriaUsersFilter}" "${hysteriaConfigPath}06_hysteria2_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local hysteriaUserName hysteriaUserPassword
            hysteriaUserName=$(echo "${user}" | jq -r '.name // .email')
            hysteriaUserPassword=$(echo "${user}" | jq -r '.password // .auth')
            echoContent skyBlue "\n ---> Account :${hysteriaUserName}"
            echo
            defaultBase64Code hysteria "${hysteria2DefaultPort}" "${hysteriaUserName}" "${hysteriaUserPassword}" || return 1
        done <<<"${accountUsers}"

    fi

    # VLESS reality vision
    if echo ${currentInstallProtocolType} | grep -q ",7,"; then
        echoContent skyBlue "============================= VLESS reality_vision  ==============================\n"
        accountUsers=$(readAccountUsers '(.inbounds[1].settings.clients//.inbounds[0].users)[]' "${configPath}07_VLESS_vision_reality_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            echoContent skyBlue "\n --->Account:${email}"
            echo
            defaultBase64Code vlessReality "$(getRealitySubscriptionPort vision)" "${email}" "$(echo "${user}" | jq -r .id//.uuid)" || return 1
        done <<<"${accountUsers}"
    fi
    # VLESS reality gRPC
    if echo ${currentInstallProtocolType} | grep -q ",8,"; then
        echoContent skyBlue "\n================================  Tuic TLS  ================================\n"
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}08_VLESS_vision_gRPC_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            echoContent skyBlue "\n --->Account:${email}"
            echo
            defaultBase64Code vlessRealityGRPC "$(getRealitySubscriptionPort grpc)" "${email}" "$(echo "${user}" | jq -r .id//.uuid)" || return 1
        done <<<"${accountUsers}"
    fi
    # tuic
    if echo ${currentInstallProtocolType} | grep -q ",9," || [[ -n "${tuicPort}" ]]; then
        echoContent skyBlue "\n================================ Tuic TLS [ Recommended ] ================================\n"
        local tuicConfigPath="${configPath}"
        if [[ "${coreInstallType}" == "1" ]]; then
            tuicConfigPath="${singBoxConfigPath}"
        fi
        accountUsers=$(readAccountUsers '.inbounds[].users[]' "${tuicConfigPath}09_tuic_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            echoContent skyBlue "\n ---> Account :$(echo "${user}" | jq -r .name)"
            echo
            defaultBase64Code tuic "${singBoxTuicPort}" "$(echo "${user}" | jq -r .name)" "$(echo "${user}" | jq -r .uuid)_$(echo "${user}" | jq -r .password)" || return 1
        done <<<"${accountUsers}"

    fi
    # naive
    if echo ${currentInstallProtocolType} | grep -q ",10," || [[ -n "${singBoxNaivePort}" ]]; then
        echoContent skyBlue "\n================================ naive TLS [ Recommended , does not support ClashMeta] ================================\n"

        accountUsers=$(readAccountUsers '.inbounds[]|.users[]' "${configPath}10_naive_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            echoContent skyBlue "\n ---> Account :$(echo "${user}" | jq -r .username)"
            echo
            defaultBase64Code naive "${singBoxNaivePort}" "$(echo "${user}" | jq -r .username)" "$(echo "${user}" | jq -r .password)" || return 1
        done <<<"${accountUsers}"

    fi
    # VMess HTTPUpgrade
    if echo ${currentInstallProtocolType} | grep -q ",11,"; then
        echoContent skyBlue "\n================================ VMess HTTPUpgrade TLS [ Only CDN Recommended ] ================================\n"
        local vmessHTTPUpgradePath="${currentPath}vws"
        if [[ ${coreInstallType} == "1" ]]; then
            vmessHTTPUpgradePath="/${currentPath}vws"
        elif [[ "${coreInstallType}" == "2" ]]; then
            vmessHTTPUpgradePath="${singBoxVMessHTTPUpgradePath}"
        fi
        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}11_VMess_HTTPUpgrade_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)

            local vmessHTTPUpgradePort=${currentDefaultPort}
            if [[ "${coreInstallType}" == "2" ]]; then
                vmessHTTPUpgradePort="${singBoxVMessHTTPUpgradePort}"
            fi

            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                echo
                if [[ -n "${line}" ]]; then
                    defaultBase64Code vmessHTTPUpgrade "${vmessHTTPUpgradePort}" "${email}${count}" "$(echo "${user}" | jq -r .id//.uuid)" "${line}" "${vmessHTTPUpgradePath}" || return 1
                    count=$((count + 1))
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')
        done <<<"${accountUsers}"
    fi
    # VLESS Reality XHTTP
    if echo ${currentInstallProtocolType} | grep -q ",12,"; then
        echoContent skyBlue "\n================================ VLESS REALITY XHTTP ================================\n"

        accountUsers=$(readAccountUsers '(.inbounds[0].settings.clients//.inbounds[0].users)[]' "${configPath}12_VLESS_XHTTP_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email=
            email=$(echo "${user}" | jq -r .email//.name)
            echo
            local vlessXHTTPPath="${currentPath}xHTTP"

            local count=
            while IFS= read -r line; do
                echoContent skyBlue "\n ---> Account :${email}${count}"
                if [[ -z "${line}" ]]; then
                    line=$(getPublicIP)
                fi
                if [[ -n "${line}" ]]; then
                    defaultBase64Code vlessXHTTP "${xrayVLESSRealityXHTTPort}" "${email}${count}" "$(echo "${user}" | jq -r .id//.uuid)" "${line}" "${vlessXHTTPPath}" || return 1
                    count=$((count + 1))
                    echo
                fi
            done < <(echo "${currentCDNAddress}" | tr ',' '\n')
        done <<<"${accountUsers}"
    fi
    # VLESS XHTTP TLS tunnel (Xray-only subscriptions)
    if echo ${currentInstallProtocolType} | grep -q ",14," && [[ -f "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
        echoContent skyBlue "\n================================ VLESS XHTTP TLS [CDN supported] ================================\n"
        local xhttpTLSCDNAddress=
        if [[ -f "/etc/v2ray-agent/cdn" ]]; then
            xhttpTLSCDNAddress=$(head -1 "/etc/v2ray-agent/cdn" | tr -d '\r\n')
        fi
        local xhttpTLSUsedNames=$'\n'
        accountUsers=$(readAccountUsers '.inbounds[0].settings.clients[]?' "${configPath}14_VLESS_XHTTP_TLS_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            local email uuidValue
            email=$(echo "${user}" | jq -r '.email // .name')
            uuidValue=$(echo "${user}" | jq -r '.id // .uuid // .password')
            local endpointIndex=0 nodeName
            while IFS=$'\t' read -r endpointAddress endpointPort endpointMode; do
                [[ -z "${endpointAddress}" ]] && continue
                nodeName=$(buildXHTTPTLSNodeName "${email}" "${endpointIndex}" "${xhttpTLSUsedNames}")
                xhttpTLSUsedNames="${xhttpTLSUsedNames}${nodeName}"$'\n'
                echoContent skyBlue "\n ---> Account :${nodeName}"
                currentXHTTPMode=${endpointMode}
                defaultBase64Code vlessXHTTPTLS "${endpointPort}" "${nodeName}" "${uuidValue}" "${endpointAddress}" "${currentPath}xHTTP" || return 1
                endpointIndex=$((endpointIndex + 1))
            done < <(listXHTTPTLSEndpoints "$(getPublicIP)" "${xrayVLESSXHTTPTLSPort}" "${xhttpTLSCDNAddress}")
        done <<<"${accountUsers}"
    fi
    # AnyTLS
    if echo ${currentInstallProtocolType} | grep -q ",13,"; then
        echoContent skyBlue "\n================================  AnyTLS ================================\n"

        accountUsers=$(readAccountUsers '.inbounds[]|.users[]' "${configPath}13_anytls_inbounds.json") || return 1
        while IFS= read -r user; do
            [[ -n "${user}" ]] || continue
            if [[ -n "${accountViewKey}" ]] && ! accountUserMatches "${user}" "${accountViewKey}"; then continue; fi
            echoContent skyBlue "\n ---> Account :$(echo "${user}" | jq -r .name)"
            echo
            defaultBase64Code anytls "${singBoxAnyTLSPort}" "$(echo "${user}" | jq -r .name)" "$(echo "${user}" | jq -r .password)" || return 1
        done <<<"${accountUsers}"

    fi
}
# Remove nginx302 configuration
removeNginx302() {
    local line
    local count=
    while IFS= read -r line; do

        if ! echo "${line}" | grep -q "request_uri"; then
            local removeIndex=
            removeIndex=$(echo "${line}" | awk -F "[:]" '{print $1}')
            removeIndex=$((removeIndex + count))
            sed -i "${removeIndex}d" "${nginxConfigPath}alone.conf"
            count=$((count - 1))
        fi
    done < <(grep -n "return 302" <"${nginxConfigPath}alone.conf")
}

# Check if 302 is successful
checkNginx302() {
    local domain302Status=
    domain302Status=$(curl -s "https://${currentHost}:${currentPort}")
    if echo "${domain302Status}" | grep -q "302"; then
        #        local domain302Result=
        #        domain302Result=$(curl -L -s "https://${currentHost}:${currentPort}")
        #        if [[ -n "${domain302Result}" ]]; then
        echoContent green " ---> 302 redirection set up successfully"
        exit 0
        #        fi
    fi
    echoContent red " ---> 302 redirection setting failed, please double check whether it is the same as the example"
    backupNginxConfig restoreBackup
}

# Backup and restore nginx files
backupNginxConfig() {
    if [[ "$1" == "backup" ]]; then
        cp ${nginxConfigPath}alone.conf /etc/v2ray-agent/alone_backup.conf
        echoContent green " ---> nginx configuration file backup successful"
    fi

    if [[ "$1" == "restoreBackup" ]] && [[ -f "/etc/v2ray-agent/alone_backup.conf" ]]; then
        cp /etc/v2ray-agent/alone_backup.conf ${nginxConfigPath}alone.conf
        echoContent green " ---> nginx configuration file restoration backup successful"
        rm /etc/v2ray-agent/alone_backup.conf
    fi

}
# Add 302 configuration
addNginx302() {

    local line
    local count=1
    while IFS= read -r line; do
        if [[ -n "${line}" ]]; then
            local insertIndex=
            insertIndex="$(echo "${line}" | awk -F "[:]" '{print $1}')"
            insertIndex=$((insertIndex + count))
            sed "${insertIndex}i return 302 '$1';" "${nginxConfigPath}alone.conf" >"${nginxConfigPath}tmpfile" && mv "${nginxConfigPath}tmpfile" "${nginxConfigPath}alone.conf"
            count=$((count + 1))
        else
            echoContent red " ---> 302 Add failed"
            backupNginxConfig restoreBackup
        fi

    done < <(grep -n "location / {" <"${nginxConfigPath}alone.conf")
}

# Update camouflage station
updateNginxBlog() {
    if [[ "${coreInstallType}" == "2" ]]; then
        echoContent red "\n ---> This feature only supports Xray-core core "
        exit 0
    fi

    echoContent skyBlue "\nProgress$1/${totalProgress}: Change disguise site"

    if ! echo "${currentInstallProtocolType}" | grep -q ",0," || [[ -z "${coreInstallType}" ]]; then
        echoContent red "\n ---> Due to environmental dependencies, please install Xray-core's VLESS_TCP_TLS_Vision first"
        exit 0
    fi
    echoContent red "=============================================================="
    echoContent yellow "# If you need to customize, please manually copy the template file to ${nginxStaticPath} \n"
    echoContent yellow "1.Newbie guide"
    echoContent yellow "2.Game website"
    echoContent yellow "3.Personal blog 01"
    echoContent yellow "4.Enterprise Station"
    echoContent yellow "5.Unlock encrypted music file template [https://github.com/ix64/unlock-music]"
    echoContent yellow "6.mikutap[https://github.com/HFIProgramming/mikutap]"
    echoContent yellow "7.Enterprise Station 02"
    echoContent yellow "8.Personal blog 02"
    echoContent yellow "9.404 automatically jumps to baidu"
    echoContent yellow "10.302 redirect website"
    echoContent red "=============================================================="
    read -r -p "Please select:" selectInstallNginxBlogType

    if [[ "${selectInstallNginxBlogType}" == "10" ]]; then
        if [[ "${coreInstallType}" == "2" ]]; then
            echoContent red "\n ---> This feature only supports Xray-core core , Wait for a future update "
            exit 0
        fi
        echoContent red "\n=============================================================="
        echoContent yellow "Redirect has a higher priority. If you change the camouflage site after configuring 302, the camouflage site under the root route will not work."
        echoContent yellow "If you want to disguise the site to achieve the function, you need to delete the 302 redirect configuration\n"
        echoContent yellow "1.Add"
        echoContent yellow "2.Delete"
        echoContent red "=============================================================="
        read -r -p "Please select:" redirectStatus

        if [[ "${redirectStatus}" == "1" ]]; then
            backupNginxConfig backup
            read -r -p "Please enter the domain name to be redirected, for example https://www.baidu.com:" redirectDomain
            removeNginx302
            addNginx302 "${redirectDomain}"
            handleNginx stop
            handleNginx start
            if ! isNginxRunning; then
                backupNginxConfig restoreBackup
                handleNginx start
                exit 0
            fi
            checkNginx302
            exit 0
        fi
        if [[ "${redirectStatus}" == "2" ]]; then
            removeNginx302
            echoContent green " ---> Removed 302 redirect successfully"
            exit 0
        fi
    fi
    if [[ "${selectInstallNginxBlogType}" =~ ^[1-9]$ ]]; then
        rm -rf "${nginxStaticPath}*"

        if [[ "${release}" == "alpine" ]]; then
            wget -q -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${selectInstallNginxBlogType}.zip"
        else
            wget -q "${wgetShowProgressStatus}" -P "${nginxStaticPath}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/fodder/blog/unable/html${selectInstallNginxBlogType}.zip"
        fi

        unzip -o "${nginxStaticPath}html${selectInstallNginxBlogType}.zip" -d "${nginxStaticPath}" >/dev/null
        rm -f "${nginxStaticPath}html${selectInstallNginxBlogType}.zip*"
        echoContent green " ---> Pseudo site replaced successfully"
    else
        echoContent red " ---> Wrong selection, please select again"
        updateNginxBlog
    fi
}

# Uninstall script
unInstall() {
    read -r -p "Are you sure you want to uninstall the installation content? [y/n]:" unInstallStatus
    if [[ "${unInstallStatus}" != "y" ]]; then
        echoContent green " ---> Give up uninstalling"
        menu
        exit 0
    fi
    removeAllPortHopping || {
        echoContent red " ---> Port hopping cleanup failed; uninstall stopped. Check the firewall and retry"
        return 1
    }
    # checkBTPanel
    echoContent yellow " ---> The script will not delete acme related configurations. To delete, please execute manually [rm -rf /root/.acme.sh]"
    handleNginx stop
    if ! isNginxRunning; then
        echoContent green " ---> Stop Nginx successfully"
    fi
    removeCoreService xray || { echoContent red " ---> Xray service cleanup failed; uninstall stopped"; return 1; }
    removeCoreService sing-box || { echoContent red " ---> sing-box service cleanup failed; uninstall stopped"; return 1; }

    rm -rf /etc/v2ray-agent
    rm -rf ${nginxConfigPath}alone.conf
    rm -rf ${nginxConfigPath}checkPortOpen.conf >/dev/null 2>&1
    rm -rf "${nginxConfigPath}sing_box_VMess_HTTPUpgrade.conf" >/dev/null 2>&1
    rm -rf ${nginxConfigPath}checkPortOpen.conf >/dev/null 2>&1

    unInstallSubscribe || return 1

    if [[ -d "${nginxStaticPath}" && -f "${nginxStaticPath}/check" ]]; then
        rm -rf "${nginxStaticPath}"
        echoContent green " ---> Deletion of fake website completed"
    fi

    rm -rf /usr/bin/vasma
    rm -rf /usr/sbin/vasma
    echoContent green " ---> Uninstallation of shortcut completed"
    echoContent green " ---> Uninstall v2ray-agent script completed"
}

# CDN节点管理
manageCDN() {
    echoContent skyBlue "\n Progress $1/1 : CDN Node management "
    local setCDNDomain=

    if echo "${currentInstallProtocolType}" | grep -qE ",1,|,2,|,3,|,5,|,11,"; then
        echoContent red "=============================================================="
        echoContent yellow "# Notes"
        echoContent yellow "\n Guide URL :"
        echoContent skyBlue "https://www.v2ray-agent.com/archives/cloudflarezi-xuan-ip"
        echoContent red "\n If Cloudflare optimization is unfamiliar , Do not use "

        echoContent yellow "1.CNAME www.digitalocean.com"
        echoContent yellow "2.CNAME who.int"
        echoContent yellow "3.CNAME blog.hostmonit.com"
        echoContent yellow "4.CNAME www.visa.com.hk"
        echoContent yellow "5. Enter manually [ Multiple entries are allowed , such as : 1.1.1.1,1.1.2.2,cloudflare.com comma-separated ]"
        echoContent yellow "6. Remove CDN Node "
        echoContent red "=============================================================="
        read -r -p " Select :" selectCDNType
        case ${selectCDNType} in
        1)
            setCDNDomain="www.digitalocean.com"
            ;;
        2)
            setCDNDomain="who.int"
            ;;
        3)
            setCDNDomain="blog.hostmonit.com"
            ;;
        4)
            setCDNDomain="www.visa.com.hk"
            ;;
        5)
            read -r -p " Enter custom CDN IP or domain :" setCDNDomain
            ;;
        6)
            echo >/etc/v2ray-agent/cdn
            echoContent green " ---> Removed "
            exit 0
            ;;
        esac

        if [[ -n "${setCDNDomain}" ]]; then
            echo >/etc/v2ray-agent/cdn
            echo "${setCDNDomain}" >"/etc/v2ray-agent/cdn"
            echoContent green " ---> Modify CDN Success "
            subscribe false false
        else
            echoContent red " ---> Cannot be empty , Enter again "
            manageCDN 1
        fi
    else
        echoContent yellow "\n Guide URL :"
        echoContent skyBlue "https://www.v2ray-agent.com/archives/cloudflarezi-xuan-ip\n"
        echoContent red " ---> No usable protocol detected , Only supports ws、grpc、HTTPUpgrade related protocols "
    fi
}
# Custom uuid
customUUID() {
    read -r -p "Please enter a legal UUID, [Enter] random UUID:" currentCustomUUID
    echo
    if [[ -z "${currentCustomUUID}" ]]; then
        if [[ "${selectInstallType}" == "1" || "${coreInstallType}" == "1" ]]; then
            currentCustomUUID=$(${ctlPath} uuid)
        elif [[ "${selectInstallType}" == "2" || "${coreInstallType}" == "2" ]]; then
            currentCustomUUID=$(${ctlPath} generate uuid)
        fi

        echoContent yellow "uuid：${currentCustomUUID}\n"

    else
        local checkUUID=
        if [[ "${coreInstallType}" == "1" ]]; then
            local referenceConfig
            referenceConfig=$(getXrayAccountReferenceConfig) || return 1
            checkUUID=$(jq -r --arg currentUUID "$currentCustomUUID" '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users)[]? | select(.id == $currentUUID or .password == $currentUUID or .auth == $currentUUID) | .email // .name' "${referenceConfig}")
        elif [[ "${coreInstallType}" == "2" ]]; then
            checkUUID=$(jq -r --arg currentUUID "$currentCustomUUID" ".inbounds[0].users[] | select(.uuid == \$currentUUID) | .name//.username" ${configPath}${frontingType}.json)
        fi

        if [[ -n "${checkUUID}" ]]; then
            echoContent red " ---> UUID cannot be repeated"
            exit 0
        fi
    fi
}

# Custom email
customUserEmail() {
    read -r -p "Please enter a valid email, [Enter] random email:" currentCustomEmail
    echo
    if [[ -z "${currentCustomEmail}" ]]; then
        currentCustomEmail="${currentCustomUUID}"
        echoContent yellow "email: ${currentCustomEmail}\n"
    else
        local checkEmail=
        local currentEmailKey
        currentEmailKey=$(accountUserKey "${currentCustomEmail}")
        if [[ "${coreInstallType}" == "1" ]]; then
            local referenceConfig
            referenceConfig=$(getXrayAccountReferenceConfig) || return 1
            checkEmail=$(jq -r --arg currentEmail "$currentEmailKey" '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users)[]? | select((.email // .name // "") | split("-")[0] == $currentEmail) | .email // .name' "${referenceConfig}")
        elif
            [[ "${coreInstallType}" == "2" ]]
        then
            checkEmail=$(jq -r --arg currentEmail "$currentEmailKey" '.inbounds[0].users[]? | select((.name // .username // "") | split("-")[0] == $currentEmail) | .name // .username' "${configPath}${frontingType}.json")
        fi

        if [[ -n "${checkEmail}" ]]; then
            echoContent red " ---> email cannot be repeated"
            exit 0
        fi
    fi
}

# Add user
addUser() {
    read -r -p "Please enter the number of users to add:" userNum
    echo
    if [[ -z ${userNum} || ${userNum} -le 0 ]]; then
        echoContent red " ---> Incorrect input, please re-enter"
        exit 0
    fi
    local userConfig=
    if [[ "${coreInstallType}" == "1" ]]; then
        userConfig=".inbounds[0].settings.clients"
    elif [[ "${coreInstallType}" == "2" ]]; then
        userConfig=".inbounds[0].users"
    fi
    while [[ ${userNum} -gt 0 ]]; do
        readConfigHostPathUUID
        local users=
        ((userNum--)) || true

        customUUID || return 1
        customUserEmail || return 1

        uuid=${currentCustomUUID}
        email=${currentCustomEmail}

        # VLESS TCP
        if echo "${currentInstallProtocolType}" | grep -q ",0,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 0 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 0 "${uuid}" "${email}")
            fi
            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}02_VLESS_TCP_inbounds.json)
            echo "${clients}" | jq . >${configPath}02_VLESS_TCP_inbounds.json
        fi

        # VLESS WS
        if echo "${currentInstallProtocolType}" | grep -q ",1,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 1 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 1 "${uuid}" "${email}")
            fi

            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}03_VLESS_WS_inbounds.json)
            echo "${clients}" | jq . >${configPath}03_VLESS_WS_inbounds.json
        fi

        # VLESS XHTTP TLS tunnel
        if echo "${currentInstallProtocolType}" | grep -q ",14," && [[ -f "${configPath}14_VLESS_XHTTP_TLS_inbounds.json" ]]; then
            local clients xhttpTLSResult
            clients=$(initXrayClients 14 "${uuid}" "${email}")
            xhttpTLSResult=$(jq --argjson clients "${clients}" '.inbounds[0].settings.clients = $clients' "${configPath}14_VLESS_XHTTP_TLS_inbounds.json")
            echo "${xhttpTLSResult}" | jq . >"${configPath}14_VLESS_XHTTP_TLS_inbounds.json"
        fi
        # VLESS Reality XHTTP
        if echo "${currentInstallProtocolType}" | grep -q ",12," && [[ -f "${configPath}12_VLESS_XHTTP_inbounds.json" ]]; then
            local clients xhttpRealityResult
            clients=$(initXrayClients 12 "${uuid}" "${email}")
            xhttpRealityResult=$(jq --argjson clients "${clients}" '.inbounds[0].settings.clients = $clients' "${configPath}12_VLESS_XHTTP_inbounds.json")
            echo "${xhttpRealityResult}" | jq . >"${configPath}12_VLESS_XHTTP_inbounds.json"
        fi

        # trojan grpc
        if echo "${currentInstallProtocolType}" | grep -q ",2,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 2 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 2 "${uuid}" "${email}")
            fi

            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}04_trojan_gRPC_inbounds.json)
            echo "${clients}" | jq . >${configPath}04_trojan_gRPC_inbounds.json
        fi
        # VMess WS
        if echo "${currentInstallProtocolType}" | grep -q ",3,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 3 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 3 "${uuid}" "${email}")
            fi

            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}05_VMess_WS_inbounds.json)
            echo "${clients}" | jq . >${configPath}05_VMess_WS_inbounds.json
        fi
        # trojan tcp
        if echo "${currentInstallProtocolType}" | grep -q ",4,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 4 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 4 "${uuid}" "${email}")
            fi
            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}04_trojan_TCP_inbounds.json)
            echo "${clients}" | jq . >${configPath}04_trojan_TCP_inbounds.json
        fi

        # vless grpc
        if echo "${currentInstallProtocolType}" | grep -q ",5,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 5 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 5 "${uuid}" "${email}")
            fi
            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}06_VLESS_gRPC_inbounds.json)
            echo "${clients}" | jq . >${configPath}06_VLESS_gRPC_inbounds.json
        fi

        # vless reality vision
        if echo "${currentInstallProtocolType}" | grep -q ",7,"; then
            local clients=
            local realityUserConfig=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 7 "${uuid}" "${email}")
                realityUserConfig=".inbounds[1].settings.clients"
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 7 "${uuid}" "${email}")
                realityUserConfig=".inbounds[0].users"
            fi
            clients=$(jq -r "${realityUserConfig} = ${clients}" ${configPath}07_VLESS_vision_reality_inbounds.json)
            echo "${clients}" | jq . >${configPath}07_VLESS_vision_reality_inbounds.json
        fi

        # vless reality grpc
        if echo "${currentInstallProtocolType}" | grep -q ",8,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 8 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 8 "${uuid}" "${email}")
            fi
            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}08_VLESS_vision_gRPC_inbounds.json)
            echo "${clients}" | jq . >${configPath}08_VLESS_vision_gRPC_inbounds.json
        fi

        # hysteria2
        if echo ${currentInstallProtocolType} | grep -q ",6,"; then
            local clients=

            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 6 "${uuid}" "${email}")
                clients=$(jq -r ".inbounds[0].settings.users = ${clients}" "${configPath}06_hysteria2_inbounds.json")
                echo "${clients}" | jq . >"${configPath}06_hysteria2_inbounds.json"
            elif [[ -n "${singBoxConfigPath}" ]]; then
                clients=$(initSingBoxClients 6 "${uuid}" "${email}")
                clients=$(jq -r ".inbounds[0].users = ${clients}" "${singBoxConfigPath}06_hysteria2_inbounds.json")
                echo "${clients}" | jq . >"${singBoxConfigPath}06_hysteria2_inbounds.json"
            fi
        fi

        # tuic
        if echo ${currentInstallProtocolType} | grep -q ",9,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 9 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 9 "${uuid}" "${email}")
            fi

            clients=$(jq -r ".inbounds[0].users = ${clients}" "${singBoxConfigPath}09_tuic_inbounds.json")

            echo "${clients}" | jq . >"${singBoxConfigPath}09_tuic_inbounds.json"
        fi
        # naive
        if echo ${currentInstallProtocolType} | grep -q ",10,"; then
            local clients=
            clients=$(initSingBoxClients 10 "${uuid}" "${email}")
            clients=$(jq -r ".inbounds[0].users = ${clients}" "${singBoxConfigPath}10_naive_inbounds.json")

            echo "${clients}" | jq . >"${singBoxConfigPath}10_naive_inbounds.json"
        fi
        # VMess WS
        if echo "${currentInstallProtocolType}" | grep -q ",11,"; then
            local clients=
            if [[ "${coreInstallType}" == "1" ]]; then
                clients=$(initXrayClients 11 "${uuid}" "${email}")
            elif [[ "${coreInstallType}" == "2" ]]; then
                clients=$(initSingBoxClients 11 "${uuid}" "${email}")
            fi

            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}11_VMess_HTTPUpgrade_inbounds.json)
            echo "${clients}" | jq . >${configPath}11_VMess_HTTPUpgrade_inbounds.json
        fi
        # anytls
        if echo "${currentInstallProtocolType}" | grep -q ",13,"; then
            local clients=
            clients=$(initSingBoxClients 13 "${uuid}" "${email}")

            clients=$(jq -r "${userConfig} = ${clients}" ${configPath}13_anytls_inbounds.json)
            echo "${clients}" | jq . >${configPath}13_anytls_inbounds.json
        fi
    done
    if ! reloadCore transaction; then
        echoContent red " ---> User saved, but core reload failed; check the configuration before restarting"
        return 1
    fi
    echoContent green " ---> Added "
    readNginxSubscribe
    if [[ -n "${subscribePort}" ]]; then
        subscribe false || return 1
    fi
    manageAccount 1
}
# Remove user
removeUser() {

    local delUserIndex=
    local uuid=
    local referenceConfig=
    if [[ "${coreInstallType}" == "1" ]]; then
        referenceConfig=$(getXrayAccountReferenceConfig) || {
            echoContent red " ---> No manageable Xray user configuration found"
            return 1
        }
        jq -r -c '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users)[]?|(.email // .name)' "${referenceConfig}" | awk '{print NR""":"$0}'
        read -r -p "Please select the user number to delete [single deletion only]:" delUserIndex
        if ! delUserIndex=$(jq -enr --arg index "${delUserIndex}" \
            --argjson count "$(jq '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users) | length' "${referenceConfig}")" '
              select($index | test("^[0-9]+$")) | ($index | tonumber) |
              select(. >= 1 and . <= $count) | . - 1'); then
            echoContent red " ---> Wrong selection"
            return 1
        else
            uuid=$(jq -r --argjson index "${delUserIndex}" '(.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users)[$index].id // (.inbounds[0].settings.clients // .inbounds[1].settings.clients // .inbounds[0].settings.users)[$index].password // (.inbounds[0].settings.users // [])[$index].auth // empty' "${referenceConfig}")
            [[ -n "${uuid}" ]] || {
                echoContent red " ---> Unable to read the selected user's UUID"
                return 1
            }
        fi
        if ! deleteXrayUserByUUID "${uuid}"; then
            echoContent red " ---> User deletion failed; check the errors above"
            return 1
        fi
        echoContent green " ---> User deleted"
        readNginxSubscribe
        if [[ -n "${subscribePort}" ]]; then
            subscribe false || echoContent red " ---> User deleted, but subscription refresh failed"
        fi
        manageAccount 1
        return
    elif [[ "${coreInstallType}" == "2" ]]; then
        jq -r -c .inbounds[0].users[].name//.inbounds[0].users[].username ${configPath}${frontingType:-$frontingTypeReality}.json | awk '{print NR""":"$0}'
        read -r -p "Please select the user number to delete [only supports single deletion]:" delUserIndex
        local singBoxReferenceConfig="${configPath}${frontingType:-$frontingTypeReality}.json"
        if ! delUserIndex=$(jq -enr --arg index "${delUserIndex}" \
            --argjson count "$(jq '.inbounds[0].users | length' "${singBoxReferenceConfig}")" '
              select($index | test("^[0-9]+$")) | ($index | tonumber) |
              select(. >= 1 and . <= $count) | . - 1'); then
            echoContent red " ---> Wrong selection"
            return 1
        fi
    fi

    if [[ -n "${delUserIndex}" && "${coreInstallType}" == 2 ]]; then
        local userFile
        for userFile in "${configPath}"*_inbounds.json; do
            [[ -f "$userFile" ]] || continue
            socks5OutboundCheckUserRemoval sing-box "$userFile" index "$delUserIndex" || return 1
        done
    fi
    if [[ -n "${delUserIndex}" ]]; then

        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",0,"; then
            local vlessVision
            vlessVision=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}02_VLESS_TCP_inbounds.json)
            echo "${vlessVision}" | jq . >${configPath}02_VLESS_TCP_inbounds.json
        fi
        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",1,"; then
            local vlessWSResult
            vlessWSResult=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}03_VLESS_WS_inbounds.json)
            echo "${vlessWSResult}" | jq . >${configPath}03_VLESS_WS_inbounds.json
        fi

        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",2,"; then
            local trojangRPCUsers
            trojangRPCUsers=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}04_trojan_gRPC_inbounds.json)
            echo "${trojangRPCUsers}" | jq . >${configPath}04_trojan_gRPC_inbounds.json
        fi

        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",3,"; then
            local vmessWSResult
            vmessWSResult=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}05_VMess_WS_inbounds.json)
            echo "${vmessWSResult}" | jq . >${configPath}05_VMess_WS_inbounds.json
        fi

        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",5,"; then
            local vlessGRPCResult
            vlessGRPCResult=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}06_VLESS_gRPC_inbounds.json)
            echo "${vlessGRPCResult}" | jq . >${configPath}06_VLESS_gRPC_inbounds.json
        fi

        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",4,"; then
            local trojanTCPResult
            trojanTCPResult=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}04_trojan_TCP_inbounds.json)
            echo "${trojanTCPResult}" | jq . >${configPath}04_trojan_TCP_inbounds.json
        fi

        if echo ${currentInstallProtocolType} | grep -q ",6,"; then
            local hysteriaResult
            if [[ "${coreInstallType}" == "1" ]]; then
                hysteriaResult=$(jq -r 'del(.inbounds[0].settings.users['"${delUserIndex}"'])' "${configPath}06_hysteria2_inbounds.json")
                echo "${hysteriaResult}" | jq . >"${configPath}06_hysteria2_inbounds.json"
            else
                hysteriaResult=$(jq -r 'del(.inbounds[0].users['"${delUserIndex}"'])' "${singBoxConfigPath}06_hysteria2_inbounds.json")
                echo "${hysteriaResult}" | jq . >"${singBoxConfigPath}06_hysteria2_inbounds.json"
            fi
        fi
        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",7,"; then
            local vlessRealityResult
            vlessRealityResult=$(jq -r 'del(.inbounds[1].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}07_VLESS_vision_reality_inbounds.json)
            echo "${vlessRealityResult}" | jq . >${configPath}07_VLESS_vision_reality_inbounds.json
        fi
        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",8,"; then
            local vlessRealityGRPCResult
            vlessRealityGRPCResult=$(jq -r 'del(.inbounds[0].settings.clients['"${delUserIndex}"']//.inbounds[0].users['"${delUserIndex}"'])' ${configPath}08_VLESS_vision_gRPC_inbounds.json)
            echo "${vlessRealityGRPCResult}" | jq . >${configPath}08_VLESS_vision_gRPC_inbounds.json
        fi

        if echo ${currentInstallProtocolType} | grep -q ",9,"; then
            local tuicResult
            tuicResult=$(jq -r 'del(.inbounds[0].users['"${delUserIndex}"'])' "${singBoxConfigPath}09_tuic_inbounds.json")
            echo "${tuicResult}" | jq . >"${singBoxConfigPath}09_tuic_inbounds.json"
        fi
        if echo ${currentInstallProtocolType} | grep -q ",10,"; then
            local naiveResult
            naiveResult=$(jq -r 'del(.inbounds[0].users['"${delUserIndex}"'])' "${singBoxConfigPath}10_naive_inbounds.json")
            echo "${naiveResult}" | jq . >"${singBoxConfigPath}10_naive_inbounds.json"
        fi
        # VMess HTTPUpgrade
        if [[ "${coreInstallType}" != "1" ]] && echo ${currentInstallProtocolType} | grep -q ",11,"; then
            local vmessHTTPUpgradeResult
            vmessHTTPUpgradeResult=$(jq -r 'del(.inbounds[0].users['"${delUserIndex}"'])' "${singBoxConfigPath}11_VMess_HTTPUpgrade_inbounds.json")
            echo "${vmessHTTPUpgradeResult}" | jq . >"${singBoxConfigPath}11_VMess_HTTPUpgrade_inbounds.json"
            echo "${vmessHTTPUpgradeResult}" | jq . >${configPath}11_VMess_HTTPUpgrade_inbounds.json
        fi
        # AnyTLS
        if echo ${currentInstallProtocolType} | grep -q ",13,"; then
            local anyTLSResult
            anyTLSResult=$(jq -r 'del(.inbounds[0].users['"${delUserIndex}"'])' "${singBoxConfigPath}13_anytls_inbounds.json")
            echo "${anyTLSResult}" | jq . >"${singBoxConfigPath}13_anytls_inbounds.json"
        fi
        if ! reloadCore transaction; then
            echoContent red " ---> User deleted, but core reload failed; check the configuration before restarting"
            return 1
        fi
        readNginxSubscribe
        if [[ -n "${subscribePort}" ]]; then
            subscribe false
        fi
    fi
    manageAccount 1
}
# update script
updateV2RayAgent() {
    echoContent skyBlue "\nProgress$1/${totalProgress}: Update v2ray-agent script"
    local scriptTemp
    scriptTemp=$(mktemp /etc/v2ray-agent/.install.XXXXXX) || return 1
    if ! wget -q -O "${scriptTemp}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/shell/install_en.sh" ||
        [[ ! -s "${scriptTemp}" ]] || ! bash -n "${scriptTemp}"; then
        rm -f "${scriptTemp}"
        echoContent red " ---> Script download or validation failed; keeping the current version"
        return 1
    fi
    if ! chmod 700 "${scriptTemp}" || ! mv -f "${scriptTemp}" /etc/v2ray-agent/install.sh; then
        rm -f "${scriptTemp}"
        return 1
    fi
    local version
    version=$(grep 'Current version: v' "/etc/v2ray-agent/install.sh" | awk -F "[v]" '{print $2}' | tail -n +2 | head -n 1 | awk -F "[\"]" '{print $1}')

    echoContent green "\n ---> Update completed"
    echoContent yellow " ---> Please manually execute [vasma] to open the script"
    echoContent green " ---> Current version: ${version}\n"
    echoContent yellow "If the update fails, please manually execute the following command\n"
    echoContent skyBlue "wget -O /root/install.sh --no-check-certificate https://raw.githubusercontent.com/mack-a/v2ray-agent/master/shell/install_en.sh && chmod 700 /root/install.sh && /root/install.sh"
    echo
    exit 0
}

# firewall
handleFirewall() {
    if systemctl status ufw 2>/dev/null | grep -q "active (exited)" && [[ "$1" == "stop" ]]; then
        systemctl stop ufw >/dev/null 2>&1
        systemctl disable ufw >/dev/null 2>&1
        echoContent green " ---> ufw closed successfully"

    fi

    if systemctl status firewalld 2>/dev/null | grep -q "active (running)" && [[ "$1" == "stop" ]]; then
        systemctl stop firewalld >/dev/null 2>&1
        systemctl disable firewalld >/dev/null 2>&1
        echoContent green " ---> firewalld closed successfully"
    fi
}

# Install BBR
bbrInstall() {
    echoContent red "\n=============================================================="
    echoContent green "The mature works of [ylx2016] used for BBR and DD scripts, the address [https://github.com/ylx2016/Linux-NetSpeed], please be familiar with it"
    echoContent yellow "1.Installation script [recommended original BBR+FQ]"
    echoContent yellow "2.Return to the home directory"
    echoContent red "=============================================================="
    read -r -p "Please select:" installBBRStatus
    if [[ "${installBBRStatus}" == "1" ]]; then
        wget -O tcpx.sh "https://github.com/ylx2016/Linux-NetSpeed/raw/master/tcpx.sh" && chmod +x tcpx.sh && ./tcpx.sh
    else
        menu
    fi
}

# View and check logs
checkLog() {
    if [[ "${coreInstallType}" == "2" ]]; then
        echoContent red "\n ---> This feature only supports Xray-core core "
        exit 0
    fi
    if [[ -z "${configPath}" && -z "${realityStatus}" ]]; then
        echoContent red " ---> The installation directory is not detected, please execute the script to install the content"
        exit 0
    fi
    local realityLogShow=
    local logStatus=false
    if grep -q "access" ${configPath}00_log.json; then
        logStatus=true
    fi

    echoContent skyBlue "\nFunction$1/${totalProgress}: View log"
    echoContent red "\n=============================================================="
    echoContent yellow "# It is recommended to only open the access log during debugging\n"

    if [[ "${logStatus}" == "false" ]]; then
        echoContent yellow "1.Open access log"
    else
        echoContent yellow "1.Close access log"
    fi

    echoContent yellow "2.Monitor access log"
    echoContent yellow "3.Monitor error log"
    echoContent yellow "4.View certificate scheduled task log"
    echoContent yellow "5.View certificate installation log"
    echoContent yellow "6.Clear the log"
    echoContent red "=============================================================="

    read -r -p "Please select:" selectAccessLogType
    local configPathLog=${configPath//conf\//}

    case ${selectAccessLogType} in
    1)
        if [[ "${logStatus}" == "false" ]]; then
            realityLogShow=true
            cat <<EOF >${configPath}00_log.json
{
  "log": {
  	"access":"${configPathLog}access.log",
    "error": "${configPathLog}error.log",
    "loglevel": "debug"
  }
}
EOF
        elif [[ "${logStatus}" == "true" ]]; then
            realityLogShow=false
            cat <<EOF >${configPath}00_log.json
{
  "log": {
    "error": "${configPathLog}error.log",
    "loglevel": "warning"
  }
}
EOF
        fi

        if [[ ${realityStatus} == "7" ]]; then
            local vlessVisionRealityInbounds
            vlessVisionRealityInbounds=$(jq -r ".inbounds[0].streamSettings.realitySettings.show=${realityLogShow}" ${configPath}07_VLESS_vision_reality_inbounds.json)
            echo "${vlessVisionRealityInbounds}" | jq . >${configPath}07_VLESS_vision_reality_inbounds.json
        fi
        if [[ ${realityStatus} == "12" ]]; then
            local vlessVisionRealityXHTTPInbounds
            vlessVisionRealityXHTTPInbounds=$(jq -r ".inbounds[0].streamSettings.realitySettings.show=${realityLogShow}" ${configPath}12_VLESS_XHTTP_inbounds.json)
            echo "${vlessVisionRealityXHTTPInbounds}" | jq . >${configPath}12_VLESS_XHTTP_inbounds.json
        fi
        reloadCore
        checkLog 1
        ;;
    2)
        tail -f "${configPathLog}access.log"
        ;;
    3)
        tail -f "${configPathLog}error.log"
        ;;
    4)
        if [[ ! -f "/etc/v2ray-agent/crontab_tls.log" ]]; then
            touch /etc/v2ray-agent/crontab_tls.log
        fi
        tail -n 100 /etc/v2ray-agent/crontab_tls.log
        ;;
    5)
        tail -n 100 /etc/v2ray-agent/tls/acme.log
        ;;
    6)
        echo >"${configPathLog}access.log"
        echo >"${configPathLog}error.log"
        ;;
    esac
}

# Script shortcut
aliasInstall() {

    if [[ -f "$HOME/install.sh" ]] && [[ -d "/etc/v2ray-agent" ]] && grep <"$HOME/install.sh" -q "Author: mack-a"; then
        mv "$HOME/install.sh" /etc/v2ray-agent/install.sh
        local vasmaType=
        if [[ -d "/usr/bin/" ]]; then
            if [[ ! -f "/usr/bin/vasma" ]]; then
                ln -s /etc/v2ray-agent/install.sh /usr/bin/vasma
                chmod 700 /usr/bin/vasma
                vasmaType=true
            fi

            rm -rf "$HOME/install.sh"
        elif [[ -d "/usr/sbin" ]]; then
            if [[ ! -f "/usr/sbin/vasma" ]]; then
                ln -s /etc/v2ray-agent/install.sh /usr/sbin/vasma
                chmod 700 /usr/sbin/vasma
                vasmaType=true
            fi
            rm -rf "$HOME/install.sh"
        fi
        if [[ "${vasmaType}" == "true" ]]; then
            echoContent green "The shortcut is created successfully, you can execute [vasma] to reopen the script"
        fi
    fi
}

# Check ipv6, ipv4
checkIPv6() {
    currentIPv6IP=$(curl -s -6 -m 4 http://www.cloudflare.com/cdn-cgi/trace | grep "ip" | cut -d "=" -f 2)

    if [[ -z "${currentIPv6IP}" ]]; then
        echoContent red " ---> does not support ipv6"
        exit 0
    fi
}

# ipv6 offload
ipv6Routing() {
    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> Not installed, please use script to install"
        menu
        exit 0
    fi

    checkIPv6
    echoContent skyBlue "\nFunction 1/${totalProgress}: IPv6 offload"
    echoContent red "\n=============================================================="
    echoContent yellow "1.View the diverted domain name"
    echoContent yellow "2.Add domain name"
    echoContent yellow "3.Set IPv6 global"
    echoContent yellow "4.Uninstall IPv6 offloading"
    echoContent red "=============================================================="
    read -r -p "Please select:" ipv6Status
    if [[ "${ipv6Status}" == "1" ]]; then
        showIPv6Routing
        exit 0
    elif [[ "${ipv6Status}" == "2" ]]; then
        echoContent red "=============================================================="
        echoContent yellow "# Notes\n"
        echoContent yellow "# Notes"
        echoContent yellow "# Notes"

        read -r -p "Please enter the domain name according to the above example:" domainList
        if [[ "${coreInstallType}" == "1" ]]; then
            addXrayRouting IPv6_out outboundTag "${domainList}"
            addXrayOutbound IPv6_out
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            addSingBoxRouteRule "IPv6_out" "${domainList}" "IPv6_route"
            addSingBoxOutbound 01_direct_outbound
            addSingBoxOutbound IPv6_out
            addSingBoxOutbound IPv4_out
        fi

        reloadCore rules || return 1
        echoContent green " ---> Added successfully"

    elif [[ "${ipv6Status}" == "3" ]]; then

        echoContent red "=============================================================="
        echoContent yellow "# Notes\n"
        echoContent yellow "All configured routing rules will be deleted. All user traffic will use the selected global outbound.\n"
        read -r -p "Confirm settings? [y/n]:" IPv6OutStatus

        if [[ "${IPv6OutStatus}" == "y" ]]; then
            socks5OutboundTransaction setGlobalRouting IPv6_out || return 1

            echoContent green " ---> IPv6 global outbound setting successful"
            return 0
        else

            echoContent green " ---> Abandon settings"
            exit 0
        fi

    elif [[ "${ipv6Status}" == "4" ]]; then
        if [[ "${coreInstallType}" == "1" ]]; then
            unInstallRouting IPv6_out outboundTag

            removeXrayOutbound IPv6_out || return 1
            addXrayOutbound "z_direct_outbound"
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            removeSingBoxConfig IPv6_out
            removeSingBoxGlobalRouting "${singBoxConfigPath%/}" IPv6_out || return 1
            removeSingBoxConfig "IPv6_route"
            addSingBoxOutbound "01_direct_outbound"
        fi

        reloadCore || return 1
        echoContent green " ---> IPv6 offload uninstall successful"
    else
        echoContent red " ---> Wrong selection"
        exit 0
    fi
}

# ipv6分流规则展示
showIPv6Routing() {
    if [[ "${coreInstallType}" == "1" ]]; then
        if jq -e --arg tag "IPv6_out" '.mode=="global" and .global_outbound_tag==$tag' \
            "${configPath}../routing-policy.json" >/dev/null 2>&1; then
            echoContent yellow "Xray-core"
            echoContent green " ---> Configured IPv6 Global routing "
        elif jq -e --arg tag "IPv6_out" 'any(.routing.rules[]?; .outboundTag==$tag)' \
            "${configPath}09_routing.json" >/dev/null 2>&1; then
            echoContent yellow "Xray-core："
            jq -r -c '.routing.rules[]|select (.outboundTag=="IPv6_out")|.domain' ${configPath}09_routing.json | jq -r
        else
            echoContent yellow " ---> Not installed: IPv6 routing "
        fi

    fi
    if [[ -n "${singBoxConfigPath}" ]]; then
        if jq -e --arg tag "IPv6_out" '.route.final==$tag' \
            "${singBoxConfigPath}global_routing.json" >/dev/null 2>&1; then
            echoContent yellow "sing-box"
            echoContent green " ---> Configured IPv6 Global routing "
        elif [[ -f "${singBoxConfigPath}IPv6_route.json" ]]; then
            echoContent yellow "sing-box"
            jq -r -c '.route.rules[]|select (.outbound=="IPv6_out")' "${singBoxConfigPath}IPv6_route.json" | jq -r
        else
            echoContent yellow " ---> Not installed: IPv6 routing "
        fi
    fi
}
# bt download management
btTools() {
    if [[ "${coreInstallType}" == "2" ]]; then
        echoContent red "\n ---> This feature only supports Xray-core core , Wait for a future update "
        exit 0
    fi
    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> Not installed, please use script to install"
        menu
        exit 0
    fi

    echoContent skyBlue "\nFunction 1/${totalProgress}: bt download management"
    echoContent red "\n=============================================================="

    if jq -e 'any(.routing.rules[]?; .outboundTag=="blackhole_out" and
        ((.protocol // []) | index("bittorrent"))!=null)' \
        "${configPath}zz_socks5_routes.json" >/dev/null 2>&1; then
        echoContent yellow "Current status: disabled"
    else
        echoContent yellow "Current status: not disabled"
    fi

    echoContent yellow "1.Disable"
    echoContent yellow "2.Open"
    echoContent red "=============================================================="
    read -r -p "Please select:" btStatus
    if [[ "${btStatus}" == "1" ]]; then

        if [[ -f "${configPath}09_routing.json" ]]; then

            unInstallRouting blackhole_out outboundTag bittorrent

            routing=$(jq -r '.routing.rules += [{"type":"field","outboundTag":"blackhole_out","protocol":["bittorrent"]}]' ${configPath}09_routing.json)

            echo "${routing}" | jq . >${configPath}09_routing.json

        else
            cat <<EOF >${configPath}09_routing.json
{
    "routing":{
        "domainStrategy": "IPOnDemand",
        "rules": [
          {
            "type": "field",
            "outboundTag": "blackhole_out",
            "protocol": [ "bittorrent" ]
          }
        ]
  }
}
EOF
        fi

        installSniffing
        removeXrayOutbound blackhole_out
        addXrayOutbound blackhole_out

        reloadCore xray-rules || return 1
        echoContent green " ---> BT download disabled successfully"

    elif [[ "${btStatus}" == "2" ]]; then

        unInstallSniffing

        unInstallRouting blackhole_out outboundTag bittorrent

        reloadCore || return 1
        echoContent green " ---> BT download opened successfully"
    else
        echoContent red " ---> Wrong selection"
        exit 0
    fi
}

# Domain name blacklist
blacklist() {
    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> Not installed, please use script to install"
        menu
        exit 0
    fi

    echoContent skyBlue "\nProgress$1/${totalProgress}: Domain name blacklist"
    echoContent red "\n=============================================================="
    echoContent yellow "1.View blocked domain names"
    echoContent yellow "2.Add domain name"
    echoContent yellow "3.Block domestic domain names + IP"
    echoContent yellow "4.Delete blacklist/whitelist"
    echoContent yellow "5.Add blocked IP"
    echoContent yellow "6.Add domain whitelist"
    echoContent red "=============================================================="

    read -r -p "Please select:" blacklistStatus
    if [[ "${blacklistStatus}" == "1" ]]; then
        jq '.routing.rules[] | select(.outboundTag=="blackhole_out" and
            ((.ruleTag // "")|startswith("agent_guard_")|not)) | .domain // empty' "${configPath}09_routing.json"
        exit 0
    elif [[ "${blacklistStatus}" == "2" ]]; then
        echoContent red "=============================================================="
        echoContent yellow "# Notes\n"
        echoContent yellow "1.Rules support predefined domain name list [https://github.com/v2fly/domain-list-community]"
        echoContent yellow "2.Rules support custom domain names"
        echoContent yellow "3.Input example: speedtest, facebook, cn, example.com"
        echoContent yellow "4.If the domain name exists in the predefined domain name list, use geosite:xx. If it does not exist, the entered domain name will be used by default."
        echoContent yellow "5.Add rules as incremental configuration and will not delete previously set content\n"
        read -r -p "Please enter the domain name according to the above example:" domainList
        if [[ "${coreInstallType}" == "1" ]]; then
            addXrayRouting blackhole_out outboundTag "${domainList}"
            addXrayOutbound blackhole_out
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            addSingBoxRouteRule "block_domain_outbound" "${domainList}" "block_domain_route"
            addSingBoxOutbound "block_domain_outbound"
            addSingBoxOutbound "01_direct_outbound"
        fi
        reloadCore rules || return 1
        echoContent green " ---> Added successfully"

    elif [[ "${blacklistStatus}" == "3" ]]; then
        local allowDomainList="googleplay.com,play.google.com,play.googleapis.com,play-lh.googleusercontent.com,play-games.googleusercontent.com,play-fe.googleapis.com,dl.google.com,apple.com,apple-pki,apple-tvplus,apple-update,itunes,icloud,beats,bing.com,microsoft.com,gstatic,xn--ngstr-lra8j.com,googleapis.com,googleapis.cn"

        if [[ "${coreInstallType}" == "1" ]]; then
            unInstallRouting blackhole_out outboundTag
            unInstallRouting blackhole_ip_out outboundTag

            addXrayRouting blackhole_out outboundTag "cn"
            addXrayIPRouting blackhole_ip_out outboundTag "cn"
            addXrayRouting allow_domain_direct_outbound outboundTag "${allowDomainList}" "top"

            addXrayOutbound blackhole_out
            addXrayOutbound blackhole_ip_out
            addXrayOutbound allow_domain_direct_outbound
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then

            addSingBoxRouteRule "cn_block_outbound" "cn" "cn_block_route"
            addSingBoxGeoIPRouteRule "block_ip_outbound" "cn" "cn_block_ip_route"
            addSingBoxRouteRule "01_direct_outbound" "${allowDomainList}" "00_allow_domain_route"

            addSingBoxOutbound "cn_block_outbound"
            addSingBoxOutbound "block_ip_outbound"
            addSingBoxOutbound "01_direct_outbound"
        fi

        reloadCore rules || return 1
        echoContent green " ---> Domestic domain name + IP blocked successfully"

    elif [[ "${blacklistStatus}" == "4" ]]; then
        if [[ "${coreInstallType}" == "1" ]]; then
            unInstallRouting blackhole_out outboundTag
            unInstallRouting blackhole_ip_out outboundTag
            unInstallRouting allow_domain_direct_outbound outboundTag

            removeXrayOutbound blackhole_ip_out
            removeXrayOutbound allow_domain_direct_outbound
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            removeSingBoxConfig "cn_block_route"
            removeSingBoxConfig "cn_block_outbound"
            removeSingBoxConfig "cn_block_ip_route"
            removeSingBoxConfig "block_ip_route"
            removeSingBoxConfig "block_ip_outbound"

            removeSingBoxConfig "cn_01_google_play_route"
            removeSingBoxConfig "00_allow_domain_route"

            removeSingBoxConfig "block_domain_route"
            removeSingBoxConfig "block_domain_outbound"
        fi
        reloadCore || return 1
        echoContent green " ---> Domain blacklist/whitelist deleted successfully"
    elif [[ "${blacklistStatus}" == "5" ]]; then
        echoContent red "=============================================================="
        echoContent yellow "Input example:1.1.1.1,8.8.8.8,1.1.1.0/24,2400:3200::/32\n"
        read -r -p "Please enter the blocked IP list:" ipList
        if [[ -z "${ipList}" ]]; then
            echoContent red " ---> ip cannot be empty"
            exit 0
        fi

        if [[ "${coreInstallType}" == "1" ]]; then
            addXrayIPRouting blackhole_ip_out outboundTag "${ipList}"
            addXrayOutbound blackhole_ip_out
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            addSingBoxIPRouteRule "block_ip_outbound" "${ipList}" "block_ip_route"
            addSingBoxOutbound "block_ip_outbound"
        fi
        reloadCore rules || return 1
        echoContent green " ---> Blocked IP added successfully"
    elif [[ "${blacklistStatus}" == "6" ]]; then
        echoContent red "=============================================================="
        echoContent yellow "Input example:speedtest,openai,google.com\n"
        read -r -p "Please enter whitelist domains:" allowDomainList
        if [[ -z "${allowDomainList}" ]]; then
            echoContent red " ---> Domain name cannot be empty"
            exit 0
        fi

        if [[ "${coreInstallType}" == "1" ]]; then
            addXrayRouting allow_domain_direct_outbound outboundTag "${allowDomainList}" "top"
            addXrayOutbound allow_domain_direct_outbound
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            addSingBoxRouteRule "01_direct_outbound" "${allowDomainList}" "00_allow_domain_route"
            addSingBoxOutbound "01_direct_outbound"
        fi
        reloadCore rules || return 1
        echoContent green " ---> Domain whitelist added successfully"
    else
        echoContent red " ---> Wrong selection"
        exit 0
    fi
}
# Download dlc.dat_plain.yml into core directory
downloadDLCPlainYAML() {
    local corePath=$1
    local dlcFilePath="${corePath}/dlc.dat_plain.yml"
    local tmpFilePath="${dlcFilePath}.tmp"

    if [[ -z "${corePath}" ]]; then
        return 1
    fi

    mkdir -p "${corePath}" >/dev/null 2>&1
    if [[ -s "${dlcFilePath}" ]]; then
        return 0
    fi
    local dlcDownloadURL="https://github.com/v2fly/domain-list-community/releases/latest/download/dlc.dat_plain.yml"
    if [[ "${release}" == "alpine" ]]; then
        wget -c -O "${tmpFilePath}" "${dlcDownloadURL}" >/dev/null 2>&1
    else
        wget -c "${wgetShowProgressStatus}" -O "${tmpFilePath}" "${dlcDownloadURL}" >/dev/null 2>&1
    fi

    # shellcheck disable=SC2181
    if [[ "$?" -ne 0 || ! -s "${tmpFilePath}" ]]; then
        rm -f "${tmpFilePath}" >/dev/null 2>&1
        return 1
    fi

    mv "${tmpFilePath}" "${dlcFilePath}" >/dev/null 2>&1
}

# Escape grep/regex pattern meta characters
escapeDLCRegexPattern() {
    # shellcheck disable=SC2016
    # shellcheck disable=SC2001
    echo "$1" | sed -e 's/[.[\*^$()+?{|]/\\&/g'
}

# Resolve nearest upper name by matched rule line
getDLCNameByRuleLine() {
    local ruleLine=$1
    local dlcFilePath=$2
    awk -v targetLine="${ruleLine}" '
    /^[[:space:]]*-[[:space:]]*name:[[:space:]]*/ {
        line = $0
        sub(/^[[:space:]]*-[[:space:]]*name:[[:space:]]*/, "", line)
        currentName = line
    }
    NR == targetLine {
        print currentName
        exit
    }' "${dlcFilePath}"
}

isDomainFormat() {
    local target=$1
    [[ "${target}" =~ ^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z0-9-]{2,63}$ ]]
}

# Resolve geosite name from dlc.dat_plain.yml by input domain
getDLCGeositeName() {
    local inputRule=$1
    local corePath=$2
    local dlcFilePath="${corePath}/dlc.dat_plain.yml"

    if [[ -z "${inputRule}" || -z "${corePath}" ]]; then
        echo ""
        return
    fi

    local normalizedInput
    normalizedInput=$(echo "${inputRule}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    normalizedInput=${normalizedInput#domain:}
    normalizedInput=${normalizedInput#full:}
    normalizedInput=${normalizedInput#keyword:}

    if [[ -z "${normalizedInput}" ]]; then
        echo ""
        return
    fi

    if isDomainFormat "${normalizedInput}"; then
        return
    fi

    if ! downloadDLCPlainYAML "${corePath}"; then
        echo ""
        return
    fi

    local escapedInput=
    escapedInput=$(escapeDLCRegexPattern "${normalizedInput}")

    local matchedLine=
    matchedLine=$(grep -n -m1 -E "^[[:space:]]*-[[:space:]]*name:[[:space:]]*\"?${escapedInput}\"?[[:space:]]*$" "${dlcFilePath}")
    if [[ -n "${matchedLine}" ]]; then
        echo "${normalizedInput}"
    fi
}

# Build final rule value: prefer geosite, fallback to domain
getDLCMatchedRuleValue() {
    local inputRule=$1
    local corePath=$2
    local normalizedInput=
    normalizedInput=$(echo "${inputRule}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

    if isDomainFormat "${normalizedInput}"; then
        local escapedDomain=
        escapedDomain=$(escapeDLCRegexPattern "${normalizedInput}")
        echo "regexp:.*${escapedDomain}.*"
        return
    fi

    local matchedRuleName=
    matchedRuleName=$(getDLCGeositeName "${normalizedInput}" "${corePath}")
    if [[ -n "${matchedRuleName}" ]]; then
        echo "geosite:${matchedRuleName}"
    else
        echo "domain:${normalizedInput}"
    fi
}

# 添加routing配置
addXrayRouting() {

    local tag=$1    # warp-socks
    local type=$2   # outboundTag/inboundTag
    local domain=$3 # domain
    local rulePosition=$4

    if [[ -z "${tag}" || -z "${type}" || -z "${domain}" ]]; then
        echoContent red " ---> Invalid parameters "
        exit 0
    fi

    local routingRule=
    if [[ ! -f "${configPath}09_routing.json" ]]; then
        cat <<EOF >${configPath}09_routing.json
{
    "routing":{
        "type": "field",
        "rules": [
            {
                "type": "field",
                "domain": [
                ],
            "outboundTag": "${tag}"
          }
        ]
  }
}
EOF
    fi
    local routingRule=
    routingRule=$(jq -r ".routing.rules[]|select(.outboundTag==\"${tag}\" and (.protocol == null) and ((.ruleTag // \"\" | startswith(\"agent_guard_\"))|not))" ${configPath}09_routing.json)

    if [[ -z "${routingRule}" ]]; then
        routingRule="{\"type\": \"field\",\"domain\": [],\"outboundTag\": \"${tag}\"}"
    fi

    while read -r line; do
        if echo "${routingRule}" | grep -q "${line}"; then
            echoContent yellow " ---> ${line} Already exists , Skip "
        else
            local matchedRuleValue
            matchedRuleValue=$(getDLCMatchedRuleValue "${line}" "/etc/v2ray-agent/xray")
            routingRule=$(echo "${routingRule}" | jq -r --arg rule "${matchedRuleValue}" '.domain += [$rule]')
        fi
    done < <(echo "${domain}" | tr ',' '\n')

    unInstallRouting "${tag}" "${type}"
    if ! grep -q "gstatic.com" ${configPath}09_routing.json && [[ "${tag}" == "blackhole_out" ]]; then
        local routing=
        routing=$(jq -r ".routing.rules += [{\"type\": \"field\",\"domain\": [\"domain:gstatic.com\"],\"outboundTag\": \"allow_domain_direct_outbound\"}]" ${configPath}09_routing.json)
        echo "${routing}" | jq . >${configPath}09_routing.json
        addXrayOutbound allow_domain_direct_outbound
    fi

    if [[ "${rulePosition}" == "top" ]]; then
        routing=$(jq -r ".routing.rules = [${routingRule}] + .routing.rules" ${configPath}09_routing.json)
    else
        routing=$(jq -r ".routing.rules += [${routingRule}]" ${configPath}09_routing.json)
    fi
    echo "${routing}" | jq . >${configPath}09_routing.json
}

# 添加 Xray IP 屏蔽路由规则
# 支持 geoip:cn 与自定义 IPv4/IPv6/CIDR
addXrayIPRouting() {

    local tag=$1
    local type=$2
    local ipList=$3

    if [[ -z "${tag}" || -z "${type}" || -z "${ipList}" ]]; then
        echoContent red " ---> Invalid parameters "
        exit 0
    fi

    if [[ ! -f "${configPath}09_routing.json" ]]; then
        cat <<EOF >${configPath}09_routing.json
{
    "routing":{
        "type": "field",
        "rules": []
    }
}
EOF
    fi

    local routingRule=
    routingRule=$(jq -r ".routing.rules[]|select(.outboundTag==\"${tag}\" and (.protocol == null) and (.ip != null))" ${configPath}09_routing.json)
    if [[ -z "${routingRule}" ]]; then
        routingRule="{\"type\": \"field\",\"ip\": [],\"outboundTag\": \"${tag}\"}"
    fi

    while read -r line; do
        line=$(echo "${line}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if [[ -z "${line}" ]]; then
            continue
        fi

        local ipRuleValue=${line}
        if [[ "${line}" == "cn" ]]; then
            ipRuleValue="geoip:cn"
        fi

        if echo "${routingRule}" | grep -q "${ipRuleValue}"; then
            echoContent yellow " ---> ${ipRuleValue} Already exists , Skip "
        else
            routingRule=$(echo "${routingRule}" | jq -r '.ip += ["'"${ipRuleValue}"'"]')
        fi
    done < <(echo "${ipList}" | tr ',' '\n')

    unInstallRouting "${tag}" "${type}"
    local routing=
    routing=$(jq -r ".routing.rules += [${routingRule}]" ${configPath}09_routing.json)
    echo "${routing}" | jq . >${configPath}09_routing.json
}

# 添加 sing-box IP 屏蔽路由规则
# 支持增量合并历史 ip_cidr
addSingBoxIPRouteRule() {
    local outboundTag=$1
    local ipList=$2
    local routingName=$3

    local historyIPs=
    if [[ -f "${singBoxConfigPath}${routingName}.json" ]]; then
        historyIPs=$(jq -r '.route.rules[0].ip_cidr[]?' "${singBoxConfigPath}${routingName}.json" | paste -sd ',')
    fi

    if [[ -n "${historyIPs}" ]]; then
        ipList="${ipList},${historyIPs}"
    fi

    local ipCIDR=[]
    ipCIDR=$(echo "${ipList}" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$' | sort -n | uniq | jq -R . | jq -s .)

    cat <<EOF >"${singBoxConfigPath}${routingName}.json"
{
  "route": {
    "rules": [
      {
        "ip_cidr": ${ipCIDR},
        "outbound": "${outboundTag}"
      }
    ]
  }
}
EOF
}

# 添加 sing-box GeoIP 远程规则
# 用于大陆 IP 自动屏蔽场景
addSingBoxGeoIPRouteRule() {
    local outboundTag=$1
    local geoipCode=$2
    local routingName=$3

    cat <<EOF >"${singBoxConfigPath}${routingName}.json"
{
  "route": {
    "rules": [
      {
        "rule_set": [
          "geoip_${geoipCode}_${routingName}"
        ],
        "outbound": "${outboundTag}"
      }
    ],
    "rule_set": [
      {
        "tag": "geoip_${geoipCode}_${routingName}",
        "type": "remote",
        "format": "binary",
        "url": "https://raw.githubusercontent.com/SagerNet/sing-geoip/rule-set/geoip-${geoipCode}.srs",
        "http_client": "rule_set_http"
      }
    ]
  }
}
EOF
}
# Uninstall Routing based on tag
unInstallRouting() {
    local tag=$1
    local type=$2
    local protocol=$3

    if [[ -f "${configPath}09_routing.json" ]]; then
        local routing=
        if [[ -n "${protocol}" ]]; then
            routing=$(jq -r "del(.routing.rules[] | select(.${type} == \"${tag}\" and (.protocol | index(\"${protocol}\"))))" ${configPath}09_routing.json)
            echo "${routing}" | jq . >${configPath}09_routing.json
        else
            routing=$(jq -r "del(.routing.rules[] | select(.${type} == \"${tag}\" and (.protocol == null ) and ((.ruleTag // \"\" | startswith(\"agent_guard_\"))|not)))" ${configPath}09_routing.json)
            echo "${routing}" | jq . >${configPath}09_routing.json
        fi
    fi
}

# Uninstall sniffing
unInstallSniffing() {
    local inbound sniffing
    while IFS= read -r -d '' inbound; do
        if grep -q "destOverride" "${inbound}"; then
            sniffing=$(jq -r '.inbounds |= map(if .tag=="dokodemo-in-VLESSReality" then . else del(.sniffing) end)' "${inbound}")
            echo "${sniffing}" | jq . >"${inbound}"
        fi
    done < <(find "${configPath}" -name "*inbounds.json*" -print0)
}

# Install sniffing
installSniffing() {
    readInstallType
    if [[ "${coreInstallType}" == "1" ]]; then
        if [[ -f "${configPath}02_VLESS_TCP_inbounds.json" ]]; then
            if ! grep -q "destOverride" <"${configPath}02_VLESS_TCP_inbounds.json"; then
                sniffing=$(jq -r '.inbounds[0].sniffing = {"enabled":true,"destOverride":["http","tls","quic"]}' "${configPath}02_VLESS_TCP_inbounds.json")
                echo "${sniffing}" | jq . >"${configPath}02_VLESS_TCP_inbounds.json"
            fi
        fi
    fi
}

# Read third-party warp configuration
readConfigWarpReg() {
    if [[ ! -f "/etc/v2ray-agent/warp/config" ]]; then
        /etc/v2ray-agent/warp/warp-reg >/etc/v2ray-agent/warp/config
    fi

    secretKeyWarpReg=$(grep <"/etc/v2ray-agent/warp/config" private_key | awk '{print $2}')

    addressWarpReg=$(grep <"/etc/v2ray-agent/warp/config" v6 | awk '{print $2}')

    publicKeyWarpReg=$(grep <"/etc/v2ray-agent/warp/config" public_key | awk '{print $2}')

    reservedWarpReg=$(grep <"/etc/v2ray-agent/warp/config" reserved | awk -F "[:]" '{print $2}')

}
# 安装warp-reg工具
installWarpReg() {
    if [[ ! -f "/etc/v2ray-agent/warp/warp-reg" ]]; then
        echo
        echoContent yellow "# Notes"
        echoContent yellow "# Requires third-party software , Understand the risks before proceeding "
        echoContent yellow "# Project URL : https://github.com/badafans/warp-reg \n"

        read -r -p "warp-reg Not installed: , Install ?[y/n]:" installWarpRegStatus

        if [[ "${installWarpRegStatus}" == "y" ]]; then

            curl -sLo /etc/v2ray-agent/warp/warp-reg "https://github.com/badafans/warp-reg/releases/download/v1.0/${warpRegCoreCPUVendor}"
            chmod 655 /etc/v2ray-agent/warp/warp-reg

        else
            echoContent yellow " ---> Cancel installation "
            exit 0
        fi
    fi
}

# 展示warp分流域名
showWireGuardDomain() {
    local type=$1
    # xray
    if [[ "${coreInstallType}" == "1" ]]; then
        if jq -e --arg tag "wireguard_out_${type}" '.mode=="global" and .global_outbound_tag==$tag' \
            "${configPath}../routing-policy.json" >/dev/null 2>&1; then
            echoContent yellow "Xray-core"
            echoContent green " ---> Configured warp ${type} Global routing "
        elif jq -e --arg tag "wireguard_out_${type}" 'any(.routing.rules[]?; .outboundTag==$tag)' \
            "${configPath}09_routing.json" >/dev/null 2>&1; then
            echoContent yellow "Xray-core"
            jq -r -c '.routing.rules[]|select (.outboundTag=="wireguard_out_'"${type}"'")|.domain' ${configPath}09_routing.json | jq -r
        else
            echoContent yellow " ---> Not installed: warp ${type} routing "
        fi
    fi

    # sing-box
    if [[ -n "${singBoxConfigPath}" ]]; then
        if jq -e --arg tag "wireguard_endpoints_${type}" '.route.final==$tag' \
            "${singBoxConfigPath}global_routing.json" >/dev/null 2>&1; then
            echoContent yellow "sing-box"
            echoContent green " ---> Configured warp ${type} Global routing "
        elif [[ -f "${singBoxConfigPath}wireguard_endpoints_${type}_route.json" ]]; then
            echoContent yellow "sing-box"
            jq -r -c '.route.rules[]' "${singBoxConfigPath}wireguard_endpoints_${type}_route.json" | jq -r
        else
            echoContent yellow " ---> Not installed: warp ${type} routing "
        fi
    fi

}

# 添加WireGuard分流
addWireGuardRoute() {
    local type=$1
    local tag=$2
    local domainList=$3
    # xray
    if [[ "${coreInstallType}" == "1" ]]; then

        addXrayRouting "wireguard_out_${type}" "${tag}" "${domainList}"
        addXrayOutbound "wireguard_out_${type}"
    fi
    # sing-box
    if [[ -n "${singBoxConfigPath}" ]]; then

        # rule
        addSingBoxRouteRule "wireguard_endpoints_${type}" "${domainList}" "wireguard_endpoints_${type}_route"
        # addSingBoxOutbound "wireguard_out_${type}" "wireguard_out"
        if [[ -n "${domainList}" ]]; then
            addSingBoxOutbound "01_direct_outbound"
        fi

        # outbound
        addSingBoxWireGuardEndpoints "${type}"
    fi
}

# 卸载wireGuard
unInstallWireGuard() {
    local type=$1
    if [[ "${coreInstallType}" == "1" ]]; then

        if [[ "${type}" == "IPv4" ]]; then
            if [[ ! -f "${configPath}wireguard_out_IPv6.json" ]]; then
                rm -rf /etc/v2ray-agent/warp/config >/dev/null 2>&1
            fi
        elif [[ "${type}" == "IPv6" ]]; then
            if [[ ! -f "${configPath}wireguard_out_IPv4.json" ]]; then
                rm -rf /etc/v2ray-agent/warp/config >/dev/null 2>&1
            fi
        fi
    fi

    if [[ -n "${singBoxConfigPath}" ]]; then
        if [[ ! -f "${singBoxConfigPath}wireguard_endpoints_IPv6_route.json" && ! -f "${singBoxConfigPath}wireguard_endpoints_IPv4_route.json" ]]; then
            rm "${singBoxConfigPath}wireguard_outbound.json" >/dev/null 2>&1
            rm -rf /etc/v2ray-agent/warp/config >/dev/null 2>&1
        fi
    fi
}
# 移除WireGuard分流
removeWireGuardRoute() {
    local type=$1
    if [[ "${coreInstallType}" == "1" ]]; then

        unInstallRouting wireguard_out_"${type}" outboundTag

        removeXrayOutbound "wireguard_out_${type}"
        if [[ ! -f "${configPath}IPv4_out.json" ]]; then
            addXrayOutbound IPv4_out
        fi
    fi

    # sing-box
    if [[ -n "${singBoxConfigPath}" ]]; then
        removeSingBoxRouteRule "wireguard_endpoints_${type}"
    fi

    unInstallWireGuard "${type}"
}
# warp offload-third-party IPv4
warpRoutingReg() {
    local type=$2
    echoContent skyBlue "\nProgress$1/${totalProgress}: WARP offload [third party]"
    echoContent red "=============================================================="

    echoContent yellow "1.View the diverted domain name"
    echoContent yellow "2.Add domain name"
    echoContent yellow "3.Set WARP global"
    echoContent yellow "4.Uninstall WARP distribution"
    echoContent red "=============================================================="
    read -r -p "Please select:" warpStatus
    installWarpReg
    readConfigWarpReg
    local address=
    if [[ ${type} == "IPv4" ]]; then
        address="172.16.0.2/32"
    elif [[ ${type} == "IPv6" ]]; then
        address="${addressWarpReg}/128"
    else
        echoContent red " ---> IP acquisition failed, exit installation"
    fi

    if [[ "${warpStatus}" == "1" ]]; then
        showWireGuardDomain "${type}"
        exit 0
    elif [[ "${warpStatus}" == "2" ]]; then
        echoContent yellow "# Notes"
        echoContent yellow "# Tutorial: https://www.v2ray-agent.com/archives/ba-he-yi-jiao-ben-yu-ming-fen-liu-jiao-cheng \n"
        echoContent yellow "# Notes"

        read -r -p "Please enter the domain name according to the above example:" domainList
        addWireGuardRoute "${type}" outboundTag "${domainList}"
        reloadCore rules || return 1
        echoContent green " ---> Added successfully"

    elif [[ "${warpStatus}" == "3" ]]; then

        echoContent red "=============================================================="
        echoContent yellow "# Notes\n"
        echoContent yellow "All configured routing rules will be deleted. All user traffic will use the selected global outbound.\n"
        read -r -p "Confirm the settings? [y/n]:" warpOutStatus

        if [[ "${warpOutStatus}" == "y" ]]; then
            socks5OutboundTransaction setGlobalRouting "wireguard_out_${type}" || return 1

            echoContent green " ---> WARP global outbound setting successful"
            return 0
        else
            echoContent green " ---> Abandon settings"
            exit 0
        fi

    elif [[ "${warpStatus}" == "4" ]]; then
        if [[ "${coreInstallType}" == "1" ]]; then
            unInstallRouting "wireguard_out_${type}" outboundTag

            removeXrayOutbound "wireguard_out_${type}" || return 1
            addXrayOutbound "z_direct_outbound"
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            removeSingBoxGlobalRouting "${singBoxConfigPath%/}" "wireguard_endpoints_${type}" || return 1
            removeSingBoxConfig "wireguard_endpoints_${type}_route"

            removeSingBoxConfig "wireguard_endpoints_${type}"
            addSingBoxOutbound "01_direct_outbound"
        fi

        reloadCore || return 1
        echoContent green " ---> Uninstall WARP ${type} Routing configured "
    else

        echoContent red " ---> Wrong selection"
        exit 0
    fi
}

# Diversion tool
routingToolsMenu() {
    echoContent skyBlue "\nFunction 1/${totalProgress}: Diversion tool"
    echoContent red "\n=============================================================="
    echoContent yellow "# Notes"
    echoContent yellow "2.WARP diversion [Third-party IPv6]"

    echoContent yellow "3.IPv6 offload"
    echoContent yellow "4.Any door diversion"
    echoContent yellow "5.DNS divert"
    echoContent yellow "6.VMess+WS+TLS offload"
    echoContent yellow "5.DNS routing "
    #    echoContent yellow "6.VMess+WS+TLS分流"
    echoContent yellow "7.SNI reverse proxy offload"

    read -r -p "Please select:" selectType

    case ${selectType} in
    1)
        warpRoutingReg 1 IPv4
        ;;
    2)
        warpRoutingReg 1 IPv6
        ;;
    3)
        ipv6Routing 1
        ;;
    4)
        socks5Routing
        ;;
    5)
        dnsRouting 1
        ;;
        #    6)
        #        if [[ -n "${singBoxConfigPath}" ]]; then
        #        fi
        #        vmessWSRouting 1
        #        ;;
        #        ;;
    7)
        if [[ -n "${singBoxConfigPath}" ]]; then
            echoContent red "\n ---> This feature does not support Hysteria2、Tuic"
        fi
        sniRouting 1
        ;;
    esac

}

# VMess+WS+TLS offload
vmessWSRouting() {
    echoContent skyBlue "\nFunction 1/${totalProgress}: VMess+WS+TLS offload"
    echoContent red "\n=============================================================="
    echoContent yellow "# Notes"
    echoContent yellow "# Notes"

    echoContent yellow "1.Add outbound"
    echoContent yellow "3.core management"
    read -r -p "Please select:" selectType

    case ${selectType} in
    1)
        setVMessWSRoutingOutbounds
        ;;
    2)
        removeVMessWSRouting
        ;;
    esac
}
# Socks5分流
# SOCKS5 inbound setup never upgrades an installed core.
installSocks5InboundTools() {
    [[ "$(id -u)" == 0 ]] || { echoContent red ' ---> Root privileges required'; return 1; }
    if [[ "${release}" == alpine ]]; then
        command -v rc-service >/dev/null && command -v rc-update >/dev/null && [[ -d /run/openrc ]] || {
            echoContent red ' ---> OpenRC is unavailable'; return 1;
        }
    else
        command -v systemctl >/dev/null && [[ -d /run/systemd/system ]] || {
            echoContent red ' ---> A running systemd instance is required'; return 1;
        }
    fi
    local tool package
    local -a packages=()
    for tool in curl wget tar jq lsof; do
        command -v "${tool}" >/dev/null 2>&1 || packages+=("${tool}")
    done
    if [[ ! -s /etc/ssl/certs/ca-certificates.crt && ! -s /etc/pki/tls/certs/ca-bundle.crt ]]; then
        packages+=(ca-certificates)
    fi
    if [[ ${#packages[@]} -gt 0 ]]; then
        if [[ "${release}" == ubuntu || "${release}" == debian ]]; then
            ${upgrade} || return 1
        fi
        for package in "${packages[@]}"; do
            ${installType} "${package}" || return 1
        done
    fi
    for tool in curl wget tar jq lsof; do
        command -v "${tool}" >/dev/null 2>&1 || return 1
    done
}

prepareSingBoxCoreForSocks5() {
    local binary=/etc/v2ray-agent/sing-box/sing-box version
    if [[ -e "${binary}" || -L "${binary}" ]]; then
        [[ -x "${binary}" ]] && "${binary}" version >/dev/null 2>&1 || {
            echoContent red ' ---> Installed sing-box cannot execute; core was not replaced'
            return 1
        }
        return 0
    fi
    version=$(curl -fsSL https://api.github.com/repos/SagerNet/sing-box/releases/latest | jq -er '.tag_name') || return 1
    installCoreRelease sing-box "${version}"
}

# Use the service manager, never a process-name match or a configuration generator.
socks5SingBoxService() {
    local action=$1
    if [[ "${release}" == alpine ]]; then
        case "${action}" in
        exists) [[ -f /etc/init.d/sing-box ]] ;;
        enabled) rc-update show default | awk '{print $1}' | grep -qx sing-box ;;
        enable) rc-update add sing-box default ;;
        disable) rc-update del sing-box default ;;
        pid) cat /var/run/sing-box.pid 2>/dev/null ;;
        status|start|stop) rc-service sing-box "${action}" ;;
        remove) rm -f /etc/init.d/sing-box ;;
        esac
    else
        case "${action}" in
        exists) [[ -e /etc/systemd/system/sing-box.service || -L /etc/systemd/system/sing-box.service ]] || systemctl cat sing-box.service >/dev/null 2>&1 ;;
        status) systemctl is-active --quiet sing-box.service ;;
        enabled) systemctl is-enabled --quiet sing-box.service ;;
        enable|disable|start|stop) systemctl "${action}" sing-box.service ;;
        pid) systemctl show -p MainPID --value sing-box.service ;;
        remove) rm -f /etc/systemd/system/sing-box.service && systemctl daemon-reload ;;
        esac
    fi
}

# Journal only rules created by this operation, so rollback never removes user rules.
socks5InboundFirewall() {
    local action=$1 port=$2 journal=$3 backend rulePort status queryStatus
    if [[ "${action}" == remove ]]; then
        [[ -f "${journal}" ]] || return 0
        while read -r backend rulePort; do
            case "${backend}" in
            ufw) ufw --force delete allow "${rulePort}/tcp" || return 1 ;;
            firewalld-runtime) firewall-cmd --zone=public --remove-port="${rulePort}/tcp" || return 1 ;;
            firewalld-permanent) firewall-cmd --zone=public --remove-port="${rulePort}/tcp" --permanent || return 1 ;;
            iptables|ip6tables)
                "${backend}" -C INPUT -p tcp --dport "${rulePort}" -m comment --comment v2ray-agent-socks5 -j ACCEPT 2>/dev/null || continue
                "${backend}" -D INPUT -p tcp --dport "${rulePort}" -m comment --comment v2ray-agent-socks5 -j ACCEPT || return 1
                netfilter-persistent save || return 1
                ;;
            esac
        done <"${journal}"
        return 0
    fi
    if command -v ufw >/dev/null 2>&1; then
        status=$(ufw status) || return 1
        if [[ "${status}" == *'Status: active'* ]]; then
            if ! printf '%s\n' "${status}" | awk -v p="${port}/tcp" '$1==p && $0 ~ /ALLOW/ {found=1} END {exit !found}'; then
                printf 'ufw %s\n' "${port}" >>"${journal}" || return 1
                ufw allow "${port}/tcp" || return 1
            fi
            return 0
        fi
    fi
    if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
        firewall-cmd --zone=public --query-port="${port}/tcp" --permanent >/dev/null
        queryStatus=$?
        [[ ${queryStatus} -le 1 ]] || return 1
        if [[ ${queryStatus} == 1 ]]; then
            printf 'firewalld-permanent %s\n' "${port}" >>"${journal}" || return 1
            firewall-cmd --zone=public --add-port="${port}/tcp" --permanent || return 1
        fi
        firewall-cmd --zone=public --query-port="${port}/tcp" >/dev/null
        queryStatus=$?
        [[ ${queryStatus} -le 1 ]] || return 1
        if [[ ${queryStatus} == 1 ]]; then
            printf 'firewalld-runtime %s\n' "${port}" >>"${journal}" || return 1
            firewall-cmd --zone=public --add-port="${port}/tcp" || return 1
        fi
    elif command -v netfilter-persistent >/dev/null 2>&1 && systemctl is-active --quiet netfilter-persistent; then
        for backend in iptables ip6tables; do
            command -v "${backend}" >/dev/null 2>&1 || continue
            if ! "${backend}" -C INPUT -p tcp --dport "${port}" -m comment --comment v2ray-agent-socks5 -j ACCEPT 2>/dev/null; then
                printf '%s %s\n' "${backend}" "${port}" >>"${journal}" || return 1
                "${backend}" -I INPUT -p tcp --dport "${port}" -m comment --comment v2ray-agent-socks5 -j ACCEPT || return 1
                netfilter-persistent save || return 1
            fi
        done
    fi
}

socks5PortAvailable() {
    local port=$1 pids pid servicePID oldPort
    [[ "${port}" =~ ^[0-9]{1,5}$ ]] && ((10#${port} >= 1 && 10#${port} <= 65535)) || return 1
    pids=$(lsof -nP -t -iTCP:"${port}" -sTCP:LISTEN 2>/dev/null)
    [[ -n "${pids}" ]] || return 0
    oldPort=$(jq -r '.inbounds[0].listen_port // empty' /etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json 2>/dev/null)
    [[ "${oldPort}" == "$((10#${port}))" ]] || return 1
    socks5SingBoxService status >/dev/null 2>&1 || return 1
    servicePID=$(socks5SingBoxService pid) || return 1
    for pid in ${pids}; do
        [[ "${pid}" == "${servicePID}" ]] || return 1
    done
}

normalizeSocks5Sources() {
    jq -cen --arg input "$1" '
      def ipv4: split(".") as $p | ($p|length)==4 and all($p[]; test("^(0|[1-9][0-9]{0,2})$") and (tonumber<=255));
      def ipv6:
        (if contains(".") then
           split(":") | .[-1] as $tail | if ($tail|ipv4) then .[-1]="0:0" | join(":") else "invalid" end
         else . end) as $ip |
        ($ip|split("::")) as $halves |
        ($ip|split(":")|map(select(length>0))) as $parts |
        ($ip|contains(":::" )|not) and ($halves|length)<=2 and all($parts[]; test("^[0-9a-fA-F]{1,4}$")) and
        (if ($halves|length)==2 then ($parts|length)<8 else ($parts|length)==8 end) and
        (($ip|startswith(":"))|not or ($ip|startswith("::"))) and
        (($ip|endswith(":"))|not or ($ip|endswith("::")));
      $input | split(",") | map(gsub("^\\s+|\\s+$";"")) |
      if length==0 or any(.[]; length==0) then error("Empty source") else . end |
      map(. as $source | split("/") as $p | $p[0] as $ip |
        if ($p|length)>2 or (($ip|ipv4)|not) and (($ip|ipv6)|not) then error("Invalid IP/CIDR")
        elif ($p|length)==2 and (($p[1]|test("^[0-9]{1,3}$"))|not) then error("Invalid prefix")
        elif ($p|length)==2 and ($p[1]|tonumber)>(if ($ip|contains(":")) then 128 else 32 end) then error("Invalid prefix")
        else $ip + "/" + (if ($p|length)==2 then ($p[1]|tonumber|tostring) elif ($ip|contains(":")) then "128" else "32" end) end) | unique'
}

# Generate all input in a private candidate directory, without touching live files.
generateSocks5InboundConfig() {
    local target=$1 port=$2 credential=$3 sources=$4 strategy=$5 domains=$6 listen=$7
    local merged rule domain name rules='[]' sets='[]' allow='[]' client
    local LC_ALL=C
    local binary=/etc/v2ray-agent/sing-box/sing-box
    [[ -n "${credential}" ]] || credential=$("${binary}" generate uuid) || return 1
    [[ -n "${credential}" && ${#credential} -le 255 ]] || return 1
    merged=$(jq -s '.' "${target}"/*.json) || return 1
    jq -n --argjson port "${port}" --arg user "${credential}" --arg listen "${listen}" \
        '{inbounds:[{type:"socks",tag:"socks5_inbound",listen:$listen,listen_port:$port,users:[{username:$user,password:$user}]}]}' \
        >"${target}/20_socks5_inbounds.json" || return 1
    if ! jq -e 'any(.[]|.outbounds[]?; .tag=="01_direct_outbound")' <<<"${merged}" >/dev/null; then
        [[ ! -e "${target}/01_direct_outbound.json" ]] || return 1
        jq -n '{outbounds:[{type:"direct",tag:"01_direct_outbound"}]}' >"${target}/01_direct_outbound.json" || return 1
    elif ! jq -e '[.[]|.outbounds[]?|select(.tag=="01_direct_outbound")]|length==1 and .[0].type=="direct" and (.[0].detour // "")==""' <<<"${merged}" >/dev/null; then
        return 1
    fi
    if ! jq -e 'any(.[]|.dns.servers[]?; .tag=="local")' <<<"${merged}" >/dev/null; then
        # Separate fragment: never rewrite an existing DNS file or resolver.
        [[ ! -e "${target}/00_socks5_dns.json" ]] || return 1
        jq -n '{dns:{servers:[{type:"local",tag:"local"}]}}' >"${target}/00_socks5_dns.json" || return 1
    elif ! jq -e '[.[]|.dns.servers[]?|select(.tag=="local")]|length==1 and (.[0].type=="local" or .[0].address=="local") and (.[0].detour // "")==""' <<<"${merged}" >/dev/null; then
        echoContent red ' ---> Incompatible local DNS tag'; return 1
    fi
    if [[ "${domains}" != '*' ]]; then
        while IFS= read -r domain; do
            domain=$(printf '%s' "${domain}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            [[ -n "${domain}" ]] || return 1
            name=
            if [[ "${domain}" == geosite:* || "${domain}" == rule-set:* ]]; then
                name=${domain#*:}
                [[ "${name}" =~ ^[a-z0-9_-]+$ ]] || return 1
            elif isDomainFormat "${domain}"; then
                rule=$(jq -n --arg d "${domain}" '{domain_suffix:[$d]}') || return 1
            else
                name=$(getDLCGeositeName "${domain}" /etc/v2ray-agent/sing-box)
                [[ -n "${name}" ]] || { echoContent red " ---> Unknown domain/rule-set: ${domain}"; return 1; }
            fi
            if [[ -n "${name}" ]]; then
                sets=$(jq --arg n "${name}" '. + [{type:"remote",tag:("socks5_"+$n),format:"binary",url:("https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-"+$n+".srs"),http_client:"rule_set_http"}] | unique_by(.tag)' <<<"${sets}") || return 1
                rule=$(jq -n --arg n "${name}" '{rule_set:[("socks5_"+$n)]}') || return 1
            fi
            allow=$(jq --argjson r "${rule}" '.+[$r]' <<<"${allow}") || return 1
        done < <(printf '%s\n' "${domains}" | tr ',' '\n')
    else
        allow='[{}]'
    fi
    if [[ "${sets}" != '[]' ]]; then
        if ! jq -e 'any(.[]|.http_clients[]?; .tag=="rule_set_http")' <<<"${merged}" >/dev/null; then
            [[ ! -e "${target}/00_socks5_http.json" ]] || return 1
            client=$(jq -n '{http_clients:[{tag:"rule_set_http"}]}') || return 1
            printf '%s\n' "${client}" >"${target}/00_socks5_http.json" || return 1
        elif ! jq -e '[.[]|.http_clients[]?|select(.tag=="rule_set_http")]|length==1 and (.[0].detour // "")==""' <<<"${merged}" >/dev/null; then
            echoContent red ' ---> Incompatible rule_set_http tag'; return 1
        fi
    fi
    rules=$(jq -n --argjson sources "${sources}" --arg strategy "${strategy}" --argjson allow "${allow}" '
      [{type:"logical",mode:"and",rules:[{inbound:["socks5_inbound"]},{source_ip_cidr:$sources,invert:true}],action:"reject"},
       {inbound:["socks5_inbound"],action:"sniff",timeout:"1s"},
       {inbound:["socks5_inbound"],action:"resolve",server:"local",strategy:$strategy}]
      + ($allow|map(.+{inbound:["socks5_inbound"],source_ip_cidr:$sources,action:"route",outbound:"01_direct_outbound"}))
      + [{inbound:["socks5_inbound"],action:"reject"}]') || return 1
    jq -n --argjson rules "${rules}" --argjson sets "${sets}" \
        '{route:{rules:$rules}} | if ($sets|length)>0 then .route.rule_set=$sets else . end' \
        >"${target}/00_socks5_guard.json" || return 1
    chmod 600 "${target}/20_socks5_inbounds.json" "${target}/00_socks5_guard.json" "${target}"/00_socks5_*.json
}

checkSocks5Candidate() {
    local candidate=$1 output=$2
    /etc/v2ray-agent/sing-box/sing-box merge "${output}" -C "${candidate}" -D /etc/v2ray-agent/sing-box/conf/ || return 1
    if declare -F socks5OutboundPrepareSingBoxMerged >/dev/null; then
        socks5OutboundPrepareSingBoxMerged "${output}" "${output%/*}" "${candidate}" || return 1
    fi
    /etc/v2ray-agent/sing-box/sing-box check -c "${output}" -D /etc/v2ray-agent/sing-box/conf/ || return 1
    # Earlier rejection is safe; no forwarding rule may bypass the inbound guard.
    jq -e '
      .route.rules as $r |
      ([$r|to_entries[]|select(.value.type=="logical" and (.value.rules[0].inbound | if type=="array" then . else [.] end)==["socks5_inbound"] and .value.action=="reject")|.key][0]) as $start |
      $start!=null and all($r[:$start][];
        (.action=="sniff" or .action=="resolve" or .action=="route-options" or .action=="reject"))' "${output}" >/dev/null
}

# Install, replace rules, and uninstall share the same commit/rollback path.
commitSocks5Inbound() (
    umask 077
    local mode=$1 port=${2:-} credential=${3:-} sources=${4:-} strategy=${5:-} domains=${6:-} listen=${7:-::}
    local root=/etc/v2ray-agent/sing-box/conf work candidate hadConfig=false hadMain=false
    local wasRunning=false wasEnabled=false hadService=false published=false serviceTouched=false success=false
    local remaining=0 pid attempt rollbackFailed=false hadFirewall=false
    trap 'exit 1' HUP INT TERM
    mkdir -p "${root}" || return 1
    work=$(mktemp -d "${root}/.socks5.XXXXXX") || return 1
    candidate="${work}/candidate"
    socks5SingBoxService exists && hadService=true
    socks5SingBoxService status >/dev/null 2>&1 && wasRunning=true
    socks5SingBoxService enabled >/dev/null 2>&1 && wasEnabled=true
    # Rollback restores the exact previous main file and starts it without merging.
    trap '
        if [[ "${success}" != true ]]; then
            if [[ "${serviceTouched}" == true ]]; then
                if socks5SingBoxService exists; then socks5SingBoxService stop || rollbackFailed=true; fi
            fi
            if [[ "${published}" == true ]]; then
                rm -rf "${root}/config"
                if [[ "${hadConfig}" == true ]]; then mv "${work}/original" "${root}/config" || rollbackFailed=true; fi
                if [[ "${hadMain}" == true ]]; then cp -p "${work}/main.json" "${root}/config.json" || rollbackFailed=true
                else rm -f "${root}/config.json"; fi
            fi
            socks5InboundFirewall remove "" "${work}/new-firewall" || rollbackFailed=true
            if [[ "${published}" == true ]]; then
                if [[ "${hadFirewall}" == true ]]; then cp "${work}/firewall" "${root}/socks5-firewall" || rollbackFailed=true
                else rm -f "${root}/socks5-firewall"; fi
            fi
            if [[ "${serviceTouched}" == true ]]; then
                if [[ "${hadService}" != true ]]; then
                    if socks5SingBoxService exists; then socks5SingBoxService disable >/dev/null 2>&1; socks5SingBoxService remove || rollbackFailed=true; fi
                else
                    if [[ "${wasEnabled}" == true ]]; then socks5SingBoxService enable || rollbackFailed=true
                    else socks5SingBoxService disable || rollbackFailed=true; fi
                    if [[ "${wasRunning}" == true ]]; then socks5SingBoxService start || rollbackFailed=true; fi
                fi
            fi
        fi
        if [[ "${rollbackFailed}" == true ]]; then echoContent red " ---> Recovery files: ${work}"
        else rm -rf "${work}"; fi
    ' EXIT
    if [[ -f "${root}/socks5-firewall" ]]; then
        cp "${root}/socks5-firewall" "${work}/firewall" || return 1
        hadFirewall=true
    fi
    mkdir "${candidate}" || return 1
    if [[ -d "${root}/config" ]]; then
        cp -pR "${root}/config/." "${candidate}/" || return 1
        hadConfig=true
    fi
    if [[ -f "${root}/config.json" ]]; then
        cp -p "${root}/config.json" "${work}/main.json" || return 1
        chmod 600 "${work}/main.json" || return 1
        hadMain=true
    fi
    find "${candidate}" -type f -name '*.json' -exec chmod 600 {} + || return 1
    if [[ "${mode}" == remove ]]; then
        rm -f "${candidate}/20_socks5_inbounds.json" "${candidate}/00_socks5_guard.json"
    else
        socks5PortAvailable "${port}" || { echoContent red ' ---> Port is invalid or in use'; return 1; }
        # Empty directories need a base object for jq -s and sing-box merge.
        [[ -n "$(find "${candidate}" -name '*.json' -print -quit)" ]] || printf '{}\n' >"${candidate}/00_socks5_base.json"
        generateSocks5InboundConfig "${candidate}" "${port}" "${credential}" "${sources}" "${strategy}" "${domains}" "${listen}" || return 1
    fi
    if [[ "${mode}" == remove ]]; then
        /etc/v2ray-agent/sing-box/sing-box merge "${work}/config.json" -C "${candidate}" -D "${root}" || return 1
        if declare -F socks5OutboundPrepareSingBoxMerged >/dev/null; then
            socks5OutboundPrepareSingBoxMerged "${work}/config.json" "${work}" "${candidate}" || return 1
        fi
        /etc/v2ray-agent/sing-box/sing-box check -c "${work}/config.json" -D "${root}" || return 1
    else
        checkSocks5Candidate "${candidate}" "${work}/config.json" || return 1
    fi
    remaining=$(jq '[.inbounds[]?]|length' "${work}/config.json") || return 1
    # Existing service definitions must load the configuration we validated.
    if [[ "${hadService}" == true ]]; then
        if [[ "${release}" == alpine ]]; then
            grep -Fxq 'command="/etc/v2ray-agent/sing-box/sing-box"' /etc/init.d/sing-box &&
                grep -Fxq 'command_args="run -c /etc/v2ray-agent/sing-box/conf/config.json"' /etc/init.d/sing-box || {
                    echoContent red ' ---> Existing service uses a different configuration path'; return 1;
                }
        else
            systemctl show -p ExecStart --value sing-box.service | grep -Fq 'argv[]=/etc/v2ray-agent/sing-box/sing-box run -c /etc/v2ray-agent/sing-box/conf/config.json ;' || {
                echoContent red ' ---> Existing service uses a different configuration path'; return 1;
            }
        fi
    fi
    serviceTouched=true
    if [[ "${wasRunning}" == true ]]; then socks5SingBoxService stop || return 1; fi
    if [[ "${hadConfig}" == true ]]; then mv "${root}/config" "${work}/original" || return 1; fi
    published=true
    if [[ "${hadConfig}" == true ]]; then
        find "${work}/original" -type f -name '*.json' -exec chmod 600 {} + || return 1
    fi
    mv "${candidate}" "${root}/config" || return 1
    chmod 600 "${work}/config.json" && mv "${work}/config.json" "${root}/config.json" || return 1
    if [[ "${mode}" != remove ]]; then
        [[ "${hadService}" == true ]] || installSingBoxService 1 defer || return 1
        socks5InboundFirewall add "${port}" "${work}/new-firewall" || return 1
    fi
    if ((remaining > 0)) && [[ "${mode}" != remove || "${wasRunning}" == true ]]; then
        socks5SingBoxService start || return 1
        for ((attempt = 1; attempt <= 30; attempt++)); do
            if socks5SingBoxService status >/dev/null 2>&1; then
                if [[ "${mode}" == remove ]]; then break; fi
                pid=$(socks5SingBoxService pid) || return 1
                if [[ "${pid}" =~ ^[1-9][0-9]*$ ]] && lsof -nP -a -p "${pid}" -iTCP:"${port}" -sTCP:LISTEN >/dev/null 2>&1; then break; fi
            fi
            [[ "${attempt}" != 30 ]] || return 1
            sleep 1
        done
        if [[ "${mode}" != remove || "${wasEnabled}" == true ]]; then socks5SingBoxService enable || return 1; fi
    elif ((remaining == 0)) && [[ "${hadService}" == true ]]; then
        socks5SingBoxService disable || return 1
    fi
    if [[ -f "${work}/new-firewall" ]]; then
        cat "${work}/new-firewall" >>"${root}/socks5-firewall" || return 1
    fi
    success=true
    if [[ "${mode}" == remove && -f "${root}/socks5-firewall" ]]; then
        if socks5InboundFirewall remove '' "${root}/socks5-firewall"; then rm -f "${root}/socks5-firewall"
        else echoContent yellow ' ---> Inbound removed; owned firewall rules could not be fully removed'; return 1; fi
    fi
)

# Export only connection fields; wildcard listen addresses are not remote endpoints.
socks5InboundShareConfig() {
    local inbound=${1:-/etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json} server
    server=$(jq -er '.inbounds[0].listen' "$inbound") || return 1
    case "$server" in '::'|'0.0.0.0'|'') server=$(getPublicIP) ;; esac
    if [[ -z "$server" ]]; then
        socks5OutboundText '未获取到公网地址，请在出站手动填写地址、端口和账号密码' 'Public address unavailable; enter the address, port and credentials manually'
        return 0
    fi
    socks5OutboundText '复制下一整行，在添加出站的地址处粘贴（包含账号密码）：' 'Copy the entire next line into the outbound address prompt (includes credentials):'
    jq -c --arg server "$server" '.inbounds[0] |
      {server:$server,server_port:.listen_port,username:(.users[0].username // ""),password:(.users[0].password // "")}' "$inbound"
}

installSocks5InboundStandalone() {
    local port credential strategy sources domains allowAll listen
    echoContent skyBlue ' ---> SOCKS5 inbound (sing-box)'
    echo
    read -r -p 'Listen address [::]: ' listen || return 1
    listen=${listen:-::}
    echo
    read -r -p 'Port [random]: ' port || return 1
    port=${port:-$((RANDOM % 50001 + 10000))}
    [[ "${port}" =~ ^[0-9]{1,5}$ ]] && ((10#${port} >= 1 && 10#${port} <= 65535)) || return 1
    port=$((10#${port}))
    echo
    read -r -p 'Username/password UUID [random]: ' credential || return 1
    echo
    read -r -p 'DNS strategy [1=IPv4, 2=IPv6, default=1]: ' strategy || return 1
    case "${strategy}" in ''|1) strategy=ipv4_only ;; 2) strategy=ipv6_only ;; *) return 1 ;; esac
    echo
    read -r -p 'Allowed source IP/CIDR (comma separated): ' sources || return 1
    [[ -n "${sources}" ]] || return 1
    echo
    read -r -p 'Allow all destinations? [y/n]: ' allowAll || return 1
    case "${allowAll}" in y|Y) domains='*' ;; n|N) echo; read -r -p 'Domains/rule-sets (comma separated): ' domains || return 1; [[ -n "${domains}" ]] || return 1 ;; *) return 1 ;; esac
    installSocks5InboundTools || return 1
    sources=$(normalizeSocks5Sources "${sources}") || return 1
    # Check before download as well as immediately before publishing.
    socks5PortAvailable "${port}" || { echoContent red ' ---> Port is invalid or in use'; return 1; }
    prepareSingBoxCoreForSocks5 || return 1
    if ! commitSocks5Inbound install "${port}" "${credential}" "${sources}" "${strategy}" "${domains}" "${listen}"; then
        echoContent red ' ---> SOCKS5 installation failed; see errors above'
        return 1
    fi
    readInstallType
    readInstallProtocolType
    echoContent green ' ---> SOCKS5 inbound installed'
    jq '{listen:.inbounds[0].listen,port:.inbounds[0].listen_port,users:.inbounds[0].users}' /etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json
    socks5InboundShareConfig
}

updateSocks5InboundRules() {
    local inbound=/etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json
    [[ -f "${inbound}" && -f /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json ]] || {
        echoContent red ' ---> This SOCKS5 inbound is not installed '; return 1;
    }
    # Reuse the same transaction; the existing inbound is never regenerated from defaults.
    local sources domains allowAll strategy
    read -r -p 'Allowed source IP/CIDR (comma separated): ' sources || return 1
    sources=$(normalizeSocks5Sources "${sources}") || return 1
    read -r -p 'Allow all destinations? [y/n]: ' allowAll || return 1
    case "${allowAll}" in y|Y) domains='*' ;; n|N) read -r -p 'Domains/rule-sets (comma separated): ' domains || return 1; [[ -n "${domains}" ]] || return 1 ;; *) return 1 ;; esac
    strategy=$(jq -r '.route.rules[]|select(.action=="resolve")|.strategy' /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json) || return 1
    commitSocks5Inbound install "$(jq -r '.inbounds[0].listen_port' "${inbound}")" \
        "$(jq -r '.inbounds[0].users[0].password' "${inbound}")" "${sources}" "${strategy}" "${domains}" "$(jq -r '.inbounds[0].listen' "${inbound}")"
}

socks5Routing() {
    echoContent skyBlue "\n Function 1/${totalProgress} : SOCKS5 routing "
    echoContent red "\n=============================================================="
    echoContent red "# Notes "
    echoContent yellow "# Traffic is sent in plaintext "

    echoContent yellow "# Only forward traffic between devices in a normal network environment , Do not use for proxy access ."
    echoContent yellow "# Usage guide : https://www.v2ray-agent.com/archives/1683226921000#heading-5 \n"

    echoContent yellow "1.Connect to an exit server (SOCKS5 outbound)"
    echoContent yellow "2.Set up an exit server (SOCKS5 inbound)"
    echoContent yellow "3. Uninstall "
    read -r -p "Please select:" selectType

    case ${selectType} in
    1)
        if [[ -z "${coreInstallType}" ]]; then
            echoContent red " ---> No protocol installed , Use 1. Install or 2. Custom installation Install before using this feature "
            return 1
        fi
        socks5OutboundRoutingMenu
        ;;
    2)
        socks5InboundRoutingMenu
        ;;
    3)
        removeSocks5Routing
        ;;
    esac
}
# Socks5入站菜单
socks5InboundRoutingMenu() {
    readInstallType
    echoContent skyBlue "\n Function 1/1 : SOCKS5 inbound "
    echoContent red "\n=============================================================="

    echoContent yellow "1. Install SOCKS5 inbound "
    echoContent yellow "2. View routing rules "
    echoContent yellow "3. Add routing rules "
    echoContent yellow "4. View inbound configuration "
    read -r -p "Please select:" selectType
    case ${selectType} in
    1)
        installSocks5InboundStandalone
        ;;
    2)
        if [[ -f /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json ]]; then
            jq '.route' /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json
        else
            echoContent red " ---> SOCKS5 inbound is not installed"
        fi
        ;;
    3)
        updateSocks5InboundRules
        ;;
    4)
        if [[ -f "/etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json" ]]; then
            echoContent yellow "\n ---> Configure the following settings in the other server's outbound , Do not use this for proxy access \n"
            echoContent green " Port : $(jq .inbounds[0].listen_port /etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json)"
            echoContent green " Username : $(jq -r .inbounds[0].users[0].username /etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json)"
            echoContent green " Password : $(jq -r .inbounds[0].users[0].password /etc/v2ray-agent/sing-box/conf/config/20_socks5_inbounds.json)"
            socks5InboundShareConfig
        else
            echoContent red " ---> This feature is not installed "
        fi
        ;;
    esac

}

# SOCKS5 outbound state, compiler and transaction. Keep this block in both scripts.
# Xray routing sources are compiled once; inbound fragments never own routing.
xrayRoutingPaths() {
    xrRoot="${socks5OutboundRoot:-/etc/v2ray-agent}/xray"
    xrBin="$xrRoot/xray"
}

xrayRoutingInitPolicy() {
    local policy=$1
    [[ -f "$policy" ]] || printf '%s\n' \
        '{"version":1,"mode":"rules","global_outbound_tag":null,"rule_default_outbound_tag":"z_direct_outbound"}' >"$policy"
}

xrayRoutingError() {
    socks5OutboundText "统一路由未应用：$1" "Unified routing was not applied: $1" >&2
    return 1
}

# Operates on a disposable directory only. policy and managed are outside confdir.
xrayRoutingCompile() (
    local dir=$1 policy=$2 managed=$3 file tag guard='[]' names
    xrayRoutingPaths
    local scratch
    scratch=$(mktemp -d "${dir%/*}/.routing-build.XXXXXX") || return 1
    trap 'rm -rf "$scratch"' EXIT
    for file in "$dir/"*.json; do
        [[ -f "$file" ]] || continue
        jq -e 'type=="object"' "$file" >/dev/null || return 1
        case "${file##*/}" in
        09_routing.json | zz_socks5_routes.json) ;;
        *)
            jq -e '.routing==null' "$file" >/dev/null || { xrayRoutingError "$file: custom routing conflict"; return 1; }
            ;;
        esac
    done
    jq -e '(keys|sort)==["global_outbound_tag","mode","rule_default_outbound_tag","version"] and
      .version==1 and (.mode|IN("rules","global")) and
      (.rule_default_outbound_tag|type=="string" and length>0) and
      (if .mode=="global" then (.global_outbound_tag|type=="string" and length>0) else .global_outbound_tag==null end)' \
        "$policy" >/dev/null || { xrayRoutingError 'invalid routing-policy.json'; return 1; }
    for file in "$dir/07_VLESS_vision_reality_inbounds.json" "$dir/14_VLESS_XHTTP_TLS_inbounds.json"; do
        [[ -f "$file" ]] || continue
        if [[ "${file##*/}" == 07* ]]; then tag=dokodemo-in-VLESSReality; else tag=dokodemo-in-VLESSXHTTPTLS; fi
        jq -e --arg tag "$tag" '
          [.inbounds[]|select(.tag==$tag)] as $ins |
          ($ins|length)==1 and $ins[0].protocol=="dokodemo-door" and
          $ins[0].settings.address=="127.0.0.1" and $ins[0].settings.network=="tcp" and
          ($ins[0].settings.port as $port | any(.inbounds[];
            .listen=="127.0.0.1" and .port==$port and .protocol=="vless"))' "$file" >/dev/null || {
            xrayRoutingError "$file: invalid local forwarding target"; return 1;
        }
        if [[ "$tag" == dokodemo-in-VLESSReality ]]; then
            names=$(jq -ce '[.inbounds[]|select(.streamSettings.security=="reality")|
              .streamSettings.realitySettings.serverNames[]] |
              if length>0 and all(.[];type=="string" and test("^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$"))
              then map("full:"+ascii_downcase)|unique else error("invalid REALITY serverNames") end' "$file") || return 1
            guard=$(jq -c --argjson names "$names" '.+[
              {ruleTag:"agent_guard_reality_sni_allow",type:"field",inboundTag:["dokodemo-in-VLESSReality"],domain:$names,outboundTag:"z_direct_outbound"},
              {ruleTag:"agent_guard_reality_sni_deny",type:"field",inboundTag:["dokodemo-in-VLESSReality"],outboundTag:"blackhole_out"}]' <<<"$guard") || return 1
            jq -e '.inbounds[] | select(.tag=="dokodemo-in-VLESSReality") |
              .sniffing.enabled==true and .sniffing.routeOnly==true and
              (.sniffing.destOverride|index("tls"))!=null' "$file" >/dev/null || {
                xrayRoutingError "$file: TLS sniffing is required for the REALITY entrance"; return 1;
            }
        else
            guard=$(jq -c '.+[{ruleTag:"agent_guard_xhttp_tls_loopback",type:"field",inboundTag:["dokodemo-in-VLESSXHTTPTLS"],outboundTag:"z_direct_outbound"}]' <<<"$guard") || return 1
        fi
    done
    for tag in $(jq -r 'map(.outboundTag)|unique[]' <<<"$guard"); do
        jq -s --arg tag "$tag" '[.[]|.outbounds[]?|select(.tag==$tag)]' "$dir/"*.json >"$scratch/outbound.json" || return 1
        if jq -e 'length==0' "$scratch/outbound.json" >/dev/null; then
            jq -n --arg tag "$tag" '{outbounds:[{tag:$tag,protocol:(if $tag=="blackhole_out" then "blackhole" else "freedom" end)}]}' \
                >"$dir/${tag}.json" || return 1
        else
            jq -e --arg tag "$tag" 'length==1 and
              (if $tag=="blackhole_out" then .[0].protocol=="blackhole" else
                .[0].protocol=="freedom" and (.[0].proxySettings==null) and
                (.[0].streamSettings.sockopt.dialerProxy==null) and
                ((.[0].settings.domainStrategy // "AsIs")|IN("AsIs","UseIP")) end)' \
                "$scratch/outbound.json" >/dev/null || { xrayRoutingError "$tag: conflicting outbound"; return 1; }
        fi
    done
    jq -e '.routing|type=="object" and (.rules|type=="array")' "$dir/09_routing.json" >/dev/null || return 1
    # Reserved names are accepted only with the exact managed match/target shape.
    jq -e '
      all(.routing.rules[]?; if (.ruleTag // ""|startswith("agent_guard_")) then
        ((keys-["ruleTag","type","inboundTag","outboundTag","domain"])|length)==0 and
        .type=="field" and
        (if .ruleTag=="agent_guard_xhttp_tls_loopback" then
           .inboundTag==["dokodemo-in-VLESSXHTTPTLS"] and .outboundTag=="z_direct_outbound" and .domain==null
         elif .ruleTag=="agent_guard_reality_sni_allow" then
           .inboundTag==["dokodemo-in-VLESSReality"] and .outboundTag=="z_direct_outbound" and
           (.domain|type=="array" and length>0 and all(.[];startswith("full:")))
         elif .ruleTag=="agent_guard_reality_sni_deny" then
           .inboundTag==["dokodemo-in-VLESSReality"] and .outboundTag=="blackhole_out" and .domain==null
         else false end)
      else true end)' "$dir/09_routing.json" >/dev/null || {
        xrayRoutingError 'reserved entrance rule name conflicts with a custom rule'; return 1;
    }
    # Reserve only our named rules; do not classify arbitrary blackholes as entrance guards.
    jq --argjson guard "$guard" '
      .routing.rules=($guard+[(.routing.rules // [])[]|
        select((.ruleTag // ""|startswith("agent_guard_"))|not)])' \
        "$dir/09_routing.json" >"$scratch/source.json" || return 1
    jq -cS . "$scratch/source.json" >"$scratch/new-canonical" || return 1
    jq -cS . "$dir/09_routing.json" >"$scratch/old-canonical" || return 1
    if ! cmp -s "$scratch/new-canonical" "$scratch/old-canonical"; then
        mv "$scratch/source.json" "$dir/09_routing.json" || return 1
    fi
    jq '[.routing.rules[]|select((.ruleTag // ""|startswith("agent_guard_"))|not)]' \
        "$dir/09_routing.json" >"$scratch/rules.json" || return 1
    # Retain existing rule-mode ordering, including explicit denials before SOCKS5 all-routes.
    if jq -e '(.rules|length)==0' "$managed" >/dev/null; then
        cp "$scratch/rules.json" "$scratch/ordered.json" || return 1
    else
        socks5OutboundOrder xray "$scratch/rules.json" "$managed" >"$scratch/ordered.json" || return 1
    fi
    jq --slurpfile policy "$policy" --slurpfile m "$managed" --slurpfile rules "$scratch/ordered.json" --argjson guards "$guard" '
      $policy[0] as $p |
      .routing.rules=($guards +
        if $p.mode=="global" then
          [{ruleTag:"agent_global",type:"field",network:"tcp,udp",outboundTag:$p.global_outbound_tag}]
        else $rules[0]+[{ruleTag:"agent_default",type:"field",network:"tcp,udp",
          outboundTag:($m[0].default_tag // $p.rule_default_outbound_tag)}] end) |
      {routing:.routing}' "$dir/09_routing.json" >"$dir/zz_socks5_routes.json" || return 1
    # A missing/removed target must never fall back silently to direct.
    jq -es --slurpfile p "$policy" --slurpfile r "$dir/zz_socks5_routes.json" '
      [.[]|.outbounds[]?.tag] as $tags |
      (($tags|length)==($tags|unique|length)) and
      all(($r[0].routing.rules[]?.outboundTag, $p[0].rule_default_outbound_tag);
        . as $tag | ($tags|index($tag))!=null)' "$dir/"*.json >/dev/null || {
        xrayRoutingError 'missing or duplicate outbound tag'; return 1;
    }
    "$xrBin" run -test -confdir "$dir" >"$scratch/check.log" 2>&1 || { cat "$scratch/check.log" >&2; return 1; }
    "$xrBin" run -dump -confdir "$dir" >"$scratch/merged.json" 2>/dev/null || return 1
    jq -e --slurpfile expected "$dir/zz_socks5_routes.json" '.routing==$expected[0].routing' \
        "$scratch/merged.json" >/dev/null || { xrayRoutingError 'final routing was overridden'; return 1; }
)

xrayRoutingLock() {
    local owner
    if ! mkdir "$xrRoot/.routing-lock" 2>/dev/null; then
        owner=$(cat "$xrRoot/.routing-lock/pid" 2>/dev/null) || return 1
        [[ "$owner" =~ ^[0-9]+$ ]] || return 1
        kill -0 "$owner" 2>/dev/null && return 1
        rm -f "$xrRoot/.routing-lock/pid" && rmdir "$xrRoot/.routing-lock" &&
            mkdir "$xrRoot/.routing-lock" || return 1
    fi
    # BASHPID is not available on all supported Bash versions. A child prints its parent's PID.
    sh -c 'echo "$PPID"' >"$xrRoot/.routing-lock/pid"
}

xrayRoutingUnlock() {
    rm -f "$xrRoot/.routing-lock/pid"
    rmdir "$xrRoot/.routing-lock"
}

xrayRoutingRunning() {
    pgrep -f "^${xrBin} run" >/dev/null 2>&1
}

# Publish a verified candidate with a persistent rollback journal outside confdir.
# Traps restore ordinary failures/signals; a later script invocation recovers an interrupted journal.
xrayRoutingApply() (
    umask 077
    xrayRoutingPaths
    socks5OutboundPaths
    local mode=${1:-keep} restart=${2:-false} file name work success=false published=false running=false
    [[ -d "$xrRoot/conf" && -x "$xrBin" ]] || return 0
    xrayRoutingLock || { xrayRoutingError 'routing is busy'; return 1; }
    work="$xrRoot/.routing-pending"
    xrayRoutingRestore() {
        local file
        [[ -f "$work/publishing" || -f "$work/published" ]] || return 0
        for file in "$xrRoot/conf/"*.json; do [[ ! -f "$file" ]] || rm -f "$file" || return 1; done
        cp -p "$work/original/"*.json "$xrRoot/conf/" || return 1
        if [[ -f "$work/original-policy.json" ]]; then
            cp -p "$work/original-policy.json" "$xrRoot/routing-policy.json" || return 1
        else rm -f "$xrRoot/routing-policy.json" || return 1; fi
        if [[ -f "$work/routes-to-publish.json" ]]; then
            cp -p "$work/live-state/routes.json" "$s5State/routes.json" || return 1
        fi
        rm -f "$work/publishing" "$work/published"
    }
    xrayRoutingFinish() {
        local failed=false
        trap - EXIT HUP INT TERM
        if [[ "$success" != true && "$published" == true ]]; then
            xrayRoutingRestore || failed=true
            if [[ "$running" == true ]]; then
                handleXray stop transaction staged
                handleXray start transaction staged || failed=true
            fi
        fi
        if [[ "$failed" == true ]]; then xrayRoutingError "rollback failed; backup: $work"
        else rm -rf "$work"; fi
        xrayRoutingUnlock
    }
    trap xrayRoutingFinish EXIT
    trap 'exit 1' HUP INT TERM
    # Recover a journal from an interrupted previous publish before reading its sources.
    if [[ -d "$work" ]]; then
        if ! xrayRoutingRestore; then
            trap - EXIT HUP INT TERM
            xrayRoutingUnlock
            xrayRoutingError "recovery failed; backup: $work"
            return 1
        fi
        if [[ -f "$work/was-running" ]] && ! xrayRoutingRunning; then
            if ! handleXray start transaction staged; then
                trap - EXIT HUP INT TERM
                xrayRoutingUnlock
                xrayRoutingError "service recovery failed; backup: $work"
                return 1
            fi
        fi
        rm -rf "$work" || return 1
    fi
    mkdir -p "$work/original" "$work/xr" "$work/state" || return 1
    cp -p "$xrRoot/conf/"*.json "$work/original/" || return 1
    cp -p "$work/original/"*.json "$work/xr/" || return 1
    if [[ -f "$xrRoot/routing-policy.json" ]]; then
        cp -p "$xrRoot/routing-policy.json" "$work/original-policy.json" || return 1
        cp -p "$xrRoot/routing-policy.json" "$work/xray-policy.json" || return 1
    fi
    xrayRoutingInitPolicy "$work/xray-policy.json" || return 1
    printf '%s\n' '{"rules":[],"default_tag":null,"guard_tags":[]}' >"$work/empty.json"
    case "$mode" in
    keep) ;;
    reset)
        rm -f "$work/xray-policy.json" "$work/xr/"{IPv4_out,IPv6_out,wireguard_out_IPv4,wireguard_out_IPv6}.json || return 1
        rm -f "$work/xr/"{blackhole_ip_out,allow_domain_direct_outbound,VMess-out,vmess-out}.json || return 1
        rm -f "$work/xr/"{02_trojan_TCP_inbounds,06_VLESS_gRPC_inbounds,08_VLESS_vision_gRPC_inbounds}.json || return 1
        printf '%s\n' '{"dns":{"servers":["localhost"]}}' >"$work/xr/11_dns.json" || return 1
        xrayRoutingInitPolicy "$work/xray-policy.json" || return 1
        initXrayRoutingRules "$work/xr/09_routing.json" || return 1
        ;;
    rules)
        socks5OutboundJsonWrite "$work/xray-policy.json" '.mode="rules" | .global_outbound_tag=null' || return 1
        ;;
    *) return 1 ;;
    esac
    if [[ -f "$s5State/outbounds.json" && -f "$s5State/routes.json" ]]; then
        mkdir "$work/live-state" || return 1
        cp -p "$s5State/"*.json "$work/live-state/" || return 1
        socks5OutboundLoad "$work/state" || return 1
        if [[ "$mode" == reset ]]; then
            clearSocks5Routing "$work/state" xray || return 1
            cp -p "$work/state/routes.json" "$work/routes-to-publish.json" || return 1
        fi
        socks5OutboundValidate "$work/state" || return 1
        socks5OutboundStage "$work" || return 1
    else
        if [[ -e "$s5State/outbounds.json" || -e "$s5State/routes.json" ]]; then
            xrayRoutingError 'incomplete SOCKS5 source state'; return 1
        fi
        # Refuse to discard generated SOCKS5 routes if their source state has gone missing.
        if [[ -f "$work/original/zz_socks5_routes.json" ]] && jq -e '
          any(.routing.rules[]?; (.outboundTag // ""|startswith("socks5_")) and
            ((.ruleTag // ""|IN("agent_default","agent_global"))|not))' \
            "$work/original/zz_socks5_routes.json" >/dev/null; then
            xrayRoutingError 'missing SOCKS5 source state'; return 1
        fi
        xrayRoutingCompile "$work/xr" "$work/xray-policy.json" "$work/empty.json" || return 1
    fi
    socks5OutboundSourcesEqual "$xrRoot/conf" "$work/original" || return 1
    [[ ! -d "$work/live-state" ]] || socks5OutboundSourcesEqual "$s5State" "$work/live-state" || return 1
    if [[ -f "$work/original-policy.json" ]]; then
        cmp -s "$work/original-policy.json" "$xrRoot/routing-policy.json" || return 1
    else [[ ! -e "$xrRoot/routing-policy.json" ]] || return 1; fi
    chmod 600 "$work/xray-policy.json" || return 1
    find "$work/xr" -type f -name '*.json' -exec chmod 600 {} + || return 1
    xrayRoutingRunning && running=true
    [[ "$running" != true ]] || touch "$work/was-running" || return 1
    touch "$work/publishing" || return 1
    published=true
    for file in "$xrRoot/conf/"*.json; do
        [[ ! -f "$file" || -f "$work/xr/${file##*/}" ]] || rm -f "$file" || return 1
    done
    for file in "$work/xr/"*.json; do
        name=${file##*/}
        cp -p "$file" "$xrRoot/conf/$name.routing-tmp" && mv -f "$xrRoot/conf/$name.routing-tmp" "$xrRoot/conf/$name" || return 1
    done
    if [[ -f "$work/routes-to-publish.json" ]]; then
        cp -p "$work/routes-to-publish.json" "$s5State/routes.json.routing-tmp" &&
            mv -f "$s5State/routes.json.routing-tmp" "$s5State/routes.json" || return 1
    fi
    cp -p "$work/xray-policy.json" "$xrRoot/routing-policy.json.tmp" &&
        mv -f "$xrRoot/routing-policy.json.tmp" "$xrRoot/routing-policy.json" || return 1
    # Complete configurations may be started; only an incomplete publish is blocked at service startup.
    mv "$work/publishing" "$work/published" || return 1
    if [[ "$restart" == true ]]; then
        if [[ "$running" == true ]]; then handleXray stop transaction staged || return 1; fi
        handleXray start transaction staged || return 1
    fi
    success=true
)

# Strict global, rule matching and rule fallback are explicit policy settings.

socks5OutboundLanguage() { printf '%s' en; }

socks5OutboundText() {
    if [[ "$(socks5OutboundLanguage)" == en ]]; then
        printf '%s\n' "$2"
    else printf '%s\n' "$1"; fi
}

socks5OutboundRead() {
    local prompt
    prompt=$(socks5OutboundText "$2" "$3")
    read -r -p "$prompt " "$1"
}

socks5OutboundPaths() {
    s5Root=${socks5OutboundRoot:-/etc/v2ray-agent}
    s5State="$s5Root/socks5"
    s5SB="$s5Root/sing-box/conf/config"
    s5XR="$s5Root/xray/conf"
    s5SBin="$s5Root/sing-box/sing-box"
    s5XBin="$s5Root/xray/xray"
}

# Scan active fragments, regardless of user-chosen filenames. Diagnostics never enter TSV output.
socks5InboundTagList() (
    local core=$1 dir file rows
    socks5OutboundPaths
    case "$core" in sing-box) dir=$s5SB ;; xray) dir=$s5XR ;; *) return 1 ;; esac
    [[ -d "$dir" ]] || return 0
    for file in "$dir"/*.json; do
        [[ -f "$file" && "$file" != "$dir/config.json" ]] || continue
        if rows=$(jq -er --arg core "$core" '
            if .inbounds == null then empty
            elif (.inbounds|type) != "array" then error("invalid inbounds")
            else .inbounds[] | select((.tag|type)=="string" and (.tag|length)>0) |
              [$core,(.type // .protocol // "unknown"),.tag,
               ((.listen // "")|tostring),((.listen_port // .port // "")|tostring)] | @tsv end' "$file" 2>/dev/null); then
            printf '%s\n' "$rows"
        else
            # jq -e also returns 4 for a fragment with no inbounds.
            if ! jq -e '(.inbounds == null) or ((.inbounds|type)=="array")' "$file" >/dev/null 2>&1; then
                socks5OutboundText "跳过无效配置：$file" "Skipping invalid config: $file" >&2
            fi
            [[ -z "$rows" ]] || printf '%s\n' "$rows"
        fi
    done | LC_ALL=C sort -u
)

socks5OutboundCores() {
    socks5OutboundPaths
    [[ ! -x "$s5SBin" || ! -d "$s5SB" ]] || printf '%s\n' sing-box
    [[ ! -x "$s5XBin" || ! -d "$s5XR" ]] || printf '%s\n' xray
    return 0
}

socks5OutboundChooseCore() {
    local cores choice
    cores=$(socks5OutboundCores)
    case "$cores" in
    sing-box | xray) socks5SelectedCore=$cores ;;
    '')
        socks5OutboundText '请先安装核心和入站协议' 'Install a core and inbound first'
        return 1
        ;;
    *)
        socks5OutboundRead choice '选择核心 [1=sing-box, 2=Xray]:' 'Core [1=sing-box, 2=Xray]:' || return 1
        case "$choice" in 1) socks5SelectedCore=sing-box ;; 2) socks5SelectedCore=xray ;; *) return 1 ;; esac
        ;;
    esac
}

socks5OutboundJsonWrite() {
    local file=$1
    shift
    jq "$@" "$file" >"$file.tmp" && chmod 600 "$file.tmp" && mv -f "$file.tmp" "$file"
}

# One route schema is used on disk and in memory.
socks5OutboundReadRoutes() {
    jq -e '
      if .version==1 and (keys|sort)==["defaults","routes","version"] and (.routes|type)=="array" then .
      else error("Invalid SOCKS5 route format") end |
      if all(.routes[];
        (.user_mode|IN("all","selected")) and
        (.user_refs|type)=="array" and
        (if .user_mode=="selected" then
          . as $route |
          (.user_refs|length)>0 and
          (.inbound_tags|type)=="array" and all(.inbound_tags[];type=="string" and length>0) and
          ((.user_refs|length)==(.user_refs|unique|length)) and
          all(.user_refs[]; (keys|sort)==["inbound_tag","user"] and
            (.inbound_tag|type)=="string" and (.inbound_tag|length)>0 and
            (.user|type)=="string" and (.user|length)>0 and
            (.inbound_tag as $tag | ($route.inbound_tags|length)==0 or ($route.inbound_tags|index($tag))!=null))
         else (.user_refs|length)==0 end)) then .
      else error("Invalid SOCKS5 user conditions") end' "$1"
}

# Discover the exact runtime authentication name, never the subscription's shortened account key.
socks5OutboundUsers() (
    local core=$1 selected=${2:-[]} dir=${3:-} file records='[]' rows
    socks5OutboundPaths
    if [[ -z "$dir" ]]; then
        case "$core" in sing-box) dir=$s5SB ;; xray) dir=$s5XR ;; *) return 1 ;; esac
    fi
    for file in "$dir/"*.json; do
        [[ -f "$file" && "$file" != "$dir/config.json" ]] || continue
        rows=$(jq -ce --arg core "$core" --argjson selected "$selected" '
          [.inbounds[]? | . as $in |
            select((.tag|type)=="string" and (.tag|length)>0) |
            select(($selected|length)==0 or (.tag as $tag | $selected|index($tag))!=null) |
            (.type // .protocol) as $protocol |
            (if $core=="sing-box" then
               if ($protocol|IN("vless","vmess","trojan","hysteria2","tuic","anytls")) then
                 .users[]? | {user:.name,account:.}
               elif ($protocol|IN("naive","socks","http","mixed")) then
                 .users[]? | {user:.username,account:.}
               else empty end
             else
               if ($protocol|IN("vless","vmess","trojan")) then
                 .settings.clients[]? | {user:.email,account:.}
               elif $protocol=="hysteria" then
                 .settings.users[]? | {user:.email,account:.}
               elif ($protocol|IN("socks","http")) then
                 .settings.accounts[]? | {user:.user,account:.}
               else empty end
             end) |
            select((.user|type)=="string" and (.user|length)>0 and (.user|test("[[:cntrl:]]")|not)) |
            . as $u |
            {inbound_tag:$in.tag,protocol:$protocol,user:.user,
             sensitive:([.account.password,.account.pass,.account.uuid,.account.id,.account.auth] |
               any(.!=null and .==$u.user))} |
            .sensitive=(.sensitive or (.user|test("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")))]' "$file") || return 1
        records=$(jq -cn --argjson old "$records" --argjson rows "$rows" '$old+$rows') || return 1
    done
    # Ambiguous names cannot distinguish two accounts in the same inbound.
    rows=$(jq -r 'group_by([.inbound_tag,.user])[]|select(length>1)|.[0].inbound_tag' <<<"$records") || return 1
    if [[ -n "$rows" ]]; then
        echoContent yellow "$(socks5OutboundText '发现同一入站内重名账号，已从用户选项中排除，请先修正配置' 'Duplicate authentication names in one inbound were excluded; fix the accounts first')" >&2
    fi
    jq 'group_by([.inbound_tag,.user]) | map(select(length==1)|.[0]) |
      sort_by([.inbound_tag,.user]) | to_entries |
      map(.value + {label:(if .value.sensitive then "[account #"+(.key+1|tostring)+"]" else .value.user end)} | del(.sensitive))' <<<"$records"
)

socks5OutboundChooseUsers() {
    local core=$1 tags=$2 defaults=${3:-[]} users choice selected valid defaultLabel row unavailable
    users=$(socks5OutboundUsers "$core" "$tags") || return 1
    selected=$(jq -r --argjson refs "$defaults" '
      [to_entries[]|select({inbound_tag:.value.inbound_tag,user:.value.user} as $u | $refs|index($u))|
        (.key+1|tostring)]|join(",")' <<<"$users") || return 1
    valid=$(jq -nr --argjson refs "$defaults" --argjson users "$users" '
      all($refs[]; . as $r | any($users[]; .inbound_tag==$r.inbound_tag and .user==$r.user))') || return 1
    echo >&2
    echoContent skyBlue "$(socks5OutboundText '选择分流用户:' 'Select routing users:')" >&2
    while IFS= read -r row; do echoContent yellow "$row" >&2; done < <(
        jq -r 'to_entries[]|"\(.key+1). \(.value.label) | \(.value.protocol|ascii_upcase)(\(.value.inbound_tag))"' <<<"$users"
    )
    unavailable=$(socks5InboundTagList "$core" | jq -Rsr --argjson users "$users" --argjson tags "$tags" '
      [split("\n")[]|select(length>0)|split("\t")|{protocol:.[1],tag:.[2]}|
        select(($tags|length)==0 or (.tag as $tag | $tags|index($tag))!=null)|
        select(.tag as $tag | all($users[];.inbound_tag!=$tag))|
        (.protocol|ascii_upcase)+"("+.tag+")"]|unique|join(", ")') || return 1
    if [[ -n "$unavailable" ]]; then
        echoContent yellow "$(socks5OutboundText "以下入站无可选认证用户（无认证、未命名或暂不支持）：$unavailable" "No selectable authentication users (unauthenticated, unnamed, or unsupported): $unavailable")" >&2
    elif [[ "$users" == '[]' ]]; then
        echoContent yellow "$(socks5OutboundText '当前入站未发现可用于分流的认证用户，仅可不限制用户' 'No supported authentication users in these inbounds; only unrestricted users are available')" >&2
    fi
    if [[ "$valid" != true ]]; then
        echoContent yellow "$(socks5OutboundText '原用户不在当前入站范围或已失效，请重新选择；0=明确取消用户限制' 'Previous users are outside this scope or unavailable; reselect, 0=remove restriction')" >&2
        defaultLabel=$(socks5OutboundText '需重新选择' 'reselection required')
    elif [[ -n "$selected" ]]; then
        defaultLabel=$selected
    else defaultLabel=$(socks5OutboundText '不限制用户' 'all users'); fi
    echoContent yellow "$(socks5OutboundText '0.不限制用户' '0.All users')" >&2
    echo
    while true; do
        socks5OutboundRead choice "选择用户编号（逗号多选，默认：${defaultLabel}，回车使用默认）:" "User numbers (comma separated, default: ${defaultLabel}, Enter=default):" || return 1
        if [[ -z "$choice" ]]; then
            [[ "$valid" == true ]] || continue
            choice=${selected:-0}
        fi
        if [[ "$choice" == 0 ]]; then
            printf '%s\n' '{"user_mode":"all","user_refs":[]}'
            return 0
        fi
        if row=$(jq -cn --arg choice "$choice" --argjson users "$users" '
          ($choice|split(",")|map(gsub("^\\s+|\\s+$";""))) as $parts |
          if all($parts[];test("^[0-9]+$")) then ($parts|map(tonumber)) else error("invalid") end |
          if length==0 or any(.[]; .<1 or .>($users|length)) then error("invalid")
          else {user_mode:"selected",user_refs:([.[] as $n|$users[$n-1]|{inbound_tag,user}]|unique)} end' 2>/dev/null); then
            printf '%s\n' "$row"
            return 0
        fi
        echo
        echoContent yellow "$(socks5OutboundText '编号无效，请输入列表中的数字，以逗号分隔' 'Invalid selection; enter listed numbers separated by commas')" >&2
    done
}

# Validate references again during all recompiles, including other menus and candidate inbound edits.
socks5OutboundCheckUsers() {
    local routes=$1 core=$2 dir=${3:-} users stale needed
    needed=$(jq -r --arg core "$core" 'any(.routes[]; .core==$core and .user_mode=="selected")' <<<"$routes") || return 1
    [[ "$needed" == true ]] || return 0
    users=$(socks5OutboundUsers "$core" '[]' "$dir") || return 1
    stale=$(jq -nr --argjson routes "$routes" --argjson users "$users" --arg core "$core" '
      $routes.routes[]|select(.core==$core and .user_mode=="selected")|. as $r|
      .user_refs[]|. as $u|select(any($users[];.inbound_tag==$u.inbound_tag and .user==$u.user)|not)|
      $r.id+" ("+$u.inbound_tag+")"') || return 1
    [[ -z "$stale" ]] && return 0
    echoContent yellow "$(socks5OutboundText "用户引用已失效，请先修改或删除相关分流规则：$stale" "User references unavailable; edit or remove routes: $stale")" >&2
    return 1
}

# Block scripted account deletion before the first live file is changed.
socks5OutboundCheckUserRemoval() (
    local core=$1 file=$2 selector=$3 value=$4 routes removed refs
    socks5OutboundPaths
    [[ -f "$s5State/routes.json" ]] || return 0
    routes=$(socks5OutboundReadRoutes "$s5State/routes.json") || return 1
    removed=$(jq -c --arg core "$core" --arg selector "$selector" --arg value "$value" '
      [.inbounds[]? | . as $in |
        (if $core=="xray" then (.settings.clients // .settings.users // []) else (.users // []) end) |
        to_entries[] | select(if $selector=="index" then (.key|tostring)==$value
          else (.value.id==$value or .value.uuid==$value or .value.password==$value or .value.auth==$value) end) |
        {inbound_tag:$in.tag,user:(.value.email // .value.name // .value.username)}]' "$file") || return 1
    refs=$(jq -nr --argjson routes "$routes" --argjson removed "$removed" --arg core "$core" '
      [$routes.routes[]|select(.core==$core and .user_mode=="selected")|. as $r|
        .user_refs[]|select(. as $u|any($removed[];.inbound_tag==$u.inbound_tag and .user==$u.user))|$r.id]|unique|join(", ")') || return 1
    [[ -z "$refs" ]] && return 0
    echoContent yellow "$(socks5OutboundText "用户仍被分流规则引用，请先修改或删除规则：$refs" "User is referenced; edit or delete routes first: $refs")" >&2
    return 1
)

# Expand targets as OR while retaining each inbound/authentication pair.
socks5OutboundBuild() {
    local core=$1 state=$2 routes
    routes=$(socks5OutboundReadRoutes "$state/routes.json") || return 1
    socks5OutboundCheckUsers "$routes" "$core" || return 1
    jq -n --slurpfile ns "$state/outbounds.json" --argjson rs "$routes" \
        --arg core "$core" '
      def tag($id): first($ns[0].nodes[]|select(.id==$id)) |
          ("socks5_"+.id);
      def active: select(.enabled);
      def routebase($r):
        (if $r.user_mode=="selected" then
           $r.user_refs | group_by(.inbound_tag)[] |
           {tags:[.[0].inbound_tag],users:map(.user)}
         else {tags:$r.inbound_tags,users:[]} end) as $match |
        if $core=="sing-box" then
          {outbound:tag($r.outbound_node),action:"route"}
          + (if ($match.tags|length)>0 then {inbound:$match.tags} else {} end)
          + (if ($match.users|length)>0 then {auth_user:$match.users} else {} end)
        else
          {type:"field",outboundTag:tag($r.outbound_node)}
          + (if ($match.tags|length)>0 then {inboundTag:$match.tags} else {} end)
          + (if ($match.users|length)>0 then {user:$match.users} else {} end)
        end;
      def settag($s): "socks5_geosite_"+$s;
      def expand($r):
        routebase($r) as $base |
        if $r.scope=="all" then [$base]
        elif $core=="sing-box" then
          [($r.domains)[] | . as $d |
            if startswith("full:") then $base+{domain:[$d[5:]]}
            elif startswith("regexp:") then $base+{domain_regex:[$d[7:]]}
            elif startswith("keyword:") then $base+{domain_keyword:[$d[8:]]}
            else $base+{domain_suffix:[($d|sub("^domain:";""))]} end]
          + [($r.rule_sets)[] | $base+{rule_set:[settag(.)]}]
          + (if ($r.ip_cidrs|length)>0 then [$base+{ip_cidr:$r.ip_cidrs}] else [] end)
        else
          (if ($r.domains|length)>0 then
             [$base+{domain:[$r.domains[]|
               if test("^(domain|full|regexp|keyword):") then . else "domain:"+. end]}]
           else [] end)
          + (if ($r.rule_sets|length)>0 then [$base+{domain:[$r.rule_sets[]|"geosite:"+.]}] else [] end)
          + (if ($r.ip_cidrs|length)>0 then [$base+{ip:$r.ip_cidrs}] else [] end)
        end;
      [ $rs.routes[] | active | select(.core==$core) ] |
      sort_by([.priority, (if .scope=="all" then 1 else 0 end),
        (if .user_mode=="selected" then 0 else 1 end),
        (if (.inbound_tags|length)>0 then 0 else 1 end), .id]) as $routes |
      {
        outbounds: [$ns[0].nodes[] | active | . as $node |
          if $core=="sing-box" then
            {type:"socks",tag:tag(.id),server:.server,server_port:.server_port,version:"5"}
            + (if (.username // "")=="" then {} else {username:.username,password:.password} end)
          else
            {protocol:"socks",tag:tag(.id),settings:{servers:[
              {address:.server,port:.server_port}
              + (if (.username // "")=="" then {} else {users:[{user:.username,pass:.password}]} end)]}}
          end],
        rules: [$routes[]|expand(.)[]],
        rule_sets: ([ $routes[]|(.rule_sets)[] |
          {tag:settag(.),type:"remote",format:"binary",
           url:("https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-"+.+".srs")} ]
          | unique_by(.tag)),
        default_tag: (if $rs.defaults[$core] == null then null else tag($rs.defaults[$core]) end)
      }'
}

# Preserve preprocessing and explicit guards before user routing. Preserve other route order.
socks5OutboundOrder() {
    local core=$1 original=$2 compiled=$3 prefix=${4:-'[]'}
    jq -n --slurpfile original "$original" --slurpfile managed "$compiled" --arg core "$core" --argjson prefix "$prefix" '
      def guard:
        if $core=="sing-box" then
          ((.action // "") | IN("sniff","hijack-dns","resolve","route-options","reject"))
          or (.outbound as $tag | ($managed[0].guard_tags // [] | index($tag))!=null)
          or (.outbound // "" | test("^(block|blackhole(_out)?|socks5_deny)$"))
        else (.outboundTag as $tag | ($managed[0].guard_tags // [] | index($tag))!=null)
          or (.outboundTag // "" | test("^(block|blackhole(_out)?|socks5_deny)$"))
          or ((.inboundTag // []) | any(startswith("dokodemo-in-"))) end;
      ($original[0] // []) as $old |
      [$old[] | select(guard)] + $prefix + $managed[0].rules + [$old[] | select(guard|not)]'
}

# Reorder after sing-box merge, so fragment filename order cannot shadow selected inbounds.
socks5OutboundNormalizeSingBox() {
    local config=$1 compiled=$2 work=$3 guard=${4:-$s5SB/00_socks5_guard.json} original prefix globalOutbound=
    if [[ -f "${guard%/*}/global_routing.json" ]]; then
        globalOutbound=$(jq -er '.route.final' "${guard%/*}/global_routing.json") || return 1
    fi
    original="$work/sb-original-rules.json"
    if [[ -f "$guard" ]]; then
        jq '.route.rules // []' "$guard" >"$work/sb-guard.json" || return 1
    else printf '%s\n' '[]' >"$work/sb-guard.json"; fi
    jq --slurpfile m "$compiled" --slurpfile guard "$work/sb-guard.json" '
      # Merge can flatten singleton lists and omit the default route action.
      def canonical: walk(
        if type=="array" and length==1 then .[0]
        elif type=="object" and has("outbound") and .action=="route" then del(.action)
        else . end);
      (($m[0].rules+$guard[0])|map(canonical)) as $generated |
      [.route.rules[]? | select((canonical as $r | $generated|index($r))==null)]' \
        "$config" >"$original" || return 1
    prefix=$(jq -n --slurpfile m "$compiled" --slurpfile guard "$work/sb-guard.json" --arg global "$globalOutbound" '
      # Intersect each managed route with the existing allow condition. Keep the final deny.
      [ $guard[0][] |
        if (.outbound // "")=="01_direct_outbound" and ((.action // "route")=="route") then
          . as $allow |
          ($m[0].rules[] |
            {type:"logical",mode:"and",
             rules:[($allow|del(.action,.outbound)),(.|del(.action,.outbound))],
             outbound:.outbound} + (if .action!=null then {action:.action} else {} end)),
          ($allow | if $global!="" then .outbound=$global else . end)
        else . end
      ]') || return 1
    socks5OutboundOrder sing-box "$original" "$compiled" "$prefix" >"$work/sb-ordered.json" || return 1
    jq --slurpfile rules "$work/sb-ordered.json" --slurpfile m "$compiled" '
      .route.rules=$rules[0] |
      if $m[0].default_tag!=null then .route.final=$m[0].default_tag
      elif (.route.final // "")=="" then
        # A managed SOCKS5 outbound must not become the implicit default.
        ($m[0].outbounds | map(.tag)) as $managed_tags |
        if (.outbounds[0].tag as $tag | $managed_tags | index($tag))!=null then
          ([.outbounds | to_entries[] |
            select(.value.tag as $tag | ($managed_tags | index($tag))==null)] | first) as $original |
          if $original!=null then
            # sing-box uses the outbound index as its tag when no tag is set.
            .route.final=(if ($original.value.tag // "")!="" then $original.value.tag else ($original.key | tostring) end)
          else
            # Replace the built-in direct fallback, which exists only with no default outbound.
            ([.outbounds[]?.tag, .endpoints[]?.tag]) as $used_tags |
            first(("direct", (range(1; ($used_tags|length)+1) | "socks5_fallback_direct_\(.)")) |
              select(. as $tag | ($used_tags | index($tag))==null)) as $fallback |
            .outbounds+=[{type:"direct",tag:$fallback}] | .route.final=$fallback
          end
        else . end
      else . end |
      if .route.rule_set!=null then .route.rule_set|=unique_by(.tag) else . end' \
        "$config" >"$config.tmp" && mv -f "$config.tmp" "$config"
}

# Validate manifest references, scope, tag existence and complete shadowing before publishing.
socks5OutboundValidate() {
    local state=$1 core tags routes
    routes=$(socks5OutboundReadRoutes "$state/routes.json") || return 1
    jq -en --slurpfile n "$state/outbounds.json" --argjson r "$routes" '
      def strings: type=="array" and all(.[];type=="string" and length>0);
      $n[0] as $ns | $r as $rs |
      ($ns.version==1 and $rs.version==1) and
      ($ns.nodes|type=="array") and ($rs.routes|type=="array") and
      ($ns.nodes|map(.id)|length== (unique|length)) and
      ($rs.routes|map(.id)|length== (unique|length)) and
      all($ns.nodes[];
        (keys|sort)==["enabled","id","inbound_core","inbound_tags","name","password","server","server_port","user_mode","user_refs","username","version"] and
        .version=="5" and (.inbound_core|IN("sing-box","xray")) and
        (.inbound_tags|strings) and (.user_mode|IN("all","selected")) and (.user_refs|type=="array") and
        (.id|test("^[a-z0-9][a-z0-9-]*$")) and (.name|type=="string" and length>0) and
        (.server|type=="string" and test("^[^[:space:]/]+$")) and
        (.server_port|type=="number" and floor==. and .>=1 and .<=65535) and
        (.username|type=="string" and length<=255) and (.password|type=="string" and length<=255) and
        ((.username=="")==(.password=="")) and (.enabled|type=="boolean")) and
      # Identical source/target matches cannot silently point to different nodes.
      ([$rs.routes[]|select(.enabled)|
         [.core,.priority,.scope,(.inbound_tags|sort),.user_mode,
          (.user_refs|sort_by([.inbound_tag,.user])),(.domains|sort),(.rule_sets|sort),(.ip_cidrs|sort)]] |
         length==(unique|length)) and
      all($rs.routes[];
        . as $route |
        (keys|sort)==["core","domains","enabled","id","inbound_tags","ip_cidrs","outbound_node","priority","rule_sets","scope","user_mode","user_refs"] and
        (.id|type=="string" and test("^[a-z0-9][a-z0-9-]*$")) and (.enabled|type=="boolean") and
        (.core|IN("sing-box","xray")) and (.scope|IN("all","match","target_only")) and
        (.priority|type=="number" and floor==. and .>=0 and .<=1000000) and
        (.user_mode|IN("all","selected")) and
        (.user_refs|type=="array") and
        (if .user_mode=="selected" then
           (.user_refs|length)>0 and
           all(.user_refs[]; (.inbound_tag|type=="string" and length>0) and (.user|type=="string" and length>0)) and
           ((.user_refs|length)==(.user_refs|unique|length)) and
           all(.user_refs[]; .inbound_tag as $tag | ($route.inbound_tags|length)==0 or ($route.inbound_tags|index($tag))!=null)
         else (.user_refs|length)==0 end) and
        (.inbound_tags|strings) and (.domains|strings) and (.rule_sets|strings) and (.ip_cidrs|strings) and
        (.outbound_node as $id | any($ns.nodes[]; .id==$id and (.enabled or ($route.enabled|not)))) and
        (if .scope=="all" then ((.inbound_tags|length)>0 or .user_mode=="selected") and
           ((.domains+.rule_sets+.ip_cidrs)|length)==0
         elif .scope=="match" then ((.inbound_tags|length)>0 or .user_mode=="selected") and ((.domains+.rule_sets+.ip_cidrs)|length)>0
         else (.inbound_tags|length)==0 and ((.domains+.rule_sets+.ip_cidrs)|length)>0 end)) and
      ($rs.defaults|keys|sort)==["sing-box","xray"] and
      all($rs.defaults|to_entries[];
        .value==null or (.value as $id|any($ns.nodes[];.id==$id and .enabled))) and
      # Reject provably shadowed rules, considering the inbound/user pairs as one source condition.
      (def rank: [.priority,(if .scope=="all" then 1 else 0 end),
         (if .user_mode=="selected" then 0 else 1 end),
         (if (.inbound_tags|length)>0 then 0 else 1 end),.id];
       def covers($a;$b):
         if $b.user_mode=="selected" then
           all($b.user_refs[]; . as $u |
             if $a.user_mode=="selected" then any($a.user_refs[];.==$u)
             else ($a.inbound_tags|length)==0 or ($a.inbound_tags|index($u.inbound_tag))!=null end)
         elif $a.user_mode=="selected" then false
         elif ($a.inbound_tags|length)==0 then true
         elif ($b.inbound_tags|length)==0 then false
         else all($b.inbound_tags[]; . as $tag | ($a.inbound_tags|index($tag))!=null) end;
       all($rs.routes[]|select(.enabled and .scope=="all"); . as $a |
         all($rs.routes[]|select(.enabled and .core==$a.core and .id!=$a.id); . as $b |
           (covers($a;$b) and (($a|rank)<($b|rank)))|not)))
      ' >/dev/null 2>&1 || {
        socks5OutboundText '节点、规则引用或优先级冲突，未保存' 'Invalid node, reference, or conflicting rule priority; nothing saved' >&2
        return 1
    }
    for core in sing-box xray; do
        socks5OutboundCheckUsers "$routes" "$core" || return 1
        tags=$(socks5InboundTagList "$core" | cut -f3 | jq -Rsc 'split("\n")|map(select(length>0))') || return 1
        jq -e --arg core "$core" --argjson tags "$tags" '
          all(.routes[]|select(.core==$core and .enabled);
            all(.inbound_tags[]; . as $tag | ($tags|index($tag))!=null))' <<<"$routes" >/dev/null || {
            socks5OutboundText "入站 tag 已变化，请先修改或禁用 $core 的旧规则" "Inbound tags changed; edit or disable stale $core rules first" >&2
            return 1
        }
    done
}

clearSocks5Routing() {
    local state=$1 core=$2
    socks5OutboundJsonWrite "$state/routes.json" --arg core "$core" \
        '.routes |= map(select(.core!=$core)) | .defaults[$core]=null'
}

removeSingBoxGlobalRouting() {
    local dir=$1 tag=${2:-}
    [[ -n "$dir" && -f "$dir/global_routing.json" ]] || return 0
    if [[ -n "$tag" ]] && ! jq -e --arg tag "$tag" '.route.final==$tag' "$dir/global_routing.json" >/dev/null; then
        return 0
    fi
    rm -f "$dir/global_routing.json"
}

# This callback runs on the transaction's copies of the core fragments and SOCKS5 state.
setGlobalRouting() {
    local state=$1 target=$2 work=${1%/state} file
    if [[ -d "$work/xr" ]]; then
        addXrayOutbound "$target" "$work/xr" || return 1
        xrayRoutingInitPolicy "$work/xray-policy.json" || return 1
        socks5OutboundJsonWrite "$work/xray-policy.json" --arg tag "$target" \
            '.mode="global" | .global_outbound_tag=$tag' || return 1
        socks5OutboundJsonWrite "$work/xr/09_routing.json" '.routing.rules=[]' || return 1
        clearSocks5Routing "$state" xray || return 1
    fi
    if [[ -d "$work/sb" ]]; then
        local singBoxConfigPath="$work/sb/" outbound=$target
        case "$target" in
        IPv6_out)
            addSingBoxOutbound IPv6_out || return 1
            ;;
        wireguard_out_IPv4 | wireguard_out_IPv6)
            local type=${target##*_}
            outbound="wireguard_endpoints_$type"
            addSingBoxWireGuardEndpoints "$type" || return 1
            ;;
        *) return 1 ;;
        esac
        addSingBoxOutbound 01_direct_outbound || return 1
        rm -f "$work/sb/"{IPv6_route,wireguard_endpoints_IPv4_route,wireguard_endpoints_IPv6_route,cn_block_route,cn_block_ip_route,block_ip_route,00_allow_domain_route,block_domain_route}.json || return 1
        for file in "$work/sb/"*.json; do
            case "${file##*/}" in
            00_socks5_guard.json | zz_socks5_routes.json | global_routing.json) continue ;;
            esac
            jq -e '.route|has("rules") or has("final")' "$file" >/dev/null || continue
            socks5OutboundJsonWrite "$file" '
                del(.route.final) |
                if .route.rules then .route.rules |= map(select(
                    .action | IN("sniff","hijack-dns","resolve","route-options"))) else . end' || return 1
        done
        jq -n --arg outbound "$outbound" '{route:{final:$outbound}}' >"$work/sb/global_routing.json" || return 1
        clearSocks5Routing "$state" sing-box || return 1
    fi
}

# Read only managed state; an empty installation starts with empty manifests.
socks5OutboundLoad() {
    local state=$1
    mkdir -p "$state" || return 1
    if [[ -e "$s5State/outbounds.json" || -e "$s5State/routes.json" ]]; then
        cp -p "$s5State/outbounds.json" "$state/outbounds.json" &&
            socks5OutboundReadRoutes "$s5State/routes.json" >"$state/routes.json"
        return $?
    fi
    socks5OutboundEmpty "$state"
}

# Compile copied core directories. Never modify active fragments while validation is pending.
socks5OutboundStage() {
    local work=$1 uninstall=${2:-false} state="$1/state" core dir compiled file
    for core in sing-box xray; do
        [[ "$core" == sing-box ]] && dir="$work/sb" || dir="$work/xr"
        [[ -d "$dir" ]] || continue
        compiled="$work/$core-compiled.json"
        socks5OutboundBuild "$core" "$state" >"$compiled" || return 1
        if [[ "$uninstall" == true ]]; then
            rm -f "$dir/zz_socks5_outbounds_tail.json" "$dir/zz_socks5_routes.json" || return 1
        fi
        jq -s '[.[]|.outbounds[]?|select(.type=="block" or .protocol=="blackhole")|.tag]' \
            "$dir/"*.json >"$work/guard-tags.json" || return 1
        socks5OutboundJsonWrite "$compiled" --slurpfile tags "$work/guard-tags.json" '.guard_tags=$tags[0]' || return 1
        # Refuse to overwrite a manually managed outbound with the same tag.
        jq '.outbounds|map(.tag)' "$compiled" >"$work/new-tags.json" || return 1
        for file in "$dir"/*.json; do
            [[ -f "$file" && "$file" != "$dir/zz_socks5_outbounds_tail.json" ]] || continue
            jq -e --slurpfile tags "$work/new-tags.json" '
              all(.outbounds[]?; .tag as $tag | ($tags[0]|index($tag))==null)' "$file" >/dev/null || return 1
            jq -e --slurpfile m "$compiled" '
              all(.route.rule_set[]?; . as $old | all($m[0].rule_sets[]; .tag!=$old.tag or .==$old))' \
                "$file" >/dev/null || return 1
        done
        if [[ "$uninstall" == false ]]; then
            # Keep generated outbounds after the base outbounds.
            jq '{outbounds:.outbounds}' "$compiled" >"$dir/zz_socks5_outbounds_tail.json" || return 1
            chmod 600 "$dir/zz_socks5_outbounds_tail.json"
            if ! jq -es 'any(.[]; (.outbounds // []|length)>0 or (.endpoints // []|length)>0)' "$dir/"*.json >/dev/null; then
                if [[ "$core" == sing-box ]]; then
                    printf '%s\n' '{"outbounds":[{"type":"direct","tag":"socks5_fallback_direct"}]}' >"$dir/zz_socks5_outbounds_tail.json"
                else
                    printf '%s\n' '{"outbounds":[{"protocol":"freedom","tag":"socks5_fallback_direct"}]}' >"$dir/zz_socks5_outbounds_tail.json"
                fi
            fi
        fi
        if [[ "$core" == sing-box ]]; then
            if [[ "$uninstall" == false ]]; then
                jq '{route:{rules:.rules,rule_set:.rule_sets}} |
                  if .route.rule_set==[] then del(.route.rule_set) else . end' "$compiled" >"$dir/zz_socks5_routes.json" || return 1
            fi
            "$s5SBin" merge "$work/sing-box.json" -C "$dir" -D "$s5Root/sing-box/conf" >"$work/check.log" 2>&1 || return 1
            socks5OutboundNormalizeSingBox "$work/sing-box.json" "$compiled" "$work" "$dir/00_socks5_guard.json" || return 1
            "$s5SBin" check -c "$work/sing-box.json" -D "$s5Root/sing-box/conf" >"$work/check.log" 2>&1 || return 1
        else
            if [[ ! -f "$work/xray-policy.json" && -f "$s5Root/xray/routing-policy.json" ]]; then
                cp -p "$s5Root/xray/routing-policy.json" "$work/xray-policy.json" || return 1
            fi
            xrayRoutingInitPolicy "$work/xray-policy.json" || return 1
            xrayRoutingCompile "$dir" "$work/xray-policy.json" "$compiled" || return 1
        fi
    done
}

socks5OutboundSourcesEqual() {
    local live=$1 snapshot=$2 file name
    for file in "$live/"*.json "$snapshot/"*.json; do
        [[ -f "$file" ]] || continue
        name=${file##*/}
        cmp -s "$live/$name" "$snapshot/$name" || return 1
    done
}

# Stage configuration changes before publishing. Rollback restores only files the transaction touched.
socks5OutboundTransaction() (
    umask 077
    socks5OutboundPaths
    xrayRoutingPaths
    local callback=$1 xrLocked=false uninstall=false
    shift
    [[ "$callback" != socks5OutboundEmpty ]] || uninstall=true
    mkdir -p "$s5Root" || return 1
    # Serialize disk writes where flock is available. The directory stays in place during uninstall.
    if command -v flock >/dev/null 2>&1; then
        exec 9<"$s5Root" && flock 9 || return 1
    fi
    rm -rf -- "$s5State/.lock" || return 1
    local runningCores=()
    if [[ -d "$xrRoot/conf" && ( "$callback" != setGlobalRouting || "${coreInstallType:-}" == 1 ) ]]; then
        xrayRoutingLock || { xrayRoutingError 'routing is busy'; return 1; }
        xrLocked=true
        if [[ -d "$xrRoot/.routing-pending" ]]; then
            xrayRoutingUnlock
            xrayRoutingError 'interrupted routing publish: recover the pending transaction first'
            return 1
        fi
    fi
    # Cover failures before the transaction's full cleanup trap is installed.
    trap '[[ "$xrLocked" != true ]] || xrayRoutingUnlock' EXIT
    mkdir -p "$s5State" || return 1
    local work purge= success=false published=false rollbackFailed=false path rel group src dst old core
    local -a changed=() cores=() startedCores=()
    work=$(mktemp -d "$s5State/.transaction.XXXXXX") || return 1
    socks5OutboundFinish() {
        local i
        trap - EXIT HUP INT TERM
        if [[ -n "$purge" && ( "$success" == true || -d "$purge/state" ) ]]; then
            rm -rf "$purge"
            [[ "$xrLocked" != true ]] || xrayRoutingUnlock
            return
        fi
        if [[ "$success" != true && "$published" == true ]]; then
            for ((i = ${#changed[@]} - 1; i >= 0; i--)); do
                if [[ -f "$work/backup/$i" ]]; then
                    cp -p "$work/backup/$i" "${changed[i]}" || rollbackFailed=true
                else rm -f "${changed[i]}" || rollbackFailed=true; fi
            done
            local core
            for core in "${startedCores[@]}"; do
                case "$core" in
                xray) handleXray stop transaction 9<&- || rollbackFailed=true ;;
                sing-box) handleSingBox stop transaction 9<&- || rollbackFailed=true ;;
                esac
            done
            if [[ ${#runningCores[@]} -gt 0 ]]; then reloadCore transaction "${runningCores[@]}" 9<&- || rollbackFailed=true; fi
            socks5OutboundText '操作失败，已恢复修改前配置' 'Operation failed; previous configuration restored' >&2
        fi
        if [[ "$rollbackFailed" == true ]]; then
            socks5OutboundText "自动恢复失败，备份保留于 $work" "Rollback failed; backup retained at $work" >&2
        else rm -rf "$work"; fi
        [[ -z "$purge" ]] || rmdir "$purge"
        [[ "$xrLocked" != true ]] || xrayRoutingUnlock
    }
    trap socks5OutboundFinish EXIT
    trap 'exit 1' HUP INT TERM
    mkdir -p "$work/state" "$work/backup" "$work/live-state" || return 1
    for path in "$s5State/"*.json; do
        [[ ! -f "$path" ]] || cp -p "$path" "$work/live-state/" || return 1
    done
    if [[ "$uninstall" == false ]]; then
        socks5OutboundLoad "$work/state" || return 1
    fi
    if [[ -x "$s5SBin" && -d "$s5SB" && ( "$callback" != setGlobalRouting || -n "${singBoxConfigPath:-}" ) ]]; then
        mkdir "$work/sb" "$work/sb-before" || return 1
        cp -p "$s5SB/"*.json "$work/sb/" || return 1
        cp -p "$s5SB/"*.json "$work/sb-before/" || return 1
        cores+=(sing-box)
    fi
    if [[ -x "$s5XBin" && -d "$s5XR" && "$xrLocked" == true ]]; then
        mkdir "$work/xr" "$work/xr-before" || return 1
        cp -p "$s5XR/"*.json "$work/xr/" || return 1
        cp -p "$s5XR/"*.json "$work/xr-before/" || return 1
        cores+=(xray)
    fi
    if [[ -f "$s5Root/xray/routing-policy.json" ]]; then
        cp -p "$s5Root/xray/routing-policy.json" "$work/policy-before.json" || return 1
    fi
    [[ ${#cores[@]} -gt 0 || "$uninstall" == true ]] || return 1
    for core in "${cores[@]}"; do
        if [[ "$core" == xray ]]; then
            xrayRoutingRunning && runningCores+=(xray)
        elif pgrep -f "^${s5SBin} run" >/dev/null 2>&1; then runningCores+=(sing-box); fi
    done
    if [[ "$callback" == socks5OutboundSetDefault && -z "$2" ]] &&
        jq -e --arg core "$1" '.defaults[$core]==null' "$work/state/routes.json" >/dev/null; then
        echoContent yellow "$(socks5OutboundText '未设置 SOCKS5 默认出站' 'No SOCKS5 default outbound is set')"
        return 0
    fi
    "$callback" "$work/state" "$@" || return 1
    socks5OutboundValidate "$work/state" || return 1
    # Active routes and fallback outbounds select rule-based routing.
    local ruleCore= route=null
    case "$callback" in
    socks5OutboundEditNode) route=${3:-null} ;;
    socks5OutboundSaveRoute) route=$1 ;;
    socks5OutboundSetDefault)
        if [[ -n "$2" ]]; then ruleCore=$1; fi
        ;;
    esac
    if [[ "$route" != null ]]; then
        ruleCore=$(jq -r --argjson route "$route" \
            '.routes[] | select(.id==$route.id and .enabled) | .core' "$work/state/routes.json") || return 1
    fi
    if [[ "$ruleCore" == sing-box && -d "$work/sb" ]]; then
        removeSingBoxGlobalRouting "$work/sb" || return 1
    fi
    if [[ "$ruleCore" == xray && -d "$work/xr" ]]; then
        [[ ! -f "$work/policy-before.json" ]] || cp -p "$work/policy-before.json" "$work/xray-policy.json" || return 1
        xrayRoutingInitPolicy "$work/xray-policy.json" || return 1
        socks5OutboundJsonWrite "$work/xray-policy.json" '.mode="rules" | .global_outbound_tag=null' || return 1
    fi
    socks5OutboundStage "$work" "$uninstall" || {
        socks5OutboundText '核心配置校验失败，未修改现有配置' 'Core configuration validation failed; live files were not changed' >&2
        return 1
    }
    # Abort if another task changed the inputs during staging.
    [[ ! -d "$work/sb-before" ]] || socks5OutboundSourcesEqual "$s5SB" "$work/sb-before" || return 1
    [[ ! -d "$work/xr-before" ]] || socks5OutboundSourcesEqual "$s5XR" "$work/xr-before" || return 1
    socks5OutboundSourcesEqual "$s5State" "$work/live-state" || return 1
    if [[ -f "$work/policy-before.json" ]]; then
        cmp -s "$work/policy-before.json" "$s5Root/xray/routing-policy.json" || return 1
    else [[ ! -f "$s5Root/xray/routing-policy.json" ]] || return 1; fi
    published=true
    for group in state sb xr; do
        [[ -d "$work/$group" ]] || continue
        case "$group" in state) dst=$s5State ;; sb) dst=$s5SB ;; xr) dst=$s5XR ;; esac
        # Include removals as well as additions; back up each destination before publishing.
        for path in "$work/$group/"*.json "$dst/"*.json; do
            [[ -f "$path" ]] || continue
            rel=${path##*/}
            src="$work/$group/$rel"
            old="$dst/$rel"
            [[ ! -f "$src" || ! -f "$old" ]] || ! cmp -s "$src" "$old" || continue
            local seen=false item
            for item in "${changed[@]}"; do [[ "$item" != "$old" ]] || seen=true; done
            [[ "$seen" == false ]] || continue
            [[ ! -f "$old" ]] || cp -p "$old" "$work/backup/${#changed[@]}" || return 1
            changed+=("$old")
            if [[ -f "$src" ]]; then
                cp "$src" "$old.socks5-tmp" && chmod 600 "$old.socks5-tmp" && mv -f "$old.socks5-tmp" "$old" || return 1
            else rm -f "$old" || return 1; fi
        done
    done
    if [[ -f "$work/xray-policy.json" ]]; then
        path="$s5Root/xray/routing-policy.json"
        [[ ! -f "$path" ]] || cp -p "$path" "$work/backup/${#changed[@]}" || return 1
        changed+=("$path")
        cp -p "$work/xray-policy.json" "$path.tmp" && mv -f "$path.tmp" "$path" || return 1
    fi
    # The sing-box merged file is also part of the rollback set.
    if [[ -f "$work/sing-box.json" ]]; then
        path="$s5Root/sing-box/conf/config.json"
        [[ ! -f "$path" ]] || cp -p "$path" "$work/backup/${#changed[@]}" || return 1
        changed+=("$path")
        if [[ " ${runningCores[*]} " != *" sing-box "* ]]; then
            cp "$work/sing-box.json" "$path.socks5-tmp" && chmod 600 "$path.socks5-tmp" &&
                mv -f "$path.socks5-tmp" "$path" || return 1
        fi
    fi
    if [[ "$callback" == setGlobalRouting ]]; then
        for core in "${cores[@]}"; do
            if [[ " ${runningCores[*]} " != *" $core "* ]]; then startedCores+=("$core"); fi
        done
        reloadCore transaction "${cores[@]}" 9<&- || return 1
    elif [[ ${#runningCores[@]} -gt 0 ]]; then
        reloadCore transaction "${runningCores[@]}" 9<&- || return 1
    fi
    if [[ "$uninstall" == true ]]; then
        rm -f "$s5SB/"*.socks5-tmp "$s5XR/"*.socks5-tmp "$s5Root/sing-box/conf/config.json.socks5-tmp" || return 1
        purge=$(mktemp -d "$s5Root/.socks5-uninstall.XXXXXX") || return 1
        mv "$s5State" "$purge/state" || return 1
        success=true
        rm -rf "$purge" || return 1
    else
        local backup
        backup="$s5State/backup/$(date +%Y%m%d-%H%M%S)-$RANDOM"
        mkdir -p "$backup" || return 1
        for path in "$work/backup/"*; do
            [[ ! -f "$path" ]] || cp -p "$path" "$backup/" || return 1
        done
        printf '%s\n' "${changed[@]}" >"$backup/paths" || return 1
    fi
    success=true
    # Report completion only after publishing and restarting the affected cores.
    local completedCN completedEN
    case "$callback" in
    socks5OutboundEditNode)
        if [[ "${2:-false}" == true ]]; then
            if [[ "$route" != null ]]; then
                completedCN='落地机和分流规则修改完成'
                completedEN='Node and route updated'
            else
                completedCN='节点修改完成'
                completedEN='Node update completed'
            fi
        elif [[ "$route" != null ]]; then
            completedCN='落地机和分流规则添加完成'
            completedEN='Node and route added'
        else
            completedCN='落地机添加完成'
            completedEN='Node added'
        fi
        ;;
    socks5OutboundSaveRoute)
        if [[ "${2:-false}" == true ]]; then
            completedCN='分流规则修改完成'
            completedEN='Route update completed'
        else
            completedCN='分流规则添加完成'
            completedEN='Route added'
        fi
        ;;
    socks5OutboundDelete)
        if [[ "$1" == node ]]; then
            completedCN='节点删除完成'
            completedEN='Node deleted'
        else
            completedCN='分流规则删除完成'
            completedEN='Route deleted'
        fi
        ;;
    socks5OutboundSetDefault)
        if [[ -n "$2" ]]; then
            completedCN='规则默认出站设置完成（仅未匹配流量）'
            completedEN='Rule fallback outbound set (unmatched traffic only)'
        else
            completedCN='原默认出站恢复完成'
            completedEN='Previous default outbound restored'
        fi
        ;;
    socks5OutboundEmpty)
        completedCN='SOCKS5 出站和规则卸载完成'
        completedEN='SOCKS5 outbounds and routes removed'
        ;;
    socks5OutboundToggle)
        completedCN='节点或规则状态修改完成'
        completedEN='Node or route status updated'
        ;;
    *) return 0 ;;
    esac
    echoContent green " ---> $(socks5OutboundText "$completedCN" "$completedEN")"
    echo
)

socks5OutboundSaveNode() {
    local state=$1 node=$2 id
    id=$(jq -r '.id' <<<"$node") || return 1
    socks5OutboundJsonWrite "$state/outbounds.json" --arg id "$id" --argjson node "$node" \
        '.nodes=([.nodes[]|select(.id!=$id)]+[$node])'
}

socks5OutboundSaveRoute() {
    local state=$1 route=$2 editing=${3:-false} id old
    id=$(jq -r '.id' <<<"$route") || return 1
    if [[ "$editing" == true ]]; then
        old=$(jq -ec --arg id "$id" '.routes[]|select(.id==$id)' "$state/routes.json") || return 1
        route=$(jq --argjson old "$old" '.enabled=$old.enabled' <<<"$route") || return 1
    fi
    socks5OutboundJsonWrite "$state/routes.json" --arg id "$id" --argjson route "$route" \
        '.routes=([.routes[]|select(.id!=$id)]+[$route])'
}

socks5OutboundSetDefault() {
    local state=$1 core=$2 node=$3
    socks5OutboundJsonWrite "$state/routes.json" --arg core "$core" --arg node "$node" \
        '.defaults[$core]=(if $node=="" then null else $node end)'
}

socks5OutboundDelete() {
    local state=$1 kind=$2 id=$3
    if [[ "$kind" == node ]]; then
        jq -e --arg id "$id" 'any(.nodes[];.id==$id)' "$state/outbounds.json" >/dev/null || return 1
        # Never implicitly cascade: a referenced node must be rebound first.
        jq -e --arg id "$id" 'all(.routes[];.outbound_node!=$id) and all(.defaults[];.!=$id)' "$state/routes.json" >/dev/null || {
            socks5OutboundText '节点仍被规则或默认出站引用，请先改绑' 'Node is still referenced by routes or a default; rebind them first' >&2
            return 1
        }
        socks5OutboundJsonWrite "$state/outbounds.json" --arg id "$id" '.nodes|=map(select(.id!=$id))'
    else
        jq -e --arg id "$id" 'any(.routes[];.id==$id)' "$state/routes.json" >/dev/null || return 1
        socks5OutboundJsonWrite "$state/routes.json" --arg id "$id" '.routes|=map(select(.id!=$id))'
    fi
}

socks5OutboundToggle() {
    local state=$1 kind=$2 id=$3 file field
    if [[ "$kind" == node ]]; then
        file="$state/outbounds.json"
        field=nodes
    else
        file="$state/routes.json"
        field=routes
    fi
    jq -e --arg id "$id" --arg field "$field" 'any(.[$field][];.id==$id)' "$file" >/dev/null || return 1
    socks5OutboundJsonWrite "$file" --arg id "$id" --arg field "$field" \
        '.[$field]|=map(if .id==$id then .enabled=(.enabled|not) else . end)'
}

socks5OutboundEmpty() {
    local state=$1
    printf '%s\n' '{"version":1,"nodes":[]}' >"$state/outbounds.json"
    printf '%s\n' '{"version":1,"routes":[],"defaults":{"sing-box":null,"xray":null}}' >"$state/routes.json"
}

# Older uninstalls could leave empty manifests behind.
socks5OutboundInstalled() (
    umask 077
    socks5OutboundPaths
    local temp
    temp=$(mktemp -d) || return 2
    trap 'rm -rf "$temp"' EXIT
    if ! socks5OutboundLoad "$temp" || ! jq -e '.nodes|type=="array"' "$temp/outbounds.json" >/dev/null 2>&1; then
        echoContent yellow "$(socks5OutboundText 'SOCKS5 出站配置读取失败，请检查配置' 'Unable to read SOCKS5 outbound configuration; check the configuration')" >&2
        echo >&2
        return 2
    fi
    jq -e '.nodes|length>0' "$temp/outbounds.json" >/dev/null
)

socks5OutboundRequireInstalled() {
    local status
    socks5OutboundInstalled && return 0
    status=$?
    if [[ "$status" == 1 ]]; then
        echoContent yellow "$(socks5OutboundText '未安装 SOCKS5 出站，请先添加落地机' 'SOCKS5 outbound is not installed; add a node first')"
        echo
    fi
    return "$status"
}

# Keep internal IDs in the snapshot for number selection, never in the display text.
socks5OutboundDisplayData() (
    umask 077
    socks5OutboundPaths
    local temp core users='[]' discovered
    temp=$(mktemp -d) || return 1
    trap 'rm -rf "$temp"' EXIT
    socks5OutboundLoad "$temp" || return 1
    for core in sing-box xray; do
        socks5InboundTagList "$core" || return 1
    done >"$temp/inbounds.tsv"
    jq -Rn '[inputs|select(length>0)|split("\t")|{core:.[0],protocol:.[1],tag:.[2]}]' \
        "$temp/inbounds.tsv" >"$temp/inbounds.json" || return 1
    for core in sing-box xray; do
        discovered=$(socks5OutboundUsers "$core") || return 1
        users=$(jq -cn --arg core "$core" --argjson old "$users" --argjson rows "$discovered" '$old+[$rows[]|.+{core:$core}]') || return 1
    done
    jq -n --argjson users "$users" --arg lang "$(socks5OutboundLanguage)" \
        --slurpfile ns "$temp/outbounds.json" --slurpfile rs "$temp/routes.json" \
        --slurpfile ins "$temp/inbounds.json" '
      def text($cn;$en): if $lang=="en" then $en else $cn end;
      def inbound($core;$tags):
        [$tags[] as $tag |
          (first($ins[0][]|select(.core==$core and .tag==$tag)) // null) as $in |
          if $in==null then $tag else ($in.protocol|ascii_upcase)+"("+$tag+")" end] |
        if length==0 then text("所有入站";"All inbounds") else join(", ") end;
      def user_label($core;$ref):
        first($users[]|select(.core==$core and .inbound_tag==$ref.inbound_tag and .user==$ref.user)|.label)
        // text("[账号已失效]";"[unavailable account]");
      def source:
        . as $r |
        if .user_mode=="selected" then
          (.user_refs|group_by(.inbound_tag)|map(
            inbound($r.core;[.[0].inbound_tag])+" | "+text("用户:";"Users:")+
            (map(user_label($r.core;.))|join(", ")))|join("; "))
        else inbound(.core;(.inbound_tags))+" | "+text("用户:全部";"Users:all") end;
      def node_name($id): first($ns[0].nodes[]|select(.id==$id)|.name) // text("未知落地机";"Unknown node");
      def state: if .enabled==false then text(" | 已禁用";" | Disabled") else "" end;
      def targets:
        ((.domains) + ((.rule_sets)|map("geosite:"+.)) + (.ip_cidrs))|join(", ");
      {
        nodes: [$ns[0].nodes[]|
          {id:.id,enabled:.enabled,text:(text("名称:";"Name:")+.name+" | "+
            (if (.server|contains(":")) then "["+.server+"]" else .server end)+":"+(.server_port|tostring)+
            " | "+(if .user_mode=="selected" then (. + {core:.inbound_core}|source)
                     else inbound(.inbound_core;(.inbound_tags)) end)+state)}],
        routes: [$rs[0].routes[]|
          {id:.id,outbound_node:.outbound_node,text:((if .scope=="all" then text("全部转发";"Forward all traffic")
            elif .scope=="match" or .user_mode=="selected" then text("目标匹配";"Match targets")
            else text("目标匹配（所有入站）";"Match targets (all inbounds)") end)+" | "+
            (source)+
            " → "+node_name(.outbound_node)+
            (if .scope!="all" and (targets|length)>0 then " | "+targets else "" end)+
            text(" | 优先级:";" | Priority:")+(.priority|tostring)+state)}],
        defaults: [$rs[0].defaults|to_entries[]|select(.value!=null)|
          .key+" | "+text("全部转发";"Forward all traffic")+" → "+node_name(.value)]
      }'
)

socks5OutboundView() {
    local data row
    data=$(socks5OutboundDisplayData) || return 1
    if ! jq -e '.nodes|length>0' <<<"$data" >/dev/null; then
        echoContent yellow "$(socks5OutboundText '未安装 SOCKS5 出站，请先添加落地机' 'SOCKS5 outbound is not installed; add a node first')"
        echo
        return 1
    fi
    echo
    echoContent skyBlue "$(socks5OutboundText '落地机:' 'Nodes:')"
    while IFS= read -r row; do echoContent green "$row"; done < <(jq -r '.nodes|to_entries[]|"\(.key+1). \(.value.text)"' <<<"$data")
    echo
    echoContent skyBlue "$(socks5OutboundText '分流规则:' 'Routing rules:')"
    if jq -e '(.routes|length)+(.defaults|length)>0' <<<"$data" >/dev/null; then
        while IFS= read -r row; do echoContent green "$row"; done < <(jq -r '(.routes|to_entries[]|"\(.key+1). \(.value.text)"),(.defaults[]|.)' <<<"$data")
    else
        echoContent green "$(socks5OutboundText '暂无分流规则' 'No routing rules')"
    fi
    echo
}

# Return a selected snapshot item as JSON. Display goes to stderr for command substitution.
# Status 2 means back/cancel; default mode uses 0 to restore the original outbound.
socks5OutboundChooseItem() {
    local kind=$1 mode=${2:-manage} node=${3:-} data items choice row selected
    data=$(socks5OutboundDisplayData) || return 1
    items=$(jq -c --arg kind "$kind" --arg mode "$mode" --arg node "$node" '
      .[$kind] |
      if $mode=="enabled" or $mode=="default" then map(select(.enabled))
      elif $mode=="node" then map(select(.outbound_node==$node))
      else . end' <<<"$data") || return 1
    if [[ "$mode" == node ]] && ! jq -e 'length>0' <<<"$items" >/dev/null; then
        return 2
    fi
    echo >&2
    if [[ "$kind" == nodes ]]; then
        echoContent skyBlue "$(socks5OutboundText '落地机:' 'Nodes:')" >&2
    else
        echoContent skyBlue "$(socks5OutboundText '分流规则:' 'Routing rules:')" >&2
    fi
    if ! jq -e 'length>0' <<<"$items" >/dev/null; then
        if [[ "$kind" == nodes ]]; then
            echoContent yellow "$(socks5OutboundText '暂无可用落地机，请先添加落地机' 'No available nodes; add a node first')" >&2
            if [[ "$mode" != default ]]; then
                echo >&2
                return 2
            fi
        else
            echoContent green "$(socks5OutboundText '暂无分流规则' 'No routing rules')" >&2
        fi
    else
        while IFS= read -r row; do echoContent green "$row" >&2; done < <(jq -r 'to_entries[]|"\(.key+1). \(.value.text)"' <<<"$items")
    fi
    echo >&2
    if [[ "$mode" == default ]]; then
        echoContent yellow "$(socks5OutboundText '0.恢复原默认出站  回车返回' '0.Restore previous default  Enter to go back')" >&2
    elif [[ "$mode" == node ]]; then
        echoContent yellow "$(socks5OutboundText '选择要更新入站和账号的规则（0=仅修改落地机，回车返回）' 'Choose a rule to update (0=edit node only, Enter=go back)')" >&2
    elif [[ "$kind" == routes ]] && ! jq -e 'length>0' <<<"$items" >/dev/null; then
        echoContent yellow "$(socks5OutboundText '1.添加规则  0.返回' '1.Add route  0.Back')" >&2
    else
        echoContent yellow "$(socks5OutboundText '0.返回' '0.Back')" >&2
    fi
    while true; do
        socks5OutboundRead choice '选择编号:' 'Select number:' || return 2
        if [[ "$kind" == routes && "$choice" == 1 ]] && ! jq -e 'length>0' <<<"$items" >/dev/null; then
            printf '{"action":"add"}\n'
            return 0
        fi
        if [[ ( "$mode" == default || "$mode" == node ) && "$choice" == 0 ]]; then
            printf '{"id":""}\n'
            return 0
        fi
        [[ -n "$choice" && "$choice" != 0 ]] || return 2
        if selected=$(jq -ce --arg choice "$choice" '
          if ($choice|test("^[0-9]+$")) then ($choice|tonumber) as $n |
            if $n>=1 and $n<=length then .[$n-1] else empty end else empty end' <<<"$items"); then
            printf '%s\n' "$selected"
            return 0
        fi
        echoContent yellow "$(socks5OutboundText '编号无效，请重新输入' 'Invalid number; try again')" >&2
    done
}

socks5OutboundManage() {
    local kind=$1 selected id choice status confirm
    while true; do
        if selected=$(socks5OutboundChooseItem "$kind"); then
            :
        else
            status=$?
            [[ "$status" == 2 ]] && return 0
            return 1
        fi
        if [[ "$(jq -r '.action // ""' <<<"$selected")" == add ]]; then
            socks5OutboundInputRoute '' || return 1
            continue
        fi
        id=$(jq -r '.id' <<<"$selected") || return 1
        echo
        echoContent green "$(socks5OutboundText '已选:' 'Selected:') $(jq -r '.text' <<<"$selected")"
        echo
        if [[ "$kind" == nodes ]]; then
            echoContent yellow "$(socks5OutboundText '1.编辑  2.删除  3.测试  0.返回' '1.Edit  2.Delete  3.Test  0.Back')"
        else
            echoContent yellow "$(socks5OutboundText '1.编辑  2.删除  0.返回' '1.Edit  2.Delete  0.Back')"
        fi
        socks5OutboundRead choice '请选择:' 'Select:' || return 0
        case "$choice" in
        1)
            if [[ "$kind" == nodes ]]; then
                socks5OutboundInputNode "$id" || return 1
            else socks5OutboundInputRoute "$id" || return 1; fi
            ;;
        2)
            socks5OutboundRead confirm '确认删除？[y/n]:' 'Confirm deletion? [y/n]:' || return 0
            if [[ "$confirm" == y || "$confirm" == Y ]]; then
                if [[ "$kind" == nodes ]]; then
                    socks5OutboundTransaction socks5OutboundDelete node "$id" || return 1
                else socks5OutboundTransaction socks5OutboundDelete route "$id" || return 1; fi
                socks5OutboundInstalled && continue
                status=$?
                [[ "$status" == 1 ]] && return 0
                return 1
            fi
            ;;
        3)
            [[ "$kind" == nodes ]] || continue
            socks5OutboundTestNode "$id" || return 1
            ;;
        0 | '') continue ;;
        *) echoContent yellow "$(socks5OutboundText '编号无效，请重新输入' 'Invalid number; try again')" ;;
        esac
    done
}

socks5OutboundMoreMenu() {
    local choice selected status confirm node
    while true; do
        echo
        echoContent skyBlue "$(socks5OutboundText '更多操作:' 'More actions:')"
        echoContent yellow "$(socks5OutboundText '1.设置默认出站（未匹配规则时）  2.卸载全部出站  0.返回' '1.Set fallback outbound  2.Uninstall all outbounds  0.Back')"
        socks5OutboundRead choice '请选择:' 'Select:' || return 0
        case "$choice" in
        1)
            socks5OutboundRequireInstalled || continue
            socks5OutboundChooseCore || return 1
            if selected=$(socks5OutboundChooseItem nodes default); then
                :
            else
                status=$?
                [[ "$status" == 2 ]] && continue
                return 1
            fi
            node=$(jq -r '.id' <<<"$selected") || return 1
            socks5OutboundTransaction socks5OutboundSetDefault "$socks5SelectedCore" "$node" || return 1
            ;;
        2)
            socks5OutboundRead confirm '卸载全部出站并清除规则、备份和残留锁？[y/n]:' \
                'Uninstall all outbounds and remove rules, backups, and stale locks? [y/n]:' || return 0
            if [[ "$confirm" == y || "$confirm" == Y ]]; then
                socks5OutboundTransaction socks5OutboundEmpty || return 1
                return 0
            fi
            ;;
        0 | '') return 0 ;;
        *) echoContent yellow "$(socks5OutboundText '编号无效，请重新输入' 'Invalid number; try again')" ;;
        esac
    done
}

socks5OutboundChooseTags() {
    local core=$1 default=${2:-[]} rows count selected choice tags row defaultLabel
    rows=$(socks5InboundTagList "$core") || return 1
    tags=$(jq -Rn '[inputs|select(length>0)|split("\t")|{protocol:.[1],tag:.[2]}]|unique_by(.tag)' <<<"$rows") || return 1
    count=$(jq 'length' <<<"$tags") || return 1
    if ((count == 0)); then
        echoContent yellow "$(socks5OutboundText '未发现可用入站 Tag' 'No inbound tags found')" >&2
        return 1
    fi
    # Callers capture stdout as JSON. Keep all display output on stderr.
    echo >&2
    echoContent skyBlue "$(socks5OutboundText '绑定入站节点:' 'Bind inbound nodes:')" >&2
    while IFS= read -r row; do
        echoContent yellow "$row" >&2
    done < <(jq -r 'to_entries[]|"\(.key+1). \(.value.protocol|ascii_upcase)(\(.value.tag))"' <<<"$tags")
    if [[ "$default" == all ]]; then
        selected=$(jq -r '[range(1;length+1)|tostring]|join(",")' <<<"$tags") || return 1
    else
        selected=$(jq -r --argjson defaults "$default" '[to_entries[]|select(.value.tag as $tag|$defaults|index($tag))|(.key+1|tostring)]|join(",")' <<<"$tags") || return 1
        selected=${selected:-0}
    fi
    echoContent yellow "$(socks5OutboundText '不绑定时，分流规则对当前核心的所有入站生效' 'Without a binding, routing rules apply to all inbounds of the selected core')" >&2
    echo
    if [[ "$selected" == 0 ]]; then
        defaultLabel=$(socks5OutboundText '不绑定' 'unbound')
    else
        defaultLabel=$selected
    fi
    while true; do
        socks5OutboundRead choice "选择入站编号（逗号多选，默认：${defaultLabel}，回车使用默认，0=不绑定）:" "Inbound numbers (comma separated, default: ${defaultLabel}, Enter=default, 0=unbound):" || return 1
        choice=${choice:-$selected}
        if [[ "$choice" == 0 ]]; then
            printf '[]\n'
            return 0
        fi
        if rows=$(jq -cn --arg choice "$choice" --argjson tags "$tags" '
          ($choice|split(",")|map(gsub("^[[:space:]]+|[[:space:]]+$";""))) as $parts |
          if all($parts[]; test("^[0-9]+$")) then ($parts|map(tonumber)) else error("invalid selection") end |
          if any(.[]; .<1 or .>($tags|length)) then error("invalid selection")
          else [.[] as $id|$tags[$id-1].tag]|unique end' 2>/dev/null); then
            printf '%s\n' "$rows"
            return 0
        fi
        echoContent yellow "$(socks5OutboundText '编号无效，请输入列表中的数字，以逗号分隔' 'Invalid selection; enter listed numbers separated by commas')" >&2
    done
}

# Treat pasted JSON strictly as data, and reject malformed input before any transaction.
socks5OutboundParseNode() {
    jq -ecs '
      if length != 1 or (.[0]|type) != "object" then error("invalid node") else .[0] end |
      {server:.server,server_port:.server_port,username:(.username // ""),password:(.password // "")} |
      if (.server|type=="string" and test("^[^[:space:]/]+$")) and
         (.server_port|type=="number" and floor==. and .>=1 and .<=65535) and
         (.username|type=="string" and length<=255 and (test("[[:cntrl:]]")|not)) and
         (.password|type=="string" and length<=255 and (test("[[:cntrl:]]")|not)) and
         ((.username=="")==(.password==""))
      then . else error("invalid node") end' 2>/dev/null
}

socks5OutboundInputNode() {
    echo
    local id=$1 name server port user pass='' node connection core tags users
    local defaults='[]' userDefaults='[]' old temp routes route=null selected status editing=false
    socks5OutboundRead name '落地机名称:' 'Node name:' || return 1
    while true; do
        socks5OutboundRead server '地址（IPv4/IPv6/域名，或粘贴入站的单行 JSON）:' 'Address (IPv4/IPv6/domain, or paste inbound single-line JSON):' || return 1
        if [[ "$server" =~ ^[[:space:]]*\{ ]]; then
            if ! connection=$(socks5OutboundParseNode <<<"$server"); then
                socks5OutboundText '节点信息无效，请重新粘贴完整的单行 JSON' 'Invalid node; paste the complete single-line JSON again' >&2
                continue
            fi
            server=$(jq -r '.server' <<<"$connection") || return 1
            port=$(jq -r '.server_port' <<<"$connection") || return 1
            user=$(jq -r '.username' <<<"$connection") || return 1
            pass=$(jq -r '.password' <<<"$connection") || return 1
        else
            socks5OutboundRead port '端口:' 'Port:' || return 1
            socks5OutboundRead user '用户名（空=无认证）:' 'Username (blank=no authentication):' || return 1
            if [[ -n "$user" ]]; then
                local prompt
                prompt=$(socks5OutboundText '密码:' 'Password:')
                read -r -p "$prompt " pass || return 1
            fi
        fi
        break
    done
    [[ "$port" =~ ^[0-9]{1,5}$ ]] && ((10#$port >= 1 && 10#$port <= 65535)) || return 1
    port=$((10#$port))
    socks5OutboundChooseCore || return 1
    core=$socks5SelectedCore
    if [[ -n "$id" ]]; then
        socks5OutboundPaths
        temp=$(mktemp -d) || return 1
        socks5OutboundLoad "$temp" || {
            rm -rf "$temp"
            return 1
        }
        old=$(jq -ec --arg id "$id" '.nodes[]|select(.id==$id)' "$temp/outbounds.json") || {
            rm -rf "$temp"
            return 1
        }
        routes=$(jq -c --arg id "$id" '[.routes[] | select(.outbound_node==$id)]' "$temp/routes.json") || {
            rm -rf "$temp"
            return 1
        }
        rm -rf "$temp"
        case "$(jq 'length' <<<"$routes")" in
        0) ;;
        1) route=$(jq -c '.[0]' <<<"$routes") || return 1 ;;
        *)
            if selected=$(socks5OutboundChooseItem routes node "$id"); then
                selected=$(jq -er '.id' <<<"$selected") || return 1
                if [[ -n "$selected" ]]; then
                    route=$(jq -ec --arg id "$selected" '.[]|select(.id==$id)' <<<"$routes") || return 1
                fi
            else
                status=$?
                [[ "$status" == 2 ]] && return 0
                return 1
            fi
            ;;
        esac
        if [[ "$(jq -r '.inbound_core' <<<"$old")" == "$core" ]]; then
            defaults=$(jq -c '.inbound_tags' <<<"$old") || return 1
            userDefaults=$(jq -c '.user_refs' <<<"$old") || return 1
        fi
    fi
    tags=$(socks5OutboundChooseTags "$core" "$defaults") || return 1
    users=$(socks5OutboundChooseUsers "$core" "$tags" "$userDefaults") || return 1
    if [[ -n "$id" ]]; then
        editing=true
    else
        id="node-$(date +%s)-$RANDOM"
        route=$(socks5OutboundReadRoute "$core" "$id" "$tags" "$users" '' true) || return 1
    fi
    node=$(jq -n --arg id "$id" --arg name "$name" --arg server "$server" --arg core "$core" --argjson port "$port" \
        --arg user "$user" --arg pass "$pass" --argjson tags "$tags" --argjson users "$users" '
      {id:$id,name:$name,server:$server,server_port:$port,version:"5",username:$user,password:$pass,inbound_tags:$tags,inbound_core:$core,
       enabled:true}+$users') || return 1
    # Tags are derived from the stable node id.
    socks5OutboundTransaction socks5OutboundEditNode "$node" "$editing" "$route"
}

socks5OutboundEditNode() {
    local state=$1 node=$2 editing=${3:-false} route=${4:-null} old
    old=$(jq --arg id "$(jq -r '.id' <<<"$node")" 'first(.nodes[]|select(.id==$id)) // null' "$state/outbounds.json") || return 1
    [[ "$editing" == false || "$old" != null ]] || return 1
    if [[ "$old" != null ]]; then
        node=$(jq --argjson old "$old" '.enabled=$old.enabled' <<<"$node") || return 1
    fi
    local defaults core
    core=$(jq -r '.inbound_core' <<<"$node") || return 1
    defaults=$(jq -cn --argjson node "$node" '{routes:[$node+{core:$node.inbound_core}]}') || return 1
    socks5OutboundCheckUsers "$defaults" "$core" || return 1
    socks5OutboundSaveNode "$state" "$node" || return 1
    if [[ "$route" == null ]]; then
        return 0
    fi
    if [[ "$editing" == true ]]; then
        # Keep the selected rule's targets, priority and enabled state.
        jq -e --argjson route "$route" --argjson node "$node" \
            'any(.routes[]; .==$route and .outbound_node==$node.id)' "$state/routes.json" >/dev/null || {
            socks5OutboundText '分流规则已变更，请重新选择后保存' 'The route changed. Select it again before saving.' >&2
            return 1
        }
        route=$(jq -c --argjson node "$node" '
          .core=$node.inbound_core | .inbound_tags=$node.inbound_tags |
          .user_mode=$node.user_mode | .user_refs=$node.user_refs |
          (($node.inbound_tags|length)>0 or $node.user_mode=="selected") as $hasSource |
          if .scope=="all" then .
          elif $hasSource then .scope="match"
          else .scope="target_only" end' <<<"$route") || return 1
        if jq -e '.scope=="all" and .inbound_tags==[] and .user_mode=="all"' <<<"$route" >/dev/null; then
            socks5OutboundText '全部转发规则需要选择至少一个入站或账号' 'An all-traffic route requires at least one inbound or account' >&2
            return 1
        fi
    fi
    socks5OutboundSaveRoute "$state" "$route" "$editing"
}

socks5OutboundParseTargets() {
    local csv=$1 core=$2 item domains='[]' sets='[]' ips='[]' catalog
    socks5OutboundPaths
    while IFS= read -r item; do
        item=$(printf '%s' "$item" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        [[ -n "$item" ]] || continue
        case "$item" in
        geosite:* | rule-set:*)
            item=${item#*:}
            [[ "$item" =~ ^[a-zA-Z0-9_@.!-]+$ ]] || return 1
            sets=$(jq --arg item "$item" '.+[$item]|unique' <<<"$sets") || return 1
            ;;
        domain:* | full:* | regexp:* | keyword:*)
            domains=$(jq --arg item "$item" '.+[$item]|unique' <<<"$domains") || return 1
            ;;
        *:* | */*)
            ips=$(jq --arg item "$item" '.+[$item]|unique' <<<"$ips") || return 1
            ;;
        *)
            if [[ "$item" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
                ips=$(jq --arg item "$item" '.+[$item]|unique' <<<"$ips") || return 1
            elif [[ "$item" == *.* ]]; then
                domains=$(jq --arg item "$item" '.+[$item]|unique' <<<"$domains") || return 1
            else
                # Preserve the existing short geosite-name interaction, without hardcoded catalogs.
                catalog=$(getDLCGeositeName "$item" "$s5Root/$core" 2>/dev/null) || return 1
                [[ -n "$catalog" ]] || {
                    socks5OutboundText "规则集不存在，请使用 geosite:名称 或域名：$item" "Unknown rule set; use geosite:name or a domain: $item" >&2
                    return 1
                }
                sets=$(jq --arg item "$catalog" '.+[$item]|unique' <<<"$sets") || return 1
            fi
            ;;
        esac
    done < <(printf '%s\n' "$csv" | tr ',' '\n')
    jq -n --argjson domains "$domains" --argjson sets "$sets" --argjson ips "$ips" \
        '{domains:$domains,rule_sets:$sets,ip_cidrs:$ips}'
}

socks5OutboundInputRoute() {
    local id=$1 tags node route defaults temp selected status old='null' users userDefaults='[]' editing=false
    if selected=$(socks5OutboundChooseItem nodes enabled); then
        :
    else
        status=$?
        [[ "$status" == 2 ]] && return 0
        return 1
    fi
    node=$(jq -r '.id' <<<"$selected") || return 1
    socks5OutboundChooseCore || return 1
    socks5OutboundPaths
    temp=$(mktemp -d) || return 1
    socks5OutboundLoad "$temp" || {
        rm -rf "$temp"
        return 1
    }
    if [[ -n "$id" ]]; then
        old=$(jq -ec --arg id "$id" '.routes[]|select(.id==$id)' "$temp/routes.json") || {
            rm -rf "$temp"
            return 1
        }
        userDefaults=$(jq -c '.user_refs' <<<"$old") || {
            rm -rf "$temp"
            return 1
        }
    fi
    defaults=$(jq -er --arg id "$node" --arg core "$socks5SelectedCore" '
      first(.nodes[]|select(.id==$id and .enabled)) |
      if .==null then error("unknown node")
      elif .inbound_core==$core then ((.inbound_tags)|tojson) else "[]" end' "$temp/outbounds.json") || {
        rm -rf "$temp"
        return 1
    }
    if [[ "$old" == null ]]; then
        userDefaults=$(jq -c --arg id "$node" --arg core "$socks5SelectedCore" '
          first(.nodes[]|select(.id==$id)) |
          if .inbound_core==$core then .user_refs else [] end' "$temp/outbounds.json") || {
            rm -rf "$temp"
            return 1
        }
    fi
    rm -rf "$temp"
    if [[ "$old" != null && "$(jq -r '.core' <<<"$old")" == "$socks5SelectedCore" ]]; then
        defaults=$(jq -c '.inbound_tags' <<<"$old") || return 1
    elif [[ "$old" != null && "$userDefaults" != '[]' ]]; then
        echoContent yellow "$(socks5OutboundText '此规则含用户条件，修改核心前请先在原核心取消用户限制' 'This rule has user conditions; remove them in the original core before switching cores')"
        return 1
    fi
    tags=$(socks5OutboundChooseTags "$socks5SelectedCore" "$defaults") || return 1
    users=$(socks5OutboundChooseUsers "$socks5SelectedCore" "$tags" "$userDefaults") || return 1
    route=$(socks5OutboundReadRoute "$socks5SelectedCore" "$node" "$tags" "$users" "$id") || return 1
    if [[ -n "$id" ]]; then editing=true; fi
    socks5OutboundTransaction socks5OutboundSaveRoute "$route" "$editing"
}

socks5OutboundReadRoute() {
    local core=$1 node=$2 tags=$3 users=$4 id=$5 addingNode=${6:-false}
    local scope=target_only choice targets='' priority
    if jq -en --argjson tags "$tags" --argjson users "$users" \
        '($tags|length)>0 or $users.user_mode=="selected"' >/dev/null; then
        scope=match
    fi
    if [[ "$addingNode" == true ]]; then
        if [[ "$scope" == match ]]; then
            socks5OutboundRead choice '分流范围 [1=全部转发（默认）, 2=目标匹配, 0=仅添加落地机]:' \
                'Scope [1=all traffic (default), 2=match targets, 0=add node only]:' || return 1
            choice=${choice:-1}
        else
            socks5OutboundRead choice '分流范围 [2=目标匹配（默认）, 0=仅添加落地机]:' \
                'Scope [2=match targets (default), 0=add node only]:' || return 1
            choice=${choice:-2}
        fi
    elif [[ "$scope" == match ]]; then
        socks5OutboundRead choice '分流范围 [1=全部转发, 2=目标匹配]:' 'Scope [1=all traffic, 2=match targets]:' || return 1
    else choice=2; fi
    case "$choice" in
    1) [[ "$scope" == match ]] || return 1; scope=all ;;
    2) ;;
    0) [[ "$addingNode" == true ]] || return 1; printf '%s\n' null; return 0 ;;
    *) return 1 ;;
    esac
    if [[ "$scope" != all ]]; then
        socks5OutboundRead targets '域名/geosite:名称/IP/CIDR（逗号分隔）:' 'Domains/geosite:name/IP/CIDR (comma separated):' || return 1
        [[ -n "$targets" ]] || return 1
    fi
    socks5OutboundRead priority '优先级 [默认100，数字越小越优先]:' 'Priority [100; smaller first]:' || return 1
    priority=${priority:-100}
    [[ "$priority" =~ ^[0-9]{1,7}$ ]] || return 1
    priority=$((10#$priority))
    targets=$(socks5OutboundParseTargets "$targets" "$core") || return 1
    id=${id:-route-$(date +%s)-$RANDOM}
    jq -n --arg id "$id" --arg core "$core" --arg scope "$scope" \
        --argjson tags "$tags" --argjson target "$targets" --argjson users "$users" --arg node "$node" --argjson priority "$priority" '
      {id:$id,core:$core,scope:$scope,inbound_tags:$tags,outbound_node:$node,priority:$priority,enabled:true}+$target+$users'
}

socks5OutboundTestNode() (
    set -o pipefail
    umask 077
    socks5OutboundPaths
    local id=$1 temp node address result exitIP
    temp=$(mktemp -d) || return 1
    trap 'rm -rf "$temp"' EXIT
    socks5OutboundLoad "$temp" || return 1
    node=$(jq -ec --arg id "$id" '.nodes[]|select(.id==$id)' "$temp/outbounds.json") || return 1
    # curl config keeps credentials out of argv. Reject line breaks; quote config strings using jq.
    jq -e '[.server,.username,.password]|all(.[];test("[\\r\\n]")|not)' <<<"$node" >/dev/null || return 1
    address=$(jq -r '.server|if contains(":") then "["+.+"]" else . end' <<<"$node")
    jq -nr --arg addr "$address:$(jq -r .server_port <<<"$node")" --argjson node "$node" '
      "socks5-hostname = "+($addr|@json),
      (if $node.username!="" then "proxy-user = "+(($node.username+":"+$node.password)|@json) else empty end),
      "url = \"https://www.cloudflare.com/cdn-cgi/trace\"",
      "connect-timeout = 10","max-time = 15","silent","show-error","fail"' >"$temp/curl.conf" || return 1
    result=$(curl --config "$temp/curl.conf") || return 1
    exitIP=$(sed -n 's/^ip=//p' <<<"$result")
    [[ -n "$exitIP" ]] || return 1
    echoContent green "$(socks5OutboundText '出口 IP:' 'Exit IP:') $exitIP"
    echoContent green " ---> $(socks5OutboundText '节点测试完成' 'Node test completed')"
    echo
)

socks5OutboundRoutingMenu() {
    local choice
    socks5OutboundPaths
    while true; do
        echo
        echoContent skyBlue "$(socks5OutboundText ' ---> SOCKS5 出站' 'SOCKS5 outbound')"
        echo
        if socks5OutboundInstalled; then
            echoContent yellow "$(socks5OutboundText '1.添加落地机  2.查看配置  3.添加规则' '1.Add node  2.View configuration  3.Add route')"
            echoContent yellow "$(socks5OutboundText '4.节点管理    5.规则管理  6.更多操作' '4.Manage nodes  5.Manage routes  6.More actions')"
        else
            if [[ $? == 1 ]]; then
                echoContent yellow "$(socks5OutboundText '1.添加落地机' '1.Add node')"
            fi
            if [[ -d "$s5State" ]]; then
                echoContent yellow "$(socks5OutboundText '6.更多操作' '6.More actions')"
            fi
        fi
        echoContent yellow "$(socks5OutboundText '0.返回' '0.Back')"
        socks5OutboundRead choice '请选择:' 'Select:' || return 0
        case "$choice" in
        2 | 3 | 4 | 5) socks5OutboundRequireInstalled || continue ;;
        6) [[ -d "$s5State" ]] || continue ;;
        esac
        case "$choice" in
        1) socks5OutboundInputNode '' ;;
        2) socks5OutboundView ;;
        3) socks5OutboundInputRoute '' ;;
        4) socks5OutboundManage nodes ;;
        5) socks5OutboundManage routes ;;
        6) socks5OutboundMoreMenu ;;
        0 | '') return 0 ;;
        *)
            echoContent yellow "$(socks5OutboundText '编号无效，请重新输入' 'Invalid number; try again')"
            continue
            ;;
        esac
        [[ $? == 0 ]] || socks5OutboundText '操作未完成，现有配置已保留' 'Operation did not complete; existing configuration preserved' >&2
    done
}

# Keep generated routes current when other script menus change routing fragments.
socks5OutboundPrepareSingBoxMerged() (
    local config=$1 work=$2 candidate=${3:-} routes
    socks5OutboundPaths
    candidate=${candidate:-$s5SB}
    [[ -f "$s5State/outbounds.json" && -f "$s5State/routes.json" ]] || return 0
    routes=$(socks5OutboundReadRoutes "$s5State/routes.json") || return 1
    socks5OutboundCheckUsers "$routes" sing-box "$candidate" || return 1
    socks5OutboundBuild sing-box "$s5State" >"$work/sing-box-compiled.json" || return 1
    socks5OutboundJsonWrite "$work/sing-box-compiled.json" --slurpfile cfg "$config" \
        '.guard_tags=[$cfg[0].outbounds[]?|select(.type=="block")|.tag]' || return 1
    socks5OutboundNormalizeSingBox "$config" "$work/sing-box-compiled.json" "$work" "$candidate/00_socks5_guard.json"
)

socks5OutboundRefreshXray() {
    xrayRoutingApply keep false
}
# End SOCKS5 outbound implementation


# 卸载Socks5分流
removeSocks5Routing() {
    echoContent skyBlue "\n Function 1/1 : Uninstall SOCKS5 routing "
    echoContent red "\n=============================================================="

    echoContent yellow "1. Uninstall SOCKS5 outbound "
    echoContent yellow "2. Uninstall SOCKS5 inbound "
    echoContent yellow "3. Uninstall all "
    read -r -p " Select :" unInstallSocks5RoutingStatus
    if [[ "${unInstallSocks5RoutingStatus}" == "2" ]]; then
        if [[ ! -f /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json ]]; then
            echoContent red " ---> This SOCKS5 inbound is not installed"
            return 1
        fi
        commitSocks5Inbound remove || return 1
        readInstallType
        readInstallProtocolType
        echoContent green " ---> SOCKS5 inbound removed"
        return 0
    fi
    if [[ "${unInstallSocks5RoutingStatus}" == "3" && -f /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json ]]; then
        socks5OutboundTransaction socks5OutboundEmpty || return 1
        commitSocks5Inbound remove || return 1
        readInstallType
        readInstallProtocolType
        # Outbound was removed before inbound so an empty core is never restarted.
        return 0
    fi
    if [[ "${unInstallSocks5RoutingStatus}" == "1" || "${unInstallSocks5RoutingStatus}" == "3" ]]; then
        socks5OutboundTransaction socks5OutboundEmpty || return 1
        return 0
    else
        echoContent red " ---> Wrong selection"
        exit 0
    fi
}
# 初始化sing-box rule配置
initSingBoxRules() {
    local domainRules=[]
    local ruleSet=[]
    while read -r line; do
        local normalizedLine=
        normalizedLine=$(echo "${line}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        if isDomainFormat "${normalizedLine}"; then
            local escapedDomain=
            escapedDomain=${normalizedLine//./\\.}
            domainRules=$(echo "${domainRules}" | jq -r --arg reg ".*${escapedDomain}.*" '. += [$reg]')
        else
            local matchedRuleName
            matchedRuleName=$(getDLCGeositeName "${normalizedLine}" "/etc/v2ray-agent/sing-box")

            if [[ -n "${matchedRuleName}" ]]; then
                ruleSet=$(echo "${ruleSet}" | jq -r ". += [{\"tag\":\"${matchedRuleName}_$2\",\"type\":\"remote\",\"format\":\"binary\",\"url\":\"https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-${matchedRuleName}.srs\",\"http_client\":\"rule_set_http\"}]")
            else
                domainRules=$(echo "${domainRules}" | jq -r --arg reg "^([a-zA-Z0-9_-]+\\.)*${normalizedLine//./\\.}" '. += [$reg]')
            fi
        fi
    done < <(echo "$1" | tr ',' '\n' | grep -v '^$' | sort -n | uniq | paste -sd ',' | tr ',' '\n')
    echo "{ \"domainRules\":${domainRules},\"ruleSet\":${ruleSet}}"
}

# 设置sniff routing规则
setSniffRouting() {
    initSingBoxLocalDNSConfig

    cat <<EOF >"/etc/v2ray-agent/sing-box/conf/config/sniff.json"
{
    "route":{
        "default_domain_resolver": "local",
        "rules":[
          {
            "action": "sniff",
            "timeout": "1s"
          },
          {
            "protocol": "dns",
            "action": "hijack-dns"
          }
        ]
    }
}
EOF
}

# 设置sniff routing规则
setStrategyRouting() {
    local tag=$1
    local strategy=$2
    cat <<EOF >"/etc/v2ray-agent/sing-box/conf/config/strategy_${strategy}_${tag}.json"
{
    "route":{
        "rules":[
          {
            "inbound": "${tag}",
            "action": "resolve",
            "strategy": "${strategy}"
          }
        ]
    }
}
EOF
}
# socks5 出站
setVMessWSRoutingOutbounds() {
    read -r -p "Please enter the address of VMess+WS+TLS:" setVMessWSTLSAddress
    echoContent red "=============================================================="
    echoContent yellow "Input example:netflix,openai\n"
    read -r -p "Please enter the domain name according to the above example:" domainList

    if [[ -z ${domainList} ]]; then
        echoContent red " ---> Domain name cannot be empty"
        setVMessWSRoutingOutbounds
    fi

    if [[ -n "${setVMessWSTLSAddress}" ]]; then
        removeXrayOutbound VMess-out

        echo
        read -r -p "Please enter the port of VMess+WS+TLS:" setVMessWSTLSPort
        echo
        if [[ -z "${setVMessWSTLSPort}" ]]; then
            echoContent red " ---> Port cannot be empty"
        fi

        read -r -p "Please enter the UUID of VMess+WS+TLS:" setVMessWSTLSUUID
        echo
        if [[ -z "${setVMessWSTLSUUID}" ]]; then
            echoContent red " ---> UUID cannot be empty"
        fi

        read -r -p "Please enter the Path of VMess+WS+TLS:" setVMessWSTLSPath
        echo
        if [[ -z "${setVMessWSTLSPath}" ]]; then
            echoContent red " ---> The path cannot be empty"
        elif ! echo "${setVMessWSTLSPath}" | grep -q "/"; then
            setVMessWSTLSPath="/${setVMessWSTLSPath}"
        fi
        addXrayOutbound "VMess-out"
        addXrayRouting VMess-out outboundTag "${domainList}"
        reloadCore xray-rules || return 1
        echoContent green " ---> Added shunt successfully"
        exit 0
    fi
    echoContent red " ---> The address cannot be empty"
    setVMessWSRoutingOutbounds
}

# Remove VMess+WS+TLS shunt
removeVMessWSRouting() {

    removeXrayOutbound VMess-out
    unInstallRouting VMess-out outboundTag

    reloadCore
    echoContent green " ---> Uninstall successful"
}

# Restart core
reloadCore() {
    # An explicit list keeps staged SOCKS5 changes and rollback on the same cores.
    if [[ "${1:-}" == transaction && $# -gt 1 ]]; then
        shift
        local core
        for core in "$@"; do
            case "$core" in
            xray)
                handleXray stop transaction || return 1
                handleXray start transaction staged || return 1
                ;;
            sing-box)
                handleSingBox stop transaction || return 1
                handleSingBox start transaction staged || return 1
                ;;
            *) return 1 ;;
            esac
        done
        return 0
    fi
    readInstallType

    if [[ "${coreInstallType}" == "1" ]]; then
        local routingMode=keep
        if [[ "${1:-}" == rules || "${1:-}" == xray-rules ]]; then routingMode=rules; fi
        xrayRoutingApply "$routingMode" true || return 1
    fi
    if echo "${currentInstallProtocolType}" | grep -q ",20," || [[ "${coreInstallType}" == "2" || -n "${singBoxConfigPath}" ]]; then
        if [[ "${1:-}" == rules ]]; then removeSingBoxGlobalRouting "${singBoxConfigPath%/}" || return 1; fi
        handleSingBox stop "${1:-}" || return 1
        handleSingBox start "${1:-}" || return 1
    fi
}

# dns divert
dnsRouting() {

    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> Not installed, please use script to install"
        menu
        exit 0
    fi
    echoContent skyBlue "\nFunction 1/${totalProgress}: DNS offloading"
    echoContent red "\n=============================================================="
    echoContent yellow "# Notes"
    echoContent yellow "# Notes"

    echoContent yellow "1.Add"
    echoContent yellow "3.core management"
    read -r -p "Please select:" selectType

    case ${selectType} in
    1)
        setUnlockDNS
        ;;
    2)
        removeUnlockDNS
        ;;
    esac
}

# SNI reverse proxy offload
sniRouting() {

    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> Not installed, please use script to install"
        menu
        exit 0
    fi
    echoContent skyBlue "\nFunction 1/${totalProgress}: SNI reverse proxy offload"
    echoContent red "\n=============================================================="
    echoContent yellow "# Notes"
    echoContent yellow "# Notes"
    echoContent yellow "# Tutorial: https://www.v2ray-agent.com/archives/ba-he-yi-jiao-ben-yu-ming-fen-liu-jiao-cheng \n"

    echoContent yellow "1.Add"
    echoContent yellow "3.core management"
    read -r -p "Please select:" selectType

    case ${selectType} in
    1)
        setUnlockSNI
        ;;
    2)
        removeUnlockSNI
        ;;
    esac
}
# Set up SNI offloading
setUnlockSNI() {
    read -r -p "Please enter the SNI IP of the offload:" setSNIP
    if [[ -n ${setSNIP} ]]; then
        echoContent red "=============================================================="

        if [[ "${coreInstallType}" == 1 ]]; then
            echoContent yellow "Input example: netflix, disney, hulu"
            read -r -p " Enter domains following the example above :" xrayDomainList
            local hosts={}
            while read -r domain; do
                local matchedRuleValue
                matchedRuleValue=$(getDLCMatchedRuleValue "${domain}" "/etc/v2ray-agent/xray")
                hosts=$(echo "${hosts}" | jq -r --arg key "${matchedRuleValue}" --arg value "${setSNIP}" '. + {($key):$value}')
            done < <(echo "${xrayDomainList}" | tr ',' '\n')
            cat <<EOF >${configPath}11_dns.json
{
    "dns": {
        "hosts":${hosts},
        "servers": [
            "8.8.8.8",
            "1.1.1.1"
        ]
    }
}
EOF
        fi
        if [[ -n "${singBoxConfigPath}" ]]; then
            echoContent yellow " Example :www.netflix.com,www.google.com"
            read -r -p " Enter domains following the example above :" singboxDomainList
            addSingBoxDNSConfig "${setSNIP}" "${singboxDomainList}" "predefined"
        fi
        echoContent yellow " ---> SNI reverse proxy routing configured "
        reloadCore
    else
        echoContent red " ---> Domain name cannot be empty"
    fi
    exit 0
}

# 添加xray dns 配置
addXrayDNSConfig() {
    local ip=$1
    local domainList=$2
    local domains=[]
    while read -r line; do
        local matchedRuleValue
        matchedRuleValue=$(getDLCMatchedRuleValue "${line}" "/etc/v2ray-agent/xray")
        domains=$(echo "${domains}" | jq -r --arg rule "${matchedRuleValue}" '. += [$rule]')
    done < <(echo "${domainList}" | tr ',' '\n')

    if [[ "${coreInstallType}" == "1" ]]; then

        cat <<EOF >${configPath}11_dns.json
{
    "dns": {
        "servers": [
            {
                "address": "${ip}",
                "port": 53,
                "domains": ${domains},
                "skipFallback": true
            },
        "localhost"
        ]
    }
}
EOF
    fi
}

# 添加sing-box dns配置
addSingBoxDNSConfig() {
    local ip=$1
    local domainList=$2
    local actionType=$3

    local rules=
    rules=$(initSingBoxRules "${domainList}" "dns")
    # domain精确匹配规则
    local domainRules=
    domainRules=$(echo "${rules}" | jq .domainRules)

    # ruleSet规则集
    local ruleSet=
    ruleSet=$(echo "${rules}" | jq .ruleSet)

    # ruleSet规则tag
    local ruleSetTag=[]
    if [[ "$(echo "${ruleSet}" | jq '.|length')" != "0" ]]; then
        ruleSetTag=$(echo "${ruleSet}" | jq '.|map(.tag)')
    fi
    if [[ -n "${singBoxConfigPath}" ]]; then
        if [[ "${actionType}" == "predefined" ]]; then
            local predefined={}
            while read -r line; do
                predefined=$(echo "${predefined}" | jq ".\"${line}\"=\"${ip}\"")
            done < <(echo "${domainList}" | tr ',' '\n' | grep -v '^$' | sort -n | uniq | paste -sd ',' | tr ',' '\n')

            cat <<EOF >"${singBoxConfigPath}dns.json"
{
  "dns": {
    "servers": [
        {
            "tag": "local",
            "type": "local"
        },
        {
            "tag": "hosts",
            "type": "hosts",
            "predefined": ${predefined}
        }
    ],
    "rules": [
        {
            "domain_regex":${domainRules},
            "server":"hosts"
        }
    ]
  }
}
EOF
        else
            cat <<EOF >"${singBoxConfigPath}dns.json"
{
  "dns": {
    "servers": [
      {
        "tag": "local",
        "type": "local"
      },
      {
        "tag": "dnsRouting",
        "type": "udp",
        "server": "${ip}"
      }
    ],
    "rules": [
      {
        "rule_set": ${ruleSetTag},
        "domain_regex": ${domainRules},
        "server":"dnsRouting"
      }
    ]
  },
  "route":{
    "rule_set":${ruleSet}
  }
}
EOF
        fi
    fi
}
# Set dns
setUnlockDNS() {
    read -r -p "Please enter the diverted DNS:" setDNS
    if [[ -n ${setDNS} ]]; then
        echoContent red "=============================================================="
        echoContent yellow "Input example: netflix, disney, hulu"
        read -r -p "Please enter the domain name according to the above example:" domainList

        if [[ "${coreInstallType}" == "1" ]]; then
            addXrayDNSConfig "${setDNS}" "${domainList}"
        fi

        if [[ -n "${singBoxConfigPath}" ]]; then
            addSingBoxOutbound 01_direct_outbound
            addSingBoxDNSConfig "${setDNS}" "${domainList}"
        fi

        reloadCore

        echoContent yellow "\n ---> If you still can't watch, you can try the following two solutions"
        echoContent yellow "1.Restart vps"
        echoContent yellow "2.After uninstalling dns unlocking, modify the local [/etc/resolv.conf] DNS settings and restart vps\n"
    else
        echoContent red " ---> dns cannot be empty"
    fi
    exit 0
}

# Remove DNS offloading
removeUnlockDNS() {
    if [[ "${coreInstallType}" == "1" && -f "${configPath}11_dns.json" ]]; then
        cat <<EOF >${configPath}11_dns.json
{
	"dns": {
		"servers": [
			"localhost"
		]
	}
}
EOF
    fi

    if [[ -n "${singBoxConfigPath}" && -f "${singBoxConfigPath}dns.json" ]]; then
        cat <<EOF >${singBoxConfigPath}dns.json
{
    "dns": {
        "servers":[
            {
                "tag":"local",
                "type":"local"
            }
        ]
    }
}
EOF
    fi

    reloadCore

    echoContent green " ---> Uninstall successful"

    exit 0
}

# Remove SNI shunt
removeUnlockSNI() {
    if [[ "${coreInstallType}" == 1 ]]; then
        cat <<EOF >${configPath}11_dns.json
{
    "dns": {
        "servers": [
            "localhost"
        ]
    }
}
EOF
    fi

    if [[ -n "${singBoxConfigPath}" && -f "${singBoxConfigPath}dns.json" ]]; then
        cat <<EOF >${singBoxConfigPath}dns.json
{
    "dns": {
        "servers":[
            {
                "tag":"local",
                "type":"local"
            }
        ]
    }
}
EOF
    fi

    reloadCore
    echoContent green " ---> Uninstall successful"

    exit 0
}

# sing-box 个性化安装
customSingBoxInstall() {
    echoContent skyBlue "\n========================Personalized installation================== =========="
    echoContent yellow "0.VLESS+Vision+TCP"
    echoContent yellow "1.VLESS+TLS+WS[CDN]"
    echoContent yellow "6.Hysteria2"
    echoContent yellow "5.VLESS+TLS+gRPC[CDN]"
    echoContent yellow "7.VLESS+Reality+uTLS+Vision[recommended]"
    echoContent yellow "7.VLESS+Reality+Vision"
    echoContent yellow "8.VLESS+Reality+gRPC"
    echoContent yellow "9.Tuic"
    echoContent yellow "10.Naive"
    echoContent yellow "11.VMess+TLS+HTTPUpgrade"
    echoContent yellow "13.anytls"

    read -r -p "Please select [multiple selection], [for example: 123]:" selectCustomInstallType
    echoContent skyBlue "--------------------------------------------------------------"
    if echo "${selectCustomInstallType}" | grep -q "，"; then
        echoContent red " ---> cannot be empty"
        exit 0
    fi
    if [[ "${selectCustomInstallType}" != "10" ]] && [[ "${selectCustomInstallType}" != "11" ]] && [[ "${selectCustomInstallType}" != "13" ]] && ((${#selectCustomInstallType} >= 2)) && ! echo "${selectCustomInstallType}" | grep -q ","; then
        echoContent red " ---> Separate multiple selections with commas "
        exit 0
    fi
    if [[ "${selectCustomInstallType: -1}" != "," ]]; then
        selectCustomInstallType="${selectCustomInstallType},"
    fi
    if [[ "${selectCustomInstallType:0:1}" != "," ]]; then
        selectCustomInstallType=",${selectCustomInstallType},"
    fi

    if [[ "${selectCustomInstallType//,/}" =~ ^[0-9]+$ ]]; then
        readLastInstallationConfig
        unInstallSubscribe || return 1
        totalProgress=9
        installTools 1 || return 1
        # Apply for tls
        if echo "${selectCustomInstallType}" | grep -q -E ",0,|,1,|,3,|,4,|,6,|,9,|,10,|,11,|,13,"; then
            initTLSNginxConfig 2 || return 1
            installTLS 3 || return 1
            handleNginx stop || return 1
        fi

        installSingBox 4 || return 1
        installSingBoxService 5 || return 1
        handleNginx stop || return 1
        reinstallCoreConfig sing-box custom 6 start || return 1
        installCronTLS 7
        # 生成账号
        checkGFWStatue 8
        showAccounts 9
    else
        echoContent red " ---> Input is illegal"
        customSingBoxInstall
    fi
}

# 一键无域名Xray-core Reality
installXrayReality() {
    selectCustomInstallType=",7,"
    readLastInstallationConfig
    unInstallSubscribe || return 1
    totalProgress=6
    installTools 1 || return 1

    handleNginx stop || return 1

    # 安装Xray
    installXray 2 false || return 1
    installXrayService 3 || return 1
    reinstallCoreConfig xray custom 4 skip || return 1
    # 生成账号
    checkGFWStatue 5
    showAccounts 6
}
# 一键无域名sing-box Reality
installSingBoxReality() {

    selectCustomInstallType=",7,"
    readLastInstallationConfig
    unInstallSubscribe || return 1
    totalProgress=6
    installTools 1 || return 1

    installSingBox 2 || return 1
    installSingBoxService 3 || return 1
    handleNginx stop || return 1
    reinstallCoreConfig sing-box custom 4 skip || return 1
    # 生成账号
    checkGFWStatue 5
    showAccounts 6
}
# Xray-core personalized installation
customXrayInstall() {
    echoContent skyBlue "\n========================Personalized installation================== =========="
    echoContent yellow "VLESS is prefixed and 0 is installed by default. If you only need to install 0, just select 0"
    echoContent yellow "0.VLESS+TLS_Vision+TCP[recommended]"
    echoContent yellow "1.VLESS+TLS+WS[CDN]"
    echoContent yellow "6.Hysteria2"
    #    echoContent yellow "2.Trojan+TLS+gRPC[仅CDN推荐]"
    echoContent yellow "5.VLESS+TLS+gRPC[CDN]"
    echoContent yellow "7.VLESS+Reality+uTLS+Vision[recommended]"
    #    echoContent yellow "5.VLESS+TLS+gRPC[仅CDN推荐]"
    echoContent yellow "7.VLESS+Reality+uTLS+Vision[ Recommended ]"
    # echoContent yellow "8.VLESS+Reality+gRPC"
    echoContent yellow "12.VLESS+REALITY+XHTTP"
    echoContent yellow "14.VLESS+XHTTP+TLS[CDN supported, Random port, No need for Nginx]"
    read -r -p "Please select [multiple selection], [for example: 123]:" selectCustomInstallType
    echoContent skyBlue "--------------------------------------------------------------"
    if echo "${selectCustomInstallType}" | grep -q "，"; then
        echoContent red " ---> cannot be empty"
        exit 0
    fi
    if [[ "${selectCustomInstallType}" != "12" && "${selectCustomInstallType}" != "14" ]] && ((${#selectCustomInstallType} >= 2)) && ! echo "${selectCustomInstallType}" | grep -q ","; then
        echoContent red " ---> Separate multiple selections with commas "
        exit 0
    fi
    selectCustomInstallType=$(normalizeXrayInstallSelection "${selectCustomInstallType}")
    if [[ "${selectCustomInstallType//,/}" =~ ^[0-9]+$ ]]; then
        readLastInstallationConfig
        unInstallSubscribe || return 1
        # checkBTPanel
        # check1Panel
        totalProgress=12
        installTools 1 || return 1
        if [[ -n "${btDomain}" ]]; then
            echoContent skyBlue "\nProgress 3/${totalProgress}: Pagoda panel detected, skip applying for TLS"
            handleXray stop
            if xraySelectionNeedsCustomPort "${selectCustomInstallType}"; then
                customPortFunction || return 1
            fi
        else
            # Apply for tls
            if xraySelectionNeedsCertificate "${selectCustomInstallType}"; then
                initTLSNginxConfig 2 || return 1
                handleXray stop
                installTLS 3 || return 1
            else
                echoContent skyBlue "\n Progress 2/${totalProgress} : Detected installation of only Reality, Skip TLS certificate step "
            fi
        fi

        handleNginx stop || return 1
        # 随机path
        if echo "${selectCustomInstallType}" | grep -qE ",1,|,2,|,3,|,5,|,12,|,14,"; then
            randomPathFunction 4
        fi
        if [[ -n "${btDomain}" ]]; then
            echoContent skyBlue "\nProgress 6/${totalProgress}: Pagoda panel detected, skipping disguised website"
        elif ! xraySelectionNeedsNginx "${selectCustomInstallType}"; then
            echoContent skyBlue "\nProgress 6/${totalProgress}: Selected protocols do not require Nginx, skipping disguised website"
        else
            nginxBlog 6
        fi
        local nginxMode=skip
        if xraySelectionNeedsNginx "${selectCustomInstallType}"; then
            updateRedirectNginxConf
            nginxMode=start
        fi

        # Install Xray
        installXray 7 false || return 1
        installXrayService 8 || return 1
        reinstallCoreConfig xray custom 9 "$nginxMode" || return 1
        if xraySelectionNeedsCertificate "${selectCustomInstallType}"; then
            installCronTLS 10
        fi
        # Generate account
        checkGFWStatue 11
        showAccounts 12
    else
        echoContent red " ---> Input is illegal"
        customXrayInstall
    fi
}

# Select core installation---v2ray-core, xray-core
selectCoreInstall() {
    echoContent skyBlue "\nFunction 1/${totalProgress}: Select core installation"
    echoContent red "\n=============================================================="
    echoContent yellow "1.Xray-core"
    echoContent yellow "2.sing-box"
    echoContent red "=============================================================="
    read -r -p "Please select:" selectCoreType
    case ${selectCoreType} in
    1)
        if [[ "${selectInstallType}" == "1" ]]; then
            xrayCoreInstall
        elif [[ "${selectInstallType}" == "2" ]]; then
            customXrayInstall
        elif [[ "${selectInstallType}" == "3" ]]; then
            installXrayReality
        fi
        ;;
    2)
        if [[ "${selectInstallType}" == "1" ]]; then
            singBoxInstall
        elif [[ "${selectInstallType}" == "2" ]]; then
            customSingBoxInstall
        elif [[ "${selectInstallType}" == "3" ]]; then
            installSingBoxReality
        fi
        ;;
    *)
        echoContent red ' ---> Wrong selection, select again'
        selectCoreInstall
        ;;
    esac
}

# xray-core installation
xrayCoreInstall() {
    readLastInstallationConfig
    unInstallSubscribe || return 1
    # checkBTPanel
    # check1Panel
    selectCustomInstallType=
    totalProgress=12
    installTools 2 || return 1
    if [[ -n "${btDomain}" ]]; then
        echoContent skyBlue "\nProgress 3/${totalProgress}: Pagoda panel detected, skip applying for TLS"
        handleXray stop
        customPortFunction || return 1
    else
        # Apply for tls
        initTLSNginxConfig 3 || return 1
        handleXray stop
        installTLS 4 || return 1
    fi

    handleNginx stop || return 1
    randomPathFunction 5

    # Install Xray
    installXray 6 false || return 1
    installXrayService 7 || return 1
    if [[ -n "${btDomain}" ]]; then
        echoContent skyBlue "\nProgress 11/${totalProgress}: Pagoda panel detected, skipping disguised website"
    else
        nginxBlog 10
    fi
    updateRedirectNginxConf

    reinstallCoreConfig xray all 8 start || return 1
    installCronTLS 9
    # 生成账号
    checkGFWStatue 11
    showAccounts 12
}

# sing-box 全部安装
singBoxInstall() {
    readLastInstallationConfig
    unInstallSubscribe || return 1
    # checkBTPanel
    # check1Panel
    selectCustomInstallType=
    totalProgress=8
    installTools 2 || return 1
    if [[ -n "${btDomain}" ]]; then
        echoContent skyBlue "\nProgress 3/${totalProgress}: Pagoda panel detected, skip applying for TLS"
        handleXray stop
        customPortFunction || return 1
    else
        # 申请tls
        initTLSNginxConfig 3 || return 1
        handleXray stop
        installTLS 4 || return 1
    fi

    handleNginx stop || return 1

    installSingBox 5 || return 1
    installSingBoxService 6 || return 1
    reinstallCoreConfig sing-box all 7 start || return 1
    installCronTLS 8
    # 生成账号
    showAccounts 9
}

# Core Management
coreVersionManageMenu() {

    if [[ -z "${coreInstallType}" ]]; then
        echoContent red "\n >The installation directory is not detected, please execute the script to install the content"
        menu
        exit 0
    fi
    echoContent skyBlue "\n Function 1/1 : Select a core "
    echoContent red "\n=============================================================="
    echoContent yellow "1.Xray-core"
    echoContent yellow "2.sing-box"
    echoContent red "=============================================================="
    read -r -p " Enter :" selectCore

    if [[ "${selectCore}" == "1" ]]; then
        xrayVersionManageMenu 1
    elif [[ "${selectCore}" == "2" ]]; then
        singBoxVersionManageMenu 1
    fi
}
# Scheduled task check
cronFunction() {
    if [[ "${cronName}" == "RenewTLS" ]]; then
        renewalTLS
        exit 0
    elif [[ "${cronName}" == "UpdateGeo" ]]; then
        updateGeoSite >>/etc/v2ray-agent/crontab_updateGeoSite.log
        echoContent green " ---> geo update date: $(date "+%F %H:%M:%S")" >>/etc/v2ray-agent/crontab_updateGeoSite.log
        exit 0
    fi
}
#Account management
manageAccount() {
    if [[ "${currentInstallProtocolType}" == ",20," ]]; then
        echoContent yellow " ---> Only SOCKS5 inbound is installed; use the SOCKS5 inbound menu"
        return 1
    fi
    echoContent skyBlue "\nFunction 1/${totalProgress}: Account Management"
    if [[ -z "${configPath}" ]]; then
        echoContent red " ---> not installed"
        exit 0
    fi

    echoContent red "\n=============================================================="
    echoContent yellow "# You can customize email and uuid when adding a single user"
    echoContent yellow "# If Hysteria or Tuic is installed, the account will be added to the corresponding type at the same time\n"
    echoContent yellow "1.Check account"
    echoContent yellow "2.View subscription"
    echoContent yellow "3.Add subscription"
    echoContent yellow "4.Add user"
    echoContent yellow "5.Delete user"
    echoContent yellow "6.Generate/update subscriptions (all users)"
    echoContent red "=============================================================="
    read -r -p "Please enter:" manageAccountStatus
    if [[ "${manageAccountStatus}" == "1" ]]; then
        viewAccountsByUser
    elif [[ "${manageAccountStatus}" == "2" ]]; then
        viewSubscriptionByUser
    elif [[ "${manageAccountStatus}" == "3" ]]; then
        addSubscribeMenu 1
    elif [[ "${manageAccountStatus}" == "4" ]]; then
        addUser
    elif [[ "${manageAccountStatus}" == "5" ]]; then
        removeUser
    elif [[ "${manageAccountStatus}" == "6" ]]; then
        subscribe
    else
        echoContent red " ---> Wrong selection"
    fi
}

# 安装订阅
installSubscribe() {
    readNginxSubscribe
    local nginxSubscribeListen=
    local nginxSubscribeSSL=
    local serverName=
    local SSLType=
    local listenIPv6=
    if [[ -z "${subscribePort}" ]]; then

        nginxVersion=$(nginx -v 2>&1)

        if echo "${nginxVersion}" | grep -q "not found" || [[ -z "${nginxVersion}" ]]; then
            echoContent yellow " Not detected: nginx, Subscription service is unavailable \n"
            read -r -p " Install [y/n]?" installNginxStatus
            if [[ "${installNginxStatus}" == "y" ]]; then
                installNginxTools || return 1
            else
                echoContent red " ---> Cancel installation nginx\n"
                exit 0
            fi
        fi
        echoContent yellow " Configure subscriptions , Enter the subscription port \n"

        mapfile -t result < <(initSingBoxPort "${subscribePort}")
        echo
        echoContent yellow " ---> Configure the subscription cover website \n"
        nginxBlog
        echo
        local httpSubscribeStatus=

        if ! echo "${selectCustomInstallType}" | grep -qE ",0,|,1,|,2,|,3,|,4,|,5,|,6,|,9,|,10,|,11,|,13,|,14," && ! echo "${currentInstallProtocolType}" | grep -qE ",0,|,1,|,2,|,3,|,4,|,5,|,6,|,9,|,10,|,11,|,13,|14," && [[ -z "${domain}" ]]; then
            httpSubscribeStatus=true
        fi

        if [[ "${httpSubscribeStatus}" == "true" ]]; then

            echoContent yellow " Not found: tls certificate , Using an unencrypted subscription , Your ISP may intercept it , Be aware of the risks ."
            echo
            read -r -p " Use http subscription [y/n]?" addNginxSubscribeStatus
            echo
            if [[ "${addNginxSubscribeStatus}" != "y" ]]; then
                echoContent yellow " ---> Exit installation "
                exit
            fi
        else
            local subscribeServerName=
            if [[ -n "${currentHost}" ]]; then
                subscribeServerName="${currentHost}"
            else
                subscribeServerName="${domain}"
            fi

            SSLType="ssl"
            serverName="server_name ${subscribeServerName};"
            nginxSubscribeSSL="ssl_certificate /etc/v2ray-agent/tls/${subscribeServerName}.crt;ssl_certificate_key /etc/v2ray-agent/tls/${subscribeServerName}.key;"
        fi
        if [[ -n "$(curl --connect-timeout 2 -s -6 http://www.cloudflare.com/cdn-cgi/trace | grep "ip" | cut -d "=" -f 2)" ]]; then
            listenIPv6="listen [::]:${result[-1]} ${SSLType};"
        fi
        if echo "${nginxVersion}" | grep -q "1.25" && [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $3}') -gt 0 ]] || [[ $(echo "${nginxVersion}" | awk -F "[.]" '{print $2}') -gt 25 ]]; then
            nginxSubscribeListen="listen ${result[-1]} ${SSLType} so_keepalive=on;http2 on;${listenIPv6}"
        else
            nginxSubscribeListen="listen ${result[-1]} ${SSLType} so_keepalive=on;${listenIPv6}"
        fi

        cat <<EOF >${nginxConfigPath}subscribe.conf
server {
    ${nginxSubscribeListen}
    ${serverName}
    ${nginxSubscribeSSL}
    ssl_protocols              TLSv1.2 TLSv1.3;
    ssl_ciphers                TLS13_AES_128_GCM_SHA256:TLS13_AES_256_GCM_SHA384:TLS13_CHACHA20_POLY1305_SHA256:ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305;
    ssl_prefer_server_ciphers  on;

    resolver                   1.1.1.1 valid=60s;
    resolver_timeout           2s;
    client_max_body_size 100m;
    root ${nginxStaticPath};
    location ~ ^/s/(clashMeta|default|clashMetaProfiles|sing-box|sing-box_profiles)/(.*) {
        default_type 'text/plain; charset=utf-8';
        alias /etc/v2ray-agent/subscribe/\$1/\$2;
    }
    location / {
    }
}
EOF
        bootStartup nginx
        handleNginx stop
        handleNginx start
    fi
    if ! isNginxRunning; then
        handleNginx start
    fi
}
# 卸载订阅
unInstallSubscribe() {
    local subscribeConfig="${nginxConfigPath}subscribe.conf"
    local resetRealityTarget=false
    # Read the listener before deleting it; cached subscription values may be stale.
    if [[ -f "${subscribeConfig}" && -n "${realityServerName}" && -n "${realityDomainPort}" ]]; then
        if awk -v host="${realityServerName}" -v targetPort="${realityDomainPort}" '
            { sub(/#.*/, ""); config = config " " $0 }
            END {
                count = split(config, directives, ";")
                for (d = 1; d <= count; d++) {
                    n = split(directives[d], fields, /[[:space:]]+/)
                    for (i = 1; i <= n; i++) {
                        if (fields[i] == "server_name") {
                            for (j = i + 1; j <= n; j++)
                                if (fields[j] == host) matchedHost = 1
                        }
                        if (fields[i] == "listen") {
                            port = fields[i + 1]
                            sub(/^.*:/, "", port)
                            for (j = i + 2; j <= n; j++)
                                if (fields[j] == "ssl" && port == targetPort) matchedPort = 1
                        }
                    }
                }
                exit !(matchedHost && matchedPort)
            }
        ' "${subscribeConfig}"; then
            resetRealityTarget=true
        fi
    fi
    rm -f "${subscribeConfig}" || return 1
    subscribePort=
    subscribeDomain=
    subscribeType=
    if [[ "${resetRealityTarget}" == true ]]; then
        realityServerName=
        realityDomainPort=
        realityDestDomain=
    fi
    return 0
}

#Add subscription
addSubscribeMenu() {
    echoContent skyBlue "\n====================== Add other machine subscriptions==================== ==="
    echoContent yellow "1.Add"
    echoContent yellow "2.Remove"
    echoContent red "=============================================================="
    read -r -p "Please select:" addSubscribeStatus
    if [[ "${addSubscribeStatus}" == "1" ]]; then
        addOtherSubscribe
    elif [[ "${addSubscribeStatus}" == "2" ]]; then
        if [[ ! -f "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl" ]]; then
            echoContent green " ---> No other subscriptions installed "
            exit 0
        fi
        grep -v '^$' "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl" | awk '{print NR""":"$0}'
        read -r -p " Select the subscription number to delete [ Delete one entry at a time ]:" delSubscribeIndex
        if [[ -z "${delSubscribeIndex}" ]]; then
            echoContent green " ---> Cannot be empty "
            exit 0
        fi

        sed -i "$((delSubscribeIndex))d" "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl" >/dev/null 2>&1

        echoContent green " ---> Other machine subscriptions were deleted successfully"
        subscribe
    fi
}
# Add other machines to clashMeta subscription
addOtherSubscribe() {
    echoContent yellow "#Notes:"
    echoContent yellow "Please read the following article carefully: https://www.v2ray-agent.com/archives/1681804748677"
    echoContent skyBlue "Input example: www.v2ray-agent.com:443:vps1\n"
    read -r -p "Please enter the domain name, port and machine alias:" remoteSubscribeUrl
    if [[ -z "${remoteSubscribeUrl}" ]]; then
        echoContent red " ---> cannot be empty"
        addOtherSubscribe
    elif ! echo "${remoteSubscribeUrl}" | grep -q ":"; then
        echoContent red " ---> Rule is illegal"
    else

        if [[ -f "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl" ]] && grep -q "${remoteSubscribeUrl}" /etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl; then
            echoContent red " ---> This subscription has already been added "
            exit 0
        fi
        echo
        read -r -p " Is this HTTP subscription ?[y/n]" httpSubscribeStatus
        if [[ "${httpSubscribeStatus}" == "y" ]]; then
            remoteSubscribeUrl="${remoteSubscribeUrl}:http"
        fi
        echo "${remoteSubscribeUrl}" >>/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl
        subscribe
    fi
}
# clashMeta configuration file
clashMetaConfig() {
    local url=$1
    local id=$2
    local publishPath=${3:-/etc/v2ray-agent/subscribe}
    cat <<EOF >"${publishPath}/clashMetaProfiles/${id}"
log-level: debug
mode: rule
ipv6: true
mixed-port: 7890
allow-lan: true
bind-address: "*"
lan-allowed-ips:
  - 0.0.0.0/0
  - ::/0
find-process-mode: strict
external-controller: 0.0.0.0:9090

geox-url:
  geoip: "https://fastly.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/geoip.dat"
  geosite: "https://fastly.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/geosite.dat"
  mmdb: "https://fastly.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/geoip.metadb"
geo-auto-update: true
geo-update-interval: 24

external-controller-cors:
  allow-private-network: true

profile:
  store-selected: true
  store-fake-ip: true

sniffer:
  enable: true
  override-destination: false
  sniff:
    QUIC:
      ports: [ 443 ]
    TLS:
      ports: [ 443 ]
    HTTP:
      ports: [80]


dns:
  enable: true
  prefer-h3: false
  listen: 0.0.0.0:1053
  ipv6: true
  enhanced-mode: fake-ip
  fake-ip-range: 198.18.0.1/16
  fake-ip-filter:
    - '*.lan'
    - '*.local'
    - 'dns.google'
    - "localhost.ptlogin2.qq.com"
  use-hosts: true
  nameserver:
    - https://1.1.1.1/dns-query
    - https://8.8.8.8/dns-query
    - 1.1.1.1
    - 8.8.8.8
  proxy-server-nameserver:
    - https://223.5.5.5/dns-query
    - https://1.12.12.12/dns-query
  nameserver-policy:
    "geosite:cn,private":
      - https://doh.pub/dns-query
      - https://dns.alidns.com/dns-query

proxy-providers:
  ${subscribeSalt}_provider:
    type: http
    path: ./${subscribeSalt}_provider.yaml
    url: ${url}
    interval: 3600
    proxy: DIRECT
    health-check:
      enable: true
      url: https://cp.cloudflare.com/generate_204
      interval: 300

proxy-groups:
  - name: 手动切换
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies: null
  - name: 自动选择
    type: url-test
    url: https://cp.cloudflare.com/generate_204
    interval: 36000
    tolerance: 50
    use:
      - ${subscribeSalt}_provider
    proxies: null

  - name: 全球代理
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择

  - name: 流媒体
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择
      - DIRECT
  - name: DNS_Proxy
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 自动选择
      - 手动切换
      - DIRECT

  - name: Telegram
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择
  - name: Google
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择
      - DIRECT
  - name: YouTube
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择
  - name: Netflix
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 流媒体
      - 手动切换
      - 自动选择
  - name: Spotify
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 流媒体
      - 手动切换
      - 自动选择
      - DIRECT
  - name: HBO
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 流媒体
      - 手动切换
      - 自动选择
  - name: Bing
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择


  - name: OpenAI
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择

  - name: ClaudeAI
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择

  - name: Disney
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 流媒体
      - 手动切换
      - 自动选择
  - name: GitHub
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - 手动切换
      - 自动选择
      - DIRECT

  - name: 国内媒体
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - DIRECT
  - name: 本地直连
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - DIRECT
      - 自动选择
  - name: 漏网之鱼
    type: select
    use:
      - ${subscribeSalt}_provider
    proxies:
      - DIRECT
      - 手动切换
      - 自动选择
rule-providers:
  lan:
    type: http
    behavior: classical
    interval: 86400
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Lan/Lan.yaml
    path: ./Rules/lan.yaml
  reject:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/reject.txt
    path: ./ruleset/reject.yaml
    interval: 86400
  proxy:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/proxy.txt
    path: ./ruleset/proxy.yaml
    interval: 86400
  direct:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/direct.txt
    path: ./ruleset/direct.yaml
    interval: 86400
  private:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/private.txt
    path: ./ruleset/private.yaml
    interval: 86400
  gfw:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/gfw.txt
    path: ./ruleset/gfw.yaml
    interval: 86400
  greatfire:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/greatfire.txt
    path: ./ruleset/greatfire.yaml
    interval: 86400
  tld-not-cn:
    type: http
    behavior: domain
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/tld-not-cn.txt
    path: ./ruleset/tld-not-cn.yaml
    interval: 86400
  telegramcidr:
    type: http
    behavior: ipcidr
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/telegramcidr.txt
    path: ./ruleset/telegramcidr.yaml
    interval: 86400
  applications:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/Loyalsoldier/clash-rules/release/applications.txt
    path: ./ruleset/applications.yaml
    interval: 86400
  Disney:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Disney/Disney.yaml
    path: ./ruleset/disney.yaml
    interval: 86400
  Netflix:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Netflix/Netflix.yaml
    path: ./ruleset/netflix.yaml
    interval: 86400
  YouTube:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/YouTube/YouTube.yaml
    path: ./ruleset/youtube.yaml
    interval: 86400
  HBO:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/HBO/HBO.yaml
    path: ./ruleset/hbo.yaml
    interval: 86400
  OpenAI:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/OpenAI/OpenAI.yaml
    path: ./ruleset/openai.yaml
    interval: 86400
  ClaudeAI:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Claude/Claude.yaml
    path: ./ruleset/claudeai.yaml
    interval: 86400
  Bing:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Bing/Bing.yaml
    path: ./ruleset/bing.yaml
    interval: 86400
  Google:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Google/Google.yaml
    path: ./ruleset/google.yaml
    interval: 86400
  GitHub:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/GitHub/GitHub.yaml
    path: ./ruleset/github.yaml
    interval: 86400
  Spotify:
    type: http
    behavior: classical
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/Spotify/Spotify.yaml
    path: ./ruleset/spotify.yaml
    interval: 86400
  ChinaMaxDomain:
    type: http
    behavior: domain
    interval: 86400
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/ChinaMax/ChinaMax_Domain.yaml
    path: ./Rules/ChinaMaxDomain.yaml
  ChinaMaxIPNoIPv6:
    type: http
    behavior: ipcidr
    interval: 86400
    url: https://gh-proxy.com/https://raw.githubusercontent.com/blackmatrix7/ios_rule_script/master/rule/Clash/ChinaMax/ChinaMax_IP_No_IPv6.yaml
    path: ./Rules/ChinaMaxIPNoIPv6.yaml
rules:
  - RULE-SET,YouTube,YouTube,no-resolve
  - RULE-SET,Google,Google,no-resolve
  - RULE-SET,GitHub,GitHub
  - RULE-SET,telegramcidr,Telegram,no-resolve
  - RULE-SET,Spotify,Spotify,no-resolve
  - RULE-SET,Netflix,Netflix
  - RULE-SET,HBO,HBO
  - RULE-SET,Bing,Bing
  - RULE-SET,OpenAI,OpenAI
  - RULE-SET,ClaudeAI,ClaudeAI
  - RULE-SET,Disney,Disney
  - RULE-SET,proxy,全球代理
  - RULE-SET,gfw,全球代理
  - RULE-SET,applications,本地直连
  - RULE-SET,ChinaMaxDomain,本地直连
  - RULE-SET,ChinaMaxIPNoIPv6,本地直连,no-resolve
  - RULE-SET,lan,本地直连,no-resolve
  - GEOIP,CN,本地直连
  - MATCH,漏网之鱼
EOF

}
# Random salt
initRandomSalt() {
    local chars="abcdefghijklmnopqrtuxyz"
    local initCustomPath=
    for i in {1..10}; do
        echo "${i}" >/dev/null
        initCustomPath+="${chars:RANDOM%${#chars}:1}"
    done
    echo "${initCustomPath}"
}
viewAccountsByUser() {
    readInstallType
    local users tempDir
    users=$(collectAccountUsers) || return 1
    selectAccountUser "${users}" || return 0
    tempDir=$(mktemp -d) || return 1
    chmod 700 "${tempDir}" || { rm -rf "${tempDir}"; return 1; }
    (
        trap 'rm -rf "${tempDir}"' EXIT
        showAccounts 1 "${accountSelectionKey}" "${tempDir}"
    )
}

# Shared subscription presentation for viewing and generation.
showUserSubscriptions() {
    local subscriptionUser=$1 emailMd5=$2 currentDomain=$3
    local publishDir=$4 subscriptionScheme=$5
    local format file subscriptionURL title description index=0
    local -a availableFormats=()
    for format in default clashMetaProfiles sing-box; do
        file="${publishDir}/${format}/${emailMd5}"
        [[ -s "${file}" ]] && availableFormats+=("${format}")
    done
    echoContent brightPurple "\n◆ User subscriptions / SUBSCRIPTIONS"
    printf 'User \033[93m%s\033[0m  /  Available \033[93m%s\033[0m types\n' "${subscriptionUser}" "${#availableFormats[@]}"
    if [[ ${#availableFormats[@]} -eq 0 ]]; then
        echoContent yellow "  No subscription files exist for this user. Use 6.Generate/update subscriptions first."
        return 1
    fi
    for format in "${availableFormats[@]}"; do
        index=$((index + 1))
        case "${format}" in
        default) title="General subscription"; description="For v2rayN, v2rayNG and compatible clients" ;;
        clashMetaProfiles) title="Mihomo subscription"; description="For Clash Verge Rev and compatible clients" ;;
        sing-box) title="sing-box subscription"; description="For sing-box clients" ;;
        esac
        echo
        echoContent gray "────────────────────────────────────────"
        printf '\033[95m%02d\033[0m  ' "${index}"
        echoContent skyBlue "${title}"
        echoContent gray "${description}"
        echo
        subscriptionURL="${subscriptionScheme}://${currentDomain}/s/${format}/${emailMd5}"
        echoContent gold "Subscription link\n"
        echoContent brightGreen "${subscriptionURL}"
        echo
        if [[ "${release}" != "alpine" ]] && command -v qrencode >/dev/null 2>&1; then
            printf '%s\n' "${subscriptionURL}" | qrencode -s 10 -m 1 -t UTF8
            echo
        fi
        echoContent gold "Online QR code\n"
        echoContent brightGreen "https://api.qrserver.com/v1/create-qr-code/?size=400x400&data=${subscriptionURL}"
    done
    echo
    echoContent gray "Copy a link or scan its QR code to import. Keep links private."

}

viewSubscriptionByUser() {
    readInstallType
    local users
    users=$(collectAccountUsers) || return 1
    selectAccountUser "${users}" || return 0
    readNginxSubscribe
    if [[ -z "${subscribePort}" || ! -f /etc/v2ray-agent/subscribe_local/subscribeSalt ]]; then
        echoContent yellow " ---> Subscription service is not initialized. Generating/updating subscriptions now."
        subscribe || return 1
        readNginxSubscribe
    fi
    local subscribeSalt emailMd5 currentDomain publishDir
    subscribeSalt=$(cat /etc/v2ray-agent/subscribe_local/subscribeSalt) || return 1
    emailMd5=$(printf '%s\n' "${accountSelectionKey}${subscribeSalt}" | md5sum | awk '{print $1}')
    currentDomain=${currentHost}
    if [[ -n "${subscribePort}" ]]; then
        if [[ "${subscribeType}" == http ]]; then
            currentDomain="$(getPublicIP):${subscribePort}"
        else
            currentDomain="${currentHost}:${subscribePort}"
        fi
    elif [[ -n "${currentDefaultPort}" && "${currentDefaultPort}" != "443" ]]; then
        currentDomain="${currentHost}:${currentDefaultPort}"
    fi
    publishDir=/etc/v2ray-agent/subscribe
    showUserSubscriptions "${accountSelectionKey}" "${emailMd5}" "${currentDomain}" "${publishDir}" "${subscribeType}"
}

# Subscribe
subscribe() (
    umask 022
    readInstallProtocolType
    if [[ "${currentInstallProtocolType}" == ",20," ]]; then
        echoContent yellow " ---> Only SOCKS5 inbound is installed; use the SOCKS5 inbound menu"
        return 1
    fi
    installSubscribe || return 1

    readNginxSubscribe
    local publishedDir=/etc/v2ray-agent/subscribe
    local subscribePublishPath publishBackup saltPath saltBackup saltTemp status hadPublished=false hadSalt=false publishStarted=false
    subscribePublishPath=$(mktemp -d "${publishedDir}.new.XXXXXX") || return 1
    publishBackup="${subscribePublishPath}.previous"
    saltPath=/etc/v2ray-agent/subscribe_local/subscribeSalt
    saltBackup="${subscribePublishPath}.salt.previous"
    saltTemp="${subscribePublishPath}.salt.new"
    # Roll back failed publication and remove staging files on every exit.
    trap '
    status=$?
    if [[ "${publishStarted}" == true && ${status} -ne 0 ]]; then
        if [[ -d "${publishBackup}" ]]; then
            rm -rf "${publishedDir}"
            mv -f "${publishBackup}" "${publishedDir}" || status=1
        elif [[ "${hadPublished}" == false ]]; then
            rm -rf "${publishedDir}"
        fi
        if [[ -f "${saltBackup}" ]]; then
            mv -f "${saltBackup}" "${saltPath}" || status=1
        elif [[ "${hadSalt}" == false ]]; then
            rm -f "${saltPath}"
        fi
    fi
    rm -rf "${subscribePublishPath}" "${publishBackup}" "${saltBackup}" "${saltTemp}"
    exit "${status}"
    ' EXIT
    mkdir -p "${subscribePublishPath}/"{default,clashMeta,clashMetaProfiles,sing-box,sing-box_profiles} || return 1
    local renewSalt=$1
    local showStatus=$2
    if [[ "${coreInstallType}" == "1" || "${coreInstallType}" == "2" ]]; then

        echoContent skyBlue "-------------------------Remarks--------------------- ----------"
        echoContent yellow "# When adding an account or modifying an account, you need to re-check the subscription before the subscription content for external access will be regenerated"
        echoContent red "# You need to manually enter the md5 encrypted salt value. If you don't know, just use random"
        echoContent yellow "# Does not affect the content of added remote subscriptions\n"

        if [[ -f "/etc/v2ray-agent/subscribe_local/subscribeSalt" && -n $(cat "/etc/v2ray-agent/subscribe_local/subscribeSalt") ]]; then
            if [[ -z "${renewSalt}" ]]; then
                read -r -p "Read the Salt set by the last installation. Do you want to use the Salt generated last time? [y/n]:" historySaltStatus
                if [[ "${historySaltStatus}" == "y" ]]; then
                    subscribeSalt=$(cat /etc/v2ray-agent/subscribe_local/subscribeSalt)
                else
                    read -r -p "Please enter the salt value, [Enter] use random:" subscribeSalt
                fi
            else
                subscribeSalt=$(cat /etc/v2ray-agent/subscribe_local/subscribeSalt)
            fi
        else
            read -r -p "Please enter the salt value, [Enter] use random:" subscribeSalt
            showStatus=
        fi

        if [[ -z "${subscribeSalt}" ]]; then
            subscribeSalt=$(initRandomSalt)
        fi
        echoContent yellow "\n ---> Salt: ${subscribeSalt}"

        rm -rf /etc/v2ray-agent/subscribe_local/default/*
        rm -rf /etc/v2ray-agent/subscribe_local/clashMeta/*
        rm -rf /etc/v2ray-agent/subscribe_local/sing-box/*
        showAccounts >/dev/null || return 1
        if [[ -n $(ls /etc/v2ray-agent/subscribe_local/default/) ]]; then
            if [[ -f "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl" && -n $(cat "/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl") ]]; then
                if [[ -z "${renewSalt}" ]]; then
                    read -r -p " Other subscriptions detected , Update ?[y/n]" updateOtherSubscribeStatus
                else
                    updateOtherSubscribeStatus=y
                fi
            fi
            local subscribePortLocal="${subscribePort}"
            local email
            while IFS= read -r email; do
                email=$(echo "${email}" | awk -F "[d][e][f][a][u][l][t][/]" '{print $2}')

                local emailMd5=
                emailMd5=$(echo -n "${email}${subscribeSalt}"$'\n' | md5sum | awk '{print $1}')

                cat "/etc/v2ray-agent/subscribe_local/default/${email}" >>"${subscribePublishPath}/default/${emailMd5}" || return 1
                if [[ "${updateOtherSubscribeStatus}" == "y" ]]; then
                    updateRemoteSubscribe "${emailMd5}" "${email}" "${subscribePublishPath}"
                fi
                local base64Result
                base64Result=$(base64 -w 0 "${subscribePublishPath}/default/${emailMd5}") || return 1
                echo "${base64Result}" >"${subscribePublishPath}/default/${emailMd5}" || return 1
                echoContent yellow "--------------------------------------------------------------"
                local currentDomain=${currentHost}

                if [[ -n "${currentDefaultPort}" && "${currentDefaultPort}" != "443" ]]; then
                    currentDomain="${currentHost}:${currentDefaultPort}"
                fi
                if [[ -n "${subscribePortLocal}" ]]; then
                    if [[ "${subscribeType}" == "http" ]]; then
                        currentDomain="$(getPublicIP):${subscribePort}"
                    else
                        currentDomain="${currentHost}:${subscribePort}"
                    fi
                fi
                if [[ -f "/etc/v2ray-agent/subscribe_local/clashMeta/${email}" ]]; then
                    cat "/etc/v2ray-agent/subscribe_local/clashMeta/${email}" >>"${subscribePublishPath}/clashMeta/${emailMd5}" || return 1

                    sed -i '1i\proxies:' "${subscribePublishPath}/clashMeta/${emailMd5}" || return 1

                    local clashProxyUrl="${subscribeType}://${currentDomain}/s/clashMeta/${emailMd5}"
                    clashMetaConfig "${clashProxyUrl}" "${emailMd5}" "${subscribePublishPath}" || return 1
                fi
                if [[ -f "/etc/v2ray-agent/subscribe_local/sing-box/${email}" ]]; then
                    cp "/etc/v2ray-agent/subscribe_local/sing-box/${email}" "${subscribePublishPath}/sing-box_profiles/${emailMd5}" || return 1

                    echoContent skyBlue " ---> Download sing-box generic configuration file "
                    if [[ "${release}" == "alpine" ]]; then
                        wget -O "${subscribePublishPath}/sing-box/${emailMd5}_download" -q "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/documents/sing-box.json" || return 1
                    else
                        wget -O "${subscribePublishPath}/sing-box/${emailMd5}_download" -q "${wgetShowProgressStatus}" "https://raw.githubusercontent.com/mack-a/v2ray-agent/master/documents/sing-box.json" || return 1
                    fi

                    jq --slurpfile nodes "/etc/v2ray-agent/subscribe_local/sing-box/${email}" '
                      .outbounds |= (map(if has("outbounds") then .outbounds += ($nodes[0] | map(.tag)) else . end) + $nodes[0])' \
                        "${subscribePublishPath}/sing-box/${emailMd5}_download" >"${subscribePublishPath}/sing-box/${emailMd5}_tmp" &&
                        mv -f "${subscribePublishPath}/sing-box/${emailMd5}_tmp" "${subscribePublishPath}/sing-box/${emailMd5}" || return 1
                    rm -f "${subscribePublishPath}/sing-box/${emailMd5}_download"
                fi
                if [[ -z "${showStatus}" ]]; then
                    showUserSubscriptions "${email}" "${emailMd5}" "${currentDomain}" "${subscribePublishPath}" "${subscribeType}" || return 1
                else
                    echoContent green " ---> email:${email}, Subscription updated , Refresh the subscription in your client "
                fi

            done < <(find /etc/v2ray-agent/subscribe_local/default/ -type f)
        fi
        if [[ -f "${saltPath}" ]]; then
            cp -p "${saltPath}" "${saltBackup}" || return 1
            hadSalt=true
        fi
        printf '%s\n' "${subscribeSalt}" >"${saltTemp}" || return 1
        if [[ -d "${publishedDir}" ]]; then
            hadPublished=true
        fi
        chmod 755 "${subscribePublishPath}" || return 1
        publishStarted=true
        if [[ "${hadPublished}" == true ]]; then
            mv -f "${publishedDir}" "${publishBackup}" || return 1
        fi
        mv -f "${subscribePublishPath}" "${publishedDir}" || return 1
        mv -f "${saltTemp}" "${saltPath}" || return 1
        publishStarted=false
    else
        echoContent red " ---> The disguise site is not installed and the subscription service cannot be used"
    fi
)

# Update remote subscription
updateRemoteSubscribe() {

    local emailMD5=$1
    local email=$2
    local publishPath=${3:-/etc/v2ray-agent/subscribe}
    while read -r line; do
        local subscribeType=
        subscribeType="https"

        local serverAlias=
        serverAlias=$(echo "${line}" | awk -F "[:]" '{print $3}')

        local remoteUrl=
        remoteUrl=$(echo "${line}" | awk -F "[:]" '{print $1":"$2}')

        local subscribeTypeRemote=
        subscribeTypeRemote=$(echo "${line}" | awk -F "[:]" '{print $4}')

        if [[ -n "${subscribeTypeRemote}" ]]; then
            subscribeType="${subscribeTypeRemote}"
        fi
        local clashMetaProxies=

        clashMetaProxies=$(curl -s "${subscribeType}://${remoteUrl}/s/clashMeta/${emailMD5}" | sed '/proxies:/d' | sed "s/\"${email}/\"${email}_${serverAlias}/g")

        if ! echo "${clashMetaProxies}" | grep -q "nginx" && [[ -n "${clashMetaProxies}" ]]; then
            echo "${clashMetaProxies}" >>"${publishPath}/clashMeta/${emailMD5}"
            echoContent green " ---> clashMeta subscription ${remoteUrl}:${email} updated successfully "
        else
            echoContent red " ---> clashMeta subscription ${remoteUrl}:${email} does not exist "
        fi

        local default=
        default=$(curl -s "${subscribeType}://${remoteUrl}/s/default/${emailMD5}")

        if ! echo "${default}" | grep -q "nginx" && [[ -n "${default}" ]]; then
            default=$(echo "${default}" | base64 -d | sed "s/#${email}/#${email}_${serverAlias}/g")
            echo "${default}" >>"${publishPath}/default/${emailMD5}"

            echoContent green " ---> generic subscription ${remoteUrl}:${email} updated successfully "
        else
            echoContent red " ---> generic subscription ${remoteUrl}:${email} does not exist "
        fi

        local singBoxSubscribe=
        singBoxSubscribe=$(curl -s "${subscribeType}://${remoteUrl}/s/sing-box_profiles/${emailMD5}")

        if ! echo "${singBoxSubscribe}" | grep -q "nginx" && [[ -n "${singBoxSubscribe}" ]]; then
            singBoxSubscribe=${singBoxSubscribe//tag\": \"${email}/tag\": \"${email}_${serverAlias}}
            singBoxSubscribe=$(jq ". +=${singBoxSubscribe}" "/etc/v2ray-agent/subscribe_local/sing-box/${email}")
            echo "${singBoxSubscribe}" | jq . >"/etc/v2ray-agent/subscribe_local/sing-box/${email}"

            echoContent green " ---> generic subscription ${remoteUrl}:${email} updated successfully "
        else
            echoContent red " ---> generic subscription ${remoteUrl}:${email} does not exist "
        fi

    done < <(grep -v '^$' <"/etc/v2ray-agent/subscribe_remote/remoteSubscribeUrl")
}

# switch alpn
switchAlpn() {
    echoContent skyBlue "\nFunction 1/${totalProgress}: switch alpn"
    if [[ -z ${currentAlpn} ]]; then
        echoContent red " ---> Unable to read alpn, please check whether it is installed"
        exit 0
    fi

    echoContent red "\n=============================================================="
    echoContent green "The first bit of the current alpn is: ${currentAlpn}"
    echoContent yellow "1.When http/1.1 is the first, trojan is available, and some gRPC clients are available [the client supports manual selection of alpn]"
    echoContent yellow "2.When h2 is the first, gRPC is available, and some trojan clients are available [the client supports manual selection of alpn]"
    echoContent yellow "3.If the client does not support manual alpn replacement, it is recommended to use this function to change the server alpn order to use the corresponding protocol"
    echoContent red "=============================================================="

    if [[ "${currentAlpn}" == "http/1.1" ]]; then
        echoContent yellow "1.Switch alpn h2 first"
    elif [[ "${currentAlpn}" == "h2" ]]; then
        echoContent yellow "1.Switch alpn http/1.1 first"
    else
        echoContent red 'does not comply'
    fi

    echoContent red "=============================================================="

    read -r -p "Please select:" selectSwitchAlpnType
    if [[ "${selectSwitchAlpnType}" == "1" && "${currentAlpn}" == "http/1.1" ]]; then

        local frontingTypeJSON
        frontingTypeJSON=$(jq -r ".inbounds[0].streamSettings.tlsSettings.alpn = [\"h2\",\"http/1.1\"]" ${configPath}${frontingType}.json)
        echo "${frontingTypeJSON}" | jq . >${configPath}${frontingType}.json

    elif [[ "${selectSwitchAlpnType}" == "1" && "${currentAlpn}" == "h2" ]]; then
        local frontingTypeJSON
        frontingTypeJSON=$(jq -r ".inbounds[0].streamSettings.tlsSettings.alpn =[\"http/1.1\",\"h2\"]" ${configPath}${frontingType}.json)
        echo "${frontingTypeJSON}" | jq . >${configPath}${frontingType}.json
    else
        echoContent red " ---> Wrong selection"
        exit 0
    fi
    reloadCore
}

#Initialize realityKey
initRealityKey() {
    echoContent skyBlue "\n========================== Generate key ================= =========\n"
    if [[ -n "${currentRealityPublicKey}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p "Read the last installation record. Do you want to use the PublicKey/PrivateKey from the last installation? [y/n]:" historyKeyStatus
        echo
        if [[ "${historyKeyStatus}" == "y" ]]; then
            realityPrivateKey=${currentRealityPrivateKey}
            realityPublicKey=${currentRealityPublicKey}
        fi
    elif [[ -n "${currentRealityPublicKey}" && -n "${lastInstallationConfig}" ]]; then
        realityPrivateKey=${currentRealityPrivateKey}
        realityPublicKey=${currentRealityPublicKey}
    fi
    if [[ -z "${realityPrivateKey}" ]]; then
        if [[ "${selectCoreType}" == "2" || "${coreInstallType}" == "2" ]]; then
            realityX25519Key=$(/etc/v2ray-agent/sing-box/sing-box generate reality-keypair)
            realityPrivateKey=$(echo "${realityX25519Key}" | head -1 | awk '{print $2}')
            realityPublicKey=$(echo "${realityX25519Key}" | tail -n 1 | awk '{print $2}')
            echo "publicKey:${realityPublicKey}" >/etc/v2ray-agent/sing-box/conf/config/reality_key
        else
            read -r -p " Enter Private Key[ Enter to generate automatically ]:" historyPrivateKey
            if [[ -n "${historyPrivateKey}" ]]; then
                realityX25519Key=$(/etc/v2ray-agent/xray/xray x25519 -i "${historyPrivateKey}")
            else
                realityX25519Key=$(/etc/v2ray-agent/xray/xray x25519)
            fi
            realityPrivateKey=$(echo "${realityX25519Key}" | grep "PrivateKey" | awk '{print $2}')
            realityPublicKey=$(echo "${realityX25519Key}" | grep "Password" | awk '{print $3}')
            if [[ -z "${realityPrivateKey}" ]]; then
                echoContent red " The entered Private Key invalid "
                initRealityKey
            else
                echoContent green "\n privateKey:${realityPrivateKey}"
                echoContent green "\n publicKey:${realityPublicKey}"
            fi
        fi
    fi
}
# 初始化 mldsa65Seed
initRealityMldsa65() {
    echoContent skyBlue "\n Generate Reality mldsa65\n"
    if /etc/v2ray-agent/xray/xray tls ping "${realityServerName}:${realityDomainPort}" 2>/dev/null | grep -q "X25519MLKEM768"; then
        length=$(/etc/v2ray-agent/xray/xray tls ping "${realityServerName}:${realityDomainPort}" | grep "Certificate chain's total length:" | awk '{print $5}' | head -1)

        if [ "$length" -gt 3500 ]; then
            if [[ -n "${currentRealityMldsa65Seed}" && -z "${lastInstallationConfig}" ]]; then
                read -r -p " Previous installation detected , Reuse the previously installed Seed/Verify ?[y/n]:" historyMldsa65Status
                echo
                if [[ "${historyMldsa65Status}" == "y" ]]; then
                    realityMldsa65Seed=${currentRealityMldsa65Seed}
                    realityMldsa65Verify=${currentRealityMldsa65Verify}
                fi
            elif [[ -n "${currentRealityMldsa65Seed}" && -n "${lastInstallationConfig}" ]]; then
                realityMldsa65Seed=${currentRealityMldsa65Seed}
                realityMldsa65Verify=${currentRealityMldsa65Verify}
            fi
            if [[ -z "${realityMldsa65Seed}" ]]; then
                #        if [[ "${selectCoreType}" == "2" || "${coreInstallType}" == "2" ]]; then
                #            realityX25519Key=$(/etc/v2ray-agent/sing-box/sing-box generate reality-keypair)
                #            realityPrivateKey=$(echo "${realityX25519Key}" | head -1 | awk '{print $2}')
                #            realityPublicKey=$(echo "${realityX25519Key}" | tail -n 1 | awk '{print $2}')
                #            echo "publicKey:${realityPublicKey}" >/etc/v2ray-agent/sing-box/conf/config/reality_key
                #        else
                realityMldsa65=$(/etc/v2ray-agent/xray/xray mldsa65)
                realityMldsa65Seed=$(echo "${realityMldsa65}" | head -1 | awk '{print $2}')
                realityMldsa65Verify=$(echo "${realityMldsa65}" | tail -n 1 | awk '{print $2}')
                #        fi
            fi
            #    echoContent green "\n Seed:${realityMldsa65Seed}"
            #    echoContent green "\n Verify:${realityMldsa65Verify}"
        else
            echoContent green " The target domain supports X25519MLKEM768, but its certificate chain is too short , Skip ML-DSA-65."
            echo
        fi
    else
        echoContent green " The target domain does not support X25519MLKEM768, Skip ML-DSA-65."
    fi
}
# Check whether the reality domain name matches
checkRealityDest() {
    local traceResult=
    traceResult=$(curl -s "https://$(echo "${realityDestDomain}" | cut -d ':' -f 1)/cdn-cgi/trace" | grep "visit_scheme=https")
    if [[ -n "${traceResult}" ]]; then
        echoContent red "\n ---> Do not use domains with enabled Cloudflare proxy-enabled domains . Forcing this may cause VPS traffic abuse by others , You are responsible for the consequences .\n"
        read -r -p "Continue? [y/n]" setRealityDestStatus
        if [[ "${setRealityDestStatus}" != 'y' ]]; then
            exit 0
        fi
        echoContent yellow "\n --->Ignore the risks and continue using"
    fi
}

# Initialize the ServersName available to the client
initRealityClientServersName() {
    local realityDestDomainList=
    if [[ "${coreInstallType}" == "1" || "${selectCoreType}" == "1" ]]; then
        realityDestDomainList="download-installer.cdn.mozilla.net,addons.mozilla.org,s0.awsstatic.com,d1.awsstatic.com,images-na.ssl-images-amazon.com,m.media-amazon.com,player.live-video.net,one-piece.com,lol.secure.dyn.riotcdn.net,www.lovelive-anime.jp,academy.nvidia.com,dl.google.com,www.google-analytics.com,www.caltech.edu,www.calstatela.edu,www.suny.edu,www.suffolk.edu,www.python.org,vuejs-jp.org,vuejs.org,zh-hk.vuejs.org,react.dev,www.java.com,www.oracle.com,www.mysql.com,www.mongodb.com,redis.io,cname.vercel-dns.com,vercel-dns.com,www.swift.com,academy.nvidia.com,www.swift.com,www.cisco.com,www.asus.com,www.samsung.com,www.amd.com,www.umcg.nl,www.fom-international.com,www.u-can.co.jp,github.io"
    elif [[ "${coreInstallType}" == "2" || "${selectCoreType}" == "2" ]]; then
        realityDestDomainList="download-installer.cdn.mozilla.net,addons.mozilla.org,s0.awsstatic.com,d1.awsstatic.com,images-na.ssl-images-amazon.com,m.media-amazon.com,player.live-video.net,one-piece.com,www.lovelive-anime.jp,academy.nvidia.com,dl.google.com,www.google-analytics.com,www.python.org,vuejs-jp.org,vuejs.org,zh-hk.vuejs.org,react.dev,www.oracle.com,www.mysql.com,www.mongodb.com,cname.vercel-dns.com,vercel-dns.com,www.swift.com,academy.nvidia.com,www.swift.com,www.cisco.com,www.asus.com,www.samsung.com,www.amd.com,www.fom-international.com,github.io"
    fi
    if [[ -n "${realityServerName}" && -z "${lastInstallationConfig}" ]]; then
        if echo ${realityDestDomainList} | grep -q "${realityServerName}"; then
            read -r -p " Previous installation setting detected: Reality Domain , Use ?[y/n]:" realityServerNameStatus
            if [[ "${realityServerNameStatus}" != "y" ]]; then
                realityServerName=
                realityDomainPort=
            fi
        else
            realityServerName=
            realityDomainPort=
        fi
    elif [[ -n "${realityServerName}" && -z "${lastInstallationConfig}" ]]; then
        realityServerName=
        realityDomainPort=
    fi

    if [[ -z "${realityServerName}" ]]; then
        if [[ -n "${domain}" ]]; then
            echo
            read -r -p " Use ${domain} as the Reality target domain ?[y/n]:" realityServerNameCurrentDomainStatus
            if [[ "${realityServerNameCurrentDomainStatus}" == "y" ]]; then
                realityServerName="${domain}"
                if [[ "${selectCoreType}" == "1" ]]; then
                    if [[ -z "${subscribePort}" ]]; then
                        echo
                        installSubscribe
                        readNginxSubscribe
                        realityDomainPort="${subscribePort}"
                    else
                        realityDomainPort="${subscribePort}"
                    fi
                fi
                if [[ "${selectCoreType}" == "2" ]]; then
                    if [[ -z "${subscribePort}" ]]; then
                        echo
                        installSubscribe
                        readNginxSubscribe
                        realityDomainPort="${subscribePort}"
                    else
                        realityDomainPort="${subscribePort}"
                    fi
                fi
            fi
        fi
        if [[ -z "${realityServerName}" ]]; then
            realityDomainPort=443
            echoContent skyBlue "\n================ Configure serverNames available to the client ================\n"
            echoContent yellow "#Notes"
            echoContent green "List of serverNames available to the client: https://www.v2ray-agent.com/archives/1680104902581#heading-8\n"
            echoContent yellow "Input example: addons.mozilla.org\n"
            read -r -p " Enter the target domain , [ Enter ] Random domain , Default port 443:" realityServerName
            if [[ -z "${realityServerName}" ]]; then
                count=$(echo ${realityDestDomainList} | awk -F',' '{print NF}')
                randomNum=$(randomNum 1 "${count}")

                realityServerName=$(echo "${realityDestDomainList}" | awk -F ',' -v randomNum="$randomNum" '{print $randomNum}')
            fi
            if echo "${realityServerName}" | grep -q ":"; then
                realityDomainPort=$(echo "${realityServerName}" | awk -F "[:]" '{print $2}')
                realityServerName=$(echo "${realityServerName}" | awk -F "[:]" '{print $1}')
            fi
        fi
    fi

    realityDestDomain="${realityServerName}:${realityDomainPort}"
    echoContent yellow "\n ---> Client server name : ${realityServerName}:${realityDomainPort}\n"
    if [[ "${coreInstallType}" == "2" || "${selectCoreType}" == "2" ]]; then
        checkRealityDest
    fi
}
# 初始化reality端口
initXrayRealityPort() {
    if [[ -n "${xrayVLESSRealityPort}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p " Previous installation detected , Reuse the previous installation port ?[y/n]:" historyRealityPortStatus
        if [[ "${historyRealityPortStatus}" == "y" ]]; then
            realityPort=${xrayVLESSRealityPort}
        fi
    elif [[ -n "${xrayVLESSRealityPort}" && -n "${lastInstallationConfig}" ]]; then
        realityPort=${xrayVLESSRealityPort}
    fi

    if [[ -z "${realityPort}" ]]; then
        #        if [[ -n "${port}" ]]; then
        #        if [[ -n "${port}" ]]; then
        #            if [[ "${realityPortTLSVisionStatus}" == "y" ]]; then
        #                realityPort=${port}
        #            fi
        #        fi
        #        if [[ -z "${realityPort}" ]]; then
        echoContent yellow " Enter the port [ Enter for random 10000-30000]"

        read -r -p " Port :" realityPort
        if [[ -z "${realityPort}" ]]; then
            realityPort=$((RANDOM % 20001 + 10000))
        fi
        #        fi
        if [[ -n "${realityPort}" && "${xrayVLESSRealityPort}" == "${realityPort}" ]]; then
            handleXray stop
        else
            checkPort "${realityPort}"
        fi
    fi
    if [[ -z "${realityPort}" ]]; then
        initXrayRealityPort
    else
        allowPort "${realityPort}"
        echoContent yellow "\n ---> Port : ${realityPort}"
    fi

}
# 初始化XHTTP端口
initXrayXHTTPort() {
    if [[ -n "${xrayVLESSRealityXHTTPort}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p " Previous installation detected , Reuse the previous installation port ?[y/n]:" historyXHTTPortStatus
        if [[ "${historyXHTTPortStatus}" == "y" ]]; then
            xHTTPort=${xrayVLESSRealityXHTTPort}
        fi
    elif [[ -n "${xrayVLESSRealityXHTTPort}" && -n "${lastInstallationConfig}" ]]; then
        xHTTPort=${xrayVLESSRealityXHTTPort}
    fi

    if [[ -z "${xHTTPort}" ]]; then

        echoContent yellow " Enter the port [ Enter for random 10000-30000]"
        read -r -p " Port :" xHTTPort
        if [[ -z "${xHTTPort}" ]]; then
            xHTTPort=$((RANDOM % 20001 + 10000))
        fi
        if [[ -n "${xHTTPort}" && "${xrayVLESSRealityXHTTPort}" == "${xHTTPort}" ]]; then
            handleXray stop
        else
            checkPort "${xHTTPort}"
        fi
    fi
    if [[ -z "${xHTTPort}" ]]; then
        initXrayXHTTPort
    else
        allowPort "${xHTTPort}"
        allowPort "${xHTTPort}" "udp"
        echoContent yellow "\n ---> Port : ${xHTTPort}"
    fi
}

# 初始化 XHTTP TLS 公网 TCP 端口
initXrayXHTTPTLSPort() {
    xHTTPTLSPort=
    if [[ -n "${xrayVLESSXHTTPTLSPort}" && -z "${lastInstallationConfig}" ]]; then
        read -r -p " Previous installation detected , Reuse the previous installation port ?[y/n]:" historyXHTTPTLSPortStatus
        echo
        [[ "${historyXHTTPTLSPortStatus}" == "y" ]] && xHTTPTLSPort=${xrayVLESSXHTTPTLSPort}
    elif [[ -n "${xrayVLESSXHTTPTLSPort}" && -n "${lastInstallationConfig}" ]]; then
        xHTTPTLSPort=${xrayVLESSXHTTPTLSPort}
    fi
    if [[ -z "${xHTTPTLSPort}" ]]; then
        read -r -p " Enter XHTTP TLS public TCP Port [ Enter for random 10000-30000]:" xHTTPTLSPort
    fi
    if [[ -z "${xHTTPTLSPort}" ]]; then
        local attempts=0
        local randomPortFound=false
        while ((attempts < 20)); do
            xHTTPTLSPort=$((RANDOM % 20001 + 10000))
            if isValidXHTTPTLSPort "${xHTTPTLSPort}" && checkPort "${xHTTPTLSPort}" transaction; then
                randomPortFound=true
                break
            fi
            attempts=$((attempts + 1))
            xHTTPTLSPort=
        done
        if [[ "${randomPortFound}" != true ]]; then
            echoContent red " ---> Random XHTTP TLS ports are all occupied "
            return 1
        fi
    fi
    if ! isValidXHTTPTLSPort "${xHTTPTLSPort}"; then
        echoContent red " ---> XHTTP TLS Invalid port "
        return 1
    fi
    checkPort "${xHTTPTLSPort}" transaction || return 1
    allowPort "${xHTTPTLSPort}"
    echoContent yellow "\n ---> XHTTP TLS Port : ${xHTTPTLSPort}"
}

#realitymanagement
manageReality() {
    readInstallProtocolType
    readConfigHostPathUUID
    readCustomPort
    readSingBoxConfig

    if ! echo "${currentInstallProtocolType}" | grep -q -E "7,|8," || [[ -z "${coreInstallType}" ]]; then
        echoContent red "\n================================================ ================="
        exit 0
    fi

    if [[ "${coreInstallType}" == "1" ]]; then
        selectCustomInstallType=",7,"
        initXrayConfig custom 1 true || return 1
    elif [[ "${coreInstallType}" == "2" ]]; then
        if echo "${currentInstallProtocolType}" | grep -q ",7,"; then
            selectCustomInstallType=",7,"
        fi
        if echo "${currentInstallProtocolType}" | grep -q ",8,"; then
            selectCustomInstallType="${selectCustomInstallType},8,"
        fi
        initSingBoxConfig custom 1 true || return 1
    fi

    reloadCore || return 1
    subscribe false
}

# 安装reality scanner
installRealityScanner() {
    if [[ ! -f "/etc/v2ray-agent/xray/reality_scan/RealiTLScanner-linux-64" ]]; then
        version=$(curl -s https://api.github.com/repos/XTLS/RealiTLScanner/releases?per_page=1 | jq -r '.[]|.tag_name')
        wget -c -q -P /etc/v2ray-agent/xray/reality_scan/ "https://github.com/XTLS/RealiTLScanner/releases/download/${version}/RealiTLScanner-linux-64"
        chmod 655 /etc/v2ray-agent/xray/reality_scan/RealiTLScanner-linux-64
    fi
}
# reality scanner
realityScanner() {
    echoContent skyBlue "\n Progress 1/1 : Scan Reality Domain "
    echoContent red "\n=============================================================="
    echoContent yellow "# Notes"
    echoContent yellow " After scanning , Review scanned sites for suitability yourself , Proceed at your own risk "
    echoContent red " Some IDC do not allow scanning , such as BandwagonHost , Proceed at your own risk \n"
    echoContent yellow "1. Scan IPv4"
    echoContent yellow "2. Scan IPv6"
    echoContent red "=============================================================="
    read -r -p " Select :" realityScannerStatus
    local type=
    if [[ "${realityScannerStatus}" == "1" ]]; then
        type=4
    elif [[ "${realityScannerStatus}" == "2" ]]; then
        type=6
    fi

    read -r -p " Some IDC do not allow scanning , such as BandwagonHost , Proceed at your own risk , Continue ?[y/n]:" scanStatus

    if [[ "${scanStatus}" != "y" ]]; then
        exit 0
    fi

    publicIP=$(getPublicIP "${type}")
    echoContent yellow "IP:${publicIP}"
    if [[ -z "${publicIP}" ]]; then
        echoContent red " ---> Unable to obtain IP"
        exit 0
    fi

    read -r -p "IP correct ?[y/n]:" ipStatus
    if [[ "${ipStatus}" == "y" ]]; then
        echoContent yellow " Results are stored in /etc/v2ray-agent/xray/reality_scan/result.log file \n"
        /etc/v2ray-agent/xray/reality_scan/RealiTLScanner-linux-64 -addr "${publicIP}" | tee /etc/v2ray-agent/xray/reality_scan/result.log
    else
        echoContent red " ---> Unable to read the correct IP"
    fi
}
# hysteriaadmin
manageHysteria() {
    echoContent skyBlue "\nProgress 1/1: Hysteria Management"
    echoContent red "\n=============================================================="
    local hysteria2Status=
    if [[ -n "${singBoxConfigPath}" ]] && [[ -f "/etc/v2ray-agent/sing-box/conf/config/06_hysteria2_inbounds.json" ]]; then
        echoContent yellow "1.Reinstall"
        echoContent yellow "1.Reinstall"
        echoContent yellow "3.core management"
        echoContent yellow "4.View log"
        hysteria2Status=true
    else
        echoContent yellow "1.Installation"
        echoContent yellow "1.Installation"
    fi

    echoContent red "=============================================================="
    read -r -p " Select :" installHysteria2Status
    if [[ "${installHysteria2Status}" == "1" ]]; then
        singBoxHysteria2Install
    elif [[ "${installHysteria2Status}" == "2" && "${hysteria2Status}" == "true" ]]; then
        unInstallSingBox hysteria2
    elif [[ "${installHysteria2Status}" == "3" && "${hysteria2Status}" == "true" ]]; then
        portHoppingMenu hysteria2
    fi
}

#tuicadmin
manageTuic() {
    echoContent skyBlue "\nProgress 1/1: Tuic Management"
    echoContent red "\n=============================================================="
    local tuicStatus=
    if [[ -n "${singBoxConfigPath}" ]] && [[ -f "/etc/v2ray-agent/sing-box/conf/config/09_tuic_inbounds.json" ]]; then
        echoContent yellow "1.Installation"
        echoContent yellow "1.Reinstall"
        echoContent yellow "3.core management"
        echoContent yellow "4.View log"
        tuicStatus=true
    else
        echoContent yellow "1.Installation"
        echoContent yellow "1.Installation"
    fi

    echoContent red "=============================================================="
    read -r -p "Please select:" installTuicStatus
    if [[ "${installTuicStatus}" == "1" ]]; then
        singBoxTuicInstall
    elif [[ "${installTuicStatus}" == "2" && "${tuicStatus}" == "true" ]]; then
        unInstallSingBox tuic
    elif [[ "${installTuicStatus}" == "3" && "${tuicStatus}" == "true" ]]; then
        portHoppingMenu tuic
    fi
}
# sing-box log日志
singBoxLog() {
    cat <<EOF >/etc/v2ray-agent/sing-box/conf/config/log.json
{
  "log": {
    "disabled": $1,
    "level": "debug",
    "output": "/etc/v2ray-agent/sing-box/conf/box.log",
    "timestamp": true
  }
}
EOF

    if [[ -f /etc/v2ray-agent/sing-box/conf/config/00_socks5_guard.json ]]; then
        singBoxMergeConfig preserve || return 1
        socks5SingBoxService stop && socks5SingBoxService start
    else
        handleSingBox stop
        handleSingBox start
    fi
}

# sing-box 版本管理
singBoxVersionManageMenu() {
    echoContent skyBlue "\n Progress $1/${totalProgress} : sing-box version management "
    if [[ -z "${singBoxConfigPath}" ]]; then
        echoContent red " ---> No installation detected , Run the installer first "
        menu
        exit 0
    fi
    echoContent red "\n=============================================================="
    echoContent yellow "1. Upgrade sing-box"
    echoContent yellow "2. Stop sing-box"
    echoContent yellow "3. Start sing-box"
    echoContent yellow "4. Restart sing-box"
    echoContent yellow "=============================================================="
    local logStatus=
    if [[ -n "${singBoxConfigPath}" && -f "${singBoxConfigPath}log.json" && "$(jq -r .log.disabled "${singBoxConfigPath}log.json")" == "false" ]]; then
        echoContent yellow "5. Disable logging "
        logStatus=true
    else
        echoContent yellow "5. Enable logging "
        logStatus=false
    fi

    echoContent yellow "6. View logs "
    echoContent red "=============================================================="

    read -r -p " Select :" selectSingBoxType
    if [[ ! -f "${singBoxConfigPath}../box.log" ]]; then
        touch "${singBoxConfigPath}../box.log" >/dev/null 2>&1
    fi
    if [[ -f "${singBoxConfigPath}00_socks5_guard.json" ]]; then
        case "${selectSingBoxType}" in
        2) socks5SingBoxService stop; return $? ;;
        3|4)
            /etc/v2ray-agent/sing-box/sing-box check -c /etc/v2ray-agent/sing-box/conf/config.json || return 1
            if [[ "${selectSingBoxType}" == 4 ]]; then socks5SingBoxService stop || return 1; fi
            socks5SingBoxService start || return 1
            sleep 1
            socks5SingBoxService status
            return $?
            ;;
        esac
    fi
    if [[ "${selectSingBoxType}" == "1" ]]; then
        installSingBox 1 || return 1
        handleSingBox stop
        handleSingBox start
    elif [[ "${selectSingBoxType}" == "2" ]]; then
        handleSingBox stop
    elif [[ "${selectSingBoxType}" == "3" ]]; then
        handleSingBox start
    elif [[ "${selectSingBoxType}" == "4" ]]; then
        handleSingBox stop
        handleSingBox start
    elif [[ "${selectSingBoxType}" == "5" ]]; then
        singBoxLog ${logStatus}
        if [[ "${logStatus}" == "false" ]]; then
            tail -f "${singBoxConfigPath}../box.log"
        fi
    elif [[ "${selectSingBoxType}" == "6" ]]; then
        tail -f "${singBoxConfigPath}../box.log"
    fi
}

# main menu
menu() {
    cd "$HOME" || exit
    echoContent red "\n=============================================================="
    echoContent green "Author: mack-a"
    echoContent green " Current version: v3.6.1"
    echoContent green "Github：https://github.com/mack-a/v2ray-agent"
    echoContent green "Description: 8-in-1 coexistence script\c"
    showInstallStatus
    checkWgetShowProgress
    echoContent red "\n============================ Promotion area================ ============"
    echoContent red "                                              "
    echoContent yellow "VPS buying guide "
    echoContent green "https://www.v2ray-agent.com/archives/1679975663984"
    echoContent yellow " Annual 10 USD budget VPS AS4837"
    echoContent green "https://www.v2ray-agent.com/archives/racknerdtao-can-zheng-li-nian-fu-10mei-yuan"
    echoContent yellow " Premium standard plans DMIT CN2-GIA"
    echoContent green "https://www.v2ray-agent.com/archives/186cee7b-9459-4e57-b9b2-b07a4f36931c"
    echoContent yellow "VPS probe : https://ping.v2ray-agent.com/"
    echoContent red "                                              "
    echoContent red "=============================================================="
    if [[ -n "${coreInstallType}" ]]; then
        echoContent yellow "1.Reinstall"
    else
        echoContent yellow "1.Installation"
    fi

    echoContent yellow "2.Install in any combination"
    echoContent yellow "4.Hysteria2 Port Hopping"
    echoContent yellow "5.REALITY Management"
    echoContent yellow "6.Tuic Management"
    echoContent yellow "7.Account management"

    echoContent skyBlue "------------------------- Tools -----------------------------"
    echoContent yellow "8.Change the camouflage station"
    echoContent yellow "9.Update certificate"
    echoContent yellow "10.Change CDN node"
    echoContent yellow "11.Diversion tool"
    echoContent yellow "13.BT download management"
    echoContent yellow "14.Switch alpn"
    echoContent yellow "15.Domain name blacklist"
    echoContent skyBlue "-------------------------Version Management-------------------- ---------"
    echoContent yellow "16.core management"
    echoContent yellow "17.Update script"
    echoContent yellow "18.Install BBR and DD scripts"
    echoContent skyBlue "-------------------------Script Management-------------------- --- ------"
    echoContent yellow "19.View log"
    echoContent red "=============================================================="
    mkdirTools
    aliasInstall
    read -r -p "Please select:" selectInstallType
    case ${selectInstallType} in
    1)
        selectCoreInstall
        ;;
    2)
        selectCoreInstall
        ;;
    3)
        selectCoreInstall
        ;;
    4)
        manageHysteriaPortHopping
        ;;
    5)
        manageReality 1
        ;;
    6)
        manageTuic
        ;;
    7)
        manageAccount 1
        ;;
    8)
        updateNginxBlog 1
        ;;
    9)
        renewalTLS 1
        ;;
    10)
        manageCDN 1
        ;;
    11)
        routingToolsMenu 1
        ;;
    13)
        btTools 1
        ;;
    14)
        switchAlpn 1
        ;;
    15)
        blacklist 1
        ;;
    16)
        coreVersionManageMenu 1
        ;;
    17)
        updateV2RayAgent 1
        ;;
    18)
        bbrInstall
        ;;
    20)
        unInstall 1
        ;;
    esac
}


cronFunction
menu
